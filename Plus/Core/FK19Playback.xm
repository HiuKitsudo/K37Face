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
static void FKAdvanceReel(void) {
    if (!fkAdvance || !owner || playSerial==lastAdvanced || !owner.viewIfLoaded.window || owner.presentedViewController) return;
    UIScrollView *scroll = FK19ReelList(owner);
    if (!FKCanMove(scroll)) return;
    CGFloat height = CGRectGetHeight(scroll.bounds);
    if (height < 250 || !isfinite(height)) return;
    CGPoint offset=scroll.contentOffset;
    CGFloat bottom=scroll.contentSize.height+scroll.adjustedContentInset.bottom-height;
    if (bottom - offset.y < height*.55) return;
    lastAdvanced = playSerial;
    FK19RecordEvent("playback.completed");
    // A native advance may already be queued. Do not skip two reels.
    const NSUInteger serial = playSerial;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,220*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if (serial!=playSerial || !fkAdvance || !FKCanMove(scroll) || !owner ||
            !owner.viewIfLoaded.window || owner.presentedViewController || fabs(offset.y-scroll.contentOffset.y)>3) return;
        if ([scroll isKindOfClass:UICollectionView.class]) {
            UICollectionView *list=(UICollectionView *)scroll;
            NSIndexPath *path=[list indexPathForItemAtPoint:CGPointMake(CGRectGetMidX(list.bounds),CGRectGetMidY(list.bounds))];
            if (path && path.section < list.numberOfSections && path.item+1 < [list numberOfItemsInSection:path.section]) {
                NSIndexPath *next=[NSIndexPath indexPathForItem:path.item+1 inSection:path.section];
                [list scrollToItemAtIndexPath:next atScrollPosition:UICollectionViewScrollPositionCenteredVertically animated:YES];
                return;
            }
        }
        if (scroll.pagingEnabled && fabs(scroll.contentSize.height+scroll.adjustedContentInset.bottom-height-bottom)<2) [scroll setContentOffset:CGPointMake(offset.x,MIN(bottom,offset.y+height)) animated:YES];
    });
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
    previousTime=-1;
    if (!fkAdvance || !currentController || !owner) return;
    FK19RecordEvent("playback.observed");
    playTimer=[NSTimer scheduledTimerWithTimeInterval:.34 repeats:YES block:^(NSTimer *t){
        id controller=currentController;
        if (!controller || !owner || !fkAdvance) { [t invalidate]; return; }
        if (UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || !owner.viewIfLoaded.window ||
            owner.presentedViewController || !FKVisiblePlayer(owner.viewIfLoaded)) { previousTime=-1; return; }
        id item=FBPDownloadSafeObjectGetter(controller,@"currentVideoPlaybackItem");
        if (currentItem!=item) {currentItem=item;previousTime=-1;playSerial++;}
        double duration=FKTimeValue(controller,@"duration");
        if (duration<=0) duration=FKTimeValue(item,@"duration");
        double time=FKTimeValue(controller,@"currentTime");
        if (time<0) time=FKTimeValue(controller,@"currentPlaybackTime");
        if (FK19Ended(previousTime,time,duration)) FKAdvanceReel();
        previousTime=time;
    }];
    playTimer.tolerance=.045;
}
void FK19PlayerChanged(id host,id playback) {
    if (![NSThread isMainThread]) {dispatch_async(dispatch_get_main_queue(),^{FK19PlayerChanged(host,playback);}); return;}
    if (![host isKindOfClass:UIViewController.class]) return;
    if (!playback && host!=owner) return;
    owner=playback ? host : nil;
    currentController=playback;
    currentItem=FBPDownloadSafeObjectGetter(playback,@"currentVideoPlaybackItem");
    playSerial++;
    FKMonitor();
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
    fkAdvance=FK3VNPrefs.shared.videoAutoAdvanceEnabled;
    FK19RefreshLayerPolicies();
    FKMonitor();
}
void FK19InstallPlayback(void) {
    FBP_ONCE(fkObserve) {
        FKReadPlayback();
        [NSNotificationCenter.defaultCenter addObserverForName:FBPSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){FKReadPlayback();}];
        [NSNotificationCenter.defaultCenter addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
            if (!fkAdvance || ![n.object isKindOfClass:AVPlayerItem.class]) return;
            if (owner.viewIfLoaded.window) {
                id controller=currentController;
                id player=FBPDownloadSafeObjectGetter(controller,@"player");
                if (n.object==currentItem || ([player isKindOfClass:AVPlayer.class] && ((AVPlayer *)player).currentItem==n.object))
                    FKAdvanceReel();
            } else FK19FeedEnded(n.object);
        }];
    }
    FKBackgroundGetter("FBVideoPlaybackController","enablePlayInBackground");
    FKBackgroundGetter("FBVideoPlaybackController","allowPlayInBackground");
    FKBackgroundGetter("FNFVideoPlaybackController","allowPlayInBackground");
    FKBackgroundGetter("FNFVideoPlaybackController","playInBackgroundEnabled");
    FKBackgroundGetter("FBVideoPlayerAudioSessionClient","enableBackgroundAudio");
}
