#import "FK3VNUpdates.h"
#import "FK3VNPrefs.h"
#import "FK19Services.h"
#import "FK19Policy.h"
#import "FBPPrefs.h"
#import "FBPCacheCleaner.h"
#import "FBPDownloadStore.h"
#import "FK3VNL10n.h"
#import <objc/runtime.h>
#import <limits.h>

static BOOL busy, ranOnLaunch;
static NSMutableDictionary<NSString *, NSNumber *> *eventTotals;
static NSUInteger sweeps;
static unsigned long long lastBytes;
void FK19RecordEvent(const char *scope) {
    if (!scope) return;
    // Only allow constant, aggregate feature categories. No event payload is retained.
    NSString *key = [[NSString stringWithUTF8String:scope] componentsSeparatedByString:@"."].firstObject;
    if (!key.length) return;
    if (![@[@"notify",@"notif",@"downloads",@"reels",@"oled",@"feed",@"story",@"ads",@"hdr",@"privacy",@"links",@"linkbridge",@"playback",@"fonts",@"display",@"glass",@"failed",@"appNotice",@"comments",@"sidebar",@"telemetry",@"verifiedBadge",@"wordmark"] containsObject:key]) return;
    @synchronized (FK3VNPrefs.class) {
        if (!eventTotals) eventTotals = [NSMutableDictionary new];
        eventTotals[key]=@([eventTotals[key] unsignedIntegerValue]+1);
    }
}
void FK19SweepCache(void (^completion)(unsigned long long)) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ FK19SweepCache(completion); });
        return;
    }
    if (busy || FBPDownloadStore.shared.activeCount) {
        if (completion) completion(ULLONG_MAX);
        return;
    }
    busy=YES;
    [FBPCacheCleaner clearAllCachesWithCompletion:^(unsigned long long bytes){
        busy=NO;
        sweeps++; lastBytes=bytes;
        [FBPPrefs.shared setDouble:NSDate.date.timeIntervalSince1970 forKey:@"fk19.lastSweep"];
        if (completion) completion(bytes);
    }];
}
static void FKCheckSchedule(void) {
    if (UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || busy || FBPDownloadStore.shared.activeCount) return;
    NSString *policy=[FBPPrefs.shared stringForKey:@"fk19.schedule"];
    BOOL start=[policy isEqualToString:@"launch"];
    double last=[FBPPrefs.shared doubleForKey:@"fk19.lastSweep"];
    if ((start && !ranOnLaunch) || FK19Due(policy.intValue,last,NSDate.date.timeIntervalSince1970)) {
        ranOnLaunch=YES;
        FK19SweepCache(nil);
    }
}
static void FKQueueCheck(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,6*NSEC_PER_SEC),dispatch_get_main_queue(),^{FKCheckSchedule(); FK3VNCheckIfDue();});
}
void FK19InstallServices(void) {
    static dispatch_once_t once;
    dispatch_once(&once,^{
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) { FKQueueCheck(); }];
        if (UIApplication.sharedApplication.applicationState==UIApplicationStateActive) FKQueueCheck();
    });
}

void FK19Report(UIViewController *host, UIView *anchor) {
    if (host.presentedViewController) return;
    NSMutableDictionary *surfaces=[NSMutableDictionary dictionary];
    for (NSString *name in @[@"FBVideoPlaybackController",@"FBVideoHomeUnifiedPlayerViewController",@"FBShortsSeenStateMutator",@"FBMediaUploadQualitySettingsService",@"FBPhotoAssetUploadDataPreparer",@"FBAnalyticsCoreLogger",@"RCTNetworking",@"FBNotificationsRenderData",@"FBNotificationPaginationManager",@"FBBaseAppDelegate",@"FBSnacksBucketViewController",@"UIGlassEffect",@"FBMovableNavigationBarView",@"FBTabBarContainerView"]) {
        surfaces[name]=@(NSClassFromString(name)!=Nil);
    }
    NSMutableDictionary *jobs=[NSMutableDictionary dictionary];
    for (FBPDownloadJob *job in FBPDownloadStore.shared.jobs) {
        NSString *stage=[NSString stringWithFormat:@"%ld",(long)job.stage];
        jobs[stage]=@([jobs[stage] integerValue]+1);
    }
    NSDictionary *counts;
    @synchronized (FK3VNPrefs.class) { counts=eventTotals.copy ?: @{}; }
    NSDictionary *report=@{@"schema":@1, @"tweak":FBP_VERSION,@"iOS":UIDevice.currentDevice.systemVersion,
        @"facebook":[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"unknown",
        @"classesPresent":surfaces,@"observedHooksByCategory":counts,@"downloadsByStage":jobs,@"cacheSweeps":@(sweeps),@"lastClearedBytes":@(lastBytes)};
    NSData *data=[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:nil];
    if (!data) return;
    NSURL *path=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"K37Face-report.json"]];
    if (![data writeToURL:path options:NSDataWritingAtomic|NSDataWritingFileProtectionComplete error:nil]) {
        UIAlertController *error=[UIAlertController alertControllerWithTitle:@"K37Face" message:FK3VNL(@"n_report_error") preferredStyle:UIAlertControllerStyleAlert];
        [error addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
        [host presentViewController:error animated:YES completion:nil]; return;
    }
    UIActivityViewController *share=[[UIActivityViewController alloc] initWithActivityItems:@[path] applicationActivities:nil];
    share.popoverPresentationController.sourceView=anchor ?: host.view;
    share.popoverPresentationController.sourceRect=anchor ? anchor.bounds : host.view.bounds;
    share.completionWithItemsHandler=^(UIActivityType type, BOOL sent, NSArray *items, NSError *error) {
        [NSFileManager.defaultManager removeItemAtURL:path error:nil];
    };
    [host presentViewController:share animated:YES completion:nil];
}
