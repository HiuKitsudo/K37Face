#import "FBPlus.h"
#import "FBPPrefs.h"
#import <PushKit/PushKit.h>
#import <objc/runtime.h>

@protocol K37ClientPlayback <NSObject>
- (void)setEnableClientBackgroundPlayback:(BOOL)value;
@end
%group K37Calls
%hook PKPushRegistry
- (void)setDesiredPushTypes:(NSSet<PKPushType> *)types {
    if (FBPEnabled(K37KeyMuteCalls) && [types containsObject:PKPushTypeVoIP]) {
        NSMutableSet *filtered=types.mutableCopy;
        [filtered removeObject:PKPushTypeVoIP];
        %orig(filtered);
        return;
    }
    %orig;
}
%end
%end

%group K37ReelControl
%hook FBShortsViewerVideoPlayerComponentController
- (void)componentExitedVisibleRange:(id)component {
    if (FBPEnabled(K37KeyReelsControl) && UIApplication.sharedApplication.applicationState==UIApplicationStateInactive) return;
    %orig;
}
%end
%end
%group K37InactivePlayer
%hook FNFSynchronousPlayer
- (void)_handleApplicationWillResignActive {
    if (FBPEnabled(K37KeyReelsControl)) {
        [(id<K37ClientPlayback>)self setEnableClientBackgroundPlayback:YES];
    }
    %orig;
}
%end
%end
void K37InitAudioOptions(void) {
    Class registry=objc_getClass("PKPushRegistry");
    if (registry && class_getInstanceMethod(registry,@selector(setDesiredPushTypes:))) {
        FBP_ONCE(k37Calls) { %init(K37Calls); }
    }
    Class player=objc_getClass("FNFSynchronousPlayer");
    if (player && class_getInstanceMethod(player,@selector(_handleApplicationWillResignActive)) &&
        class_getInstanceMethod(player,@selector(setEnableClientBackgroundPlayback:))) {
        FBP_ONCE(k37Active) { %init(K37InactivePlayer); }
    }
    Class viewer=objc_getClass("FBShortsViewerVideoPlayerComponentController");
    if (viewer && class_getInstanceMethod(viewer,@selector(componentExitedVisibleRange:))) {
        FBP_ONCE(k37Control) { %init(K37ReelControl); }
    }
}
