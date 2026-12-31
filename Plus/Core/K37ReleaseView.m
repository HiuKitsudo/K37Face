#import "K37ReleaseView.h"
#import "K37HomeView.h"
#import "FK3VNL10n.h"
#import "FK3VNUIUtils.h"
#import "FBPResources.h"

static NSString *const K37GitHubRelease = @"https://github.com/HiuKitsudo/K37Face/releases/latest";
static NSString *const K37TelegramRelease = @"https://t.me/jtisvn";
static NSInteger const K37ToastTag = 0x4B3737;

static UILabel *K37ReleaseLabel(NSString *text, CGFloat size, UIFontWeight weight, CGFloat alpha) {
    UILabel *label=[UILabel new];
    label.numberOfLines=0;
    label.text=text;
    label.textColor=[UIColor colorWithWhite:1 alpha:alpha];
    label.font=[UIFontMetrics.defaultMetrics scaledFontForFont:[UIFont systemFontOfSize:size weight:weight]
                                             maximumPointSize:size*1.75];
    label.adjustsFontForContentSizeCategory=YES;
    [label setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
    return label;
}

static UIImageView *K37Badge(CGFloat side) {
    UIImageView *mark=[[UIImageView alloc] initWithImage:K37WelcomeEmblem()];
    mark.contentMode=UIViewContentModeScaleAspectFit;
    mark.isAccessibilityElement=NO;
    [NSLayoutConstraint activateConstraints:@[
        [mark.widthAnchor constraintEqualToConstant:side],
        [mark.heightAnchor constraintEqualToConstant:side]
    ]];
    return mark;
}

static void K37RemoveStatus(UIView *container) {
    for (UIView *child in container.subviews) {
        if (child.tag==K37ToastTag && [child isKindOfClass:UIStackView.class]) [child removeFromSuperview];
    }
}

void K37Toast(UIViewController *host, NSString *message) {
    if (!host.viewIfLoaded.window || host.navigationController.topViewController!=host ||
        host.isBeingDismissed || host.presentedViewController || !message.length ||
        UIApplication.sharedApplication.applicationState!=UIApplicationStateActive) return;
    UIView *root=host.navigationController.view;
    K37RemoveStatus(root);
    UILabel *text=K37ReleaseLabel(message,14,UIFontWeightSemibold,1);
    text.textAlignment=NSTextAlignmentNatural;
    UIStackView *pill=[[UIStackView alloc] initWithArrangedSubviews:@[K37Badge(23),text]];
    pill.tag=K37ToastTag;
    pill.spacing=12;
    pill.alignment=UIStackViewAlignmentCenter;
    pill.layoutMarginsRelativeArrangement=YES;
    pill.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(11,16,11,16);
    pill.userInteractionEnabled=NO;
    pill.backgroundColor=[UIColor colorWithWhite:.16 alpha:.97];
    pill.layer.cornerRadius=22.5;
    pill.layer.cornerCurve=kCACornerCurveContinuous;
    pill.layer.borderColor=[UIColor colorWithWhite:1 alpha:.22].CGColor;
    pill.layer.borderWidth=.7;
    pill.translatesAutoresizingMaskIntoConstraints=NO;
    [root addSubview:pill];
    UILayoutGuide *safe=root.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [pill.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [pill.widthAnchor constraintLessThanOrEqualToAnchor:safe.widthAnchor constant:-32],
        [pill.widthAnchor constraintLessThanOrEqualToConstant:520],
        [pill.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-64]
    ]];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,message);
    if (!UIAccessibilityIsReduceMotionEnabled()) pill.transform=CGAffineTransformMakeTranslation(0,9);
    pill.alpha=0;
    [UIView animateWithDuration:.18 animations:^{pill.alpha=1; pill.transform=CGAffineTransformIdentity;}];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)((UIAccessibilityIsVoiceOverRunning()?5.:2.6)*NSEC_PER_SEC)),
                   dispatch_get_main_queue(),^{
        if (!pill.superview) return;
        [UIView animateWithDuration:.2 animations:^{pill.alpha=0;}
                         completion:^(BOOL finished){[pill removeFromSuperview];}];
    });
}

@interface K37ReleaseController : UIViewController
@property(nonatomic,copy) NSString *version;
@property(nonatomic,copy) NSString *notes;
@property(nonatomic,strong) CAGradientLayer *sky;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIStackView *content;
@property(nonatomic,strong) UIStackView *dock;
@property(nonatomic,copy) NSArray<NSLayoutConstraint *> *dockConstraints;
@end

@implementation K37ReleaseController
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (UIView *)notesCard {
    UILabel *heading=K37ReleaseLabel(FK3VNL(@"k_update_notes"),13,UIFontWeightMedium,.66);
    heading.accessibilityTraits|=UIAccessibilityTraitHeader;
    // Render release text locally. No HTML, remote media or actions from release metadata.
    NSString *body=[self.notes stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    UILabel *notes=K37ReleaseLabel(body.length ? body : FK3VNL(@"k_update_empty"),15,UIFontWeightRegular,.98);
    UIStackView *card=[[UIStackView alloc] initWithArrangedSubviews:@[heading,notes]];
    card.axis=UILayoutConstraintAxisVertical;
    card.layoutMarginsRelativeArrangement=YES;
    card.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(16,16,18,16);
    card.spacing=10;
    card.backgroundColor=[UIColor colorWithWhite:1 alpha:.085];
    card.layer.cornerRadius=16;
    card.layer.cornerCurve=kCACornerCurveContinuous;
    return card;
}

- (UIButton *)action:(NSString *)text art:(UIImage *)image selector:(SEL)selector {
    UIButton *button=[UIButton buttonWithType:UIButtonTypeCustom];
    button.backgroundColor=[UIColor colorWithWhite:.115 alpha:1];
    button.layer.cornerRadius=15;
    button.layer.cornerCurve=kCACornerCurveContinuous;
    button.accessibilityLabel=text;
    button.isAccessibilityElement=YES;
    button.accessibilityTraits=UIAccessibilityTraitButton;
    [button addTarget:self action:selector forControlEvents:UIControlEventTouchUpInside];
    [button addTarget:self action:@selector(press:) forControlEvents:UIControlEventTouchDown|UIControlEventTouchDragEnter];
    [button addTarget:self action:@selector(lift:) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel|UIControlEventTouchDragExit];
    UIStackView *row=[UIStackView new];
    row.userInteractionEnabled=NO;
    row.alignment=UIStackViewAlignmentCenter;
    row.spacing=9;
    if (image) {
        UIImageView *art=[[UIImageView alloc] initWithImage:image];
        art.contentMode=UIViewContentModeScaleAspectFit;
        art.tintColor=UIColor.whiteColor;
        [art.widthAnchor constraintEqualToConstant:22].active=YES;
        [art.heightAnchor constraintEqualToConstant:22].active=YES;
        [row addArrangedSubview:art];
    }
    UILabel *title=K37ReleaseLabel(text,16,UIFontWeightSemibold,1);
    title.textAlignment=NSTextAlignmentCenter;
    [row addArrangedSubview:title];
    row.translatesAutoresizingMaskIntoConstraints=NO;
    [button addSubview:row];
    NSLayoutConstraint *height=[button.heightAnchor constraintEqualToConstant:52];
    height.priority=UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [row.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],
        [row.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
        [row.widthAnchor constraintLessThanOrEqualToAnchor:button.widthAnchor constant:-26],
        [row.heightAnchor constraintLessThanOrEqualToAnchor:button.heightAnchor constant:-18],
        [button.heightAnchor constraintGreaterThanOrEqualToConstant:52],height
    ]];
    return button;
}
- (void)press:(UIButton *)button { button.alpha=.68; }
- (void)lift:(UIButton *)button { button.alpha=1; }
- (void)github { FK3VNOpenURL(K37GitHubRelease); }
- (void)telegram { FK3VNOpenURL(K37TelegramRelease); }
- (void)later { [self dismissViewControllerAnimated:YES completion:nil]; }
- (BOOL)accessibilityPerformEscape { [self later]; return YES; }

- (UIStackView *)actions {
    UIImage *git=[UIImage fk3vn_fbp_imageNamed:@"github"] ?: [UIImage systemImageNamed:@"arrow.down.circle"];
    UIImage *tg=[UIImage fk3vn_fbp_originalImageNamed:@"telegram"] ?: [UIImage systemImageNamed:@"paperplane.fill"];
    UIStackView *dock=[[UIStackView alloc] initWithArrangedSubviews:@[
        [self action:FK3VNL(@"k_update_github") art:git selector:@selector(github)],
        [self action:FK3VNL(@"k_update_telegram") art:tg selector:@selector(telegram)],
        [self action:FK3VNL(@"k_later") art:nil selector:@selector(later)]
    ]];
    dock.translatesAutoresizingMaskIntoConstraints=NO;
    dock.axis=UILayoutConstraintAxisVertical;
    dock.layoutMarginsRelativeArrangement=YES;
    dock.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(15,0,12,0);
    dock.spacing=12;
    UIView *line=[UIView new];
    line.translatesAutoresizingMaskIntoConstraints=NO;
    line.backgroundColor=[UIColor colorWithWhite:1 alpha:.12];
    [dock addSubview:line];
    [NSLayoutConstraint activateConstraints:@[
        [line.topAnchor constraintEqualToAnchor:dock.topAnchor],
        [line.leadingAnchor constraintEqualToAnchor:dock.leadingAnchor],
        [line.trailingAnchor constraintEqualToAnchor:dock.trailingAnchor],
        [line.heightAnchor constraintEqualToConstant:.5]
    ]];
    return dock;
}

// Keep the actions visible on a phone in portrait. In a short viewport or at
// accessibility text sizes, scroll them with the notes so every action is reachable.
- (void)placeDock {
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    BOOL flow=CGRectGetHeight(safe.layoutFrame)<500 ||
        UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory);
    if (self.dock.superview && (self.dock.superview==self.content)==flow) return;
    [NSLayoutConstraint deactivateConstraints:self.dockConstraints ?: @[]];
    [self.dock removeFromSuperview];
    if (flow) {
        [self.content addArrangedSubview:self.dock];
        self.dockConstraints=@[[self.scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]];
    } else {
        [self.view addSubview:self.dock];
        self.dockConstraints=@[
            [self.dock.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
            [self.dock.widthAnchor constraintEqualToAnchor:self.content.widthAnchor],
            [self.dock.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
            [self.scroll.bottomAnchor constraintEqualToAnchor:self.dock.topAnchor]
        ];
    }
    [NSLayoutConstraint activateConstraints:self.dockConstraints];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    self.view.backgroundColor=UIColor.blackColor;
    self.sky=[CAGradientLayer layer];
    self.sky.colors=@[(id)[UIColor colorWithRed:.076 green:.115 blue:.20 alpha:1].CGColor,
                      (id)[UIColor colorWithRed:.026 green:.039 blue:.071 alpha:1].CGColor,
                      (id)UIColor.blackColor.CGColor];
    self.sky.locations=@[@0,@.5,@.82];
    [self.view.layer insertSublayer:self.sky atIndex:0];
    self.scroll=[UIScrollView new];
    self.scroll.translatesAutoresizingMaskIntoConstraints=NO;
    self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    self.scroll.indicatorStyle=UIScrollViewIndicatorStyleWhite;
    [self.view addSubview:self.scroll];

    UILabel *title=K37ReleaseLabel(FK3VNL(@"n_available"),26,UIFontWeightBold,1);
    title.textAlignment=NSTextAlignmentCenter;
    title.accessibilityTraits|=UIAccessibilityTraitHeader;
    NSString *subtitle=[FK3VNL(@"k_update_version") stringByReplacingOccurrencesOfString:@"%@" withString:self.version];
    UILabel *detail=K37ReleaseLabel(subtitle,14,UIFontWeightRegular,.64);
    detail.textAlignment=NSTextAlignmentCenter;
    UIStackView *icon=[[UIStackView alloc] initWithArrangedSubviews:@[K37Badge(42)]];
    icon.axis=UILayoutConstraintAxisVertical;
    icon.alignment=UIStackViewAlignmentCenter;
    self.content=[[UIStackView alloc] initWithArrangedSubviews:@[icon,title,detail,[self notesCard]]];
    self.content.translatesAutoresizingMaskIntoConstraints=NO;
    self.content.axis=UILayoutConstraintAxisVertical;
    self.content.spacing=16;
    [self.content setCustomSpacing:13 afterView:icon];
    [self.content setCustomSpacing:9 afterView:title];
    [self.scroll addSubview:self.content];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    UILayoutGuide *area=self.scroll.contentLayoutGuide;
    UILayoutGuide *frame=self.scroll.frameLayoutGuide;
    NSLayoutConstraint *width=[self.content.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-46];
    width.priority=UILayoutPriorityRequired-1;
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [area.widthAnchor constraintEqualToAnchor:frame.widthAnchor],
        [self.content.centerXAnchor constraintEqualToAnchor:area.centerXAnchor],
        [self.content.topAnchor constraintEqualToAnchor:area.topAnchor constant:21],
        [self.content.bottomAnchor constraintEqualToAnchor:area.bottomAnchor constant:-16],
        [self.content.widthAnchor constraintLessThanOrEqualToConstant:552],
        [self.content.widthAnchor constraintLessThanOrEqualToAnchor:frame.widthAnchor constant:-32],width
    ]];
    self.dock=[self actions];
    [self placeDock];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.sky.frame=self.view.bounds;
    [CATransaction commit];
    [self placeDock];
}
@end

UIViewController *K37ReleaseView(NSString *version, NSString *notes) {
    K37ReleaseController *screen=[K37ReleaseController new];
    screen.version=version;
    screen.notes=notes ?: @"";
    screen.modalPresentationStyle=UIModalPresentationFullScreen;
    screen.modalTransitionStyle=UIModalTransitionStyleCrossDissolve;
    return screen;
}
