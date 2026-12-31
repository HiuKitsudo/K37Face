#import "LEMSeason.h"
#import "FBPPrefs.h"
#import <objc/message.h>
#import "FBPlus.h"
#import "FK19Policy.h"
#import "FBPHeaders.h"
#import "FK3VNSettingsViewController.h"
#import <objc/runtime.h>

#pragma mark - Settings gesture

@interface FBPSettingsGesture : UILongPressGestureRecognizer
@property(nonatomic,weak) UIView *wordmark;
@property(nonatomic) BOOL wordmarkOnly;
@end
@implementation FBPSettingsGesture
@end

static BOOL K37GestureFromLEM(Class cls) {
    const char *path=class_getImageName(cls);
    if (!path) return NO;
    static const char *markers[]={"LEMMenuHome","LEMThemeController","LEMAnalysisController"};
    for (const char *marker : markers) {
        Class candidate=objc_lookUpClass(marker);
        const char *other=candidate ? class_getImageName(candidate) : NULL;
        if (other && strcmp(path,other)==0) return YES;
    }
    return NO;
}

static BOOL K37RelatedViews(UIView *left,UIView *right) {
    return left && right && left.window && left.window==right.window &&
        (left==right || [left isDescendantOfView:right] || [right isDescendantOfView:left]);
}

static K37PressOrder K37CompetingPress(UIGestureRecognizer *ours,UIGestureRecognizer *other) {
    if (!other.enabled || ![other isKindOfClass:UILongPressGestureRecognizer.class] ||
        [other isKindOfClass:FBPSettingsGesture.class] || !K37RelatedViews(ours.view,other.view))
        return K37PressUnrelated;
    UILongPressGestureRecognizer *press=(UILongPressGestureRecognizer *)other;
    BOOL singleHold=press.numberOfTouchesRequired==1 && press.numberOfTapsRequired==0;
    Class cls=object_getClass(press);
    const char *name=class_getName(cls);
    if (!strcmp(name,"FBPSettingsGesture"))
        return K37MenuPriority(name,K37GestureFromLEM(cls),false,singleHold);

    // Do not change the system's context-menu, drag, edit or accessibility gestures.
    BOOL plain=cls==UILongPressGestureRecognizer.class;
    NSString *type=NSStringFromClass(cls);
    if (!plain && ([type hasPrefix:@"_UI"] || [type hasPrefix:@"UI"] ||
                   [type hasPrefix:@"_FB"] || [type containsString:@"ContextMenu"]))
        return K37PressUnrelated;
    NSString *label=[NSString stringWithFormat:@"%@ %@",type,press.name ?: @""];
    BOOL named=[label localizedCaseInsensitiveContainsString:@"settings"] ||
        [label localizedCaseInsensitiveContainsString:@"preferences"] ||
        [label localizedCaseInsensitiveContainsString:@"tweak"] ||
        [label localizedCaseInsensitiveContainsString:@"menugesture"] ||
        [label localizedCaseInsensitiveContainsString:@"menupress"];
    // A plain recognizer has no owner metadata. Only match a non-cancelling
    // shortcut on the same target or an actual tab in the bar, never a window.
    BOOL onTab=[NSStringFromClass(other.view.class) containsString:@"TabBar"];
    BOOL shortcut=(other.view==ours.view || onTab) && !other.cancelsTouchesInView;
    return K37MenuPriority(name,false,named || shortcut,singleHold);
}

@interface FBPSettingsTarget : NSObject <UIGestureRecognizerDelegate>
@end

@implementation FBPSettingsTarget

+ (instancetype)shared {
    static FBPSettingsTarget *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ shared = [[self alloc] init]; });
    return shared;
}

// Set failure dependencies per touch, so a tweak loading later participates
// without modifying any outside recognizer or relying on add order.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)ours
        shouldRequireFailureOfGestureRecognizer:(UIGestureRecognizer *)other {
    return K37CompetingPress(ours,other)==K37PressPlusFirst;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)ours
        shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    return K37CompetingPress(ours,other)==K37PressMenuFirst;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    FBPSettingsGesture *press=(FBPSettingsGesture *)gesture;
    if (!press.view.window || touch.window!=press.view.window || !touch.view) return NO;
    if (press.wordmarkOnly) {
        UIView *logo=press.wordmark;
        if (!logo || logo.hidden || logo.alpha<.05 || !K37RelatedViews(logo,press.view) ||
            !CGRectContainsPoint(CGRectInset(logo.bounds,-5,-5),[touch locationInView:logo])) return NO;
    }
    // A tab item can lay out before its bar. Let the nearest K37 recognizer
    // own that touch rather than firing both on nested surfaces.
    for (UIView *v=touch.view; v && v!=press.view; v=v.superview) {
        for (UIGestureRecognizer *child in v.gestureRecognizers) {
            if (child.enabled && [child isKindOfClass:FBPSettingsGesture.class] &&
                !((FBPSettingsGesture *)child).wordmarkOnly) return NO;
        }
    }
    return YES;
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateBegan || !recognizer.view.window) return;
    UIViewController *root=recognizer.view.window.rootViewController;
    if (!root || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    UIImpactFeedbackGenerator *feedback = [[UIImpactFeedbackGenerator alloc]
        initWithStyle:UIImpactFeedbackStyleMedium];
    [feedback impactOccurred];
    [FK3VNSettingsViewController presentFromViewController:root];
}

@end

static FBPSettingsGesture *K37AttachedMenu(UIView *view) {
    for (UIGestureRecognizer *rec in view.gestureRecognizers)
        if ([rec isKindOfClass:FBPSettingsGesture.class]) return (FBPSettingsGesture *)rec;
    return nil;
}

static void FBPAttachSettingsGesture(UIView *view, UIView *logo=nil) {
    if (!view || ![view isKindOfClass:UIView.class]) return;
    FBPSettingsGesture *gesture=K37AttachedMenu(view);
    if (!gesture) {
        for (UIView *parent=view.superview; parent; parent=parent.superview) {
            FBPSettingsGesture *above=K37AttachedMenu(parent);
            if (above && above.enabled && !above.wordmarkOnly) return;
        }
        gesture=[[FBPSettingsGesture alloc] initWithTarget:FBPSettingsTarget.shared action:@selector(handleLongPress:)];
        gesture.minimumPressDuration = 0.5;
        gesture.cancelsTouchesInView = NO;
        gesture.delegate=FBPSettingsTarget.shared;
        gesture.name=@"com.kitsudo.K37Face.menu";
        [view addGestureRecognizer:gesture];
    }
    gesture.wordmarkOnly=logo!=nil;
    gesture.wordmark=logo;
}

#pragma mark - Facebook settings button

/// Facebook's own settings button also offers Facebook Plus settings, so the tweak is
/// reachable from where a user would look for settings anyway.
static void FBPInterceptSettingsButton(UIView *root) {
    if (!root) return;
    UIView *button = nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSInteger visited = 0;
    while (queue.count && visited < 400) {
        UIView *candidate = queue.firstObject;
        [queue removeObjectAtIndex:0];
        visited += 1;
        if ([candidate.accessibilityIdentifier isEqualToString:FBPAXNavSettingsButton]) {
            button = candidate;
            break;
        }
        [queue addObjectsFromArray:candidate.subviews];
    }
    if (button) FBPAttachSettingsGesture(button);
}

#pragma mark - Top "facebook" wordmark

/// Breadth-first search under @c root for the first view the block accepts,
/// bounded so a layout pass never walks an unbounded tree.
static UIView *FBPFirstViewWhere(UIView *root, NSInteger limit,
                                 BOOL (^test)(UIView *candidate)) {
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSInteger visited = 0;
    while (queue.count && visited < limit) {
        UIView *candidate = queue.firstObject;
        [queue removeObjectAtIndex:0];
        visited += 1;
        if (test(candidate)) return candidate;
        [queue addObjectsFromArray:candidate.subviews];
    }
    return nil;
}

/// Is this the top "facebook" wordmark? Two tests, because the bar differs by
/// OS: an accessibility identifier containing "wordmark" (the app ships both
/// "facebook-wordmark" and "fb-nav-header-wordmark", neither translated), or
/// else an image view labelled Facebook and shaped like the wordmark. Neither
/// test alone finds it on both the iOS 18 bar and the newer one.
BOOL FBPIsWordmarkView(UIView *candidate) {
    NSString *identifier = candidate.accessibilityIdentifier;
    if (identifier.length &&
        [identifier.lowercaseString containsString:@"wordmark"]) {
        return YES;
    }
    if (![candidate isKindOfClass:UIImageView.class]) return NO;
    if (![candidate.accessibilityLabel isEqualToString:@"Facebook"]) return NO;
    CGSize size = candidate.bounds.size;
    return size.width > size.height && size.height > 0 && size.height <= 60;
}

static __weak UIView *gFBPWordmarkTarget = nil;
static CFAbsoluteTime gFBPWordmarkSearchedAt = 0;

static void FBPAttachWordmarkGesture(UIView *bar) {
    if (!bar) return;
    UIView *attached = gFBPWordmarkTarget;
    if (attached && attached.window && attached.window == bar.window) {
        FBPSettingsGesture *existing=K37AttachedMenu(attached);
        UIView *mark=existing.wordmark;
        if (existing.enabled && mark && !mark.hidden && mark.alpha>.05 &&
            K37RelatedViews(mark,attached)) return;
    }

    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - gFBPWordmarkSearchedAt < 1.0) return;
    gFBPWordmarkSearchedAt = now;

    BOOL (^test)(UIView *) = ^BOOL(UIView *candidate) {
        return FBPIsWordmarkView(candidate);
    };

    UIView *logo = FBPFirstViewWhere(bar, 600, test);
    if (!logo && bar.window) {
        logo = FBPFirstViewWhere(bar.window, 1200, test);
    }
    if (!logo) {
        return;
    }

    // The image view is non-interactive; its wrapper carries touches and is sized
    // to the wordmark. Fall back to the image view itself if it has no superview.
    UIView *target = logo.userInteractionEnabled ? logo : (logo.superview ?: logo);
    target.userInteractionEnabled = YES;
    FBPAttachSettingsGesture(target,logo);
    gFBPWordmarkTarget = target;
}

static void FKFindMenuSurfaces(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow || window.hidden) continue;
            FBPInterceptSettingsButton(window);
            FBPAttachWordmarkGesture(window);
            UIView *tab = FBPFirstViewWhere(window, 700, ^BOOL(UIView *view) {
                NSString *cls = NSStringFromClass(view.class);
                return [cls isEqualToString:@"FBTabBar"] || [cls isEqualToString:@"FBTabBarContainerView"] ||
                    [cls isEqualToString:@"FBFloatingTabBar"] || [cls isEqualToString:@"FBNativeTabBar"];
            });
            if (tab) FBPAttachSettingsGesture(tab);
        }
    }
}



static const NSInteger kFBPTabBarGlassTag = 0x46424C47;
static const void *kFBPSavedBarFill   = &kFBPSavedBarFill;
static const void *kFBPSavedBarBorder = &kFBPSavedBarBorder;

static void FBPApplyTabBarGlass(UIView *bar) {
    UIView *capsule = bar.superview;
    if (!capsule || [capsule isKindOfClass:UIWindow.class] || capsule.bounds.size.height>160) return;
    UIVisualEffectView *glass =
        (UIVisualEffectView *)[capsule viewWithTag:kFBPTabBarGlassTag];

    if (!FBPEnabled(FBPKeyGlassTabBar)) {
        if (!glass) return;
        [glass removeFromSuperview];
        id fill = objc_getAssociatedObject(capsule, kFBPSavedBarFill);
        NSNumber *border = objc_getAssociatedObject(capsule, kFBPSavedBarBorder);
        capsule.backgroundColor = (fill == NSNull.null) ? nil : fill;
        capsule.layer.borderWidth = border.doubleValue;
        objc_setAssociatedObject(capsule, kFBPSavedBarFill, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(capsule, kFBPSavedBarBorder, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }

    // iOS 26 and later only: below it there is no glass to ask for, and an
    // imitation would read worse than the bar Facebook already draws.
    Class glassClass = NSClassFromString(@"UIGlassEffect");
    if (!glassClass) glassClass = UIBlurEffect.class;

    SEL pillOnGlass = NSSelectorFromString(@"setUsesLiquidGlassBackground:");
    if (glassClass != UIBlurEffect.class && [bar respondsToSelector:pillOnGlass]) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(bar, pillOnGlass, YES);
    }

    if (!glass) {
        UIVisualEffect *effect = glassClass == UIBlurEffect.class ? [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial] : [[glassClass alloc] init];
        if (![effect isKindOfClass:UIVisualEffect.class]) return;
        objc_setAssociatedObject(capsule, kFBPSavedBarFill,
                                 capsule.backgroundColor ?: (id)NSNull.null,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(capsule, kFBPSavedBarBorder,
                                 @(capsule.layer.borderWidth),
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        glass = [[UIVisualEffectView alloc] initWithEffect:effect];
        glass.tag = kFBPTabBarGlassTag;
        glass.userInteractionEnabled = NO;
        glass.autoresizingMask =
            UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [capsule insertSubview:glass atIndex:0];
    }
    glass.frame = capsule.bounds;
    capsule.backgroundColor = UIColor.clearColor;
    capsule.layer.borderWidth = 0.0;
}

%group FKMenu0
%hook FBTabBar
- (void)layoutSubviews {
    %orig;
    FBPAttachSettingsGesture((UIView *)self);
    FBPApplyTabBarGlass((UIView *)self);
    K37ThemeTab((UIView *)self);
}
%end
%end

%group FKMenu1
%hook FBTabBarContainerView
- (void)layoutSubviews {
    %orig;
    FBPAttachSettingsGesture((UIView *)self);
    K37ThemeTab((UIView *)self);
}
%end
%end

%group FKMenu2
%hook FBTabBarItemDefaultView
- (void)layoutSubviews {
    %orig;
    FBPAttachSettingsGesture((UIView *)self);
}
%end
%end

%group FKMenu3
%hook FBFloatingTabBar
- (void)layoutSubviews {
    %orig;
    FBPApplyTabBarGlass((UIView *)self);
    FBPAttachSettingsGesture((UIView *)self);
    K37ThemeTab((UIView *)self);
}
%end
%end

%group FKMenu4
%hook FBNativeTabBar
- (void)layoutSubviews {
    %orig;
    FBPAttachSettingsGesture((UIView *)self);
    K37ThemeTab((UIView *)self);
}
%end
%end

%group FKMenu5
%hook FBNavigationBar
- (void)layoutSubviews {
    %orig;
    FBPAttachWordmarkGesture((UIView *)self);
    static CFAbsoluteTime lastCheck;
    if (CFAbsoluteTimeGetCurrent() - lastCheck > 1.0) {
        lastCheck = CFAbsoluteTimeGetCurrent();
        FBPInterceptSettingsButton((UIView *)self);
    }
}
%end
%end

%group FKMenu6
%hook FBMovableNavigationBarView
- (void)layoutSubviews {
    %orig;
    FBPAttachWordmarkGesture((UIView *)self);
    static CFAbsoluteTime lastCheck;
    if (CFAbsoluteTimeGetCurrent() - lastCheck > 1.0) {
        lastCheck = CFAbsoluteTimeGetCurrent();
        FBPInterceptSettingsButton((UIView *)self);
    }
}
%end
%end

static BOOL FKMenuCanLayout(const char *name) {
    Class cls = objc_getClass(name);
    return cls && [cls isSubclassOfClass:UIView.class] && class_getInstanceMethod(cls, @selector(layoutSubviews));
}

void FK3VNInitMenu(void) {
    if (FKMenuCanLayout("FBTabBar")) {
        FBP_ONCE(menu0) { %init(FKMenu0); }
    }
    if (FKMenuCanLayout("FBTabBarContainerView")) {
        FBP_ONCE(menu1) { %init(FKMenu1); }
    }
    if (FKMenuCanLayout("FBTabBarItemDefaultView")) {
        FBP_ONCE(menu2) { %init(FKMenu2); }
    }
    if (FKMenuCanLayout("FBFloatingTabBar")) {
        FBP_ONCE(menu3) { %init(FKMenu3); }
    }
    if (FKMenuCanLayout("FBNativeTabBar")) {
        FBP_ONCE(menu4) { %init(FKMenu4); }
    }
    if (FKMenuCanLayout("FBNavigationBar")) {
        FBP_ONCE(menu5) { %init(FKMenu5); }
    }
    if (FKMenuCanLayout("FBMovableNavigationBarView")) {
        FBP_ONCE(menu6) { %init(FKMenu6); }
    }
    FBP_ONCE(menuNotifications) {
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
                object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            FKFindMenuSurfaces();
        }];
        dispatch_async(dispatch_get_main_queue(), ^{ FKFindMenuSurfaces(); });
    }
}
