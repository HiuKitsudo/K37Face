#import "FK3VNUpdates.h"
#import "FK19Policy.h"
#import "FBPPrefs.h"
#import "FK3VNL10n.h"
#import "FK3VNUIUtils.h"

NSNotificationName const FK3VNUpdateChanged = @"com.kitsudo.fk3vn.update.changed";
static NSString *const repo = @"https://github.com/HiuKitsudo/FK3VN";
static NSString *const api = @"https://api.github.com/repos/HiuKitsudo/FK3VN/releases/latest";
static NSString *const fallback = @"https://raw.githubusercontent.com/HiuKitsudo/FK3VN/main/FK3VN-version.json";
static NSString *const groupURL = @"https://t.me/jtisvietnamrepo";
static BOOL checking;
static NSUInteger generation;
static __weak UIViewController *presenter;
static NSTimer *nextCheck;
static NSDictionary *cached;

static NSString *FKString(id obj, NSUInteger limit) {
    return [obj isKindOfClass:NSString.class] && [obj length]<=limit ? obj : nil;
}
static BOOL FKVersionOK(NSString *value) {
    if (!value.length || value.length>38 || value.length!=strlen(value.UTF8String)) return NO;
    return FK19Compare(value.UTF8String,FBP_VERSION.UTF8String)!=-2;
}
static NSDictionary *FKDecode(NSData *data, BOOL manifest) {
    if (!data.length) return nil;
    id raw = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![raw isKindOfClass:NSDictionary.class]) return nil;
    if (manifest && ![raw[@"package"] isEqual:@"com.kitsudo.fk3vn"]) return nil;
    if (!manifest && (![raw[@"draft"] isEqual:@NO] || ![raw[@"prerelease"] isEqual:@NO])) return nil;
    NSString *tag = FKString(raw[manifest ? @"version" : @"tag_name"],38);
    if (!FKVersionOK(tag)) return nil;
    NSString *version = ([tag hasPrefix:@"v"] || [tag hasPrefix:@"V"]) ? [tag substringFromIndex:1] : tag;
    NSString *body = FKString(raw[manifest ? @"changelog" : @"body"],65536) ?: @"";
    if (body.length>1600) body=[[body substringWithRange:[body rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,1600)]] stringByAppendingString:@"…"];
    NSMutableDictionary *result=[@{@"version":version,@"body":body} mutableCopy];
    NSArray *assets=raw[@"assets"];
    if (![assets isKindOfClass:NSArray.class]) return result;
    NSDictionary *files=@{[NSString stringWithFormat:@"FK3VN-%@-RootHide.deb",version]:@"roothide",
                          [NSString stringWithFormat:@"FK3VN-%@-Rootless.deb",version]:@"rootless",
                          @"FK3VN.dylib":@"dylib"};
    for (id asset in assets) {
        if (![asset isKindOfClass:NSDictionary.class]) continue;
        NSString *name=FKString(asset[@"name"],128);
        if (!name || !files[name]) continue;
        NSString *link=[NSString stringWithFormat:@"%@/releases/download/%@/%@",repo,tag,name];
        if ([asset[@"browser_download_url"] isEqual:link]) result[files[name]]=link;
    }
    return result;
}

// Read-only public release requests. Only the result sheet opens a download.
@interface FK3VNReleaseRequest : NSObject <NSURLSessionDataDelegate>
@property(nonatomic,copy) void (^done)(NSDictionary *, NSInteger);
@property(nonatomic,strong) NSMutableData *body;
@property(nonatomic) NSInteger status;
@property(nonatomic) BOOL manifest;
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
    NSDictionary *release = (error || self.status!=200) ? nil : FKDecode(self.body,self.manifest);
    dispatch_async(dispatch_get_main_queue(),^{
        if (self.done) self.done(release,self.status);
        self.done=nil;
    });
    [s finishTasksAndInvalidate];
}
@end

static void FKFetch(BOOL manifest, void (^completion)(NSDictionary *,NSInteger)) {
    FK3VNReleaseRequest *check=[FK3VNReleaseRequest new];
    check.body=[NSMutableData data];
    check.manifest=manifest;
    check.done=completion;
    NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPShouldSetCookies=NO;
    config.HTTPCookieStorage=nil;
    config.URLCredentialStorage=nil;
    config.URLCache=nil;
    config.timeoutIntervalForRequest=10;
    config.timeoutIntervalForResource=15;
    config.HTTPAdditionalHeaders=@{@"User-Agent":@"FK3VN-Updater",@"Accept":manifest ? @"application/json" : @"application/vnd.github+json"};
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:check delegateQueue:nil];
    [[session dataTaskWithURL:[NSURL URLWithString:manifest ? fallback : api]] resume];
}

static BOOL FKNewer(NSDictionary *info) {
    NSString *version=FKString(info[@"version"],38);
    return FKVersionOK(version) && FK19Compare(version.UTF8String,FBP_VERSION.UTF8String)>0;
}
BOOL FK3VNHasUpdate(void) {
    if (!cached) {
        NSString *saved=[FBPPrefs.shared stringForKey:@"fk20.release"];
        NSData *data=[saved dataUsingEncoding:NSUTF8StringEncoding];
        id parsed=data.length && data.length<=65536 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
        cached=[parsed isKindOfClass:NSDictionary.class] ? parsed : @{};
    }
    return FKNewer(cached);
}
BOOL FK3VNChecking(void) { return checking; }

static void FKPresent(UIViewController *host, NSDictionary *release, NSString *issue) {
    if (!host.viewIfLoaded.window || host.presentedViewController || host.navigationController.topViewController!=host) return;
    BOOL newer=FKNewer(release);
    NSString *version=FKString(release[@"version"],38);
    NSString *title = !version ? FK3VNL(@"update_title") : FK3VNL(newer ? @"n_available" : @"n_current");
    NSMutableArray *lines=[NSMutableArray arrayWithObject:[NSString stringWithFormat:@"%@  %@",FK3VNL(@"update_installed"),FBP_VERSION]];
    if (issue.length) [lines addObject:issue];
    if (version) [lines addObject:[NSString stringWithFormat:@"%@  %@",FK3VNL(@"update_published"),version]];
    NSString *notes=FKString(release[@"body"],1800);
    if (notes.length) [lines addObject:notes];
    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:title message:[lines componentsJoinedByString:@"\n\n"] preferredStyle:UIAlertControllerStyleAlert];
    void (^link)(NSString *,NSString *)=^(NSString *label,NSString *url){
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){ FK3VNOpenURL(url); }]];
    };
    for (NSString *kind in @[@"roothide",@"rootless",@"dylib"]) {
        NSString *url=FKString(release[kind],512);
        if (!url || ![url hasPrefix:[repo stringByAppendingString:@"/releases/download/"]]) continue;
        link(FK3VNL([@"get_" stringByAppendingString:kind]),url);
    }
    link(FK3VNL(@"view_releases"),[repo stringByAppendingString:@"/releases"]);
    link(FK3VNL(@"open_telegram"),groupURL);
    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"fk_done") style:UIAlertActionStyleCancel handler:nil]];
    [host presentViewController:sheet animated:YES completion:nil];
}
static void FKRefresh(void) {
    [NSNotificationCenter.defaultCenter postNotificationName:FK3VNUpdateChanged object:nil];
}
static void FKFinish(NSUInteger token,NSDictionary *result,BOOL noRelease) {
    if (token!=generation) return;
    BOOL hasSaved=FK3VNHasUpdate();
    NSString *issue=nil;
    if (result || noRelease) {
        cached=result ?: @{};
        NSData *data=[NSJSONSerialization dataWithJSONObject:cached options:0 error:NULL];
        if (data) [FBPPrefs.shared setString:[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] forKey:@"fk20.release"];
        if (!result) issue=FK3VNL(@"no_release");
    } else {
        issue=FK3VNL(hasSaved ? @"update_offline" : @"n_update_error");
        if (hasSaved) result=cached;
    }
    checking=NO;
    UIViewController *page=presenter;
    presenter=nil;
    FKRefresh();
    if (page) FKPresent(page,result,issue);
}
static void FKStart(void) {
    if (checking) return;
    checking=YES;
    NSUInteger token=++generation;
    [FBPPrefs.shared setDouble:NSDate.date.timeIntervalSince1970 forKey:@"fk20.lastCheck"];
    FKRefresh();
    FKFetch(NO,^(NSDictionary *result,NSInteger status) {
        if (generation!=token) return;
        if (status==0) { FKFinish(token,result,NO); return; }
        FKFetch(YES,^(NSDictionary *other,NSInteger code) {
            // An explicit, newer manifest can announce an update ahead of a release.
            // When both sources agree, prefer the release's actual attached files.
            NSString *a=other[@"version"], *b=result[@"version"];
            BOOL useManifest=other && (!result || FK19Compare(a.UTF8String,b.UTF8String)>0);
            FKFinish(token,useManifest ? other : result,status==404 && code==404);
        });
    });
}
void FK3VNCheckNow(UIViewController *host) {
    presenter=host;
    FKStart();
    FK3VNScheduleUpdates();
}
void FK3VNCheckIfDue(void) {
    if (UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    double last=[FBPPrefs.shared doubleForKey:@"fk20.lastCheck"];
    double now=NSDate.date.timeIntervalSince1970;
    if (last>now || FK19Due(24,last,now)) FKStart();
    FK3VNScheduleUpdates();
}
void FK3VNScheduleUpdates(void) {
    [nextCheck invalidate];
    nextCheck=nil;
    if (UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    double since=NSDate.date.timeIntervalSince1970-[FBPPrefs.shared doubleForKey:@"fk20.lastCheck"];
    NSTimeInterval wait=MAX(8.,86400.-MAX(0.,since));
    nextCheck=[NSTimer scheduledTimerWithTimeInterval:wait repeats:NO block:^(NSTimer *timer){ FK3VNCheckIfDue(); }];
    nextCheck.tolerance=15;
}
void FK3VNResetUpdates(void) {
    ++generation;
    checking=NO;
    cached=nil;
    presenter=nil;
    FKRefresh();
    FK3VNScheduleUpdates();
}
