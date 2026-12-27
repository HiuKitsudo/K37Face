#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPTrace.h"

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
@interface FBQuickPromotionFBAppUpgradeInterstitialFilter : NSObject
@end
@interface FBQuickPromotionFBAppUpgradeMegaphoneFilter : NSObject
@end

%group FBPAppNotice

%hook FBQuickPromotionFBAppUpgradeInterstitialFilter

- (BOOL)passesFilterWithEligibilityContext:(id)context
                            triggerContext:(id)trigger
                             withDebugInfo:(NSDictionary **)info
                              forPromotion:(id)promotion {
    if (!FBPEnabled(FBPKeyHideAppNotice)) return %orig;
    FBPTraceFire("appNotice.page.hidden");
    if (info) *info = @{};
    return NO;
}

%end

%hook FBQuickPromotionFBAppUpgradeMegaphoneFilter

- (BOOL)passesFilterWithEligibilityContext:(id)context
                            triggerContext:(id)trigger
                             withDebugInfo:(NSDictionary **)info
                              forPromotion:(id)promotion {
    if (!FBPEnabled(FBPKeyHideAppNotice)) return %orig;
    FBPTraceFire("appNotice.strip.hidden");
    if (info) *info = @{};
    return NO;
}

%end

%end // FBPAppNotice
static BOOL FBPOSNoticeHas(const char *name, SEL selector) {
    Class cls = objc_getClass(name);
    return cls && class_getInstanceMethod(cls, selector);
}

void FBPInitOSNoticeHooks(void) {
    SEL passes = @selector(passesFilterWithEligibilityContext:triggerContext:withDebugInfo:forPromotion:);
    if (FBPOSNoticeHas("FBQuickPromotionFBAppUpgradeInterstitialFilter", passes) &&
        FBPOSNoticeHas("FBQuickPromotionFBAppUpgradeMegaphoneFilter", passes)) {
        FBP_ONCE(gApp) { %init(FBPAppNotice); }
    }
}
