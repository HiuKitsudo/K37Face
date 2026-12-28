#import "K37NotificationStatus.h"
#import "FK3VNL10n.h"
#import <UserNotifications/UserNotifications.h>
#import <dlfcn.h>

// Read only the current application's signing flags. Never read keychain items or APNs tokens.
static NSDictionary *K37SigningStatus(void) {
    typedef CFTypeRef (*CreateTask)(CFAllocatorRef);
    typedef CFTypeRef (*CopyValue)(CFTypeRef,CFStringRef,CFErrorRef *);
    CreateTask create=(CreateTask)dlsym(RTLD_DEFAULT,"SecTaskCreateFromSelf");
    CopyValue copy=(CopyValue)dlsym(RTLD_DEFAULT,"SecTaskCopyValueForEntitlement");
    CFTypeRef task=(create && copy) ? create(NULL) : NULL;
    NSMutableDictionary *result=[NSMutableDictionary dictionary];
    NSDictionary *names=@{@"aps-environment":@"push",
        @"com.apple.developer.usernotifications.communication":@"communication",
        @"com.apple.developer.usernotifications.time-sensitive":@"urgent",
        @"keychain-access-groups":@"sharing"};
    for (NSString *key in names) {
        CFErrorRef failure=NULL;
        id value=task ? CFBridgingRelease(copy(task,(__bridge CFStringRef)key,&failure)) : nil;
        NSString *state=@"unknown";
        if (task && !failure) {
            if ([key isEqualToString:@"aps-environment"]) {
                state=[@[@"development",@"production"] containsObject:value ?: @""] ? value : @"missing";
            } else if ([key isEqualToString:@"keychain-access-groups"]) {
                state=([value isKindOfClass:NSArray.class] && [value count]) ? @"yes" : @"missing";
            } else state=[value isEqual:@YES] ? @"yes" : @"missing";
        }
        if (failure) CFRelease(failure);
        result[names[key]]=state;
    }
    if (task) CFRelease(task);
    return result;
}

static NSString *K37Switch(UNNotificationSetting value) {
    switch (value) {
        case UNNotificationSettingEnabled: return @"yes";
        case UNNotificationSettingDisabled: return @"no";
        case UNNotificationSettingNotSupported: return @"na";
    }
    return @"unknown";
}

static NSDictionary *K37ExtensionStatus(void) {
    NSString *status=@"missing", *bridge=@"missing";
    NSURL *root=NSBundle.mainBundle.builtInPlugInsURL;
    NSError *error=nil;
    NSFileManager *fm=NSFileManager.defaultManager;
    NSArray *urls=root ? [fm contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:&error] : nil;
    if (error && error.code!=NSFileReadNoSuchFileError) status=bridge=@"unknown";
    for (NSURL *url in urls) {
        if (![url.pathExtension isEqualToString:@"appex"]) continue;
        NSDictionary *info=[NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]];
        if (!info) { status=bridge=@"unknown"; continue; }
        if (![info[@"NSExtension"][@"NSExtensionPointIdentifier"] isEqualToString:@"com.apple.usernotifications.service"]) continue;
        status=@"yes";
        bridge=@"missing";
        for (NSString *path in @[@"FBPNotifyBridge.dylib",@"Frameworks/FBPNotifyBridge.dylib"]) {
            if ([fm fileExistsAtPath:[url URLByAppendingPathComponent:path].path]) bridge=@"yes";
        }
        break;
    }
    return @{@"service":status,@"bridge":bridge};
}

static void K37NotificationSnapshot(void (^completion)(NSDictionary *)) {
    BOOL registered=UIApplication.sharedApplication.isRegisteredForRemoteNotifications;
    [UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *s) {
        NSString *permission=@"unknown";
        switch (s.authorizationStatus) {
            case UNAuthorizationStatusAuthorized: permission=@"allowed"; break;
            case UNAuthorizationStatusDenied: permission=@"denied"; break;
            case UNAuthorizationStatusNotDetermined: permission=@"unasked"; break;
            case UNAuthorizationStatusProvisional: permission=@"quiet"; break;
            case UNAuthorizationStatusEphemeral: permission=@"temporary"; break;
        }
        NSString *preview=@"unknown";
        switch (s.showPreviewsSetting) {
            case UNShowPreviewsSettingAlways: preview=@"always"; break;
            case UNShowPreviewsSettingWhenAuthenticated: preview=@"unlocked"; break;
            case UNShowPreviewsSettingNever: preview=@"never"; break;
        }
        NSMutableDictionary *data=[@{@"permission":permission,@"alert":K37Switch(s.alertSetting),
            @"sounds":K37Switch(s.soundSetting),@"badge":K37Switch(s.badgeSetting),
            @"lock":K37Switch(s.lockScreenSetting),@"center":K37Switch(s.notificationCenterSetting),
            @"preview":preview,@"time":K37Switch(s.timeSensitiveSetting),
            @"scheduled":K37Switch(s.scheduledDeliverySetting),
            @"critical":K37Switch(s.criticalAlertSetting),@"siri":K37Switch(s.announcementSetting),
            @"car":K37Switch(s.carPlaySetting),@"registered":registered?@"yes":@"no",
            @"bundle":NSBundle.mainBundle.bundleIdentifier ?: @"unknown"} mutableCopy];
        [data addEntriesFromDictionary:K37SigningStatus()];
        [data addEntriesFromDictionary:K37ExtensionStatus()];
        dispatch_async(dispatch_get_main_queue(),^{ completion(data.copy); });
    }];
}

void K37ReadNotificationStatus(void (^completion)(NSDictionary<NSString *,NSString *> *)) {
    K37NotificationSnapshot(^(NSDictionary *data){
        NSMutableDictionary *result=[NSMutableDictionary dictionary];
        NSDictionary *groups=@{@"k_permission":@[@"permission",@"alert",@"sounds",@"badge",@"lock",@"center",@"preview"],
            @"k_delivery":@[@"time",@"scheduled",@"critical",@"siri",@"car"],
            @"k_push":@[@"bundle",@"registered",@"push",@"communication",@"urgent",@"sharing",@"service",@"bridge"]};
        for (NSString *group in groups) {
            NSMutableArray *lines=[NSMutableArray array];
            for (NSString *name in groups[group]) {
                NSString *raw=data[name];
                NSString *value=[name isEqualToString:@"bundle"] ? raw : FK3VNL([@"ns_" stringByAppendingString:raw]);
                [lines addObject:[NSString stringWithFormat:@"%@  ·  %@",FK3VNL([@"ns_" stringByAppendingString:name]),value]];
            }
            result[group]=[lines componentsJoinedByString:@"\n"];
        }
        completion(result.copy);
    });
}

void K37OpenNotificationSettings(void) {
    UIApplication *app=UIApplication.sharedApplication;
    NSString *url=UIApplicationOpenSettingsURLString;
    if (@available(iOS 16.0,*)) url=UIApplicationOpenNotificationSettingsURLString;
    [app openURL:[NSURL URLWithString:url] options:@{} completionHandler:^(BOOL opened){
        if (!opened && ![url isEqualToString:UIApplicationOpenSettingsURLString])
            [app openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];
    }];
}

void K37ExportNotificationStatus(UIViewController *host, UIView *source) {
    K37NotificationSnapshot(^(NSDictionary *values) {
        if (!host.viewIfLoaded.window || host.presentedViewController) return;
        NSDictionary *info=@{@"schema":@1,@"version":FBP_VERSION,@"iOS":UIDevice.currentDevice.systemVersion,
                             @"notifications":values};
        NSData *data=[NSJSONSerialization dataWithJSONObject:info options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:nil];
        NSString *name=[NSString stringWithFormat:@"K37Face-notifications-%@.json",NSUUID.UUID.UUIDString];
        NSURL *path=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
        if (![data writeToURL:path options:NSDataWritingAtomic|NSDataWritingFileProtectionComplete error:nil]) {
            UIAlertController *error=[UIAlertController alertControllerWithTitle:FK3VNL(@"section_notifications")
                message:FK3VNL(@"n_report_error") preferredStyle:UIAlertControllerStyleAlert];
            [error addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
            [host presentViewController:error animated:YES completion:nil];
            return;
        }
        UIActivityViewController *share=[[UIActivityViewController alloc] initWithActivityItems:@[path] applicationActivities:nil];
        UIView *anchor=source.window ? source : host.view;
        share.popoverPresentationController.sourceView=anchor;
        share.popoverPresentationController.sourceRect=anchor.bounds;
        share.completionWithItemsHandler=^(UIActivityType type, BOOL sent, NSArray *items, NSError *error){
            [NSFileManager.defaultManager removeItemAtURL:path error:nil];
        };
        [host presentViewController:share animated:YES completion:nil];
    });
}
