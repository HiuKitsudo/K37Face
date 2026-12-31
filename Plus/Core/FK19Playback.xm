#import "FK19Services.h"
#import "FBPPrefs.h"
#import "FK3VNPrefs.h"
#import "FK19Policy.h"
#import "FBPDownloadVariants.h"
#import <objc/runtime.h>
#import <objc/message.h>
#import <AVFoundation/AVFoundation.h>
#import <substrate.h>

#include <atomic>
static std::atomic<bool> fkBackground(false);
static BOOL fkAdvance;
static __weak UIViewController *owner;
static __weak id currentController;
static __weak id currentItem;
static double previousTime = -1;
static NSUInteger playSerial, lastAdvanced;
static NSTimer *playTimer;
extern UIScrollView *FK19ReelList(UIViewController *owner);
extern void FK19FeedEnded(AVPlayerItem *item);
extern void FK19RefreshLayerPolicies(void);

static BOOL FKVisiblePlayer(UIView *player) {
    UIWindow *window = player.window;
    if (!window.isKeyWindow || !window.rootViewController) return NO;
    UIViewController *front = window.rootViewController;
    while (front.presentedViewController) front = front.presentedViewController;
    return front.viewIfLoaded && !front.isBeingDismissed && !front.isBeingPresented &&
           [player isDescendantOfView:front.viewIfLoaded] && !player.hidden && player.alpha>.1 &&
           CGRectIntersectsRect([player convertRect:player.bounds toView:window],window.bounds);
}
static BOOL FKCanMove(UIScrollView *scroll) {
    return scroll && scroll.window.isKeyWindow && !scroll.hidden && scroll.alpha>.1 &&
        scroll.scrollEnabled && !scroll.tracking && !scroll.dragging && !scroll.decelerating &&
        FKVisiblePlayer(scroll) &&
        UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
}
static NSUInteger pendingSerial, nextTicket;
static BOOL nativePending, finishHook;
static CFTimeInterval nextMove;
static NSUInteger nativeEnds, nativeMoves, fallbackMoves, guardSkips;
extern "C" NSDictionary *K37ReelReport(void) {
    return @{@"enabled":@(fkAdvance),@"finishHook":@(finishHook),@"finishEvents":@(nativeEnds),
             @"nativeMoves":@(nativeMoves),@"fallbackMoves":@(fallbackMoves),@"guardSkips":@(guardSkips)};
}
static CFTimeInterval nextProbe;
extern UIViewController *K37ActiveReel(id *active);
extern AVPlayer *K37VisibleAVPlayer(UIView *root);

static AVPlayer *K37AVPlayer(id controller) {
    if ([controller isKindOfClass:AVPlayer.class]) return controller;
    for (NSString *key in @[@"player",@"avPlayer"]) {
        id value=FBPDownloadSafeObjectGetter(controller,key);
        if ([value isKindOfClass:AVPlayer.class]) return value;
    }
    return K37VisibleAVPlayer(owner.viewIfLoaded);
}

// Adapted from LEM Facebook 1.1.30, LEMExtras.xm and LEM130.m (GPL-3.0).
// The component controller is not necessarily a UIViewController. Its visible
// surface can be nested inside a pager above the video host.
static UIWindow *K37FrontWindow(UIView *surface) {
    UIWindow *source=surface.window;
    if (source) return source.isKeyWindow && !source.hidden ? source : nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] ||
            scene.activationState!=UISceneActivationStateForegroundActive) continue;
        UIWindow *key=((UIWindowScene *)scene).keyWindow;
        if (key && !key.hidden && key.windowLevel==UIWindowLevelNormal) return key;
    }
    return nil;
}
static BOOL K37HitAllowed(UIWindow *window, UIView **hitOut, BOOL *viewerOut) {
    if (!window.isKeyWindow || window.hidden || window.windowLevel>=UIWindowLevelAlert ||
        UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return NO;
    CGPoint middle=CGPointMake(CGRectGetMidX(window.bounds),CGRectGetMidY(window.bounds));
    UIView *hit=[window hitTest:middle withEvent:nil];
    if (!hit) return NO;
    BOOL viewer=NO;
    NSUInteger n=0;
    for (UIResponder *r=hit;r && n++<70;r=r.nextResponder) {
        NSString *name=NSStringFromClass(r.class);
        if ([name containsString:@"Shorts"] || [name containsString:@"Reels"] ||
            [name containsString:@"VideoHomeUnifiedPlayer"]) viewer=YES;
        if ([name containsString:@"Comment"] || [name containsString:@"Reply"] ||
            [name containsString:@"Sheet"] || [name containsString:@"Alert"] ||
            [name containsString:@"Dialog"] || [name containsString:@"K37Welcome"] ||
            [r isKindOfClass:UITextView.class] || [r isKindOfClass:UITextField.class]) return NO;
    }
    if (hitOut) *hitOut=hit;
    if (viewerOut) *viewerOut=viewer;
    return YES;
}
static BOOL K37OccupiesCenter(UIView *view,UIWindow *window) {
    if (!view || !window || view.window!=window) return NO;
    for (UIView *v=view;v;v=v.superview) if (v.hidden || v.alpha<.05) return NO;
    CGPoint center=CGPointMake(CGRectGetMidX(window.bounds),CGRectGetMidY(window.bounds));
    return CGRectContainsPoint([view convertRect:view.bounds toView:window],center);
}
static BOOL K37PagerShape(UIScrollView *s,UIWindow *w) {
    CGFloat h=s.bounds.size.height, width=s.bounds.size.width;
    return h>=w.bounds.size.height*.65 && width>=w.bounds.size.width*.82 &&
        s.contentSize.height>=h*1.45 && s.contentSize.width<=width*1.3 &&
        (s.pagingEnabled || [s isKindOfClass:UICollectionView.class]) && K37OccupiesCenter(s,w);
}
static UIScrollView *K37ContainingPager(UIView *view,UIWindow *window) {
    for (UIView *v=view;v && v!=window;v=v.superview) {
        if ([v isKindOfClass:UIScrollView.class] && K37PagerShape((UIScrollView *)v,window))
            return (UIScrollView *)v;
    }
    return nil;
}
static BOOL K37OnPage(UIScrollView *list,UIView *surface,BOOL nativeEvent) {
    if (!FKCanMove(list)) return NO;
    UIWindow *w=list.window;
    UIView *hit=nil;
    BOOL inViewer=NO;
    if (!K37HitAllowed(w,&hit,&inViewer) || !K37OccupiesCenter(list,w)) return NO;
    if (surface && !K37OccupiesCenter(surface,w)) return NO;
    if (nativeEvent && !surface && !inViewer) return NO;
    if (hit!=list && ![hit isDescendantOfView:list]) {
        // A transparent player-control layer can be a sibling of the pager.
        // Require both a visible native surface and a Reels responder in that case.
        if (!inViewer || !surface || ![surface isDescendantOfView:list]) return NO;
    }
    return YES;
}
static NSIndexPath *K37PageAtCenter(UICollectionView *cv) {
    UIWindow *window=cv.window;
    if (!window) return nil;
    CGPoint middle=CGPointMake(CGRectGetMidX(window.bounds),CGRectGetMidY(window.bounds));
    return [cv indexPathForItemAtPoint:[window convertPoint:middle toView:cv]];
}
static CGFloat K37NextOffset(UIScrollView *list,NSIndexPath *original) {
    CGFloat rowHeight=0,y=0,next=0;
    BOOL grid=[list isKindOfClass:UICollectionView.class];
    if (grid) {
        UICollectionView *cv=(UICollectionView *)list;
        NSIndexPath *index=K37PageAtCenter(cv);
        if (!index || ![index isEqual:original] || index.section>=cv.numberOfSections ||
            index.item>=[cv numberOfItemsInSection:index.section]) return -INFINITY;
        UICollectionViewLayoutAttributes *a=[cv layoutAttributesForItemAtIndexPath:index];
        if (!a) return -INFINITY;
        NSInteger section=index.section, item=index.item+1;
        while (section<cv.numberOfSections && item>=[cv numberOfItemsInSection:section]) {
            section++; item=0;
        }
        if (section>=cv.numberOfSections) return -INFINITY;
        UICollectionViewLayoutAttributes *b=[cv layoutAttributesForItemAtIndexPath:
            [NSIndexPath indexPathForItem:item inSection:section]];
        if (!b) return -INFINITY;
        rowHeight=a.size.height; y=CGRectGetMinY(a.frame); next=CGRectGetMinY(b.frame);
    }
    return K37ReelDestination(list.contentOffset.y,list.bounds.size.height,list.contentSize.height,
        list.adjustedContentInset.top,list.adjustedContentInset.bottom,grid,rowHeight,y,next);
}
static void K37ScheduleMove(UIScrollView *scroll,UIView *surface,BOOL nativeEvent) {
    if (!K37CanScheduleReel(fkAdvance,nativeEvent,pendingSerial!=0,nativePending,
                            CACurrentMediaTime(),nextMove) || !K37OnPage(scroll,surface,nativeEvent)) return;
    const CGPoint offset=scroll.contentOffset;
    const CGFloat height=scroll.bounds.size.height;
    NSIndexPath *page=[scroll isKindOfClass:UICollectionView.class] ? K37PageAtCenter((UICollectionView *)scroll) : nil;
    if (!page && [scroll isKindOfClass:UICollectionView.class]) return;
    NSUInteger serial=++nextTicket, playback=playSerial;
    pendingSerial=serial; nativePending=nativeEvent;
    __weak UIViewController *target=owner;
    __weak UIScrollView *weakScroll=scroll;
    __weak UIView *weakSurface=surface;
    BOOL requireSurface=surface!=nil;
    FK19RecordEvent("playback.completed");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(nativeEvent ? 55 : 180)*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if (pendingSerial!=serial) return;
        pendingSerial=0; nativePending=NO;
        UIScrollView *list=weakScroll;
        UIView *anchor=weakSurface;
        if (!fkAdvance || !list || (requireSurface && !anchor) || CACurrentMediaTime()<nextMove ||
            !K37SamePage(offset.y,list.contentOffset.y,height,list.bounds.size.height,list.tracking,list.dragging,list.decelerating) ||
            !K37OnPage(list,anchor,nativeEvent)) { guardSkips++; return; }
        if (!nativeEvent && (!target || target!=owner || playback!=playSerial ||
            target.presentedViewController || ![list isDescendantOfView:target.viewIfLoaded])) return;
        CGFloat destination=K37NextOffset(list,page);
        if (!isfinite(destination)) { guardSkips++; return; }
        nextMove=CACurrentMediaTime()+1.0;
        if (nativeEvent) nativeMoves++; else fallbackMoves++;
        lastAdvanced=playSerial;
        previousTime=-1; nextProbe=0;
        [list setContentOffset:CGPointMake(offset.x,destination) animated:!UIAccessibilityIsReduceMotionEnabled()];
        FK19RecordEvent("playback.advanced");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,550*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            if (playSerial!=playback) return;
            previousTime=-1; nextProbe=0; playSerial++;
        });
    });
}
static void FKAdvanceReel(void) {
    if (!fkAdvance || !owner || playSerial==lastAdvanced || pendingSerial || CACurrentMediaTime()<nextMove ||
        !owner.viewIfLoaded.window || owner.presentedViewController || !FKVisiblePlayer(owner.viewIfLoaded)) return;
    K37ScheduleMove(FK19ReelList(owner),nil,NO);
}
static void K37FinishedReel(id controller,id player) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(),^{ K37FinishedReel(controller,player); });
        return;
    }
    if (!fkAdvance || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    nativeEnds++;
    if (CACurrentMediaTime()<nextMove) return;
    id item=FBPDownloadSafeObjectGetter(player,@"currentVideoPlaybackItem");
    if (item && FBPDownloadItemIsBroadcastingNow(item)) return;
    id view=FBPDownloadSafeObjectGetter(controller,@"view");
    UIView *surface=[view isKindOfClass:UIView.class] ? view : nil;
    UIWindow *w=K37FrontWindow(surface);
    UIView *hit=nil;
    BOOL inViewer=NO;
    if (!K37HitAllowed(w,&hit,&inViewer)) { guardSkips++; return; }
    if (surface.window && !K37OccupiesCenter(surface,w)) { guardSkips++; return; }
    if (!surface.window) surface=nil;
    if (!surface && !inViewer) { guardSkips++; return; }
    UIScrollView *list=K37ContainingPager(surface,w) ?: K37ContainingPager(hit,w);
    if (!list) { guardSkips++; return; }
    K37ScheduleMove(list,surface,YES);
}

%group K37FinishReel
%hook FBShortsViewerVideoPlayerComponentController
- (void)videoPlaybackControllerDidFinishPlayback:(id)player {
    %orig;
    K37FinishedReel(self,player);
}
%end
%end

static void K37InstallFinishReel(void) {
    if (finishHook) return;
    Class cls=objc_getClass("FBShortsViewerVideoPlayerComponentController");
    SEL sel=NSSelectorFromString(@"videoPlaybackControllerDidFinishPlayback:");
    Method m=cls ? class_getInstanceMethod(cls,sel) : NULL;
    if (!m || method_getNumberOfArguments(m)!=3) return;
    char ret[12]={},arg[12]={};
    method_getReturnType(m,ret,sizeof(ret)); method_getArgumentType(m,2,arg,sizeof(arg));
    if (ret[0]!='v' || arg[0]!='@') return;
    FBP_ONCE(k37ReelFinishOnce) {
        %init(K37FinishReel);
        finishHook=YES;
    }
}

static double FKTimeValue(id target, NSString *getter) {
    if (!target) return -1;
    SEL selector=NSSelectorFromString(getter);
    Method method=class_getInstanceMethod(object_getClass(target),selector);
    if (!method || method_getNumberOfArguments(method)!=2) return -1;
    char type[128]={};
    method_getReturnType(method,type,sizeof type);
    @try {
        if (*type=='d') return ((double(*)(id,SEL))objc_msgSend)(target,selector);
        if (*type=='f') return ((float(*)(id,SEL))objc_msgSend)(target,selector);
        if (*type=='@') {
            id number=FBPDownloadSafeObjectGetter(target,getter);
            if ([number isKindOfClass:NSNumber.class]) return [number doubleValue];
        }
        if (!strcmp(type,@encode(CMTime))) return CMTimeGetSeconds(((CMTime(*)(id,SEL))objc_msgSend)(target,selector));
    } @catch (__unused NSException *e) {}
    return -1;
}
static void FKMonitor(void) {
    [playTimer invalidate]; playTimer=nil;
    previousTime=-1; pendingSerial=0; nextProbe=0;
    if (!fkAdvance) return;
    playTimer=[NSTimer scheduledTimerWithTimeInterval:.20 repeats:YES block:^(NSTimer *t){
        if (!fkAdvance) { [t invalidate]; return; }
        if (UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) {
            previousTime=-1; nextProbe=0; return;
        }
        CFTimeInterval now=CACurrentMediaTime();
        if (now>=nextProbe) {
            nextProbe=now+(owner ? 1.2 : .8);
            id active=nil;
            UIViewController *live=K37ActiveReel(&active);
            if (live && FKVisiblePlayer(live.viewIfLoaded) && (owner!=live || (active && currentController!=active))) {
                owner=live; currentController=active; currentItem=nil; previousTime=-1; playSerial++;
                FK19RecordEvent("playback.observed");
            }
        }
        if (!owner.viewIfLoaded.window || owner.presentedViewController || !FKVisiblePlayer(owner.viewIfLoaded)) {
            previousTime=-1;return;
        }
        id controller=currentController;
        id item=FBPDownloadSafeObjectGetter(controller,@"currentVideoPlaybackItem");
        double duration=FKTimeValue(controller,@"duration");
        if (!isfinite(duration) || duration<=0) duration=FKTimeValue(item,@"duration");
        double time=FKTimeValue(controller,@"currentTime");
        if (!isfinite(time) || time<0) time=FKTimeValue(controller,@"currentPlaybackTime");
        if (!FK19ValidClock(time,duration) || !item) {
            AVPlayer *player=K37AVPlayer(controller);
            AVPlayerItem *av=player.currentItem;
            if (av) {
                item=item ?: av;
                double seconds=CMTimeGetSeconds(av.duration);
                if (isfinite(seconds) && seconds>0) {
                    duration=seconds;
                    time=CMTimeGetSeconds(player.currentTime);
                }
            }
        }
        if (currentItem!=item) {currentItem=item;previousTime=-1;playSerial++;}
        if (!FK19ValidClock(time,duration) || FBPDownloadItemIsBroadcastingNow(item)) {previousTime=-1;return;}
        if (FK19Ended(previousTime,time,duration)) FKAdvanceReel();
        previousTime=time;
    }];
    playTimer.tolerance=.023;
}
void FK19PlayerChanged(id host,id playback) {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(),^{ FK19PlayerChanged(host,playback); }); return; }
    if (![host isKindOfClass:UIViewController.class] || (!playback && host!=owner)) return;
    id item=FBPDownloadSafeObjectGetter(playback,@"currentVideoPlaybackItem");
    if (playback && host==owner && playback==currentController && item==currentItem) return;
    owner=playback ? host : nil;
    currentController=playback;
    currentItem=item;
    playSerial++;
    previousTime=-1;
    nextProbe=0;
    if (fkAdvance && playback) FK19RecordEvent("playback.observed");
    if (fkAdvance && !playTimer.valid) FKMonitor();
}


static char savedPolicy;
void FK19UpdatePolicy(AVPlayer *player, BOOL eligible) {
    if (!player || !NSThread.isMainThread) return;
    if (@available(iOS 15.0,*)) {
        if (![player respondsToSelector:@selector(setAudiovisualBackgroundPlaybackPolicy:)]) return;
        NSNumber *before=objc_getAssociatedObject(player,&savedPolicy);
        if (eligible && fkBackground) {
            if (!before) objc_setAssociatedObject(player,&savedPolicy,@(player.audiovisualBackgroundPlaybackPolicy),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            player.audiovisualBackgroundPlaybackPolicy=AVPlayerAudiovisualBackgroundPlaybackPolicyContinuesIfPossible;
        } else if (before) {
            player.audiovisualBackgroundPlaybackPolicy=(AVPlayerAudiovisualBackgroundPlaybackPolicy)before.integerValue;
            objc_setAssociatedObject(player,&savedPolicy,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}

// Use only existing, type-checked boolean getters. Disabling the feature calls the original.
static void FKBackgroundGetter(const char *className,const char *methodName) {
    Class cls=objc_getClass(className);
    if (!cls) return;
    SEL selector=sel_registerName(methodName);
    Method method=class_getInstanceMethod(cls,selector);
    if (!method || method_getNumberOfArguments(method)!=2) return;
    char type[16]={};method_getReturnType(method,type,sizeof type);
    if (*type!='B' && *type!='c') return;
    static NSMutableSet *registered;
    if (!registered) registered=[NSMutableSet set];
    NSString *key=[NSString stringWithFormat:@"%s.%s",className,methodName];
    if ([registered containsObject:key]) return;
    [registered addObject:key];
    __block IMP original=NULL;
    IMP replacement=imp_implementationWithBlock(^BOOL(id object){
        if (fkBackground) return YES;
        return original ? ((BOOL(*)(id,SEL))original)(object,selector) : NO;
    });
    MSHookMessageEx(cls,selector,replacement,&original);
}
static void FKReadPlayback(void) {
    fkBackground=FBPEnabled(@"fk19.bg");
    BOOL before=fkAdvance;
    fkAdvance=FK3VNPrefs.shared.videoAutoAdvanceEnabled;
    if (before!=fkAdvance) playSerial++;
    FK19RefreshLayerPolicies();
    if (before!=fkAdvance || (fkAdvance && !playTimer.valid)) FKMonitor();
}
void FK19InstallPlayback(void) {
    K37InstallFinishReel();
    FBP_ONCE(fkObserve) {
        FKReadPlayback();
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillResignActiveNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                pendingSerial=0; nativePending=NO; previousTime=-1; nextProbe=0;
            }];
        [NSNotificationCenter.defaultCenter addObserverForName:FBPSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){FKReadPlayback();}];
        [NSNotificationCenter.defaultCenter addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
            if (!fkAdvance || ![n.object isKindOfClass:AVPlayerItem.class]) return;
            if (owner.viewIfLoaded.window) {
                id controller=currentController;
                id player=K37AVPlayer(controller);
                if (n.object==currentItem || ([player isKindOfClass:AVPlayer.class] && ((AVPlayer *)player).currentItem==n.object))
                    FKAdvanceReel();
            } else if (!pendingSerial && CACurrentMediaTime()>=nextMove) FK19FeedEnded(n.object);
        }];
    }
    FKBackgroundGetter("FBVideoPlaybackController","enablePlayInBackground");
    FKBackgroundGetter("FBVideoPlaybackController","allowPlayInBackground");
    FKBackgroundGetter("FNFVideoPlaybackController","allowPlayInBackground");
    FKBackgroundGetter("FNFVideoPlaybackController","playInBackgroundEnabled");
    FKBackgroundGetter("FBVideoPlayerAudioSessionClient","enableBackgroundAudio");
}
