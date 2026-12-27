#import "FK3VNUpdates.h"
#import "FK19Policy.h"
#import "FBPPrefs.h"
#import "FK3VNL10n.h"
#import "FK3VNUIUtils.h"

NSNotificationName const FK3VNUpdateChanged = @"com.kitsudo.fk3vn.update.changed";
static NSString *const api = @"https://api.github.com/repos/HiuKitsudo/K37Face/releases/latest";
static BOOL checking;
static NSUInteger generation;
static __weak UIViewController *presenter;
static NSDictionary *cached;

static NSString *FKString(id obj, NSUInteger limit) {
    return [obj isKindOfClass:NSString.class] && [obj length]<=limit ? obj : nil;
}
static BOOL FKVersionOK(NSString *value) {
    if (!value.length || value.length>38 || value.length!=strlen(value.UTF8String)) return NO;
    return FK19Compare(value.UTF8String,FBP_VERSION.UTF8String)!=-2;
}
static NSDictionary *FKDecode(NSData *data) {
    if (!data.length) return nil;
    id raw = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![raw isKindOfClass:NSDictionary.class]) return nil;
    if ((![raw[@"draft"] isEqual:@NO] || ![raw[@"prerelease"] isEqual:@NO])) return nil;
    NSString *tag = FKString(raw[@"tag_name"],38);
    if (!FKVersionOK(tag)) return nil;
    NSString *version = ([tag hasPrefix:@"v"] || [tag hasPrefix:@"V"]) ? [tag substringFromIndex:1] : tag;
    NSString *body = FKString(raw[@"body"],65536) ?: @"";
    if (body.length>1600) body=[[body substringWithRange:[body rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,1600)]] stringByAppendingString:@"…"];
    return @{@"version":version,@"body":body};
}

// Read-only public release requests. Only the result sheet opens a download.
@interface FK3VNReleaseRequest : NSObject <NSURLSessionDataDelegate>
@property(nonatomic,copy) void (^done)(NSDictionary *, NSInteger);
@property(nonatomic,strong) NSMutableData *body;
@property(nonatomic) NSInteger status;
@end
@implementation FK3VNReleaseRequest
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))reply {
    reply(nil);
}
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)task didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))reply {
    self.status=[response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
    reply(self.status==200 && response.expectedContentLength<=524288 ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
    if (self.body.length+data.length>524288) { [task cancel]; return; }
    [self.body appendData:data];
}
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t didCompleteWithError:(NSError *)error {
    NSDictionary *release = (error || self.status!=200) ? nil : FKDecode(self.body);
    dispatch_async(dispatch_get_main_queue(),^{
        if (self.done) self.done(release,self.status);
        self.done=nil;
    });
    [s finishTasksAndInvalidate];
}
@end

static void FKFetch(void (^completion)(NSDictionary *,NSInteger)) {
    FK3VNReleaseRequest *check=[FK3VNReleaseRequest new];
    check.body=[NSMutableData data];
    check.done=completion;
    NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPShouldSetCookies=NO;
    config.HTTPCookieStorage=nil;
    config.URLCredentialStorage=nil;
    config.URLCache=nil;
    config.timeoutIntervalForRequest=10;
    config.timeoutIntervalForResource=15;
    config.HTTPAdditionalHeaders=@{@"User-Agent":@"K37Face-Updater",@"Accept":@"application/vnd.github+json"};
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:check delegateQueue:nil];
    [[session dataTaskWithURL:[NSURL URLWithString:api]] resume];
}

static BOOL FKNewer(NSDictionary *info) {
    NSString *version=FKString(info[@"version"],38);
    return FKVersionOK(version) && FK19Compare(version.UTF8String,FBP_VERSION.UTF8String)>0;
}
BOOL FK3VNHasUpdate(void) { return FKNewer(cached); }
BOOL FK3VNChecking(void) { return checking; }

static void FKRefresh(void) {
    [NSNotificationCenter.defaultCenter postNotificationName:FK3VNUpdateChanged object:nil];
}
static void K37Toast(UIViewController *host,NSString *message) {
    if (!host.viewIfLoaded.window || host.navigationController.topViewController!=host || host.presentedViewController) return;
    UIView *root=host.navigationController.view ?: host.view;
    [[root viewWithTag:0x4B3737] removeFromSuperview];
    UILabel *text=[UILabel new];
    text.numberOfLines=0; text.text=message; text.textColor=UIColor.whiteColor;
    text.textAlignment=NSTextAlignmentCenter; text.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    UIView *pill=[UIView new]; pill.tag=0x4B3737; pill.userInteractionEnabled=NO;
    pill.backgroundColor=[UIColor colorWithWhite:.11 alpha:.97]; pill.layer.cornerRadius=17;
    pill.translatesAutoresizingMaskIntoConstraints=NO; text.translatesAutoresizingMaskIntoConstraints=NO;
    [root addSubview:pill]; [pill addSubview:text];
    [NSLayoutConstraint activateConstraints:@[
        [pill.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],
        [pill.bottomAnchor constraintEqualToAnchor:root.safeAreaLayoutGuide.bottomAnchor constant:-20],
        [pill.widthAnchor constraintLessThanOrEqualToAnchor:root.widthAnchor constant:-36],
        [text.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:16],
        [text.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-16],
        [text.topAnchor constraintEqualToAnchor:pill.topAnchor constant:12],
        [text.bottomAnchor constraintEqualToAnchor:pill.bottomAnchor constant:-12]
    ]];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,message);
    [UIView animateWithDuration:.2 delay:2.4 options:UIViewAnimationOptionAllowUserInteraction animations:^{pill.alpha=0;} completion:^(BOOL done){[pill removeFromSuperview];}];
}
static void K37Offer(UIViewController *page,NSDictionary *info,BOOL manual) {
    NSString *version=info[@"version"];
    if (!manual) {
        if (!FBPEnabled(FBPKeyNotifyUpdates)) return;
        NSString *last=[FBPPrefs.shared stringForKey:FBPKeyLastNotifiedVersion];
        if (FKVersionOK(last) && FK19Compare(version.UTF8String,last.UTF8String)<=0) return;
        page=FK3VNTopViewController();
        while (page.presentedViewController) page=page.presentedViewController;
    }
    if (!page.viewIfLoaded.window || page.isBeingDismissed || page.isBeingPresented ||
        [page isKindOfClass:UIAlertController.class] || page.presentedViewController ||
        UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    if (manual && page.navigationController.topViewController!=page) return;
    NSString *notes=FKString(info[@"body"],1800);
    NSString *message=[NSString stringWithFormat:@"K37Face %@  →  %@%@",FBP_VERSION,version,notes.length? [@"\n\n" stringByAppendingString:notes]:@""];
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:FK3VNL(@"n_available") message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"k_later") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"k_download") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        FK3VNOpenURL(@"https://github.com/HiuKitsudo/K37Face/releases/latest");
    }]];
    [page presentViewController:alert animated:YES completion:^{
        [FBPPrefs.shared setString:version forKey:FBPKeyLastNotifiedVersion];
        [FBPPrefs.shared commit];
    }];
}
static BOOL manualCheck;
static void FKStart(void) {
    if (checking) return;
    checking=YES;
    NSUInteger token=++generation;
    FKRefresh();
    FKFetch(^(NSDictionary *info, NSInteger status) {
        if (token!=generation) return;
        checking=NO;
        BOOL manual=manualCheck;
        UIViewController *page=presenter;
        presenter=nil; manualCheck=NO;
        if (info || status==404) cached=info;
        FKRefresh();
        if (manual && !page) return;
        if (!info) {
            if (manual) K37Toast(page,FK3VNL(status==404 ? @"no_release" : @"n_update_error"));
            return;
        }
        if (FKNewer(info)) K37Offer(page,info,manual);
        else if (manual) K37Toast(page,FK3VNL(@"n_current"));
    });
}
void FK3VNCheckNow(UIViewController *host) {
    presenter=host;
    manualCheck=YES;
    FKStart();
}
void FK3VNCheckIfDue(void) {
    static BOOL launched;
    if (launched || checking || cached || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    launched=YES;
    if (FBPEnabled(FBPKeyNotifyUpdates)) FKStart();
}
void FK3VNResetUpdates(void) {
    ++generation;
    checking=NO;
    manualCheck=NO;
    cached=nil;
    presenter=nil;
    FKRefresh();
}
