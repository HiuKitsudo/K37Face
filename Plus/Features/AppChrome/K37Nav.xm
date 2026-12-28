// Adapted for K37Face 1.10.1 from shajon-dev/Facebook-Plus 4a4a777db1 (GPL-3.0).
#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPGlassNavBar.h"
#import <objc/runtime.h>
#import <dlfcn.h>
static BOOL FBPFacebookDrawsGlass(void) {
    BOOL (*enabled)(void) =
        (BOOL (*)(void))dlsym(RTLD_DEFAULT, "METAIsLiquidGlassEnabled");
    return enabled && enabled();
}

@protocol FBPGlassTintable <NSObject>
- (UIColor *)tintColor;
- (void)setTintColor:(UIColor *)tintColor;
@end

/// Only the capsules in the floating nav bar: this view class is Facebook's
/// own and is free to be used, tinted as its owner wants, anywhere else.
static BOOL FBPInsideFloatingNavBar(UIView *view) {
    for (UIView *parent = view.superview; parent; parent = parent.superview) {
        if ([NSStringFromClass(parent.class) isEqualToString:@"FBFloatingNavBarView"]) {
            return YES;
        }
        if ([parent isKindOfClass:UIWindow.class]) break;
    }
    return NO;
}

// Facebook paints these capsules #0C1014 at 0.65 alpha, a black slab over a
// dark feed rather than glass; the tab bar below carries no tint at all, which
// is what Apple's material looks like. Setting the colour alone shows nothing:
// UIKit reads the effect when it is assigned, so it is assigned again.
static void FBPClearGlassTint(UIView *glass) {
    Class glassEffect = objc_getClass("UIGlassEffect");
    if (!glassEffect) return;
    for (UIView *sub in glass.subviews) {
        if (![sub isKindOfClass:UIVisualEffectView.class]) continue;
        UIVisualEffectView *effectView = (UIVisualEffectView *)sub;
        id<FBPGlassTintable> effect = (id<FBPGlassTintable>)effectView.effect;
        if (![effect isKindOfClass:glassEffect] || !effect.tintColor) continue;
        effect.tintColor = nil;
        effectView.effect = (UIVisualEffect *)effect;
        FBPTraceFire("chrome.FBLiquidGlassView.tintCleared");
    }
}

%group FBPGlassNavBar

%hook FBLiquidGlassView

// Re-asserted on layout because the capsules are rebuilt as the bar collapses
// and expands. Cleared only when a tint is there, so re-assigning the effect
// cannot lay out forever.
- (void)layoutSubviews {
    %orig;
    if (!FBPEnabled(FBPKeyGlassNavBar)) return;
    UIView *glass = (UIView *)self;
    if (!FBPInsideFloatingNavBar(glass)) return;
    FBPClearGlassTint(glass);
}

%end

%hook _TtC16FBFloatingNavBar22FBFloatingNavBarConfig

- (id)initWithSession:(id)session hostViewController:(id)host {
    FBPTraceFire("chrome.FBFloatingNavBarConfig.initWithSession");
    if (!session || ![session respondsToSelector:@selector(adminMc)] || !FBPEnabled(FBPKeyGlassNavBar) || !FBPFacebookDrawsGlass()) {
        return %orig;
    }
    id standIn = FBPGlassNavBarSession(session);
    id config = %orig(standIn, host);
    BOOL opened = config && FBPGlassNavBarOpen(config, standIn);
    if (opened) FBPTraceFire("glass.nav");
    return config;
}

%end

%end
void K37InitNav(void) {
    if (!objc_getClass("UIGlassEffect")) return;
    Class bar=objc_getClass("_TtC16FBFloatingNavBar22FBFloatingNavBarConfig");
    if (bar && class_getInstanceMethod(bar,@selector(initWithSession:hostViewController:)) &&
        objc_getClass("FBLiquidGlassView")) {
        FBP_ONCE(k37Nav) { %init(FBPGlassNavBar); }
    }
}
