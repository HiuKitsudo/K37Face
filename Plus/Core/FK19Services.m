#import "K37Gallery.h"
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
extern NSDictionary *K37ReminderSummary(void);

extern NSDictionary *K37HDRSummary(void);
extern NSDictionary *K37ReelReport(void);
#import <stdatomic.h>
static atomic_uint k37Counts[8];
void K37CountLocal(unsigned bucket) {
    if (bucket<8) atomic_fetch_add_explicit(&k37Counts[bucket],1,memory_order_relaxed);
}
static NSDictionary *K37SessionCounts(void) {
    NSArray *labels=@[@"feedOther",@"reels",@"story",@"survey",@"suggestions",@"ads",@"oledDarkGrey",@"oledGrey"];
    NSMutableDictionary *values=[NSMutableDictionary dictionary];
    for (unsigned i=0;i<8;i++) values[labels[i]]=@(atomic_load(&k37Counts[i]));
    return values;
}
static BOOL busy, ranOnLaunch;
static NSMutableDictionary<NSString *, NSNumber *> *eventTotals;
static NSUInteger sweeps;
static unsigned long long lastBytes;
// A bounded summary of the same allow-listed event counters as the diagnostics report.
// Never persist raw trace messages, account names, URLs or notification text.
static NSString *const K37BasicLogKey=@"com.kitsudo.K37Face.logBuckets";
static NSMutableDictionary *K37Buckets;
static BOOL K37SavingLog;
static void K37TrimLog(void) {
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    if (!K37Buckets) K37Buckets=[[d dictionaryForKey:K37BasicLogKey] mutableCopy] ?: [NSMutableDictionary dictionary];
    NSInteger now=(NSInteger)(NSDate.date.timeIntervalSince1970/900);
    for (NSString *key in K37Buckets.allKeys)
        if (key.integerValue<=now-48 || key.integerValue>now) [K37Buckets removeObjectForKey:key];
}
static void K37FlushLog(void) {
    @synchronized(FK3VNPrefs.class) {
        K37TrimLog();
        [NSUserDefaults.standardUserDefaults setObject:K37Buckets.copy forKey:K37BasicLogKey];
        K37SavingLog=NO;
    }
}
static void K37Track(NSString *category) {
    if (!FBPEnabled(FBPKeyLogsKeep)) return;
    @synchronized (FK3VNPrefs.class) {
        NSString *quarter=[NSString stringWithFormat:@"%ld",(long)(NSDate.date.timeIntervalSince1970/900)];
        if (!K37Buckets[quarter]) K37TrimLog();
        NSMutableDictionary *bucket=[K37Buckets[quarter] mutableCopy] ?: [NSMutableDictionary dictionary];
        bucket[category]=@([bucket[category] unsignedIntegerValue]+1);
        K37Buckets[quarter]=bucket;
        if (!K37SavingLog) {
            K37SavingLog=YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),dispatch_get_main_queue(),^{ K37FlushLog(); });
        }
    }
}
void K37ClearBasicLog(void) {
    for (unsigned i=0;i<8;i++) atomic_store(&k37Counts[i],0);
    @synchronized (FK3VNPrefs.class) {
        K37Buckets=[NSMutableDictionary dictionary];
        [NSUserDefaults.standardUserDefaults removeObjectForKey:K37BasicLogKey];
    }
}
void K37ExportBasicLog(UIViewController *host, UIView *anchor) {
    K37FlushLog();
    NSDictionary *records;
    @synchronized (FK3VNPrefs.class) { records=K37Buckets.copy; }
    if (!records.count) {
        UIAlertController *empty=[UIAlertController alertControllerWithTitle:FK3VNL(@"k_logs") message:FK3VNL(@"k_log_empty") preferredStyle:UIAlertControllerStyleAlert];
        [empty addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
        [host presentViewController:empty animated:YES completion:nil];
        return;
    }
    NSArray *keys=[records.allKeys sortedArrayUsingSelector:@selector(compare:)];
    NSMutableString *text=[NSMutableString stringWithFormat:@"K37Face %@\n",FBP_VERSION];
    for (NSString *time in keys) {
        NSDate *date=[NSDate dateWithTimeIntervalSince1970:time.doubleValue*900];
        [text appendFormat:@"\n%@\n",date];
        NSDictionary *counts=records[time];
        for (NSString *key in [counts.allKeys sortedArrayUsingSelector:@selector(compare:)])
            [text appendFormat:@"%@  %@\n",key,counts[key]];
    }
    NSURL *url=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:
        [NSString stringWithFormat:@"K37Face-log-%@.txt",NSUUID.UUID.UUIDString]]];
    if (![[text dataUsingEncoding:NSUTF8StringEncoding] writeToURL:url options:NSDataWritingAtomic|NSDataWritingFileProtectionComplete error:nil]) {
        UIAlertController *error=[UIAlertController alertControllerWithTitle:FK3VNL(@"k_logs") message:FK3VNL(@"n_report_error") preferredStyle:UIAlertControllerStyleAlert];
        [error addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
        [host presentViewController:error animated:YES completion:nil];
        return;
    }
    UIActivityViewController *sheet=[[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    sheet.popoverPresentationController.sourceView=anchor ?: host.view;
    sheet.popoverPresentationController.sourceRect=anchor ? anchor.bounds : host.view.bounds;
    sheet.completionWithItemsHandler=^(UIActivityType type, BOOL sent, NSArray *items, NSError *error){
        [NSFileManager.defaultManager removeItemAtURL:url error:nil];
    };
    [host presentViewController:sheet animated:YES completion:nil];
}

void FK19RecordEvent(const char *scope) {
    if (!scope) return;
    // Only allow constant, aggregate feature categories. No event payload is retained.
    NSString *key = [[NSString stringWithUTF8String:scope] componentsSeparatedByString:@"."].firstObject;
    if (!key.length) return;
    if (![@[@"notify",@"notif",@"downloads",@"reels",@"oled",@"feed",@"story",@"ads",@"hdr",@"privacy",@"links",@"linkbridge",@"playback",@"fonts",@"display",@"glass",@"failed",@"appNotice",@"comments",@"sidebar",@"telemetry",@"verifiedBadge",@"wordmark",@"marketplace",@"calls",@"chrome",@"audio"] containsObject:key]) return;
    K37Track(key);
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
        K37FlushLog();
        for (NSString *event in @[UIApplicationDidEnterBackgroundNotification,UIApplicationDidBecomeActiveNotification]) {
            [NSNotificationCenter.defaultCenter addObserverForName:event object:nil queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *note){ K37FlushLog(); }];
        }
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
        @"classesPresent":surfaces,@"observedHooksByCategory":counts,@"reelAdvance":K37ReelReport(),@"hdrRendering":K37HDRSummary(),@"iosReminder":K37ReminderSummary(),@"localCounters":K37SessionCounts(),@"storyPreview":K37StorySummary(),@"downloadsByStage":jobs,@"cacheSweeps":@(sweeps),@"lastClearedBytes":@(lastBytes)};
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
