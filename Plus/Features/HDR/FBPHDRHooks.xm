// "Disable HDR": force SDR rendering app-wide, so HDR photos and video stop
// over-brightening the app.
//
// The brightness is not UIScreen.brightness but the display's EDR headroom: an
// HDR layer asks the compositor for luminance above SDR white, and Facebook's
// own shaders and CoreImage filters scale their output by the headroom the
// screen reports. Both have to go — the layers' request for EDR, and the
// headroom the app is told it has.
//
// The levers are all public or stable system API, none tied to a Facebook
// class, grouped below as layers asking for EDR (preferredDynamicRange,
// wantsExtendedDynamicRangeContent, the EDR ceiling and strength,
// toneMapToStandardDynamicRange, CAMetalLayer.EDRMetadata), the screen and view
// headroom properties, and the image dynamic-range properties — including
// Facebook's own image views, which are UIView subclasses carrying their own
// copy and so are missed entirely by the UIImageView hooks.
//
// contentsFormat is deliberately left alone. Downgrading RGBA16Float to 8-bit
// strips precision from ordinary wide-gamut content and buys nothing: a float
// layer whose EDR ceiling is 1.0 and whose EDR request is NO does not drive the
// panel brighter.
//
// Every forced value is one the system already accepts, so none of this can
// crash the host. Each group installs only when every selector it hooks is
// present, because hooking a missing selector creates it.

#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPTrace.h"

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdatomic.h>
#import <dlfcn.h>

// UIImageDynamicRangeStandard is 0. CALayer uses a string on iOS 26.
static const NSInteger kFBPDynamicRangeStandard = 0;

/// EDR headroom as a multiple of SDR white; 1.0 is "none".
static const CGFloat kFBPNoHeadroom = 1.0;

/// Mirror of the "Disable HDR" preference, and not FBPEnabled(), which is not
/// an optimisation: these hooks sit on Core Animation's own paths (a feed
/// scroll sets the EDR ceiling hundreds of times, and UIKit resolves the
/// headroom properties for every view). An NSUserDefaults read there puts a
/// cfprefsd round trip inside them and the app never launches at all, killed by
/// the watchdog. Seeded at install, refreshed from the settings notification.
static atomic_bool gFBPHDRDisabled = false;

static inline BOOL FBPHDRDisabled(void) {
    return atomic_load_explicit(&gFBPHDRDisabled, memory_order_relaxed);
}

static void FBPRefreshHDRFlag(void) {
    atomic_store_explicit(&gFBPHDRDisabled, FBPEnabled(FBPKeyDisableHDR) ? true : false,
                          memory_order_relaxed);
}

// Not in the public SDK. These declarations only tell the compiler the shapes;
// the per-selector guards in FBPInitHDRHooks are what check the platform.
@interface CALayer (FBPHDRPrivate)
- (void)setToneMapToStandardDynamicRange:(BOOL)toneMap;
- (void)setContentsMaximumDesiredEDR:(CGFloat)value;
- (void)setDisplayMaximumDesiredEDR:(CGFloat)value;
- (void)setContentsEDRStrength:(CGFloat)value;
@end

/// Puts a freshly created player layer on the SDR path, using properties the
/// layer already has, so a layer that would never show HDR is unaffected.
static void FBPToneMapLayerToSDR(CALayer *layer, const char *trace) {
    if (!layer || !FBPHDRDisabled()) {
        return;
    }
    if ([layer respondsToSelector:@selector(setToneMapToStandardDynamicRange:)]) {
        [layer setToneMapToStandardDynamicRange:YES];
    }
    // Sent, not called: the SDK marks this iOS 17+ and the deployment target
    // is older. -respondsToSelector: above asks the device, which is stricter.
    SEL wantsEDR = NSSelectorFromString(@"setWantsExtendedDynamicRangeContent:");
    if ([layer respondsToSelector:wantsEDR]) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(layer, wantsEDR, NO);
    }
    static BOOL traced = NO;
    if (!traced) { traced = YES; FBPTraceFire(trace); }
}

// Reapply on player replacement and on preference changes, not just init.
// Keep this off the scrolling / display-link path. All counters are aggregate.
static atomic_uint k37VideoPasses, k37ImagePasses, k37WindowPasses, k37MetalBlocks;
static NSUInteger k37ScalarPaths, k37FloatPaths;
static BOOL k37FloatContents, k37FloatDisplay, k37FloatStrength;
static BOOL k37CeilContents, k37CeilDisplay, k37Strength, k37PlayerHook, k37MetalHook;
static char rangeKey;
static BOOL K37MatchesArgument(Class cls,SEL sel,char c) {
    Method m=class_getInstanceMethod(cls,sel);
    if (!m || method_getNumberOfArguments(m)!=3) return NO;
    char type[12]={0};
    method_getArgumentType(m,2,type,sizeof(type));
    return type[0]==c;
}
static __thread BOOL k37Unmodified;
// Display-only fallback for photos. Retain the source only while the same
// restricted image is being presented. A reused cell never gets its old photo.
@interface K37HDRPhoto : NSObject
@property(nonatomic,strong) UIImage *original;
@property(nonatomic,weak) UIImage *displayed;
@end
@implementation K37HDRPhoto
@end

static char photoKey, itemMetadataKey, metalMetadataKey, layerRangeKey;
static atomic_uint restrictedPhotos, limitedItems, optedOutStreams, limitedSurfaces;
static BOOL hasPhotoRestriction, hasPlayerPolicy, hasHeadroom, hasLayerRange, hasItemMetadata;
static NSString *standardRange;
static NSUInteger installedImagePaths, installedVideoPaths;
static __thread BOOL updatingPhoto;
static BOOL K37TaggedPhoto(UIImage *image) {
    if (!hasPhotoRestriction || !image) return NO;
    SEL high=NSSelectorFromString(@"isHighDynamicRange");
    return [image respondsToSelector:high] && ((BOOL(*)(id,SEL))objc_msgSend)(image,high);
}
static UIImage *K37RestrictedDisplay(UIImageView *view,UIImage *input) {
    K37HDRPhoto *pair=objc_getAssociatedObject(view,&photoKey);
    if (pair && input && pair.displayed==input) {
        if (FBPHDRDisabled()) return input;
        input=pair.original;
    }
    if (pair && FBPHDRDisabled() && pair.original==input) {
        UIImage *cached=pair.displayed;
        if (cached) return cached;
    }
    if (pair) objc_setAssociatedObject(view,&photoKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!FBPHDRDisabled() || !K37TaggedPhoto(input) || input.images.count) return input;
    SEL restricted=NSSelectorFromString(@"imageRestrictedToStandardDynamicRange");
    if (![input respondsToSelector:restricted]) return input;
    UIImage *display=((UIImage *(*)(id,SEL))objc_msgSend)(input,restricted);
    if (!display || display==input) return input;
    K37HDRPhoto *record=[K37HDRPhoto new];
    record.original=input;
    record.displayed=display;
    objc_setAssociatedObject(view,&photoKey,record,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    atomic_fetch_add_explicit(&restrictedPhotos,1,memory_order_relaxed);
    return display;
}

// Keep detached items restorable without retaining the player or the asset.
// Item replacement is allowed off the main thread.
static NSHashTable<AVPlayerItem *> *K37LimitedItems(void) {
    static NSHashTable<AVPlayerItem *> *items;
    static dispatch_once_t once;
    dispatch_once(&once,^{ items=[NSHashTable weakObjectsHashTable]; });
    return items;
}
static void K37ApplyItem(AVPlayerItem *item,BOOL active) {
    if (!item || !hasItemMetadata) return;
    NSNumber *saved=objc_getAssociatedObject(item,&itemMetadataKey);
    if (active) {
        if (!saved) {
            objc_setAssociatedObject(item,&itemMetadataKey,@(item.appliesPerFrameHDRDisplayMetadata),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSHashTable *items=K37LimitedItems();
            @synchronized(items) { [items addObject:item]; }
            atomic_fetch_add_explicit(&limitedItems,1,memory_order_relaxed);
        }
        if (item.appliesPerFrameHDRDisplayMetadata) item.appliesPerFrameHDRDisplayMetadata=NO;
    } else if (saved) {
        objc_setAssociatedObject(item,&itemMetadataKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        item.appliesPerFrameHDRDisplayMetadata=saved.boolValue;
        NSHashTable *items=K37LimitedItems();
        @synchronized(items) { [items removeObject:item]; }
    }
}

static void K37ApplyLayerRange(CALayer *layer,BOOL active) {
    if (!hasLayerRange || !standardRange) return;
    SEL get=NSSelectorFromString(@"preferredDynamicRange"),set=NSSelectorFromString(@"setPreferredDynamicRange:");
    id old=objc_getAssociatedObject(layer,&layerRangeKey);
    if (active) {
        if (!old) {
            BOOL prior=k37Unmodified; k37Unmodified=YES;
            id original=((id(*)(id,SEL))objc_msgSend)(layer,get);
            k37Unmodified=prior;
            objc_setAssociatedObject(layer,&layerRangeKey,original ?: NSNull.null,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        ((void(*)(id,SEL,id))objc_msgSend)(layer,set,standardRange);
    } else if (old) {
        objc_setAssociatedObject(layer,&layerRangeKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        ((void(*)(id,SEL,id))objc_msgSend)(layer,set,old==NSNull.null ? nil : old);
    }
}
static void K37ApplyMetalMetadata(CALayer *layer,BOOL active) {
    SEL set=NSSelectorFromString(@"setEDRMetadata:"),get=NSSelectorFromString(@"EDRMetadata");
    if (![layer respondsToSelector:set] || ![layer respondsToSelector:get]) return;
    id prior=objc_getAssociatedObject(layer,&metalMetadataKey);
    if (active) {
        id metadata=((id(*)(id,SEL))objc_msgSend)(layer,get);
        if (metadata) {
            objc_setAssociatedObject(layer,&metalMetadataKey,metadata,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            ((void(*)(id,SEL,id))objc_msgSend)(layer,set,nil);
        }
    } else if (prior) {
        objc_setAssociatedObject(layer,&metalMetadataKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        ((void(*)(id,SEL,id))objc_msgSend)(layer,set,prior);
    }
}


static NSInteger K37OriginalRange(UIImageView *view) {
    k37Unmodified=YES;
    NSInteger old=((NSInteger (*)(id,SEL))objc_msgSend)(view,NSSelectorFromString(@"preferredImageDynamicRange"));
    k37Unmodified=NO;
    return old;
}
static char k37OriginalLayer;
static NSArray *K37RangeProperties(void) {
    static NSArray *props;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        props=@[@[@"wantsExtendedDynamicRangeContent",@"setWantsExtendedDynamicRangeContent:"],
                @[@"toneMapToStandardDynamicRange",@"setToneMapToStandardDynamicRange:"],
                @[@"contentsMaximumDesiredEDR",@"setContentsMaximumDesiredEDR:"],
                @[@"displayMaximumDesiredEDR",@"setDisplayMaximumDesiredEDR:"],
                @[@"contentsEDRStrength",@"setContentsEDRStrength:"],
                @[@"contentsHeadroom",@"setContentsHeadroom:"],
                @[@"inverseTonemappingEnabled",@"setInverseTonemappingEnabled:"],
                @[@"enableInverseTonemap",@"setEnableInverseTonemap:"]];
    });
    return props;
}
static void K37RememberLayer(CALayer *layer) {
    if (objc_getAssociatedObject(layer,&k37OriginalLayer)) return;
    NSMutableDictionary *old=[NSMutableDictionary dictionary];
    k37Unmodified=YES;
    for (NSArray *pair in K37RangeProperties()) {
        SEL get=NSSelectorFromString(pair[0]), set=NSSelectorFromString(pair[1]);
        Method m=class_getInstanceMethod(layer.class,get);
        if (!m || ![layer respondsToSelector:set]) continue;
        char type[12]={0}; method_getReturnType(m,type,sizeof(type));
        if (!K37MatchesArgument(layer.class,set,type[0])) continue;
        if (*type=='B' || *type=='c') old[pair[1]]=@(((BOOL(*)(id,SEL))objc_msgSend)(layer,get));
        if (*type=='f') old[pair[1]]=@(((float(*)(id,SEL))objc_msgSend)(layer,get));
        if (*type=='d') old[pair[1]]=@(((double(*)(id,SEL))objc_msgSend)(layer,get));
    }
    k37Unmodified=NO;
    objc_setAssociatedObject(layer,&k37OriginalLayer,old,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void K37RestoreLayer(CALayer *layer) {
    K37ApplyLayerRange(layer,NO);
    if ([layer isKindOfClass:CAMetalLayer.class]) K37ApplyMetalMetadata(layer,NO);
    if ([layer isKindOfClass:AVPlayerLayer.class]) K37ApplyItem(((AVPlayerLayer *)layer).player.currentItem,NO);
    NSDictionary *old=objc_getAssociatedObject(layer,&k37OriginalLayer);
    if (!old) return;
    objc_setAssociatedObject(layer,&k37OriginalLayer,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (NSString *name in old) {
        SEL set=NSSelectorFromString(name);
        NSNumber *v=old[name];
        if (K37MatchesArgument(layer.class,set,'d')) ((void(*)(id,SEL,double))objc_msgSend)(layer,set,v.doubleValue);
        else if (K37MatchesArgument(layer.class,set,'f')) ((void(*)(id,SEL,float))objc_msgSend)(layer,set,v.floatValue);
        else if (K37MatchesArgument(layer.class,set,'B') || K37MatchesArgument(layer.class,set,'c'))
            ((void(*)(id,SEL,BOOL))objc_msgSend)(layer,set,v.boolValue);
    }
}

static void K37VideoSDR(CALayer *layer) {
    if (!layer || !FBPHDRDisabled()) return;
    atomic_fetch_add_explicit(&k37VideoPasses,1,memory_order_relaxed);
    K37RememberLayer(layer);
    FBPToneMapLayerToSDR(layer,"hdr.rebindVideo");
    if (k37FloatContents) ((void(*)(id,SEL,float))objc_msgSend)(layer,@selector(setContentsMaximumDesiredEDR:),1.f);
    if (k37FloatDisplay) ((void(*)(id,SEL,float))objc_msgSend)(layer,@selector(setDisplayMaximumDesiredEDR:),1.f);
    if (k37FloatStrength) ((void(*)(id,SEL,float))objc_msgSend)(layer,@selector(setContentsEDRStrength:),0.f);
    if (k37CeilContents) [layer setContentsMaximumDesiredEDR:1.0];
    if (k37CeilDisplay) [layer setDisplayMaximumDesiredEDR:1.0];
    if (k37Strength) [layer setContentsEDRStrength:0];
    K37ApplyLayerRange(layer,YES);
    if (hasHeadroom) {
        SEL set=NSSelectorFromString(@"setContentsHeadroom:");
        ((void(*)(id,SEL,CGFloat))objc_msgSend)(layer,set,1.0);
    }
    if ([layer isKindOfClass:CAMetalLayer.class]) K37ApplyMetalMetadata(layer,YES);
    if ([layer isKindOfClass:AVPlayerLayer.class]) K37ApplyItem(((AVPlayerLayer *)layer).player.currentItem,YES);
    for (NSString *name in @[@"setEnableInverseTonemap:",@"setInverseTonemappingEnabled:"]) {
        SEL set=NSSelectorFromString(name);
        if (K37MatchesArgument(layer.class,set,'B') || K37MatchesArgument(layer.class,set,'c'))
            ((void(*)(id,SEL,BOOL))objc_msgSend)(layer,set,NO);
    }
}

// A shared player binding avoids chaining two hooks on AVPlayerLayer.setPlayer:.
// The custom IOSurface player enters here via its own existing layout callback.
extern "C" void K37PlayerBinding(CALayer *layer,BOOL replaced) {
    if (!layer) return;
    if (!FBPHDRDisabled()) {
        if (objc_getAssociatedObject(layer,&k37OriginalLayer)) K37RestoreLayer(layer);
        return;
    }
    if (!replaced && objc_getAssociatedObject(layer,&k37OriginalLayer)) {
        // A reused IOSurface can re-enable EDR without replacing its player.
        if (![layer respondsToSelector:@selector(wantsExtendedDynamicRangeContent)]) return;
        BOOL saved=k37Unmodified;
        k37Unmodified=YES;
        BOOL drift=((BOOL(*)(id,SEL))objc_msgSend)(layer,@selector(wantsExtendedDynamicRangeContent));
        k37Unmodified=saved;
        if (!drift) return;
    }
    if (!replaced) atomic_fetch_add_explicit(&limitedSurfaces,1,memory_order_relaxed);
    K37VideoSDR(layer);
}
static void K37RangeOnImage(UIImageView *view,BOOL enable) {
    SEL set=NSSelectorFromString(@"setPreferredImageDynamicRange:");
    SEL get=NSSelectorFromString(@"preferredImageDynamicRange");
    if (![view respondsToSelector:get] || ![view respondsToSelector:set]) return;
    NSNumber *old=objc_getAssociatedObject(view,&rangeKey);
    if (enable) {
        if (!old) {
            SEL high=NSSelectorFromString(@"isHighDynamicRange");
            UIImage *image=view.image;
            if (!objc_getAssociatedObject(view,&photoKey) &&
                (![image respondsToSelector:high] || !((BOOL(*)(id,SEL))objc_msgSend)(image,high))) return;
            // The getter hook reports SDR, so request its original value for this snapshot.
            NSInteger original=K37OriginalRange(view);
            objc_setAssociatedObject(view,&rangeKey,@(original),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        ((void(*)(id,SEL,NSInteger))objc_msgSend)(view,set,kFBPDynamicRangeStandard);
        atomic_fetch_add_explicit(&k37ImagePasses,1,memory_order_relaxed);
    } else if (old) {
        objc_setAssociatedObject(view,&rangeKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        ((void(*)(id,SEL,NSInteger))objc_msgSend)(view,set,old.integerValue);
    }
}
static void K37RefreshPhoto(UIImageView *view,BOOL active) {
    if (updatingPhoto) return;
    UIImage *current=view.image;
    BOOL held=objc_getAssociatedObject(view,&photoKey)!=nil;
    if (!held && !objc_getAssociatedObject(view,&rangeKey) && (!active || !K37TaggedPhoto(current))) return;
    updatingPhoto=YES;
    @try {
        UIImage *shown=K37RestrictedDisplay(view,current);
        if (shown!=current) view.image=shown;
        K37RangeOnImage(view,active);
    } @finally { updatingPhoto=NO; }
}
static void K37RecheckLayers(CALayer *layer,BOOL active,NSUInteger depth) {
    if (depth>96 || (active && layer.hidden)) return;
    if ([layer isKindOfClass:AVPlayerLayer.class] || [layer isKindOfClass:AVSampleBufferDisplayLayer.class] ||
        [layer isKindOfClass:CAMetalLayer.class] || FBPClassIsKind(layer.class,"FNFIOSurfacePlayerLayer")) {
        if (active) K37VideoSDR(layer);
        else K37RestoreLayer(layer);
    }
    for (CALayer *child in layer.sublayers.copy) K37RecheckLayers(child,active,depth+1);
}
static void K37RecheckImages(UIView *view,BOOL active,NSUInteger depth) {
    if (depth>96 || (active && view.hidden)) return;
    if ([view isKindOfClass:UIImageView.class]) K37RefreshPhoto((UIImageView *)view,active);
    for (UIView *child in view.subviews.copy) K37RecheckImages(child,active,depth+1);
}
// UIKit on iOS 17+ propagates this public trait to future image views too.
// Restore any explicit app override. Never reset unrelated traits.
static char k37RangeOverride;
static atomic_uint k37WindowsWithTrait;
static void K37WindowRange(UIWindow *window,BOOL active) {
    if (@available(iOS 17.0,*)) {
        SEL overrides=NSSelectorFromString(@"traitOverrides");
        SEL get=NSSelectorFromString(@"imageDynamicRange"),set=NSSelectorFromString(@"setImageDynamicRange:");
        SEL contains=NSSelectorFromString(@"containsTrait:"),remove=NSSelectorFromString(@"removeTrait:");
        Class trait=objc_getClass("UITraitImageDynamicRange");
        if (!trait || ![window respondsToSelector:overrides]) return;
        id traits=((id(*)(id,SEL))objc_msgSend)(window,overrides);
        if (![traits respondsToSelector:contains] || ![traits respondsToSelector:remove] ||
            ![traits respondsToSelector:get] || ![traits respondsToSelector:set]) return;
        id old=objc_getAssociatedObject(window,&k37RangeOverride);
        if (active) {
            if (!old) {
                BOOL prior=((BOOL(*)(id,SEL,Class))objc_msgSend)(traits,contains,trait);
                id priorValue=prior ? (id)@(((NSInteger(*)(id,SEL))objc_msgSend)(traits,get)) : (id)NSNull.null;
                objc_setAssociatedObject(window,&k37RangeOverride,priorValue,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            ((void(*)(id,SEL,NSInteger))objc_msgSend)(traits,set,kFBPDynamicRangeStandard);
            atomic_fetch_add_explicit(&k37WindowsWithTrait,1,memory_order_relaxed);
        } else if (old) {
            if (old==NSNull.null) ((void(*)(id,SEL,Class))objc_msgSend)(traits,remove,trait);
            else ((void(*)(id,SEL,NSInteger))objc_msgSend)(traits,set,[old integerValue]);
            objc_setAssociatedObject(window,&k37RangeOverride,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}

static void K37RecheckHDR(void) {
    dispatch_async(dispatch_get_main_queue(),^{
        BOOL active=FBPHDRDisabled();
        if (!active && hasItemMetadata) {
            NSHashTable *items=K37LimitedItems();
            NSArray *pending;
            @synchronized(items) { pending=items.allObjects; }
            for (AVPlayerItem *item in pending) K37ApplyItem(item,NO);
        }
        [CATransaction begin]; [CATransaction setDisableActions:YES];
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState==UISceneActivationStateBackground) continue;
            for (UIWindow *window in ((UIWindowScene *)scene).windows) {
                if ((active && window.hidden) || window.windowLevel>=UIWindowLevelAlert) continue;
                atomic_fetch_add_explicit(&k37WindowPasses,1,memory_order_relaxed);
                K37WindowRange(window,active);
                K37RecheckImages(window,active,0);
                K37RecheckLayers(window.layer,active,0);
            }
        }
        [CATransaction commit];
    });
}
extern "C" NSDictionary *K37HDRSummary(void) {
    return @{@"enabled":@(FBPEnabled(FBPKeyDisableHDR)),@"active":@(FBPHDRDisabled()),
             @"photoRestriction":@(hasPhotoRestriction),@"restrictedPhotos":@(atomic_load(&restrictedPhotos)),
             @"playerPolicy":@(hasPlayerPolicy),@"metadataPolicy":@(hasItemMetadata),
             @"limitedItems":@(atomic_load(&limitedItems)),@"playerQueries":@(atomic_load(&optedOutStreams)),
             @"surfaceBindings":@(atomic_load(&limitedSurfaces)),@"stringRange":@(hasLayerRange),
             @"fbImagePaths":@(installedImagePaths),@"fbVideoPaths":@(installedVideoPaths),
             @"playerBinding":@(k37PlayerHook),@"metalOverride":@(k37MetalHook),
             @"scalarPaths":@(k37ScalarPaths),@"floatPaths":@(k37FloatPaths),
        @"contentsLimit":@(k37CeilContents || k37FloatContents),@"displayLimit":@(k37CeilDisplay || k37FloatDisplay),
        @"strength":@(k37Strength || k37FloatStrength),
             @"traitPasses":@(atomic_load(&k37WindowsWithTrait)),@"windowsChecked":@(atomic_load(&k37WindowPasses)),@"imagesAdjusted":@(atomic_load(&k37ImagePasses)),
             @"videoLayerPasses":@(atomic_load(&k37VideoPasses)),@"metalRequestsBlocked":@(atomic_load(&k37MetalBlocks))};
}

// AVFoundation selection and presentation are distinct. Suppress HDR track
// selection up front, and apply the policy again to replacement playback items.
%group K37PlaybackPolicy
%hook AVPlayer
+ (BOOL)eligibleForHDRPlayback {
    if (!FBPHDRDisabled()) return %orig;
    atomic_fetch_add_explicit(&optedOutStreams,1,memory_order_relaxed);
    return NO;
}
%end
%end

%group K37LegacyPlayerModes
%hook AVPlayer
+ (AVPlayerHDRMode)availableHDRModes {
    if (!FBPHDRDisabled()) return %orig;
    return (AVPlayerHDRMode)0;
}
%end
%end

%group K37ItemBinding
%hook AVPlayer
- (void)replaceCurrentItemWithPlayerItem:(AVPlayerItem *)item {
    K37ApplyItem(item,FBPHDRDisabled());
    %orig(item);
}
%end
%end

%group K37PhotoDisplay
%hook UIImageView
- (void)setImage:(UIImage *)image {
    BOOL active=FBPHDRDisabled();
    if (updatingPhoto || (!active && !objc_getAssociatedObject(self,&photoKey) &&
                          !objc_getAssociatedObject(self,&rangeKey))) { %orig; return; }
    UIImage *shown=K37RestrictedDisplay(self,image);
    %orig(shown);
    // Drop the previous photo's saved range when Facebook reuses a cell.
    BOOL restricted=objc_getAssociatedObject(self,&photoKey)!=nil || (active && K37TaggedPhoto(shown));
    if (restricted || objc_getAssociatedObject(self,&rangeKey))
        K37RangeOnImage(self,active && restricted);
}
- (void)didMoveToWindow {
    %orig;
    if (self.window && (FBPHDRDisabled() || objc_getAssociatedObject(self,&photoKey) ||
                        objc_getAssociatedObject(self,&rangeKey))) K37RefreshPhoto(self,FBPHDRDisabled());
}
%end
%end

// CADynamicRange is an NSString on iOS 26. UIImageDynamicRange is a
// separate NSInteger enum: integer zero would send nil to this setter.
%group K37StringRange
%hook CALayer
- (void)setPreferredDynamicRange:(NSString *)value {
    NSString *effective=FBPHDRDisabled() ? standardRange : value;
    %orig(effective);
}
- (NSString *)preferredDynamicRange {
    if (FBPHDRDisabled() && !k37Unmodified) return standardRange;
    return %orig;
}
%end
%end

%group K37ContentsHeadroom
%hook CALayer
- (void)setContentsHeadroom:(CGFloat)headroom {
    CGFloat effective=FBPHDRDisabled() && headroom>1 ? 1 : headroom;
    %orig(effective);
}
%end
%end


%group K37MetalOverride
%hook CAMetalLayer
- (void)setWantsExtendedDynamicRangeContent:(BOOL)requested {
    BOOL active=FBPHDRDisabled();
    if (active && requested) atomic_fetch_add_explicit(&k37MetalBlocks,1,memory_order_relaxed);
    BOOL value=active ? NO : requested;
    %orig(value);
}
%end
%end


#pragma mark - Images

%group FBPHDRImage

%hook UIImageView

- (void)setPreferredImageDynamicRange:(NSInteger)range {
    NSInteger effective = range;
    if (FBPHDRDisabled()) {
        effective = kFBPDynamicRangeStandard;
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.UIImageView.setPreferredImageDynamicRange.forcedStandard"); }
    }
    %orig(effective);
}

%end
%end

%group K37PreferredRangeRead
%hook UIImageView
- (NSInteger)preferredImageDynamicRange {
    if (k37Unmodified) return %orig;
    if (FBPHDRDisabled()) {
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.UIImageView.preferredImageDynamicRange.clamped"); }
        return kFBPDynamicRangeStandard;
    }
    return %orig;
}

%end

%end // FBPHDRImage

// Private, so kept apart from the group above: they may not survive a release.
%group FBPHDRImageInternals

%hook UIImageView

- (NSInteger)imageDynamicRange {
    if (FBPHDRDisabled()) return kFBPDynamicRangeStandard;
    return %orig;
}

%end
%end

%group K37ImageRangeCap
%hook UIImageView
- (CGFloat)_maximumEDRForDynamicRange:(NSInteger)range {
    if (FBPHDRDisabled()) return kFBPNoHeadroom;
    return %orig;
}

%end

%end // FBPHDRImageInternals

#pragma mark - Layers (EDR: HDR video + Metal)

// The older lever, present on every build this tweak supports.
%group FBPHDRLayerWantsEDR

%hook CALayer

- (void)setWantsExtendedDynamicRangeContent:(BOOL)wants {
    BOOL effective = wants;
    if (FBPHDRDisabled() && wants) {
        effective = NO;
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.CALayer.wantsExtendedDynamicRangeContent.forcedOff"); }
    }
    %orig(effective);
}

%end
%end

%group K37ReadEDR
%hook CALayer
- (BOOL)wantsExtendedDynamicRangeContent {
    if (k37Unmodified) return %orig;
    if (FBPHDRDisabled()) return NO;
    return %orig;
}

%end

%end // FBPHDRLayerWantsEDR

// The EDR ceiling and how much of it to use; 1.0 and 0.0 are plain SDR.
%group FBPHDRLayerEDRCeiling

%hook CALayer

- (void)setContentsMaximumDesiredEDR:(CGFloat)value {
    CGFloat effective = value;
    if (FBPHDRDisabled() && value > kFBPNoHeadroom) {
        effective = kFBPNoHeadroom;
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.CALayer.setContentsMaximumDesiredEDR.clamped"); }
    }
    %orig(effective);
}

%end
%end

%group K37LimitDisplay
%hook CALayer
- (void)setDisplayMaximumDesiredEDR:(CGFloat)value {
    CGFloat effective = value;
    if (FBPHDRDisabled() && value > kFBPNoHeadroom) effective = kFBPNoHeadroom;
    %orig(effective);
}

%end
%end

%group K37LimitStrength
%hook CALayer
- (void)setContentsEDRStrength:(CGFloat)value {
    CGFloat effective = value;
    if (FBPHDRDisabled()) effective = 0.0;
    %orig(effective);
}

%end

%end // FBPHDRLayerEDRCeiling

// Mapping HDR down into SDR, rather than refusing to show it.
%group FBPHDRLayerToneMap

%hook CALayer

- (void)setToneMapToStandardDynamicRange:(BOOL)toneMap {
    BOOL effective = toneMap;
    if (FBPHDRDisabled()) {
        effective = YES;
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.CALayer.setToneMapToStandardDynamicRange.forcedOn"); }
    }
    %orig(effective);
}

%end

%end // FBPHDRLayerToneMap

// A player layer that is never configured never reaches a setter, so both video
// layer classes are tone-mapped at creation. Both also override the property,
// so the CALayer hook above does not reach them.
%group FBPHDRPlayerLayerToneMap

%hook AVPlayerLayer

- (instancetype)init {
    CALayer *layer = %orig;
    if (layer && FBPHDRDisabled()) K37VideoSDR(layer);
    return (id)layer;
}

%end
%end

%group FBPHDRPlayerLayerToneMapSet
%hook AVPlayerLayer
- (void)setToneMapToStandardDynamicRange:(BOOL)toneMap {
    BOOL effective = toneMap;
    if (FBPHDRDisabled()) effective = YES;
    %orig(effective);
}

%end

%end // FBPHDRPlayerLayerToneMap

%group FBPHDRSampleLayerToneMap

%hook AVSampleBufferDisplayLayer

- (instancetype)init {
    CALayer *layer = %orig;
    if (layer && FBPHDRDisabled()) K37VideoSDR(layer);
    return (id)layer;
}

%end
%end

%group FBPHDRSampleLayerToneMapSet
%hook AVSampleBufferDisplayLayer
- (void)setToneMapToStandardDynamicRange:(BOOL)toneMap {
    BOOL effective = toneMap;
    if (FBPHDRDisabled()) effective = YES;
    %orig(effective);
}

%end

%end // FBPHDRSampleLayerToneMap

// The HLG / HDR10 description attached to a Metal layer. Without it the
// compositor has nothing to expand.
%group FBPHDRMetalEDRMetadata

%hook CAMetalLayer

- (void)setEDRMetadata:(id)metadata {
    id effective = metadata;
    if (FBPHDRDisabled() && metadata) {
        effective = nil;
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.CAMetalLayer.setEDRMetadata.dropped"); }
    }
    %orig(effective);
}

%end

%end // FBPHDRMetalEDRMetadata

#pragma mark - Reported headroom

// Facebook's shaders and CoreImage filters scale their output by the headroom
// the screen reports, so a layer clamp alone still leaves content that was
// expanded before it ever reached a layer.
// Scalar methods have varied across OS builds. Never call a float IMP as a double.
static char K37ReturnCode(Class cls,SEL selector) {
    Method method=class_getInstanceMethod(cls,selector);
    if (!method || method_getNumberOfArguments(method)!=2) return 0;
    char code[16]={};
    method_getReturnType(method,code,sizeof(code));
    return code[0];
}

%group K37ScreenNowd
%hook UIScreen
- (double)currentEDRHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ScreenNowf
%hook UIScreen
- (float)currentEDRHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ScreenPotentiald
%hook UIScreen
- (double)potentialEDRHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ScreenPotentialf
%hook UIScreen
- (float)potentialEDRHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ScreenMaxd
%hook UIScreen
- (double)maximumDynamicRangeHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ScreenMaxf
%hook UIScreen
- (float)maximumDynamicRangeHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ScreenCurrentd
%hook UIScreen
- (double)currentDynamicRangeHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ScreenCurrentf
%hook UIScreen
- (float)currentDynamicRangeHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ViewMaxd
%hook UIView
- (double)maximumDynamicRangeHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ViewMaxf
%hook UIView
- (float)maximumDynamicRangeHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ViewCurrentd
%hook UIView
- (double)currentDynamicRangeHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37ViewCurrentf
%hook UIView
- (float)currentDynamicRangeHeadroom {
    if (FBPHDRDisabled()) return 1;
    return %orig;
}
%end
%end

%group K37FloatContents
%hook CALayer
- (void)setContentsMaximumDesiredEDR:(float)value {
    if (FBPHDRDisabled() && value>1.f) value=1.f;
    %orig(value);
}
%end
%end

%group K37FloatDisplay
%hook CALayer
- (void)setDisplayMaximumDesiredEDR:(float)value {
    if (FBPHDRDisabled() && value>1.f) value=1.f;
    %orig(value);
}
%end
%end

%group K37FloatStrength
%hook CALayer
- (void)setContentsEDRStrength:(float)value {
    if (FBPHDRDisabled()) value=0.f;
    %orig(value);
}
%end
%end

#pragma mark - Facebook image views (photos)

// Facebook's own image views are UIView subclasses, NOT UIImageView, each with
// its own preferredImageDynamicRange backed by a private ivar, so the hooks
// above never reach them — the reason HDR photos still over-brightened. Force
// setter and getter on each, and answer -_isImageHDR: NO, which FB asks before
// boosting.
%group K37Image0
%hook FBWebImageView
- (void)setPreferredImageDynamicRange:(NSInteger)range {
    NSInteger effective = range;
    if (FBPHDRDisabled()) {
        effective = kFBPDynamicRangeStandard;
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.FBWebImageView.setPreferredImageDynamicRange.forcedStandard"); }
    }
    %orig(effective);
}
%end
%end

%group K37Image1
%hook FBWebImageView
- (NSInteger)preferredImageDynamicRange {
    if (k37Unmodified) return %orig;
    if (FBPHDRDisabled()) return kFBPDynamicRangeStandard;
    return %orig;
}
%end
%end

%group K37Image2
%hook FBWebImageView
- (BOOL)_isImageHDR:(id)arg {
    if (FBPHDRDisabled()) return NO;
    return %orig;
}
%end
%end

%group K37Image3
%hook FBNetworkImageView
- (void)setPreferredImageDynamicRange:(NSInteger)range {
    NSInteger effective = range;
    if (FBPHDRDisabled()) effective = kFBPDynamicRangeStandard;
    %orig(effective);
}
%end
%end

%group K37Image4
%hook FBNetworkImageView
- (NSInteger)preferredImageDynamicRange {
    if (k37Unmodified) return %orig;
    if (FBPHDRDisabled()) return kFBPDynamicRangeStandard;
    return %orig;
}
%end
%end

%group K37Image5
%hook FBWebImageCoreAnimatedImageView
- (void)setPreferredImageDynamicRange:(NSInteger)range {
    NSInteger effective = range;
    if (FBPHDRDisabled()) effective = kFBPDynamicRangeStandard;
    %orig(effective);
}
%end
%end

%group K37Image6
%hook FBWebImageCoreAnimatedImageView
- (NSInteger)preferredImageDynamicRange {
    if (k37Unmodified) return %orig;
    if (FBPHDRDisabled()) return kFBPDynamicRangeStandard;
    return %orig;
}
%end
%end

%group K37Image7
%hook MRCAnimatedImageView
- (void)setPreferredImageDynamicRange:(NSInteger)range {
    NSInteger effective = range;
    if (FBPHDRDisabled()) {
        effective = kFBPDynamicRangeStandard;
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.MRCAnimatedImageView.setPreferredImageDynamicRange.forcedStandard"); }
    }
    %orig(effective);
}
%end
%end

%group K37Image8
%hook MRCAnimatedImageView
- (NSInteger)preferredImageDynamicRange {
    if (k37Unmodified) return %orig;
    if (FBPHDRDisabled()) return kFBPDynamicRangeStandard;
    return %orig;
}
%end
%end

#pragma mark - Video inverse-tonemap (the EDR boost on playback)

// HDR video and Reels glare rides Facebook's own inverse-tonemap path, an
// SDR->HDR expansion on its player layers that is independent of
// CALayer.preferredDynamicRange, so clamping the layer alone leaves video
// glaring. Every inverse-tonemap enable is forced NO. (A literal goes through a
// local to avoid logos' "%orig(NO)" argument gotcha.)
%group K37Video9
%hook FNFCAMetalLayer
- (void)setEnableInverseTonemap:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) {
        effective = NO;
        static BOOL traced = NO;
        if (!traced) { traced = YES; FBPTraceFire("hdr.FNFCAMetalLayer.setEnableInverseTonemap.forcedOff"); }
    }
    %orig(effective);
}
%end
%end

%group K37Video10
%hook FNFCAMetalLayer
- (void)setInverseTonemappingEnabled:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) effective = NO;
    %orig(effective);
}
%end
%end

%group K37Video11
%hook FBVideoPlaybackController
- (void)setPrecomputedEnableCAMetalLayerInverseTonemap:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) effective = NO;
    %orig(effective);
}
%end
%end

%group K37Video12
%hook FBVideoPlaybackController
- (void)_setEnableInverseTonemap:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) effective = NO;
    %orig(effective);
}
%end
%end

%group K37Video13
%hook FNFVideoPlaybackController
- (void)setEnableInverseTonemap:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) effective = NO;
    %orig(effective);
}
%end
%end

%group K37Video14
%hook FNFPlayerDisplayRendering
- (void)setEnableInverseTonemap:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) effective = NO;
    %orig(effective);
}
%end
%end

%group K37Video15
%hook FNFAVSampleBufferDisplayLayer
- (void)setInverseTonemappingEnabled:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) effective = NO;
    %orig(effective);
}
%end
%end

%group K37Video16
%hook FNFIOSurfacePlayerLayer
- (void)setInverseTonemappingEnabled:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) effective = NO;
    %orig(effective);
}
%end
%end

%group K37Video17
%hook FNFPlayerMetalLayer
- (void)setInverseTonemappingEnabled:(BOOL)on {
    BOOL effective = on;
    if (FBPHDRDisabled()) effective = NO;
    %orig(effective);
}
%end
%end

#pragma mark - Init

/// YES when @c cls has every one of these selectors, read from the runtime
/// rather than asked with -instancesRespondToSelector:: hooking a selector a
/// class lacks ADDS it, so a blind install makes -respondsToSelector: answer
/// YES for an API the platform does not have. CALayer.preferredDynamicRange is
/// that case, absent on iOS 18.
static BOOL FBPHDRHasAll(const char *className, NSArray<NSString *> *selectorNames) {
    Class cls = objc_getClass(className);
    if (!cls) {
        return NO;
    }
    for (NSString *name in selectorNames) {
        if (!FBPClassDefinesSelector(cls, NSSelectorFromString(name))) {
            return NO;
        }
    }
    return YES;
}

void FBPInitHDRHooks(void) {
    // Every check below is latched. The installer re-runs for each of the
    // hundreds of images dyld loads, and FBPHDRHasAll walks a class's whole
    // method list up its superclass chain; a class that is not there yet still
    // gets another look on a later image.
    //
    // This one covers the toggle mirror and its observer.
    FBP_ONCE(gHDRFlag) {
        FBPRefreshHDRFlag();
        [NSNotificationCenter.defaultCenter
            addObserverForName:FBPSettingsDidChangeNotification
                        object:nil
                         queue:nil
                    usingBlock:^(__unused NSNotification *note) {
            BOOL before=FBPHDRDisabled();
            FBPRefreshHDRFlag();
            if (before!=FBPHDRDisabled()) K37RecheckHDR();
        }];
    }

    // Guard SDK additions individually. No class messages in the early loader:
    // the class may not have received +initialize when the tweak is loaded.
    Class ca=objc_getClass("CALayer");
    Class playerType=objc_getClass("AVPlayer");
    if (!hasPlayerPolicy && playerType && class_getClassMethod(playerType,@selector(eligibleForHDRPlayback))) {
        hasPlayerPolicy=YES;
        %init(K37PlaybackPolicy);
    }
    static BOOL modesInstalled;
    if (!modesInstalled && playerType && class_getClassMethod(playerType,@selector(availableHDRModes))) {
        modesInstalled=YES;
        %init(K37LegacyPlayerModes);
    }
    if (!hasItemMetadata && FBPHDRHasAll("AVPlayerItem",@[ @"appliesPerFrameHDRDisplayMetadata",
                                                       @"setAppliesPerFrameHDRDisplayMetadata:" ]) &&
        FBPHDRHasAll("AVPlayer",@[ @"replaceCurrentItemWithPlayerItem:" ])) {
        hasItemMetadata=YES;
        %init(K37ItemBinding);
    }
    if (!hasPhotoRestriction && FBPHDRHasAll("UIImage",@[ @"isHighDynamicRange",@"imageRestrictedToStandardDynamicRange" ]) &&
        FBPHDRHasAll("UIImageView",@[ @"setImage:", @"didMoveToWindow" ])) {
        hasPhotoRestriction=YES;
        %init(K37PhotoDisplay);
    }
    if (!hasLayerRange && ca && K37MatchesArgument(ca,NSSelectorFromString(@"setPreferredDynamicRange:"),'@') &&
        FBPHDRHasAll("CALayer",@[ @"preferredDynamicRange" ])) {
        CFStringRef const *constant=(CFStringRef const *)dlsym(RTLD_DEFAULT,"CADynamicRangeStandard");
        if (constant && *constant) {
            standardRange=(__bridge NSString *)*constant;
            hasLayerRange=YES;
            %init(K37StringRange);
        }
    }
    if (!hasHeadroom && ca && K37MatchesArgument(ca,NSSelectorFromString(@"setContentsHeadroom:"),'d') &&
        FBPHDRHasAll("CALayer",@[ @"contentsHeadroom" ])) {
        hasHeadroom=YES;
        %init(K37ContentsHeadroom);
    }
    if (!k37PlayerHook && FBPHDRHasAll("AVPlayerLayer",@[ @"setPlayer:" ])) k37PlayerHook=YES;
    SEL wants=NSSelectorFromString(@"setWantsExtendedDynamicRangeContent:");
    Class metal=objc_getClass("CAMetalLayer");
    if (!k37MetalHook && metal && class_getInstanceMethod(metal,wants) &&
        class_getInstanceMethod(metal,wants)!=class_getInstanceMethod(ca,wants)) {
        k37MetalHook=YES;
        %init(K37MetalOverride);
    }
    FBP_ONCE(k37HDRWatch) {
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
            queue:nil usingBlock:^(__unused NSNotification *n){
                if (FBPHDRDisabled()) K37RecheckHDR();
            }];
        [NSNotificationCenter.defaultCenter addObserverForName:UIWindowDidBecomeVisibleNotification object:nil
            queue:nil usingBlock:^(NSNotification *n){
                UIWindow *window=n.object;
                if (![window isKindOfClass:UIWindow.class] || window.windowLevel>=UIWindowLevelAlert) return;
                BOOL active=FBPHDRDisabled();
                if (!active && !objc_getAssociatedObject(window,&k37RangeOverride)) return;
                K37WindowRange(window,active);
                K37RecheckImages(window,active,0);
                K37RecheckLayers(window.layer,active,0);
            }];
        if (FBPHDRDisabled()) K37RecheckHDR();
    }


    static BOOL haveK37PreferredRangeRead;
    if (!haveK37PreferredRangeRead && FBPHDRHasAll("UIImageView",@[ @"preferredImageDynamicRange" ])) {
        haveK37PreferredRangeRead=YES;
        %init(K37PreferredRangeRead);
        k37ScalarPaths++;
    }
    static BOOL haveFBPHDRImage;
    if (!haveFBPHDRImage && FBPHDRHasAll("UIImageView",@[ @"setPreferredImageDynamicRange:" ])) {
        haveFBPHDRImage=YES;
        %init(FBPHDRImage);
        k37ScalarPaths++;
    }
    static BOOL haveFBPHDRImageInternals;
    if (!haveFBPHDRImageInternals && FBPHDRHasAll("UIImageView",@[ @"imageDynamicRange" ])) {
        haveFBPHDRImageInternals=YES;
        %init(FBPHDRImageInternals);
        k37ScalarPaths++;
    }
    static BOOL haveK37ImageRangeCap;
    if (!haveK37ImageRangeCap && FBPHDRHasAll("UIImageView",@[ @"_maximumEDRForDynamicRange:" ])) {
        haveK37ImageRangeCap=YES;
        %init(K37ImageRangeCap);
        k37ScalarPaths++;
    }
    static BOOL haveK37ReadEDR;
    if (!haveK37ReadEDR && FBPHDRHasAll("CALayer",@[ @"wantsExtendedDynamicRangeContent" ])) {
        haveK37ReadEDR=YES;
        %init(K37ReadEDR);
        k37ScalarPaths++;
    }
    static BOOL haveFBPHDRLayerWantsEDR;
    if (!haveFBPHDRLayerWantsEDR && FBPHDRHasAll("CALayer",@[ @"setWantsExtendedDynamicRangeContent:" ])) {
        haveFBPHDRLayerWantsEDR=YES;
        %init(FBPHDRLayerWantsEDR);
        k37ScalarPaths++;
    }
    if (!k37CeilContents && K37MatchesArgument(ca,@selector(setContentsMaximumDesiredEDR:),@encode(CGFloat)[0])) {
        k37CeilContents=YES;
        %init(FBPHDRLayerEDRCeiling);
    }
    if (!k37CeilDisplay && K37MatchesArgument(ca,@selector(setDisplayMaximumDesiredEDR:),@encode(CGFloat)[0])) {
        k37CeilDisplay=YES;
        %init(K37LimitDisplay);
    }
    if (!k37Strength && K37MatchesArgument(ca,@selector(setContentsEDRStrength:),@encode(CGFloat)[0])) {
        k37Strength=YES;
        %init(K37LimitStrength);
    }
    static BOOL gHDRLayerToneMapFound = NO;
    if (!gHDRLayerToneMapFound && FBPHDRHasAll("CALayer", @[ @"setToneMapToStandardDynamicRange:" ])) {
        gHDRLayerToneMapFound = YES;
        FBP_ONCE(gHDRLayerToneMap) {
            %init(FBPHDRLayerToneMap);
            FBPLogOnce(@"hdr: layer tone-map-to-SDR installed");
        }
    }

    static BOOL haveFBPHDRPlayerLayerToneMap;
    if (!haveFBPHDRPlayerLayerToneMap && FBPHDRHasAll("AVPlayerLayer",@[ @"init" ])) {
        haveFBPHDRPlayerLayerToneMap=YES;
        %init(FBPHDRPlayerLayerToneMap);
        k37ScalarPaths++;
    }
    static BOOL haveFBPHDRPlayerLayerToneMapSet;
    if (!haveFBPHDRPlayerLayerToneMapSet && FBPHDRHasAll("AVPlayerLayer",@[ @"setToneMapToStandardDynamicRange:" ]) &&
        class_getInstanceMethod(objc_getClass("AVPlayerLayer"),NSSelectorFromString(@"setToneMapToStandardDynamicRange:"))!=class_getInstanceMethod(ca,NSSelectorFromString(@"setToneMapToStandardDynamicRange:"))) {
        haveFBPHDRPlayerLayerToneMapSet=YES;
        %init(FBPHDRPlayerLayerToneMapSet);
        k37ScalarPaths++;
    }
    static BOOL haveFBPHDRSampleLayerToneMap;
    if (!haveFBPHDRSampleLayerToneMap && FBPHDRHasAll("AVSampleBufferDisplayLayer",@[ @"init" ])) {
        haveFBPHDRSampleLayerToneMap=YES;
        %init(FBPHDRSampleLayerToneMap);
        k37ScalarPaths++;
    }
    static BOOL haveFBPHDRSampleLayerToneMapSet;
    if (!haveFBPHDRSampleLayerToneMapSet && FBPHDRHasAll("AVSampleBufferDisplayLayer",@[ @"setToneMapToStandardDynamicRange:" ]) &&
        class_getInstanceMethod(objc_getClass("AVSampleBufferDisplayLayer"),NSSelectorFromString(@"setToneMapToStandardDynamicRange:"))!=class_getInstanceMethod(ca,NSSelectorFromString(@"setToneMapToStandardDynamicRange:"))) {
        haveFBPHDRSampleLayerToneMapSet=YES;
        %init(FBPHDRSampleLayerToneMapSet);
        k37ScalarPaths++;
    }
    static BOOL gHDRMetalMetadataFound = NO;
    if (!gHDRMetalMetadataFound && FBPHDRHasAll("CAMetalLayer", @[ @"setEDRMetadata:" ])) {
        gHDRMetalMetadataFound = YES;
        FBP_ONCE(gHDRMetalMetadata) {
            %init(FBPHDRMetalEDRMetadata);
            FBPLogOnce(@"hdr: Metal EDR metadata drop installed");
        }
    }

    static BOOL haveK37ScreenNowd;
    if (!haveK37ScreenNowd && K37ReturnCode(objc_getClass("UIScreen"),NSSelectorFromString(@"currentEDRHeadroom"))=='d') {
        haveK37ScreenNowd=YES;
        %init(K37ScreenNowd);
        k37ScalarPaths++;
    }
    static BOOL haveK37ScreenNowf;
    if (!haveK37ScreenNowf && K37ReturnCode(objc_getClass("UIScreen"),NSSelectorFromString(@"currentEDRHeadroom"))=='f') {
        haveK37ScreenNowf=YES;
        %init(K37ScreenNowf);
        k37FloatPaths++; k37ScalarPaths++;
    }
    static BOOL haveK37ScreenPotentiald;
    if (!haveK37ScreenPotentiald && K37ReturnCode(objc_getClass("UIScreen"),NSSelectorFromString(@"potentialEDRHeadroom"))=='d') {
        haveK37ScreenPotentiald=YES;
        %init(K37ScreenPotentiald);
        k37ScalarPaths++;
    }
    static BOOL haveK37ScreenPotentialf;
    if (!haveK37ScreenPotentialf && K37ReturnCode(objc_getClass("UIScreen"),NSSelectorFromString(@"potentialEDRHeadroom"))=='f') {
        haveK37ScreenPotentialf=YES;
        %init(K37ScreenPotentialf);
        k37FloatPaths++; k37ScalarPaths++;
    }
    static BOOL haveK37ScreenMaxd;
    if (!haveK37ScreenMaxd && K37ReturnCode(objc_getClass("UIScreen"),NSSelectorFromString(@"maximumDynamicRangeHeadroom"))=='d') {
        haveK37ScreenMaxd=YES;
        %init(K37ScreenMaxd);
        k37ScalarPaths++;
    }
    static BOOL haveK37ScreenMaxf;
    if (!haveK37ScreenMaxf && K37ReturnCode(objc_getClass("UIScreen"),NSSelectorFromString(@"maximumDynamicRangeHeadroom"))=='f') {
        haveK37ScreenMaxf=YES;
        %init(K37ScreenMaxf);
        k37FloatPaths++; k37ScalarPaths++;
    }
    static BOOL haveK37ScreenCurrentd;
    if (!haveK37ScreenCurrentd && K37ReturnCode(objc_getClass("UIScreen"),NSSelectorFromString(@"currentDynamicRangeHeadroom"))=='d') {
        haveK37ScreenCurrentd=YES;
        %init(K37ScreenCurrentd);
        k37ScalarPaths++;
    }
    static BOOL haveK37ScreenCurrentf;
    if (!haveK37ScreenCurrentf && K37ReturnCode(objc_getClass("UIScreen"),NSSelectorFromString(@"currentDynamicRangeHeadroom"))=='f') {
        haveK37ScreenCurrentf=YES;
        %init(K37ScreenCurrentf);
        k37FloatPaths++; k37ScalarPaths++;
    }
    static BOOL haveK37ViewMaxd;
    if (!haveK37ViewMaxd && K37ReturnCode(objc_getClass("UIView"),NSSelectorFromString(@"maximumDynamicRangeHeadroom"))=='d') {
        haveK37ViewMaxd=YES;
        %init(K37ViewMaxd);
        k37ScalarPaths++;
    }
    static BOOL haveK37ViewMaxf;
    if (!haveK37ViewMaxf && K37ReturnCode(objc_getClass("UIView"),NSSelectorFromString(@"maximumDynamicRangeHeadroom"))=='f') {
        haveK37ViewMaxf=YES;
        %init(K37ViewMaxf);
        k37FloatPaths++; k37ScalarPaths++;
    }
    static BOOL haveK37ViewCurrentd;
    if (!haveK37ViewCurrentd && K37ReturnCode(objc_getClass("UIView"),NSSelectorFromString(@"currentDynamicRangeHeadroom"))=='d') {
        haveK37ViewCurrentd=YES;
        %init(K37ViewCurrentd);
        k37ScalarPaths++;
    }
    static BOOL haveK37ViewCurrentf;
    if (!haveK37ViewCurrentf && K37ReturnCode(objc_getClass("UIView"),NSSelectorFromString(@"currentDynamicRangeHeadroom"))=='f') {
        haveK37ViewCurrentf=YES;
        %init(K37ViewCurrentf);
        k37FloatPaths++; k37ScalarPaths++;
    }
    static BOOL haveK37FloatContents;
    if (!haveK37FloatContents && K37MatchesArgument(ca,@selector(setContentsMaximumDesiredEDR:),'f')) {
        haveK37FloatContents=YES;
        %init(K37FloatContents);
        k37FloatContents=YES; k37FloatPaths++; k37ScalarPaths++;
    }
    static BOOL haveK37FloatDisplay;
    if (!haveK37FloatDisplay && K37MatchesArgument(ca,@selector(setDisplayMaximumDesiredEDR:),'f')) {
        haveK37FloatDisplay=YES;
        %init(K37FloatDisplay);
        k37FloatDisplay=YES; k37FloatPaths++; k37ScalarPaths++;
    }
    static BOOL haveK37FloatStrength;
    if (!haveK37FloatStrength && K37MatchesArgument(ca,@selector(setContentsEDRStrength:),'f')) {
        haveK37FloatStrength=YES;
        %init(K37FloatStrength);
        k37FloatStrength=YES; k37FloatPaths++; k37ScalarPaths++;
    }

    // Retry absent classes or selectors when Facebook loads another framework.
    static BOOL readyK37Image0;
    if (!readyK37Image0 && FBPFindMethod(objc_getClass("FBWebImageView"),NSSelectorFromString(@"setPreferredImageDynamicRange:"))) {
        readyK37Image0=YES;
        %init(K37Image0);
        installedImagePaths++;
    }
    static BOOL readyK37Image1;
    if (!readyK37Image1 && FBPFindMethod(objc_getClass("FBWebImageView"),NSSelectorFromString(@"preferredImageDynamicRange"))) {
        readyK37Image1=YES;
        %init(K37Image1);
        installedImagePaths++;
    }
    static BOOL readyK37Image2;
    if (!readyK37Image2 && FBPFindMethod(objc_getClass("FBWebImageView"),NSSelectorFromString(@"_isImageHDR:"))) {
        readyK37Image2=YES;
        %init(K37Image2);
        installedImagePaths++;
    }
    static BOOL readyK37Image3;
    if (!readyK37Image3 && FBPFindMethod(objc_getClass("FBNetworkImageView"),NSSelectorFromString(@"setPreferredImageDynamicRange:"))) {
        readyK37Image3=YES;
        %init(K37Image3);
        installedImagePaths++;
    }
    static BOOL readyK37Image4;
    if (!readyK37Image4 && FBPFindMethod(objc_getClass("FBNetworkImageView"),NSSelectorFromString(@"preferredImageDynamicRange"))) {
        readyK37Image4=YES;
        %init(K37Image4);
        installedImagePaths++;
    }
    static BOOL readyK37Image5;
    if (!readyK37Image5 && FBPFindMethod(objc_getClass("FBWebImageCoreAnimatedImageView"),NSSelectorFromString(@"setPreferredImageDynamicRange:"))) {
        readyK37Image5=YES;
        %init(K37Image5);
        installedImagePaths++;
    }
    static BOOL readyK37Image6;
    if (!readyK37Image6 && FBPFindMethod(objc_getClass("FBWebImageCoreAnimatedImageView"),NSSelectorFromString(@"preferredImageDynamicRange"))) {
        readyK37Image6=YES;
        %init(K37Image6);
        installedImagePaths++;
    }
    static BOOL readyK37Image7;
    if (!readyK37Image7 && FBPFindMethod(objc_getClass("MRCAnimatedImageView"),NSSelectorFromString(@"setPreferredImageDynamicRange:"))) {
        readyK37Image7=YES;
        %init(K37Image7);
        installedImagePaths++;
    }
    static BOOL readyK37Image8;
    if (!readyK37Image8 && FBPFindMethod(objc_getClass("MRCAnimatedImageView"),NSSelectorFromString(@"preferredImageDynamicRange"))) {
        readyK37Image8=YES;
        %init(K37Image8);
        installedImagePaths++;
    }
    static BOOL readyK37Video9;
    if (!readyK37Video9 && FBPFindMethod(objc_getClass("FNFCAMetalLayer"),NSSelectorFromString(@"setEnableInverseTonemap:"))) {
        readyK37Video9=YES;
        %init(K37Video9);
        installedVideoPaths++;
    }
    static BOOL readyK37Video10;
    if (!readyK37Video10 && FBPFindMethod(objc_getClass("FNFCAMetalLayer"),NSSelectorFromString(@"setInverseTonemappingEnabled:"))) {
        readyK37Video10=YES;
        %init(K37Video10);
        installedVideoPaths++;
    }
    static BOOL readyK37Video11;
    if (!readyK37Video11 && FBPFindMethod(objc_getClass("FBVideoPlaybackController"),NSSelectorFromString(@"setPrecomputedEnableCAMetalLayerInverseTonemap:"))) {
        readyK37Video11=YES;
        %init(K37Video11);
        installedVideoPaths++;
    }
    static BOOL readyK37Video12;
    if (!readyK37Video12 && FBPFindMethod(objc_getClass("FBVideoPlaybackController"),NSSelectorFromString(@"_setEnableInverseTonemap:"))) {
        readyK37Video12=YES;
        %init(K37Video12);
        installedVideoPaths++;
    }
    static BOOL readyK37Video13;
    if (!readyK37Video13 && FBPFindMethod(objc_getClass("FNFVideoPlaybackController"),NSSelectorFromString(@"setEnableInverseTonemap:"))) {
        readyK37Video13=YES;
        %init(K37Video13);
        installedVideoPaths++;
    }
    static BOOL readyK37Video14;
    if (!readyK37Video14 && FBPFindMethod(objc_getClass("FNFPlayerDisplayRendering"),NSSelectorFromString(@"setEnableInverseTonemap:"))) {
        readyK37Video14=YES;
        %init(K37Video14);
        installedVideoPaths++;
    }
    static BOOL readyK37Video15;
    if (!readyK37Video15 && FBPFindMethod(objc_getClass("FNFAVSampleBufferDisplayLayer"),NSSelectorFromString(@"setInverseTonemappingEnabled:"))) {
        readyK37Video15=YES;
        %init(K37Video15);
        installedVideoPaths++;
    }
    static BOOL readyK37Video16;
    if (!readyK37Video16 && FBPFindMethod(objc_getClass("FNFIOSurfacePlayerLayer"),NSSelectorFromString(@"setInverseTonemappingEnabled:"))) {
        readyK37Video16=YES;
        %init(K37Video16);
        installedVideoPaths++;
    }
    static BOOL readyK37Video17;
    if (!readyK37Video17 && FBPFindMethod(objc_getClass("FNFPlayerMetalLayer"),NSSelectorFromString(@"setInverseTonemappingEnabled:"))) {
        readyK37Video17=YES;
        %init(K37Video17);
        installedVideoPaths++;
    }
}
