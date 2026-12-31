// Onboarding layout adapted from LEM Facebook and Facebook Plus,
// src/Features/Onboarding/FBPWelcomeController.m, 69b827d66978, GPL-3.0.
// K37Face uses its own artwork, palette, strings and presentation state.
#import <UIKit/UIKit.h>
#import "K37HomeView.h"
#import "FK3VNUIUtils.h"
#import "FK3VNL10n.h"

static NSString *const K37GuidePreference=@"com.kitsudo.k37face.hideWelcomeV2";
static BOOL K37GuideShown;
static __weak UIViewController *K37GuideActive;

@interface K37WelcomeController : UIViewController
@property(nonatomic,strong) CAGradientLayer *gradient;
@property(nonatomic,strong) UISwitch *hideGuide;
@property(nonatomic,strong) UIButton *startButton;
@property(nonatomic,strong) UIStackView *rows;
@property(nonatomic,strong) UIStackView *actions;
@property(nonatomic,strong) UIScrollView *scroll;
@end

@implementation K37WelcomeController
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (UILabel *)text:(NSString *)title size:(CGFloat)size weight:(UIFontWeight)weight secondary:(BOOL)secondary {
    UILabel *label=[UILabel new];
    label.text=title;
    label.numberOfLines=0;
    label.textColor=[UIColor colorWithWhite:1 alpha:secondary ? .71 : 1];
    UIFont *base=[UIFont systemFontOfSize:size weight:weight];
    label.font=[UIFontMetrics.defaultMetrics scaledFontForFont:base maximumPointSize:size*1.6];
    label.adjustsFontForContentSizeCategory=YES;
    [label setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
    return label;
}
- (UIStackView *)header {
    UIImageView *logo=[[UIImageView alloc] initWithImage:K37WelcomeEmblem()];
    logo.contentMode=UIViewContentModeScaleAspectFit;
    [logo.widthAnchor constraintEqualToConstant:50].active=YES;
    [logo.heightAnchor constraintEqualToConstant:50].active=YES;
    UILabel *name=[self text:@"K37Face" size:31 weight:UIFontWeightBold secondary:NO];
    name.numberOfLines=1;
    name.minimumScaleFactor=.68;
    name.adjustsFontSizeToFitWidth=YES;
    name.accessibilityTraits=UIAccessibilityTraitHeader;
    UIStackView *brand=[[UIStackView alloc] initWithArrangedSubviews:@[logo,name]];
    brand.alignment=UIStackViewAlignmentCenter;
    brand.spacing=12;
    UILabel *version=[self text:[NSString stringWithFormat:@"v%@",K37DeviceValues()[@"k_version"] ?: @""]
        size:13 weight:UIFontWeightMedium secondary:YES];
    UIStackView *header=[[UIStackView alloc] initWithArrangedSubviews:@[brand,version]];
    header.axis=UILayoutConstraintAxisVertical;
    header.alignment=UIStackViewAlignmentCenter;
    header.spacing=8;
    return header;
}
- (UIStackView *)feature:(NSString *)key symbol:(NSString *)symbol descriptionKey:(NSString *)desc {
    UILabel *title=[self text:FK3VNL(key) size:18 weight:UIFontWeightSemibold secondary:NO];
    UILabel *subtitle=[self text:desc ? FK3VNL(desc) : FK3VNLDesc(key) size:15 weight:UIFontWeightRegular secondary:YES];
    UIStackView *copy=[[UIStackView alloc] initWithArrangedSubviews:@[title,subtitle]];
    copy.axis=UILayoutConstraintAxisVertical;
    copy.spacing=4;
    UIImageSymbolConfiguration *config=[UIImageSymbolConfiguration configurationWithPointSize:28 weight:UIImageSymbolWeightMedium];
    UIImage *icon=[UIImage systemImageNamed:symbol withConfiguration:config] ?: [UIImage systemImageNamed:@"sparkles"];
    UIImageView *glyph=[[UIImageView alloc]initWithImage:icon];
    glyph.tintColor=K37Accent(YES);
    glyph.contentMode=UIViewContentModeCenter;
    [glyph.widthAnchor constraintEqualToConstant:44].active=YES;
    [glyph.heightAnchor constraintEqualToConstant:44].active=YES;
    UIStackView *row=[[UIStackView alloc] initWithArrangedSubviews:@[glyph,copy]];
    row.alignment=UIStackViewAlignmentTop;
    row.spacing=12;
    row.isAccessibilityElement=YES;
    row.accessibilityLabel=[NSString stringWithFormat:@"%@. %@",title.text,subtitle.text];
    return row;
}
- (void)styleCard:(UIView *)card {
    card.backgroundColor=[UIColor colorWithWhite:1 alpha:.083];
    card.layer.cornerRadius=16;
    card.layer.cornerCurve=kCACornerCurveContinuous;
    [card.heightAnchor constraintGreaterThanOrEqualToConstant:52].active=YES;
}
- (UIStackView *)bottomPanel {
    UILabel *label=[self text:FK3VNL(@"k_guide_hide") size:15 weight:UIFontWeightMedium secondary:NO];
    self.hideGuide=[UISwitch new];
    self.hideGuide.onTintColor=K37Accent(YES);
    self.hideGuide.accessibilityLabel=label.text;
    label.isAccessibilityElement=NO;
    [self.hideGuide setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    NSNumber *pref=[NSUserDefaults.standardUserDefaults objectForKey:K37GuidePreference];
    self.hideGuide.on=pref ? pref.boolValue : YES;
    UIStackView *toggle=[[UIStackView alloc] initWithArrangedSubviews:@[label,self.hideGuide]];
    toggle.spacing=14;
    toggle.alignment=UIStackViewAlignmentCenter;
    toggle.layoutMarginsRelativeArrangement=YES;
    toggle.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(10,16,10,14);
    [self styleCard:toggle];

    UIButton *telegram=[UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *join=UIButtonConfiguration.plainButtonConfiguration;
    join.title=FK3VNL(@"k_telegram");
    join.image=[UIImage systemImageNamed:@"paperplane.fill"];
    join.imagePadding=9;
    join.baseForegroundColor=UIColor.whiteColor;
    telegram.configuration=join;
    [self styleCard:telegram];
    [telegram addTarget:self action:@selector(openGroup) forControlEvents:UIControlEventTouchUpInside];

    self.startButton=[UIButton buttonWithType:UIButtonTypeSystem];
    [self.startButton setTitle:FK3VNL(@"k_guide_start") forState:UIControlStateNormal];
    [self.startButton setTitleColor:[UIColor colorWithWhite:.055 alpha:1] forState:UIControlStateNormal];
    self.startButton.backgroundColor=K37Accent(YES);
    self.startButton.titleLabel.font=[UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    self.startButton.layer.cornerRadius=27;
    self.startButton.layer.cornerCurve=kCACornerCurveContinuous;
    [self.startButton.heightAnchor constraintEqualToConstant:54].active=YES;
    [self.startButton addTarget:self action:@selector(finish) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *panel=[[UIStackView alloc] initWithArrangedSubviews:@[toggle,telegram,self.startButton]];
    panel.axis=UILayoutConstraintAxisVertical;
    panel.spacing=11;
    [panel setCustomSpacing:16 afterView:telegram];
    return panel;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    self.view.backgroundColor=UIColor.blackColor;
    self.view.accessibilityViewIsModal=YES;
    self.gradient=[CAGradientLayer layer];
    self.gradient.colors=@[(id)K37BarTone().CGColor,(id)[UIColor colorWithRed:.036 green:.054 blue:.098 alpha:1].CGColor,
                           (id)UIColor.blackColor.CGColor];
    self.gradient.locations=@[@0,@.56,@1];
    [self.view.layer insertSublayer:self.gradient atIndex:0];

    UIScrollView *scroll=[UIScrollView new];
    self.scroll=scroll;
    scroll.showsVerticalScrollIndicator=NO;
    scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    scroll.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:scroll];

    UIStackView *rows=[UIStackView new];
    self.rows=rows;
    rows.axis=UILayoutConstraintAxisVertical;
    rows.spacing=22;
    rows.translatesAutoresizingMaskIntoConstraints=NO;
    [scroll addSubview:rows];
    UIView *header=[self header];
    [rows addArrangedSubview:header];
    [rows setCustomSpacing:32 afterView:header];
    [rows addArrangedSubview:[self feature:@"k_guide_menu" symbol:@"hand.tap" descriptionKey:@"k_guide_open"]];
    [rows addArrangedSubview:[self feature:@"anonymous_stories" symbol:@"eye.slash" descriptionKey:nil]];
    [rows addArrangedSubview:[self feature:@"section_download" symbol:@"arrow.down.circle" descriptionKey:nil]];
    [rows addArrangedSubview:[self feature:@"k_gallery" symbol:@"paintpalette" descriptionKey:nil]];
    UIStackView *panel=[self bottomPanel];
    self.actions=panel;
    panel.translatesAutoresizingMaskIntoConstraints=NO;
    [scroll addSubview:panel];

    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    UILayoutGuide *content=scroll.contentLayoutGuide;
    UILayoutGuide *frame=scroll.frameLayoutGuide;
    NSLayoutConstraint *ideal=[rows.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-48];
    ideal.priority=UILayoutPriorityDefaultHigh;
    NSLayoutConstraint *fill=[content.heightAnchor constraintEqualToAnchor:frame.heightAnchor];
    fill.priority=UILayoutPriorityDefaultLow;
    NSLayoutConstraint *bottom=[panel.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-14];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [content.widthAnchor constraintEqualToAnchor:frame.widthAnchor],
        [rows.topAnchor constraintEqualToAnchor:content.topAnchor constant:28],
        [rows.centerXAnchor constraintEqualToAnchor:content.centerXAnchor],
        [rows.widthAnchor constraintLessThanOrEqualToAnchor:frame.widthAnchor constant:-36],
        [rows.widthAnchor constraintLessThanOrEqualToConstant:480],ideal,
        [panel.topAnchor constraintGreaterThanOrEqualToAnchor:rows.bottomAnchor constant:28],
        [panel.widthAnchor constraintEqualToAnchor:rows.widthAnchor],
        [panel.centerXAnchor constraintEqualToAnchor:rows.centerXAnchor],
        bottom,fill
    ]];
    // Retain natural spacing when large text, rotation or a smaller phone needs scrolling.
    NSLayoutConstraint *gap=[panel.topAnchor constraintEqualToAnchor:rows.bottomAnchor constant:34];
    gap.priority=UILayoutPriorityDefaultLow-1;
    gap.active=YES;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.gradient.frame=self.view.bounds;
    [CATransaction commit];
}
- (void)openGroup { FK3VNOpenURL(@"https://t.me/jtisvietnamrepo"); }
- (void)finish {
    [NSUserDefaults.standardUserDefaults setBool:self.hideGuide.on forKey:K37GuidePreference];
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (BOOL)accessibilityPerformEscape { [self finish]; return YES; }
@end

void K37WelcomeFrom(UIViewController *host,BOOL manual) {
    if (!NSThread.isMainThread || !host.viewIfLoaded.window || host.presentedViewController ||
        host.isBeingDismissed || host.isBeingPresented || K37GuideActive ||
        UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    if (!manual && (K37GuideShown || [NSUserDefaults.standardUserDefaults boolForKey:K37GuidePreference])) return;
    K37WelcomeController *guide=[K37WelcomeController new];
    guide.modalPresentationStyle=UIModalPresentationOverFullScreen;
    guide.modalTransitionStyle=UIModalTransitionStyleCrossDissolve;
    K37GuideActive=guide;
    [host presentViewController:guide animated:YES completion:^{ K37GuideShown=YES; }];
}
