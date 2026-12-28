#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "FBPPrefs.h"
#import "K37HomeView.h"

// Decorative only. Leave Facebook's own title, icon, reaction state and hit area untouched.
@interface K37ButtonWash : UIView
@property(nonatomic,strong) UIColor *accent;
@end

@implementation K37ButtonWash
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    self.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    self.userInteractionEnabled=NO;
    self.isAccessibilityElement=NO;
    self.accessibilityElementsHidden=YES;
    self.layer.cornerCurve=kCACornerCurveContinuous;
    self.layer.borderWidth=.75;
    return self;
}
- (void)paint {
    BOOL dark=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    self.backgroundColor=[self.accent colorWithAlphaComponent:dark ? .15 : .09];
    self.layer.borderColor=[self.accent colorWithAlphaComponent:dark ? .34 : .22].CGColor;
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if ([self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previous]) {
        self.accent=K37Accent(self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark);
        [self paint];
    }
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size=self.bounds.size;
    self.hidden=size.width<28 || size.height<18 || size.height>78;
    self.layer.cornerRadius=MIN(16,size.height*.48);
}
@end

static char washKey;
static NSHashTable<UIView *> *targets;
static BOOL enabled, queued;
static BOOL K37SupportedButton(NSString *name) {
    if (![name isKindOfClass:NSString.class]) return NO;
    return [name isEqualToString:@"feed-inline-composer-button"] ||
        ([name hasPrefix:@"cell-ufi-"] && [name hasSuffix:@"-button"]);
}
static void K37RemoveWash(UIView *target) {
    K37ButtonWash *wash=objc_getAssociatedObject(target,&washKey);
    if (!wash) return;
    [wash removeFromSuperview];
    objc_setAssociatedObject(target,&washKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void K37PaintButtons(void) {
    if (queued) return;
    queued=YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        queued=NO;
        UIColor *light=K37Accent(NO), *dark=K37Accent(YES);
        for (UIView *view in targets.allObjects) {
            if (!enabled || !K37SupportedButton(view.accessibilityIdentifier)) {
                K37RemoveWash(view);
                [targets removeObject:view];
                continue;
            }
            // Some releases tag both the hit target and its content.
            BOOL nested=NO;
            for (UIView *p=view.superview;p;p=p.superview) {
                if ([targets containsObject:p]) { nested=YES; break; }
            }
            if (nested) { K37RemoveWash(view); continue; }
            K37ButtonWash *wash=objc_getAssociatedObject(view,&washKey);
            if (!wash) {
                wash=[[K37ButtonWash alloc] initWithFrame:view.bounds];
                objc_setAssociatedObject(view,&washKey,wash,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            if (wash.superview!=view) [view insertSubview:wash atIndex:0];
            wash.frame=view.bounds;
            wash.accent=view.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark ? dark : light;
            [wash paint];
            [wash setNeedsLayout];
        }
    });
}
%group K37ButtonAppearance
%hook UIView
- (void)setAccessibilityIdentifier:(NSString *)identifier {
    %orig;
    if (!enabled || !NSThread.isMainThread) return;
    if (K37SupportedButton(identifier)) {
        [targets addObject:self];
        K37PaintButtons();
    } else if ([targets containsObject:self]) {
        [targets removeObject:self];
        K37RemoveWash(self);
        K37PaintButtons();
    }
}
%end
%end

// Discover already visible controls once on enable, never during scroll or layout.
static void K37CollectVisible(UIView *view, NSUInteger depth) {
    if (depth>60 || view.hidden || !view.window || [view isKindOfClass:K37ButtonWash.class]) return;
    if (K37SupportedButton(view.accessibilityIdentifier)) [targets addObject:view];
    for (UIView *child in view.subviews) K37CollectVisible(child,depth+1);
}
static void K37RefreshButtons(void) {
    BOOL next=FBPEnabled(FBPKeyLemSeasonButtons);
    BOOL first=next && !enabled;
    if (!enabled && !next) return;
    enabled=next;
    if (first) {
        static dispatch_once_t install;
        dispatch_once(&install, ^{
            targets=[NSHashTable weakObjectsHashTable];
            %init(K37ButtonAppearance);
        });
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow *window in ((UIWindowScene *)scene).windows)
                if (window.windowLevel==UIWindowLevelNormal) K37CollectVisible(window,0);
        }
    }
    K37PaintButtons();
}
void K37InstallButtonAppearance(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        [NSNotificationCenter.defaultCenter addObserverForName:FBPSettingsDidChangeNotification object:nil
            queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){ K37RefreshButtons(); }];
        K37RefreshButtons();
    });
}
