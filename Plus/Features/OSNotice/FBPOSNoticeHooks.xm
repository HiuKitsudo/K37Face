#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPTrace.h"

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <UIKit/UIKit.h>
#import <stdatomic.h>

static atomic_uint k37PageHits, k37StripHits, k37DialogHits;
static BOOL k37PageInstalled, k37StripInstalled;

extern "C" NSDictionary *K37ReminderSummary(void) {
    return @{@"pageFilter":@(k37PageInstalled), @"bannerFilter":@(k37StripInstalled),
             @"pageMatches":@(atomic_load(&k37PageHits)), @"bannerMatches":@(atomic_load(&k37StripHits)),
             @"dialogMatches":@(atomic_load(&k37DialogHits))};
}

static BOOL K37FilterAvailable(const char *name, SEL selector) {
    Method method=class_getInstanceMethod(objc_getClass(name),selector);
    if (!method || method_getNumberOfArguments(method)!=6) return NO;
    char type[24]={};
    method_getReturnType(method,type,sizeof(type));
    if (*type!='B' && *type!='c') return NO;
    for (unsigned index=2;index<6;index++) {
        method_getArgumentType(method,index,type,sizeof(type));
        const char *p=type;
        while (*p && strchr("rnNoORV",*p)) ++p;
        if (index==4 ? (*p!='^' || (p[1]!='@' && p[1]!='v')) : *p!='@') return NO;
    }
    return YES;
}

@interface FBQuickPromotionFBOSUpgradeInterstitialFilter : NSObject @end
%group K37OSPage
%hook FBQuickPromotionFBOSUpgradeInterstitialFilter
- (BOOL)passesFilterWithEligibilityContext:(id)context
                            triggerContext:(id)trigger
                             withDebugInfo:(NSDictionary **)info
                              forPromotion:(id)promotion {
    if (!FBPEnabled(FBPKeyHideOSNotice)) return %orig;
    if (info) *info=@{};
    atomic_fetch_add(&k37PageHits,1);
    FBPTraceFire("osNotice.page.hidden");
    return NO;
}
%end
%end

@interface FBQuickPromotionFBOSUpgradeMegaphoneFilter : NSObject @end
%group K37OSStrip
%hook FBQuickPromotionFBOSUpgradeMegaphoneFilter
- (BOOL)passesFilterWithEligibilityContext:(id)context
                            triggerContext:(id)trigger
                             withDebugInfo:(NSDictionary **)info
                              forPromotion:(id)promotion {
    if (!FBPEnabled(FBPKeyHideOSNotice)) return %orig;
    if (info) *info=@{};
    atomic_fetch_add(&k37StripHits,1);
    FBPTraceFire("osNotice.strip.hidden");
    return NO;
}
%end
%end

@interface FBQuickPromotionFBAppUpgradeInterstitialFilter : NSObject @end
%group K37AppPage
%hook FBQuickPromotionFBAppUpgradeInterstitialFilter
- (BOOL)passesFilterWithEligibilityContext:(id)context
                            triggerContext:(id)trigger
                             withDebugInfo:(NSDictionary **)info
                              forPromotion:(id)promotion {
    if (!FBPEnabled(FBPKeyHideAppNotice)) return %orig;
    if (info) *info=@{};
    FBPTraceFire("appNotice.page.hidden");
    return NO;
}
%end
%end

@interface FBQuickPromotionFBAppUpgradeMegaphoneFilter : NSObject @end
%group K37AppStrip
%hook FBQuickPromotionFBAppUpgradeMegaphoneFilter
- (BOOL)passesFilterWithEligibilityContext:(id)context
                            triggerContext:(id)trigger
                             withDebugInfo:(NSDictionary **)info
                              forPromotion:(id)promotion {
    if (!FBPEnabled(FBPKeyHideAppNotice)) return %orig;
    if (info) *info=@{};
    FBPTraceFire("appNotice.strip.hidden");
    return NO;
}
%end
%end

// Some releases deliver the optional iPhone update card as a Bloks sheet.
// Do not scan news feed posts, message composers, account dialogs or system UI.
static BOOL K37IsUpgradeContainer(UIViewController *vc) {
    static NSSet *allowed;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        allowed=[NSSet setWithArray:@[@"FBQuickPromotionInterstitialViewController",
            @"FBQuickPromotionMessagesInterstitialNuxViewController",@"FBBloksContentDialogViewController",
            @"FBNativeTemplateDialogViewController",@"FBNativeTemplateShellViewController",
            @"BKBloksFullScreenContainerViewController",@"BKScreenViewController",
            @"CDSBloksScreenQueryViewController",@"FBBloksScreenQueryViewController",@"MDSNUXViewController"]];
    });
    return [allowed containsObject:NSStringFromClass(vc.class)];
}

static void K37ReminderText(UIView *view, NSMutableString *text, unsigned *budget, unsigned depth) {
    if (!*budget || depth>14 || view.hidden || view.alpha<=.01 || text.length>=3000) return;
    --*budget;
    if ([view isKindOfClass:UITextField.class] || [view isKindOfClass:UITextView.class]) return;
    NSString *label=nil;
    if ([view isKindOfClass:UILabel.class]) label=((UILabel *)view).text;
    else if ([view isKindOfClass:UIButton.class]) label=((UIButton *)view).currentTitle;
    else if (view.isAccessibilityElement ||
             [@[@"FBRichTextKitView",@"FBRichTextView",@"FoATextKitView"] containsObject:NSStringFromClass(view.class)])
        label=view.accessibilityLabel;
    if (label.length && label.length<=1200) [text appendFormat:@" %@",label];
    for (UIView *child in view.subviews) {
        if (!*budget) break;
        K37ReminderText(child,text,budget,depth+1);
    }
}
static BOOL K37OptionalUpgrade(UIViewController *vc) {
    NSMutableString *text=[NSMutableString string];
    unsigned budget=180;
    K37ReminderText(vc.viewIfLoaded,text,&budget,0);
    NSString *raw=[[text lowercaseString] stringByFoldingWithOptions:NSDiacriticInsensitiveSearch
                                                           locale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
    NSArray *words=[raw componentsSeparatedByCharactersInSet:NSCharacterSet.alphanumericCharacterSet.invertedSet];
    NSString *t=[[words filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"length > 0"]] componentsJoinedByString:@" "];
    for (NSString *stop in @[@"password",@"verification code",@"login code",@"sign in",@"sign out",@"two factor",
                              @"mat khau",@"ma xac minh",@"dang nhap",@"danh tinh",@"unlock account",@"checkpoint",
                              @"update facebook",@"cap nhat facebook"]) if ([t containsString:stop]) return NO;
    BOOL english=[t containsString:@"update your iphone"] &&
        ([t containsString:@"software update"] || [t containsString:@"iphone software"] ||
         [t containsString:@"security alert update your iphone"] || [t containsString:@"security warning update your iphone"]);
    BOOL vietnamese=[t containsString:@"cap nhat iphone cua ban"] &&
        ([t containsString:@"cap nhat phan mem"] || [t containsString:@"phan mem iphone"] ||
         [t containsString:@"canh bao bao mat cap nhat iphone"] || [t containsString:@"canh bao bao mat hay cap nhat iphone"]);
    return english || vietnamese;
}
static char k37ReminderTicket;
static void K37TryOptionalReminder(UIViewController *vc, NSObject *ticket) {
    if (!vc || objc_getAssociatedObject(vc,&k37ReminderTicket)!=ticket ||
        !FBPEnabled(FBPKeyHideOSNotice) || !vc.viewIfLoaded.window || vc.presentedViewController ||
        vc.isBeingDismissed || vc.isBeingPresented || vc.isModalInPresentation || !K37IsUpgradeContainer(vc)) return;
    UIViewController *sheet=vc;
    UINavigationController *nav=vc.navigationController;
    if (nav) {
        if (nav.topViewController!=vc || nav.viewControllers.count!=1) return;
        sheet=nav;
    }
    UIViewController *presenter=sheet.presentingViewController;
    if (!presenter || presenter.presentedViewController!=sheet || sheet.presentedViewController ||
        sheet.isModalInPresentation || sheet.isBeingDismissed || sheet.isBeingPresented ||
        sheet.viewIfLoaded.window!=vc.viewIfLoaded.window || !K37OptionalUpgrade(vc)) return;
    objc_setAssociatedObject(vc,&k37ReminderTicket,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    atomic_fetch_add(&k37DialogHits,1);
    FBPTraceFire("osNotice.dialog.hidden");
    [sheet dismissViewControllerAnimated:NO completion:nil];
}

extern "C" void K37InspectOptionalReminder(UIViewController *vc) {
    if (!K37IsUpgradeContainer(vc) || !FBPEnabled(FBPKeyHideOSNotice)) return;
    NSObject *ticket=[NSObject new];
    objc_setAssociatedObject(vc,&k37ReminderTicket,ticket,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIViewController *weak=vc;
    for (NSNumber *delay in @[@0.0,@0.32,@1.05]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),
                       dispatch_get_main_queue(),^{ K37TryOptionalReminder(weak,ticket); });
    }
}

void FBPInitOSNoticeHooks(void) {
    SEL passes=NSSelectorFromString(@"passesFilterWithEligibilityContext:triggerContext:withDebugInfo:forPromotion:");
    if (K37FilterAvailable("FBQuickPromotionFBOSUpgradeInterstitialFilter",passes)) {
        FBP_ONCE(onceK37OSPage) {
            %init(K37OSPage);
            k37PageInstalled=YES;
        }
    }
    if (K37FilterAvailable("FBQuickPromotionFBOSUpgradeMegaphoneFilter",passes)) {
        FBP_ONCE(onceK37OSStrip) {
            %init(K37OSStrip);
            k37StripInstalled=YES;
        }
    }
    if (K37FilterAvailable("FBQuickPromotionFBAppUpgradeInterstitialFilter",passes)) {
        FBP_ONCE(onceK37AppPage) {
            %init(K37AppPage);
        }
    }
    if (K37FilterAvailable("FBQuickPromotionFBAppUpgradeMegaphoneFilter",passes)) {
        FBP_ONCE(onceK37AppStrip) {
            %init(K37AppStrip);
        }
    }
}
