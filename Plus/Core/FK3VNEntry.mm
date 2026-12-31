#import "FK19Services.h"
#import "FBPPrefs.h"
#import <mach-o/dyld.h>
#import <atomic>
#import <objc/runtime.h>
extern "C" void FBPMediaConversionPrewarm(void);
extern "C" void FBPVP9BridgePrewarm(void);
extern void FK3VNInstallFeedVideo(void);
extern void FK3VNInstallLegacy(void);
extern void FK3VNInstallStories(void);
extern void FK3VNInitMenu(void);
extern void FBPInitSidebarHooks(void);
extern void FBPInitHDRHooks(void);
extern void FBPInitHistoryHooks(void);
extern void FBPInitTelemetryHooks(void);
extern void FBPInitOSNoticeHooks(void);
extern void FBPInitLinkBridge(void);
extern void FK19InstallSort(void);
extern void FK19InstallUnfold(void);
extern void FBPInitFontHooks(void);
extern void FBPInitTextColor(void);
extern void FBPInitWordmark(void);
extern void FBPInitGlassChrome(void);
extern void K37InstallButtonAppearance(void);
extern void FK19InstallPlayback(void);
extern void FBPInitFeedHooks(void);
extern void FBPInitOLEDHooks(void);

// Defer the UIKit appearance hooks until OLED or an app-wide theme is first enabled.
static void FK3VNInstallOLED(void) {
    static BOOL installed;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        [NSNotificationCenter.defaultCenter addObserverForName:FBPSettingsDidChangeNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            if (!installed && (FBPEnabled(FBPKeyOLED) || FBPEnabled(@"k37.globalTheme"))) {
                installed = YES;
                FBPInitOLEDHooks();
            }
        }];
    });
    if ((FBPEnabled(FBPKeyOLED) || FBPEnabled(@"k37.globalTheme"))) {
        installed = YES;
        FBPInitOLEDHooks();
    }
}
extern void FBPInitFeedRestoreHooks(void);
extern void FBPInitAILabelHooks(void);
extern void FBPInitFeedSeenHooks(void);
extern void FBPInitAIPostHooks(void);
extern void FBPInitReelsResumeHooks(void);
extern void FBPInitReelsChromeHooks(void);
extern void FBPInitFeedSurveyHooks(void);
extern void FBPInitAdsHooks(void);
extern void FBPInitCommentHooks(void);
extern void FBPInitReelsSurveyHooks(void);
extern void FBPInitReelsMidCardHooks(void);
extern void FBPInitReelsOverlayHooks(void);
extern void FBPInitReelsCinemaFill(void);
extern void FBPInitStoryHooks(void);
extern void FBPInitReelsDownloader(void);
extern void FBPInitOwnProfile(void);
extern void FBPInitFakeFollowersHooks(void);
extern void FBPInitVerifiedBadgeHooks(void);
extern void FBPInitExtras(void);

extern void FBPInitTabHideHooks(void);
extern void FBPInitAudioFocus(void);
extern void FBPInitLinkHooks(void);
extern void FBPInitConfirmHooks(void);
extern void FBPInitActionConfirm(void);
extern void K37InitNav(void);
extern void K37InitAudioOptions(void);
extern void K37InitLatestFeed(void);
extern void K37InitMessengerBar(void);
extern void K37InitBestPlayback(void);

static void FK3VNInstallFeatures(void) {
    K37InitLatestFeed();
    K37InitMessengerBar();
    K37InitBestPlayback();
    FK3VNInstallLegacy();
    FK3VNInitMenu();
    FK3VNInstallOLED();
    FBPInitSidebarHooks();
    FK3VNInstallFeedVideo();
    FBPInitFeedHooks();
    FBPInitFeedRestoreHooks();
    FBPInitAILabelHooks();
    FBPInitFeedSeenHooks();
    FBPInitAIPostHooks();
    FBPInitReelsResumeHooks();
    FBPInitReelsChromeHooks();
    FBPInitFeedSurveyHooks();
    FBPInitAdsHooks();
    FBPInitCommentHooks();
    FBPInitReelsSurveyHooks();
    FBPInitReelsMidCardHooks();
    FBPInitReelsOverlayHooks();
    FBPInitReelsCinemaFill();
    FBPInitStoryHooks();
    FBPInitReelsDownloader();
    FK3VNInstallStories();
    FBPInitOwnProfile();
    FBPInitFakeFollowersHooks();
    FBPInitVerifiedBadgeHooks();
    FBPInitExtras();
    FBPInitHDRHooks();
    FBPInitHistoryHooks();
    FBPInitTelemetryHooks();
    FBPInitOSNoticeHooks();
    FBPInitLinkBridge();
    FK19InstallSort();
    FK19InstallUnfold();
    FBPInitFontHooks();
    FBPInitTextColor();
    FBPInitWordmark();
    FBPInitGlassChrome();
    K37InstallButtonAppearance();
    FK19InstallPlayback();
    FK19InstallServices();
    FBPInitTabHideHooks();
    FBPInitAudioFocus();
    FBPInitLinkHooks();
    FBPInitConfirmHooks();
    FBPInitActionConfirm();
    K37InitNav();
    K37InitAudioOptions();

}

// Coalesce lazy framework loads. Install UI hooks only on the main thread.
static std::atomic<bool> pending(false);
static void FK3VNOnLoad(const struct mach_header *, intptr_t) {
    if (pending.exchange(true)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        pending.store(false);
        FBPAppHasStarted();
        FK3VNInstallFeatures();
    });
}
__attribute__((constructor)) static void FK3VNStart(void) {
    @autoreleasepool {
        NSBundle *host = NSBundle.mainBundle;
        if (![host.bundlePath.pathExtension isEqualToString:@"app"]) return;
        if (![host.executableURL.lastPathComponent isEqualToString:@"Facebook"] &&
            ![host.bundleIdentifier isEqualToString:@"com.facebook.Facebook"]) return;
        NSString *marker = @"com.kitsudo.fk3vn.loaded";
        const void *key = (const void *)sel_registerName(marker.UTF8String);
        if (objc_getAssociatedObject(host, key)) return;
        objc_setAssociatedObject(host, key, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        (void)FBPPrefs.shared;
        // Match the original HDR startup order before media capability queries.
        // Keep the rest of the UI installers deferred to the main queue.
        FBPInitHDRHooks();
        FBPInitOSNoticeHooks();
        K37InitLatestFeed();
        _dyld_register_func_for_add_image(&FK3VNOnLoad);
        FBPMediaConversionPrewarm();
        FBPVP9BridgePrewarm();
    }
}
