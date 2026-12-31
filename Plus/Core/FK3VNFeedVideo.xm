#import "FBPToast.h"
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#import "FK3VNPrefs.h"
#import "FK3VNUIUtils.h"
#import "FK3VNL10n.h"
#import "FBPDownloadVariants.h"
#import "FBPPrefs.h"

extern void FK3VNStartVideo(FBPDownloadVariant *, NSString *, NSString *, NSURL *, FBPDownloadVariantRefresher);
extern "C" void K37PlayerBinding(CALayer *,BOOL);
static NSHashTable<CALayer *> *observedLayers;
static char kControl;

// Resolve only the playback item belonging to this video surface.
// Do not guess from recently played media or unrelated network responses.
static FBPDownloadSource *FKPlayback(UIView *host) {
    for (UIView *v=host; v && ![v isKindOfClass:UIScrollView.class]; v=v.superview) {
        for (NSString *sel in @[@"videoPlaybackController", @"playbackController", @"activePlaybackController"]) {
            id controller = FBPDownloadSafeObjectGetter(v, sel);
            if (!controller) continue;
            FBPDownloadSource *source = FBPDownloadSourceFromPlaybackController(controller);
            if (source.variants.count) return source;
        }
    }
    return nil;
}

static NSURL *FKDirectURL(CALayer *layer) {
    if (![layer isKindOfClass:AVPlayerLayer.class]) return nil;
    AVAsset *asset = ((AVPlayerLayer *)layer).player.currentItem.asset;
    if (![asset isKindOfClass:AVURLAsset.class] || asset.hasProtectedContent) return nil;
    NSURL *url = ((AVURLAsset *)asset).URL;
    if (![url.scheme.lowercaseString isEqualToString:@"https"]) return nil;
    if ([@[@"m3u8", @"mpd", @"m4s", @"ts"] containsObject:url.pathExtension.lowercaseString]) return nil;
    return url;
}

static UIView *FKHost(CALayer *layer) {
    UIView *host = nil;
    for (CALayer *node=layer; node; node=node.superlayer) {
        if (node.hidden || node.opacity < 0.02) return nil;
        if (!host && [node.delegate isKindOfClass:UIView.class]) host = (UIView *)node.delegate;
    }
    if (!host.window || !host.window.isKeyWindow) return nil;
    // Dedicated downloaders own Story and the unified Reels/Watch viewer.
    BOOL feed = NO;
    for (UIResponder *r=host; r; r=r.nextResponder) {
        NSString *cls = NSStringFromClass(r.class);
        if ([cls containsString:@"Snacks"] || [cls containsString:@"StoryViewer"] ||
            [cls containsString:@"Reel"] || [cls containsString:@"Shorts"] ||
            [cls containsString:@"VideoHomeUnified"] || [cls hasPrefix:@"FK3VN"]) return nil;
        if ([cls containsString:@"Feed"] || [r isKindOfClass:UITableViewCell.class] ||
            [r isKindOfClass:UICollectionViewCell.class]) feed = YES;
    }
    if (!feed) return nil;
    while (host && !host.userInteractionEnabled) host = host.superview;
    if (!host || [host isKindOfClass:UIWindow.class] || [host isKindOfClass:UIScrollView.class]) return nil;
    CGRect rect = [layer convertRect:layer.bounds toLayer:host.window.layer];
    CGRect onScreen = CGRectIntersection(rect,host.window.bounds);
    return CGRectGetWidth(onScreen)>=145 && CGRectGetHeight(onScreen)>=92 ? host : nil;
}

@interface FK3VNMediaControl : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic,weak) CALayer *video;
@property (nonatomic,strong) UIButton *button;
@property (nonatomic,strong) UILongPressGestureRecognizer *press;
@property (nonatomic,weak) UIView *host;
- (void)detach;
@end
@implementation FK3VNMediaControl
- (instancetype)init {
    if ((self=[super init])) {
        _button = [UIButton buttonWithType:UIButtonTypeCustom];
        _button.backgroundColor = [UIColor colorWithWhite:0.04 alpha:0.62];
        _button.tintColor = UIColor.whiteColor;
        _button.layer.cornerRadius = 21;
        _button.accessibilityLabel = FK3VNL(@"download_video");
        [_button setImage:[UIImage systemImageNamed:@"arrow.down.to.line"] forState:UIControlStateNormal];
        [_button addTarget:self action:@selector(download) forControlEvents:UIControlEventTouchUpInside];
        _press = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(hold:)];
        _press.delegate = self;
        _press.minimumPressDuration = 0.6;
        _press.cancelsTouchesInView = NO;
    }
    return self;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    if (!self.video || !self.host || [touch.view isDescendantOfView:self.button]) return NO;
    CGRect rect = [self.video convertRect:self.video.bounds toLayer:self.host.layer];
    return CGRectContainsPoint(rect,[touch locationInView:self.host]);
}
- (void)hold:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state == UIGestureRecognizerStateBegan && [FK3VNPrefs shared].longPressDownloadEnabled) [self download];
}
- (void)download {
    if (![FK3VNPrefs shared].downloadVideoEnabled || !self.host || self.host != FKHost(self.video)) return;
    FBPDownloadSource *source = FKPlayback(self.host);
    if (source.item && FBPDownloadItemIsBroadcastingNow(source.item)) {
        [FBPToastManager.shared showMessage:FK3VNL(@"k_live") success:NO];
        return;
    }
    NSArray *variants = source.variants;
    NSURL *url = FKDirectURL(self.video);
    if (!variants.count && url) variants = FBPDownloadSingleVariant(url,nil);
    if (!variants.count) return;
    NSString *identifier = source.videoID ?: NSUUID.UUID.UUIDString;
    NSString *title = source.mediaTitle ?: @"Video";
    NSURL *thumb = source.thumbnailURL;
    __weak UIView *origin = self.host;
    FBPDownloadVariantRefresher refresh=^NSArray *{
        if (!origin) return nil;
        FBPDownloadSource *live=FKPlayback(origin);
        if (FBPDownloadItemIsBroadcastingNow(live.item)) return nil;
        return [live.videoID isEqualToString:identifier] ? live.variants : nil;
    };
    FBPDownloadPresentPicker(variants,FK3VNTopViewController(),self.button,refresh,^(FBPDownloadVariant *choice){
        FK3VNStartVideo(choice,identifier,title,thumb,refresh);
    });
}
- (void)detach {
    [self.button removeFromSuperview];
    [self.press.view removeGestureRecognizer:self.press];
    self.host = nil;
}
- (void)dealloc {
    UIButton *button = _button;
    UILongPressGestureRecognizer *press = _press;
    dispatch_async(dispatch_get_main_queue(), ^{
        [button removeFromSuperview];
        [press.view removeGestureRecognizer:press];
    });
}
@end

static void FKUpdateMedia(void) {
    FK3VNPrefs *prefs = [FK3VNPrefs shared];
    BOOL enabled = prefs.downloadVideoEnabled;
    BOOL hold = prefs.longPressDownloadEnabled;
    NSMutableSet *used = [NSMutableSet set];
    for (CALayer *layer in observedLayers.allObjects) {
        FK3VNMediaControl *control = objc_getAssociatedObject(layer, &kControl);
        UIView *host = enabled ? FKHost(layer) : nil;
        if (!host || [used containsObject:host] ||
            (!FKDirectURL(layer) && !FKPlayback(host).variants.count)) {
            [control detach];
            continue;
        }
        [used addObject:host];
        if (!control) {
            control = [FK3VNMediaControl new];
            control.video = layer;
            objc_setAssociatedObject(layer,&kControl,control,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (control.host != host) { [control detach]; control.host = host; }
        if (control.button.superview != host) [host addSubview:control.button];
        if (hold && !control.press.view) [host addGestureRecognizer:control.press];
        if (!hold && control.press.view) [host removeGestureRecognizer:control.press];
        CGRect frame = CGRectIntersection([layer convertRect:layer.bounds toLayer:host.layer], host.bounds);
        control.button.hidden = CGRectIsEmpty(frame) || CGRectGetWidth(frame)<60 || CGRectGetHeight(frame)<60;
        if (!control.button.hidden) control.button.frame = CGRectMake(CGRectGetMinX(frame)+10, CGRectGetMinY(frame)+10, 42, 42);
    }
}

extern void FK19UpdatePolicy(AVPlayer *player,BOOL eligible);

static BOOL FK19VideoEligible(CALayer *layer) {
    if (FKHost(layer)) return YES;
    for (CALayer *p=layer; p; p=p.superlayer) {
        if (![p.delegate isKindOfClass:UIView.class]) continue;
        for (UIResponder *r=(UIView *)p.delegate;r;r=r.nextResponder) {
            NSString *name=NSStringFromClass(r.class);
            if ([name containsString:@"Shorts"] || [name containsString:@"Reel"] || [name containsString:@"VideoHomeUnified"]) return YES;
        }
        break;
    }
    return NO;
}
void FK19RefreshLayerPolicies(void) {
    for (CALayer *layer in observedLayers.allObjects) {
        if (![layer isKindOfClass:AVPlayerLayer.class]) continue;
        AVPlayer *player=((AVPlayerLayer *)layer).player;
        if (player) FK19UpdatePolicy(player,FK19VideoEligible(layer));
    }
}
// Only consider a large layer in the active Reels viewport. Excludes preloads.
AVPlayer *K37VisibleAVPlayer(UIView *root) {
    if (!root.window || !NSThread.isMainThread) return nil;
    AVPlayer *best=nil;
    CGFloat area=0;
    for (CALayer *layer in observedLayers.allObjects) {
        if (![layer isKindOfClass:AVPlayerLayer.class] || layer.hidden || layer.opacity<.05) continue;
        CALayer *parent=layer;
        while (parent && parent!=root.layer && !parent.hidden && parent.opacity>=.05) parent=parent.superlayer;
        if (parent!=root.layer) continue;
        AVPlayer *player=((AVPlayerLayer *)layer).player;
        if (!player.currentItem) continue;
        CGRect visible=CGRectIntersection([layer convertRect:layer.bounds toLayer:root.layer],root.bounds);
        if (CGRectIsEmpty(visible) || visible.size.width<root.bounds.size.width*.5 || visible.size.height<root.bounds.size.height*.25) continue;
        CGFloat score=visible.size.width*visible.size.height*(player.rate>0 ? 2 : 1);
        if (score>area) { best=player; area=score; }
    }
    return best;
}
void FK19FeedEnded(AVPlayerItem *item) {
    if (UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    for (CALayer *layer in observedLayers.allObjects) {
        if (![layer isKindOfClass:AVPlayerLayer.class] || ((AVPlayerLayer *)layer).player.currentItem!=item) continue;
        UIView *host=FKHost(layer);
        if (!host || host.window.rootViewController.presentedViewController) continue;
        UIScrollView *list=nil;
        for (UIView *v=host.superview;v;v=v.superview) {
            if ([v isKindOfClass:UIScrollView.class] && ((UIScrollView *)v).contentSize.height>v.bounds.size.height) { list=(UIScrollView *)v; break; }
        }
        if (!list || list.dragging || list.tracking || list.decelerating || !list.scrollEnabled) continue;
        CGFloat y=CGRectGetMidY([host convertRect:host.bounds toView:list]);
        CGFloat next=CGFLOAT_MAX;
        for (CALayer *other in observedLayers.allObjects) {
            if (other==layer) continue;
            UIView *view=nil;
            for (CALayer *p=other;p;p=p.superlayer) if ([p.delegate isKindOfClass:UIView.class]) {view=(UIView *)p.delegate;break;}
            if (!view || ![view isDescendantOfView:list] || view.hidden || other.hidden || view.bounds.size.width<145 || view.bounds.size.height<92) continue;
            CGFloat cy=CGRectGetMidY([view convertRect:view.bounds toView:list]);
            if (cy>y+80) next=MIN(cy,next);
        }
        if (next==CGFLOAT_MAX) {
            if (!list.pagingEnabled) return;
            next=CGRectGetMidY(list.bounds)+list.bounds.size.height;
        }
        CGFloat destination=MIN(next-list.bounds.size.height/2,list.contentSize.height+list.adjustedContentInset.bottom-list.bounds.size.height);
        CGFloat current=list.contentOffset.y;
        if (destination<current+25) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,240*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            if (!host.window || !list.window || ![FK3VNPrefs shared].videoAutoAdvanceEnabled ||
                list.dragging || list.tracking || list.decelerating || fabs(list.contentOffset.y-current)>3 ||
                ((AVPlayerLayer *)layer).player.currentItem!=item || list.window.rootViewController.presentedViewController ||
                UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
            [list setContentOffset:CGPointMake(list.contentOffset.x,destination) animated:YES];
        });
        return;
    }
}

static void FKObserveVideo(CALayer *layer) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ FKObserveVideo(layer); });
        return;
    }
    K37PlayerBinding(layer,[layer isKindOfClass:AVPlayerLayer.class]);
    if (!observedLayers) observedLayers = [NSHashTable weakObjectsHashTable];
    if ([layer isKindOfClass:AVPlayerLayer.class]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            FK19UpdatePolicy(((AVPlayerLayer *)layer).player,FK19VideoEligible(layer));
        });
    }
    if ([observedLayers containsObject:layer]) return;
    [observedLayers addObject:layer];
    static __weak NSTimer *timer;
    if (!timer) {
        timer = [NSTimer scheduledTimerWithTimeInterval:0.72 repeats:YES block:^(NSTimer *t) {
            if (!observedLayers.count) { [t invalidate]; timer = nil; return; }
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) FKUpdateMedia();
        }];
    }
}

%group FKFeedPlayer
%hook AVPlayerLayer
- (void)setPlayer:(AVPlayer *)player {
    %orig;
    if (player) FKObserveVideo(self);
}
%end
%end

@interface FNFIOSurfacePlayerLayer : CALayer @end
%group FKFeedSurface
%hook FNFIOSurfacePlayerLayer
- (void)layoutSublayers {
    %orig;
    FKObserveVideo(self);
}
%end
%end

void FK3VNInstallFeedVideo(void) {
    FBP_ONCE(feedPlayer) { %init(FKFeedPlayer); }
    Class surface = NSClassFromString(@"FNFIOSurfacePlayerLayer");
    if (surface && [surface isSubclassOfClass:CALayer.class]) {
        FBP_ONCE(feedSurface) { %init(FKFeedSurface); }
    }
}
