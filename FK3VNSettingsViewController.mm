#import "K37WallpaperController.h"
#import "K37Gallery.h"
#import "LEMOwnProfile.h"
#import <CoreText/CoreText.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
extern "C" void FBPReloadFonts(void);
extern "C" NSString *FBPUserFontsDirectoryPath(void);
static void K37ResetUILanguage(void) {
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    NSString *last=[d stringForKey:@"K37SelectedUILanguage"];
    if (!last.length) return;
    if ([[d arrayForKey:@"AppleLanguages"].firstObject isEqual:last]) {
        NSArray *prior=[d arrayForKey:@"K37SavedUILanguages"];
        if (prior.count) [d setObject:prior forKey:@"AppleLanguages"];
        else [d removeObjectForKey:@"AppleLanguages"];
    }
    [d removeObjectForKey:@"K37SavedUILanguages"];
    [d removeObjectForKey:@"K37SelectedUILanguage"];
}
#import "K37NotificationStatus.h"
extern "C" void K37ForgetIcon(void);
#import "K37HomeView.h"
#import "FK3VNUpdates.h"
#import "FK19Services.h"
#import "LEMDecor.h"
#import <limits.h>

#import "FK3VNAboutViewController.h"
#import "FBPPrefs.h"
#import "FBPAppIconController.h"
#import "FBPDownloadManagerController.h"
#import "FBPCacheCleaner.h"
#import "LEMWordsController.h"
#import "FK3VNSettingsViewController.h"
#import "FK3VNPrefs.h"
#import "FK3VNL10n.h"
#import "FK3VNUIUtils.h"

extern "C" NSArray<NSString *> *FBPRegisteredFontFamilies(void);

// Keep the menu preference separate from the host application's language.
static void K37SetAppLanguage(NSString *code) {
    NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    if (!code.length) { K37ResetUILanguage(); return; }
    if (![d objectForKey:@"K37SelectedUILanguage"]) {
        NSArray *prior=[d persistentDomainForName:NSBundle.mainBundle.bundleIdentifier][@"AppleLanguages"];
        [d setObject:prior ?: @[] forKey:@"K37SavedUILanguages"];
    }
    NSMutableOrderedSet *order=[NSMutableOrderedSet orderedSetWithObject:code];
    [order addObjectsFromArray:[d arrayForKey:@"K37SavedUILanguages"] ?: @[]];
    [order addObject:@"en"];
    [d setObject:order.array forKey:@"AppleLanguages"];
    [d setObject:code forKey:@"K37SelectedUILanguage"];
}

static UIFont *K37Font(CGFloat size, UIFontWeight weight) {
    return [[UIFontMetrics defaultMetrics] scaledFontForFont:[UIFont systemFontOfSize:size weight:weight]];
}

// Keep the current choice beside the labels. Let long translations wrap on smaller screens.
@interface K37ValueCell : UITableViewCell
@property(nonatomic,strong) UIImageView *tile;
@property(nonatomic,strong) UILabel *nameLabel, *hintLabel, *choice;
@property(nonatomic,strong) UIStackView *details;
@property(nonatomic,strong) NSLayoutConstraint *choiceLimit;
@end
@implementation K37ValueCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse {
    if (!(self=[super initWithStyle:style reuseIdentifier:reuse])) return nil;
    _tile=[UIImageView new];
    _tile.contentMode=UIViewContentModeScaleAspectFit;
    _nameLabel=[UILabel new]; _hintLabel=[UILabel new]; _choice=[UILabel new];
    for (UILabel *label in @[_nameLabel,_hintLabel,_choice]) {
        label.numberOfLines=0;
        label.adjustsFontForContentSizeCategory=YES;
        label.font=K37Font(label==_hintLabel ? 12 : label==_choice ? 14 : 15,UIFontWeightRegular);
        label.textColor=label==_nameLabel ? UIColor.labelColor : UIColor.secondaryLabelColor;
    }
    UIStackView *text=[[UIStackView alloc] initWithArrangedSubviews:@[_nameLabel,_hintLabel]];
    text.axis=UILayoutConstraintAxisVertical;
    text.spacing=3;
    _details=[[UIStackView alloc] initWithArrangedSubviews:@[text,_choice]];
    _details.alignment=UIStackViewAlignmentCenter;
    [_choice setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
    [_choice setContentCompressionResistancePriority:UILayoutPriorityDefaultHigh+1 forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *line=[[UIStackView alloc] initWithArrangedSubviews:@[_tile,_details]];
    line.alignment=UIStackViewAlignmentCenter;
    line.spacing=11;
    line.translatesAutoresizingMaskIntoConstraints=NO;
    [self.contentView addSubview:line];
    _choiceLimit=[_choice.widthAnchor constraintLessThanOrEqualToAnchor:_details.widthAnchor multiplier:.44];
    [NSLayoutConstraint activateConstraints:@[
        [_tile.widthAnchor constraintEqualToConstant:27], [_tile.heightAnchor constraintEqualToConstant:27],
        [line.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:13],
        [line.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-13],
        [line.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:9],
        [line.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-9]
    ]];
    self.separatorInset=UIEdgeInsetsMake(0,51,0,0);
    self.isAccessibilityElement=YES;
    self.accessibilityTraits=UIAccessibilityTraitButton;
    return self;
}
- (void)configureKey:(NSString *)key value:(NSString *)value hint:(NSString *)hint width:(CGFloat)width {
    NSString *title=[self.reuseIdentifier isEqualToString:@"credit"] ? @"" : FK3VNL(key);
    self.tile.image=FK3VNMenuIcon(key);
    self.nameLabel.text=title;
    self.hintLabel.text=hint;
    self.hintLabel.hidden=!hint.length;
    self.choice.text=value;
    self.choiceLimit.active=NO;
    self.choice.hidden=!value.length;
    CGFloat room=MAX(100,width-64);
    BOOL stack=UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory) ||
        [value sizeWithAttributes:@{NSFontAttributeName:self.choice.font}].width>room*.64;
    self.choiceLimit.active=value.length && !stack;
    self.details.axis=stack ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
    self.details.alignment=stack ? UIStackViewAlignmentFill : UIStackViewAlignmentCenter;
    self.details.spacing=stack ? 3 : 9;
    self.choice.textAlignment=stack ? NSTextAlignmentNatural :
        (self.effectiveUserInterfaceLayoutDirection==UIUserInterfaceLayoutDirectionRightToLeft ? NSTextAlignmentLeft : NSTextAlignmentRight);
    self.accessibilityLabel=title;
    self.accessibilityValue=value;
    self.accessibilityHint=hint;
    self.accessibilityIdentifier=[@"fk3vn." stringByAppendingString:key];
}
@end

UITableViewCell *K37CreditCell(UITableView *table, NSString *key, NSString *title, NSString *hint) {
    K37ValueCell *cell=[table dequeueReusableCellWithIdentifier:@"credit"] ?:
        [[K37ValueCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"credit"];
    [cell configureKey:key value:nil hint:hint width:CGRectGetWidth(table.bounds)];
    cell.nameLabel.text=title;
    cell.accessibilityLabel=title;
    if (!cell.accessoryView) {
        UIImageView *arrow=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.right"]];
        arrow.tintColor=UIColor.tertiaryLabelColor;
        cell.accessoryView=arrow;
    }
    return cell;
}

@interface K37LanguageController : UITableViewController
@property(nonatomic,strong) UISegmentedControl *scope;
@property(nonatomic,copy) NSArray<NSString *> *menuCodes, *appCodes;
@property(nonatomic,copy) void (^menuChanged)(NSString *code);
@end

@implementation K37LanguageController
static NSString *K37LanguageLabel(NSString *code) {
    if (!code.length) return FK3VNL(@"fk_system");
    NSLocale *locale=[NSLocale localeWithLocaleIdentifier:code];
    NSString *name=[locale localizedStringForLocaleIdentifier:code];
    return name.length ? name : FK3VNLanguageDisplayName(code);
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.scope=[[UISegmentedControl alloc] initWithItems:@[@"K37Face",@"Facebook"]];
    self.scope.selectedSegmentIndex=0;
    [self.scope addTarget:self action:@selector(changeScope) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView=self.scope;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(closePicker)];
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight=48;
    self.menuCodes=[@[@""] arrayByAddingObjectsFromArray:FK3VNAvailableLanguageCodes()];
    // Include downloaded/local app variants, even if missing from this build's initial list.
    NSMutableOrderedSet<NSString *> *languages=[NSMutableOrderedSet orderedSetWithArray:
        @[@"ar",@"bn",@"de",@"en",@"es",@"fr",@"hi",@"id",@"it",@"ja",@"ko",@"pl",@"pt-BR",
          @"ru",@"th",@"tr",@"vi",@"zh-Hans",@"zh-Hant"]];
    [languages addObjectsFromArray:FK3VNAvailableLanguageCodes()];
    [languages addObjectsFromArray:NSBundle.mainBundle.localizations ?: @[]];
    NSString *saved=[NSUserDefaults.standardUserDefaults stringForKey:@"K37SelectedUILanguage"];
    if (saved.length) [languages addObject:saved];
    [languages removeObject:@"Base"];
    [languages removeObject:@""];
    [languages sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [K37LanguageLabel(a) localizedCaseInsensitiveCompare:K37LanguageLabel(b)];
    }];
    self.appCodes=[@[@""] arrayByAddingObjectsFromArray:languages.array];
    [self changeScope];
}
- (void)closePicker { [self dismissViewControllerAnimated:YES completion:nil]; }
- (NSArray<NSString *> *)codes { return self.scope.selectedSegmentIndex ? self.appCodes : self.menuCodes; }
- (NSString *)chosen {
    NSString *code=self.scope.selectedSegmentIndex
        ? [NSUserDefaults.standardUserDefaults stringForKey:@"K37SelectedUILanguage"]
        : FK3VNPrefs.shared.languageOverride;
    return code.length && [self.codes containsObject:code] ? code : @"";
}
- (void)changeScope {
    self.scope.accessibilityLabel=FK3VNL(@"fk_language");
    self.navigationController.view.tintColor=K37Accent(self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark);
    [self.tableView reloadData];
    NSUInteger idx=[self.codes indexOfObject:self.chosen];
    if (idx!=NSNotFound) [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:idx inSection:0]
        atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.codes.count; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.scope.selectedSegmentIndex ? FK3VNL(@"k_fblang") : FK3VNL(@"fk_language");
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return self.scope.selectedSegmentIndex ? FK3VNL(@"k_fblang_desc") : nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"language"] ?:
        [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"language"];
    NSString *code=self.codes[path.row];
    BOOL chosen=[code isEqualToString:self.chosen];
    cell.textLabel.text=K37LanguageLabel(code);
    cell.textLabel.numberOfLines=0;
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleCallout];
    cell.textLabel.adjustsFontForContentSizeCategory=YES;
    cell.accessoryType=chosen ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    cell.accessibilityTraits=UIAccessibilityTraitButton|(chosen ? UIAccessibilityTraitSelected : 0);
    cell.accessibilityIdentifier=[@"k37.language." stringByAppendingString:code.length ? code : @"system"];
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    NSString *code=self.codes[path.row];
    if ([code isEqualToString:self.chosen]) return;
    if (self.scope.selectedSegmentIndex) K37SetAppLanguage(code);
    else if (self.menuChanged) self.menuChanged(code.length ? code : @"system");
    self.scope.accessibilityLabel=FK3VNL(@"fk_language");
    [tableView reloadData];
}
@end

typedef void (^FK3VNToggleHandler)(BOOL value);

@interface FK3VNSettingRow : NSObject
@property (nonatomic, copy) NSString *titleKey;
@property (nonatomic, assign) BOOL notWiredYet;
@property (nonatomic, copy) BOOL (^getter)(void);
@property (nonatomic, copy) FK3VNToggleHandler setter;
@end
@implementation FK3VNSettingRow @end

@interface FK3VNSettingsViewController () <UIColorPickerViewControllerDelegate, UIDocumentPickerDelegate>
@property (nonatomic, copy) NSString *colorKey;
@property (nonatomic) BOOL colorChanged;
@property(nonatomic,strong) K37HomeView *home;
@property(nonatomic,copy) NSDictionary<NSString *,NSString *> *notificationValues;
@property(nonatomic) NSUInteger notificationGeneration;
@property(nonatomic,copy) NSArray<NSDictionary *> *results;
@property(nonatomic,strong) NSNumber *focusIndex;
@property(nonatomic) BOOL searching;
@property (nonatomic) BOOL clearing;
@property (nonatomic,copy) NSString *selectedGroup;
@property (nonatomic,copy) NSArray<FK3VNSettingRow *> *rows;
@property (nonatomic,copy) NSDictionary<NSString *, NSArray<FK3VNSettingRow *> *> *rowsByGroup;
@property (nonatomic,copy) NSArray<NSArray<NSString *> *> *menuGroups;
@property(nonatomic,copy) NSDictionary<NSString *,NSString *> *deviceValues;
@property(nonatomic,copy) NSArray<NSNumber *> *starts;
@property(nonatomic) BOOL revealAdvanced;
@property(nonatomic,copy) NSArray<NSString *> *headings;
@end

extern "C" void K37WelcomeFrom(UIViewController *host,BOOL manual);

@implementation FK3VNSettingsViewController

+ (void)presentFromViewController:(UIViewController *)presenter {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self presentFromViewController:presenter]; });
        return;
    }
    static __weak UINavigationController *active;
    if (active && (active.presentingViewController || active.viewIfLoaded.window)) return;
    UIViewController *host = presenter ?: FK3VNTopViewController();
    while (host.presentedViewController) host = host.presentedViewController;
    if (!host.viewIfLoaded.window || host.isBeingDismissed || host.isBeingPresented ||
        [host isKindOfClass:UIAlertController.class] || [host isKindOfClass:FK3VNSettingsViewController.class]) return;
    FK3VNSettingsViewController *vc = [[self alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [nav setNavigationBarHidden:YES animated:NO];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    nav.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    active = nav;
    [host presentViewController:nav animated:YES completion:nil];
}

+ (void)presentFromTopViewController {
    [self presentFromViewController:FK3VNTopViewController()];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateDidChange:) name:FK3VNUpdateChanged object:nil];

    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = self.selectedGroup ? 58 : 49;
    self.tableView.cellLayoutMarginsFollowReadableWidth = YES;
    self.tableView.sectionHeaderTopPadding = 0;
    self.navigationItem.backButtonDisplayMode = UINavigationItemBackButtonDisplayModeMinimal;
    if (self.selectedGroup) {
        [self prepareSections];
        self.title = FK3VNL(self.selectedGroup);
        self.navigationItem.titleView=[UIView new];
        if ([self.selectedGroup isEqualToString:@"section_notifications"] || [self.selectedGroup isEqualToString:@"section_download"]) {
            [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(reloadPermissions:)
                name:UIApplicationDidBecomeActiveNotification object:nil];
        }
    } else {
        self.title = @"K37Face";
        [self buildSections];
        [self installHome];
    }
    [self buildRightBarButton];
}

- (void)buildRightBarButton {
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:FK3VNL(@"fk_done")
        style:UIBarButtonItemStyleDone target:self action:@selector(dismissSelf)];
}

- (void)dismissSelf {
    [FBPPrefs.shared commit];
    [self.navigationController dismissViewControllerAnimated:YES completion:nil];
}
- (void)languageTapped:(UIView *)sender {
    [self.home.search resignFirstResponder];
    K37LanguageController *page=[[K37LanguageController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    __weak FK3VNSettingsViewController *weakSelf=self;
    page.menuChanged=^(NSString *code){ [weakSelf selectLanguage:code]; };
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:page];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)selectLanguage:(NSString *)code {
    [FK3VNPrefs shared].languageOverride = code;
    FK3VNInvalidateLanguageCache();
    [FBPPrefs.shared commit];
    self.title = @"K37Face";
    [self refreshSummary];
    [self filter:self.home.search.text];
    [self buildRightBarButton];
}

- (void)buildSections {
    FK3VNPrefs *p = [FK3VNPrefs shared];

    FK3VNSettingRow *(^row)(NSString *, BOOL, BOOL (^)(void), FK3VNToggleHandler) =
        ^(NSString *key, BOOL notWiredYet, BOOL (^getter)(void), FK3VNToggleHandler setter) {
        FK3VNSettingRow *r = [FK3VNSettingRow new];
        r.titleKey = key;
        r.notWiredYet = notWiredYet;
        r.getter = getter;
        r.setter = setter;
        return r;
    };

    // notWiredYet = YES nghĩa là hook cho tính năng này chưa được xác nhận khớp
    // với bản Facebook thực tế đang cài (chưa class-dump lại) — bật công tắc
    // vẫn lưu cấu hình bình thường nhưng có thể chưa thấy hiệu ứng thật.
    FK3VNSettingRow *(^toggle)(NSString *, NSString *) = ^(NSString *title, NSString *key) {
        return row(title, NO, ^{ return FBPEnabled(key); }, ^(BOOL value) {
            [FBPPrefs.shared setBool:value forKey:key];
        });
    };
    NSArray *group_download = @[
        row(@"download_video", NO, ^{ return p.downloadVideoEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"downloadVideoEnabled"]; }),
        row(@"download_reels", NO, ^{ return p.downloadReelsEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"downloadReelsEnabled"]; }),
        row(@"download_story", NO, ^{ return p.downloadStoryEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"downloadStoryEnabled"]; }),
        row(@"long_press_download", NO, ^{ return p.longPressDownloadEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"longPressDownloadEnabled"]; }),
        row(@"fk_downloadquality", NO, nil, nil),
        row(@"fk_manager", NO, nil, nil),
        row(@"k_photo_access", NO, nil, nil),
    ];
    NSArray *group_play = @[
        row(@"video_auto_advance", NO, ^{ return p.videoAutoAdvanceEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"videoAutoAdvanceEnabled"]; }),
        toggle(@"fk_lemspeed", FBPKeyLemKeepSpeed),
        toggle(@"fk_reelspip", FBPKeyReelsPiPEnabled),
        toggle(@"n_hdr", FBPKeyDisableHDR),
        toggle(@"k_best_play", K37KeyMaxPlayback),
        toggle(@"n_bg", @"fk19.bg"),
        toggle(@"k_focus", FBPKeyAudioFocus),
        toggle(@"k_control", K37KeyReelsControl),
        toggle(@"n_hd", FBPKeyLemPhotoHD),
        toggle(@"k_video_hd", K37KeyVideoHD),
    ];
    NSArray *group_reels = @[
        toggle(@"fk_reelscinema", FBPKeyReelsCinema),
        toggle(@"fk_overlay", FBPKeyReelsHideOverlay),
        toggle(@"k_hide_seek", FBPKeyReelsHideSeekBar),
        toggle(@"fk_noreelssearchbar", FBPKeyNoReelsSearchBar),
        toggle(@"fk_noreelsfollow", FBPKeyNoReelsFollow),
        toggle(@"k_hide_reels", FBPKeyHideReelsTab),
        toggle(@"fk_noreelsrecommended", FBPKeyNoReelsRecommended),
        toggle(@"fk_noreelscards", FBPKeyNoReelsCards),
    ];
    NSArray *group_story = @[
        row(@"anonymous_stories", NO, ^{ return p.anonymousStoriesEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"anonymousStoriesEnabled"]; }),
        toggle(@"k_mark", K37KeyStorySeen),
        toggle(@"fk_noautonext", FBPKeyNoAutoNext),
        toggle(@"fk_nomainstories", FBPKeyNoMainStories),
        toggle(@"fk_nostories", FBPKeyNoStories),
        toggle(@"fk_nostorypymk", FBPKeyNoStoryPYMK),
    ];
    NSArray *group_feed = @[
        row(@"block_ads", NO, ^{ return p.blockAdsEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"blockAdsEnabled"]; }),
        toggle(@"n_market", @"fk19.market"),
        row(@"fk_lemwords", NO, nil, nil),
        toggle(@"fk_noseenposts", FBPKeyNoSeenPosts),
        toggle(@"fk_noautorefresh", FBPKeyNoAutoRefresh),
        toggle(@"k_latest", K37KeyLatestFeed),
        toggle(@"k_hide_cta", K37KeyMessengerBar),
        toggle(@"fk_keepfeedposition", FBPKeyKeepFeedPosition),
    ];
    NSArray *group_hide = @[
        row(@"hide_pymk", NO, ^{ return p.hidePeopleYouMayKnowEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"hidePeopleYouMayKnowEnabled"]; }),
        row(@"hide_group_suggestions", NO, ^{ return p.hideGroupSuggestionsEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"hideGroupSuggestionsEnabled"]; }),
        row(@"hide_suggested_reels", NO, ^{ return p.hideSuggestedReelsEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"hideSuggestedReelsEnabled"]; }),
        toggle(@"fk_norecs", FBPKeyNoRecs),
        toggle(@"fk_nosuggestedpages", FBPKeyNoSuggestedPages),
        toggle(@"fk_nothreads", FBPKeyNoThreads),
        toggle(@"fk_nosurveys", FBPKeyNoSurveys),
        toggle(@"fk_noailabels", FBPKeyNoAILabels),
        toggle(@"fk_hideupgrades", FBPKeyHideSidebarUpgrades),
        toggle(@"fk_hidemeta", FBPKeyHideSidebarAlsoFromMeta),
        toggle(@"k_groups", K37KeyMarketGroups),
        toggle(@"k_pages", K37KeyMarketPages),
    ];
    NSArray *group_comments = @[
        toggle(@"fk_allcomments", FBPKeyAllComments),
        toggle(@"fk_nocommentbanner", FBPKeyNoCommentProductBanner),
        toggle(@"fk_nocommentemojibar", FBPKeyNoCommentEmojiBar),
    ];
    NSArray *group_privacy = @[
        toggle(@"n_history", FBPKeyNoWatchHistory),
        toggle(@"n_metrics", FBPKeyNoTelemetry),
        toggle(@"k_calls", K37KeyMuteCalls),
    ];
    NSArray *group_confirm = @[
        row(@"confirm_like", NO, ^{ return p.confirmLikeEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmLikeEnabled"]; }),
        row(@"confirm_comment", NO, ^{ return p.confirmCommentEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmCommentEnabled"]; }),
        row(@"confirm_share", NO, ^{ return p.confirmShareEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmShareEnabled"]; }),
        row(@"confirm_post", NO, ^{ return p.confirmPostEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmPostEnabled"]; }),
        row(@"confirm_friend_request", NO, ^{ return p.confirmFriendRequestEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmFriendRequestEnabled"]; }),
        row(@"confirm_follow", NO, ^{ return p.confirmFollowEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmFollowEnabled"]; }),
        row(@"confirm_message", NO, ^{ return p.confirmMessageEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmMessageEnabled"]; }),
        row(@"confirm_report", NO, ^{ return p.confirmReportEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmReportEnabled"]; }),
    ];
    NSArray *group_profile = @[
        toggle(@"fk_fakeverified", FBPKeyFakeVerifiedBadge),
        toggle(@"fk_fakefollowers", FBPKeyFakeFollowers),
        row(@"fk_fakefollowercount", NO, nil, nil),
        row(@"fk_fakefollowingcount", NO, nil, nil),
        row(@"fk_fakeverifiedcolor", NO, nil, nil),
        row(@"n_badgehex", NO, nil, nil),
        row(@"n_frame", NO, nil, nil),
        row(@"k_title", NO, nil, nil),
        row(@"k_plate", NO, nil, nil),
        row(@"k_titlefont", NO, nil, nil),
        row(@"k_titlemode", NO, nil, nil),
        toggle(@"k_titleshine", FBPKeyLemTitleShimmer),
        row(@"n_namemode", NO, nil, nil),
        row(@"n_namehex", NO, nil, nil),
        row(@"n_namefont", NO, nil, nil),
        toggle(@"n_nameshine", FBPKeyLemNameShimmer),
        toggle(@"k_advanced", @"k37.profileAdvanced"),
        row(@"fk_lemownname", NO, nil, nil),
        row(@"n_size", NO, nil, nil),
        row(@"n_lift", NO, nil, nil),
        row(@"n_tick", NO, nil, nil),
        row(@"n_symbol", NO, nil, nil),
    ];
    NSArray *group_logo = @[
        row(@"n_logotext", NO, nil, nil),
        row(@"n_logofont", NO, nil, nil),
        row(@"n_logomode", NO, nil, nil),
        row(@"n_logohex", NO, nil, nil),
        toggle(@"n_logoshine", FBPKeyLemLogoShimmer),
    ];
    NSArray *group_type = @[
        row(@"n_font", NO, nil, nil),
        row(@"k_fonts", NO, nil, nil),
        row(@"n_scale", NO, nil, nil),
        row(@"n_textmode", NO, nil, nil),
        row(@"n_texthex", NO, nil, nil),
    ];
    NSArray *group_glass = @[
        toggle(@"n_tabs", FBPKeyGlassTabBar),
        toggle(@"k_nav", FBPKeyGlassNavBar),
        toggle(@"n_buttons", FBPKeyLemGlassButtons),
        toggle(@"n_composer", FBPKeyLemGlassComposer),
        toggle(@"n_glassreels", FBPKeyLemGlassReels),
        toggle(@"n_cards", FBPKeyLemGlassMenu),
    ];
    NSArray *group_app = @[
        row(@"fk_appicon", NO, nil, nil),
        toggle(@"k_globaltheme", @"k37.globalTheme"),
        row(@"k_gallery", NO, nil, nil),
        row(@"k_wall", NO, nil, nil),
        row(@"k_wall_visible", NO, nil, nil),
        toggle(@"k_theme_buttons", FBPKeyLemSeasonButtons),
        toggle(@"k_fall", FBPKeyLemSeasonFall),
        row(@"k_hearts", NO, nil, nil),
        toggle(@"fk_oled", FBPKeyOLED),
        toggle(@"fk_dividers", FBPKeyOLEDDividers),
        toggle(@"n_links", @"fk19.links"),
        toggle(@"k_browser", FBPKeyLinksInSafari),
        toggle(@"n_notice", FBPKeyHideAppNotice),
        toggle(@"k_os", FBPKeyHideOSNotice),
    ];
    NSArray *group_notifications = @[
        toggle(@"n_flat", FBPKeyNotifFlatList),
        toggle(@"n_newest", FBPKeyNotifNewestFirst),
        row(@"k_permission", NO, nil, nil),
        row(@"k_bundleid", NO, nil, nil),
        row(@"k_signing", NO, nil, nil),
        row(@"k_service", NO, nil, nil),
        row(@"k_push", NO, nil, nil),
        row(@"k_bridge", NO, nil, nil),
        row(@"k_share", NO, nil, nil),
        row(@"k_ents", NO, nil, nil),
        row(@"k_notify_export", NO, nil, nil),
        row(@"k_test_push", NO, nil, nil),
    ];
    NSArray *group_manage = @[
        row(@"fk_clearcache", NO, nil, nil),
        row(@"n_schedule", NO, nil, nil),
        toggle(@"k_notify", FBPKeyNotifyUpdates),
        row(@"n_check", NO, nil, nil),
        row(@"k_welcome", NO, nil, nil),
        toggle(@"k_logs", FBPKeyLogsKeep),
        toggle(@"k_countfeed", FBPKeyLogFeedUnits),
        toggle(@"k_countgrey", FBPKeyOLEDGreyDiag),
        row(@"k_log_export", NO, nil, nil),
        row(@"k_log_clear", NO, nil, nil),
        row(@"n_report", NO, nil, nil),
        row(@"n_reset", NO, nil, nil),
    ];
    self.rowsByGroup = @{
        @"section_download": group_download,
        @"section_play": group_play,
        @"section_reels": group_reels,
        @"section_story": group_story,
        @"section_feed": group_feed,
        @"section_hide": group_hide,
        @"section_comments": group_comments,
        @"section_privacy": group_privacy,
        @"section_confirm": group_confirm,
        @"section_profile": group_profile,
        @"section_logo": group_logo,
        @"section_type": group_type,
        @"section_glass": group_glass,
        @"section_app": group_app,
        @"section_notifications": group_notifications,
        @"section_manage": group_manage,
    };
    self.menuGroups = @[
        @[@"section_download", @"section_play", @"section_reels", @"section_story"],
        @[@"section_feed", @"section_hide", @"section_comments", @"section_privacy", @"section_confirm"],
        @[@"section_app", @"section_profile", @"section_logo", @"section_type", @"section_glass",
          @"section_notifications", @"section_manage"],
        @[@"k_telegram", @"fk_about"],
        @[@"k_version", @"k_facebook", @"k_ios", @"k_device"],
        @[@"fk_quit"]
    ];
}

// Keep search results and switch tags in flat model order. Only UIKit sees sections.
- (void)prepareSections {
    NSDictionary<NSString *,NSString *> *anchors=@{
        @"download_video":@"h_sources",
        @"fk_downloadquality":@"h_files",
        @"video_auto_advance":@"h_playback",
        @"n_bg":@"h_audio",
        @"n_hd":@"h_upload",
        @"fk_reelscinema":@"h_player",
        @"k_hide_reels":@"h_discovery",
        @"anonymous_stories":@"h_viewing",
        @"fk_nomainstories":@"h_discovery",
        @"block_ads":@"h_filters",
        @"fk_noautorefresh":@"h_reading",
        @"hide_pymk":@"h_suggestions",
        @"fk_nosurveys":@"h_extras",
        @"fk_hideupgrades":@"h_sidebar",
        @"k_groups":@"h_market",
        @"confirm_like":@"h_posts",
        @"confirm_friend_request":@"h_people",
        @"fk_fakeverified":@"h_badge",
        @"fk_fakeverifiedcolor":@"h_identity",
        @"k_title":@"k_title",
        @"n_namemode":@"h_name",
        @"k_advanced":@"h_advanced",
        @"n_logotext":@"h_wordmark",
        @"n_logomode":@"h_effects",
        @"n_font":@"h_fonts",
        @"n_textmode":@"h_textcolor",
        @"n_tabs":@"h_nav",
        @"n_buttons":@"h_controls",
        @"fk_appicon":@"h_appearance",
        @"n_links":@"h_links",
        @"n_notice":@"h_reminders",
        @"n_flat":@"h_sorting",
        @"k_permission":@"h_permission",
        @"k_notify_export":@"",
        @"fk_clearcache":@"h_storage",
        @"k_notify":@"h_updates",
        @"k_logs":@"h_logs",
        @"n_reset":@"h_reset",
    };
    NSMutableArray *offsets=[NSMutableArray array], *titles=[NSMutableArray array];
    NSUInteger limit=self.rows.count;
    if ([self.selectedGroup isEqualToString:@"section_profile"]) {
        NSUInteger advanced=[self.rows indexOfObjectPassingTest:^BOOL(FK3VNSettingRow *row, NSUInteger i, BOOL *stop){
            return [row.titleKey isEqualToString:@"k_advanced"];
        }];
        if (advanced!=NSNotFound) {
            if (self.focusIndex && self.focusIndex.unsignedIntegerValue>advanced) self.revealAdvanced=YES;
            if (!self.revealAdvanced && !FBPEnabled(@"k37.profileAdvanced")) limit=advanced+1;
        }
    }
    for (NSUInteger i=0;i<limit;i++) {
        NSString *heading=anchors[self.rows[i].titleKey];
        if (i && !heading) continue;
        [offsets addObject:@(i)];
        [titles addObject:heading ?: @""];
    }
    [offsets addObject:@(limit)];
    self.starts=offsets;
    self.headings=titles;
}
- (NSInteger)flatIndex:(NSIndexPath *)path {
    return self.starts[path.section].integerValue+path.row;
}
- (NSIndexPath *)pathForIndex:(NSInteger)index {
    for (NSUInteger s=0;s<self.headings.count;s++) {
        if (index<self.starts[s+1].integerValue)
            return [NSIndexPath indexPathForRow:index-self.starts[s].integerValue inSection:s];
    }
    return nil;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.searching ? 1 : self.selectedGroup ? self.headings.count : self.menuGroups.count;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.searching) return self.results.count;
    if (self.selectedGroup) return self.starts[section+1].integerValue-self.starts[section].integerValue;
    return self.menuGroups[section].count;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.selectedGroup) return self.headings[section].length ? FK3VNL(self.headings[section]) : nil;
    if (self.searching) return self.results.count ? [NSString stringWithFormat:@"%@  ·  %lu",FK3VNL(@"k_results"),(unsigned long)self.results.count] : FK3VNL(@"k_empty");
    NSArray *headers = @[@"fk_media", @"fk_content", @"fk_personal"];
    return section < (NSInteger)headers.count ? FK3VNL(headers[section]) : nil;
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (self.searching && !self.results.count) return FK3VNL(@"k_hint");
    if (section==0 && [self.selectedGroup isEqualToString:@"section_profile"]) return FK3VNL(@"fk_profile_note");
    if (!self.selectedGroup || section+1!=(NSInteger)self.headings.count) return nil;
    if ([self.selectedGroup isEqualToString:@"section_confirm"]) return FK3VNL(@"confirm_note");
    if ([self.selectedGroup isEqualToString:@"section_glass"]) return FK3VNL(@"n_glass_note");
    if ([self.selectedGroup isEqualToString:@"section_notifications"]) return self.notificationValues[@"footer"];
    if ([self.selectedGroup isEqualToString:@"section_manage"]) return FK3VNL(@"n_manage_note");
    if ([self.selectedGroup isEqualToString:@"section_type"]) return FK3VNL(@"n_type_note");

    for (FK3VNSettingRow *r in self.rows) {
        if (r.notWiredYet) return FK3VNL(@"footer_not_wired_hint");
    }
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return [self tableView:tableView titleForHeaderInSection:section].length ? UITableViewAutomaticDimension : 5;
}
- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section {
    return [self tableView:tableView titleForFooterInSection:section].length ? UITableViewAutomaticDimension : 6;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.selectedGroup) K37ShowSectionHeader(self.tableView,FK3VNL(self.selectedGroup),self.selectedGroup);
    [self layoutSummary];
}

- (void)applyAppearance {
    UINavigationBar *bar = self.navigationController.navigationBar;
    self.navigationController.overrideUserInterfaceStyle = UIUserInterfaceStyleUnspecified;
    BOOL black = FBPEnabled(FBPKeyOLED) && self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    BOOL dark=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    K37PaintBackground(self.tableView,dark,black);
    [self.home refreshValues];
    self.navigationController.view.backgroundColor = self.tableView.backgroundColor;
    UIColor *accent = K37Accent(dark);
    bar.tintColor = accent;
    self.navigationController.view.tintColor = accent;
    self.view.tintColor = accent;
    UINavigationBarAppearance *appearance = [UINavigationBarAppearance new];
    [appearance configureWithOpaqueBackground];
    appearance.backgroundColor = self.tableView.backgroundColor;
    appearance.shadowColor = nil;
    bar.standardAppearance = appearance;
    bar.scrollEdgeAppearance = appearance;
    bar.compactAppearance = appearance;
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (self.isViewLoaded && previous && [self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previous]) {
        [self applyAppearance];
        [self.tableView reloadData];
    }
}
- (void)reloadPermissions:(NSNotification *)sender {
    if (sender && !self.viewIfLoaded.window) return;
    if ([self.selectedGroup isEqualToString:@"section_download"]) { [self.tableView reloadData]; return; }
    NSUInteger generation=++self.notificationGeneration;
    __weak FK3VNSettingsViewController *weakSelf=self;
    K37ReadNotificationStatus(^(NSDictionary<NSString *,NSString *> *values){
        FK3VNSettingsViewController *vc=weakSelf;
        if (!vc || vc.notificationGeneration!=generation) return;
        vc.notificationValues=values;
        [vc.tableView reloadData];
    });
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if ([self.selectedGroup isEqualToString:@"section_notifications"]) [self reloadPermissions:nil];
    [self.navigationController setNavigationBarHidden:!self.selectedGroup animated:animated];
    [self applyAppearance];
    if (!self.selectedGroup) { self.deviceValues=K37DeviceValues(); [self.home refresh]; }
    [self.tableView reloadData];
}

- (UITableViewCell *)informationCell:(UITableView *)tableView key:(NSString *)key {
    K37ValueCell *cell=[tableView dequeueReusableCellWithIdentifier:@"device"] ?:
        [[K37ValueCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"device"];
    BOOL night=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    NSString *label=FK3VNL(key);
    if ([key isEqualToString:@"k_ios"] && UIDevice.currentDevice.userInterfaceIdiom==UIUserInterfaceIdiomPad)
        label=[label stringByReplacingOccurrencesOfString:@"iOS" withString:@"iPadOS"];
    NSString *value=self.deviceValues[key];
    [cell configureKey:key value:value hint:nil width:CGRectGetWidth(tableView.bounds)-2*tableView.layoutMargins.left];
    cell.nameLabel.font=K37Font(14,UIFontWeightRegular);
    cell.nameLabel.text=label;
    cell.accessibilityTraits=UIAccessibilityTraitStaticText;
    cell.backgroundColor=K37Panel(night);
    cell.separatorInset=UIEdgeInsetsMake(0,51,0,0);
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    cell.accessibilityIdentifier=[@"fk3vn." stringByAppendingString:key];
    cell.accessibilityLabel=label;
    cell.accessibilityValue=value;
    return cell;
}
- (UITableViewCell *)restoreCell:(UITableView *)tableView {
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"restoreAll"] ?:
        [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"restoreAll"];
    UIColor *color=UIColor.systemRedColor;
    UIListContentConfiguration *item=[UIListContentConfiguration cellConfiguration];
    item.text=FK3VNL(@"n_reset");
    item.textProperties.color=color;
    item.textProperties.font=K37Font(15,UIFontWeightRegular);
    item.textProperties.alignment=UIListContentTextAlignmentCenter;
    item.textProperties.numberOfLines=0;
    item.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(14,16,14,16);
    cell.contentConfiguration=item;
    cell.backgroundColor=[color colorWithAlphaComponent:.095];
    cell.accessibilityIdentifier=@"fk3vn.n_reset";
    cell.accessibilityHint=FK3VNLDesc(@"n_reset");
    cell.accessibilityTraits=UIAccessibilityTraitButton;
    return cell;
}
- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)path {
    if (!self.selectedGroup && !self.searching && self.deviceValues[self.menuGroups[path.section][path.row]]) return nil;
    return path;
}

- (UITableViewCell *)visibilityCell {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.accessibilityIdentifier=@"fk3vn.k_wall_visible";
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    cell.backgroundColor=K37Panel(self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark);
    UILabel *name=[UILabel new], *number=[UILabel new];
    name.text=FK3VNL(@"k_wall_visible");
    name.font=K37Font(15,UIFontWeightRegular);
    name.adjustsFontForContentSizeCategory=YES;
    name.numberOfLines=0;
    number.font=[UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightRegular];
    number.textColor=UIColor.secondaryLabelColor;
    [number setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [number setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *caption=[[UIStackView alloc] initWithArrangedSubviews:@[name,number]];
    caption.spacing=10; caption.alignment=UIStackViewAlignmentCenter;
    UISlider *slider=[UISlider new];
    slider.maximumValue=100; slider.value=round((1-K37WallShade())*100);
    slider.accessibilityLabel=name.text;
    number.text=[NSString stringWithFormat:@"%.0f%%",slider.value];
    slider.accessibilityValue=number.text;
    UIStackView *stack=[[UIStackView alloc] initWithArrangedSubviews:@[caption,slider]];
    stack.axis=UILayoutConstraintAxisVertical; stack.spacing=5;
    stack.translatesAutoresizingMaskIntoConstraints=NO;
    [cell.contentView addSubview:stack];
    UILayoutGuide *m=cell.contentView.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:m.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:m.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:m.trailingAnchor]
    ]];
    __weak UITableView *table=self.tableView;
    [slider addAction:[UIAction actionWithHandler:^(__kindof UIAction *action) {
        UISlider *control=(UISlider *)action.sender;
        CGFloat v=round(control.value);
        number.text=[NSString stringWithFormat:@"%.0f%%",v];
        control.accessibilityValue=number.text;
        K37PreviewVisibility(table,v);
        // VoiceOver and keyboard changes don't send touch-up events.
        if (!control.tracking) K37SaveVisibility(v);
    }] forControlEvents:UIControlEventValueChanged];
    [slider addAction:[UIAction actionWithHandler:^(__kindof UIAction *action) {
        K37SaveVisibility(((UISlider *)action.sender).value);
    }] forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel];
    return cell;
}



- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    BOOL top = self.selectedGroup == nil;
    FK3VNSettingRow *row = top ? nil : self.rows[[self flatIndex:indexPath]];
    NSDictionary *hit=self.searching ? self.results[indexPath.row] : nil;
    NSString *key = hit ? hit[@"key"] : top ? self.menuGroups[indexPath.section][indexPath.row] : row.titleKey;
    if (top && self.deviceValues[key]) return [self informationCell:tableView key:key];
    if (!top && [key isEqualToString:@"k_wall_visible"]) return [self visibilityCell];
    if (!top && [key isEqualToString:@"n_reset"]) return [self restoreCell:tableView];
    if (!top && !row.getter) {
        NSString *value=[self actionDetail:key];
        if (value.length) {
            K37ValueCell *choice=[tableView dequeueReusableCellWithIdentifier:@"value"] ?:
                [[K37ValueCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"value"];
            BOOL plain=[@[@"fk_fakefollowercount",@"fk_fakefollowingcount",@"fk_fakeverifiedcolor",
                @"k_title",@"k_titlefont",@"k_titlemode",@"k_plate",@"n_namefont",@"n_logofont",@"n_logomode"] containsObject:key];
            CGFloat width=CGRectGetWidth(tableView.bounds)-2*tableView.layoutMargins.left;
            [choice configureKey:key value:value hint:(plain || K37IsNotifyCheck(key)) ? nil : FK3VNLDesc(key) width:width];
            choice.accessoryType=K37IsNotifyCheck(key) ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
            choice.backgroundColor=K37Panel(self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark);
            return choice;
        }
    }
    NSString *reuse = top ? @"category" : @"option";
    K37ValueCell *cell=[tableView dequeueReusableCellWithIdentifier:reuse] ?:
        [[K37ValueCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuse];
    NSString *title=FK3VNL(key);
    BOOL quit=[key isEqualToString:@"fk_quit"];
    NSString *description=FK3VNLDesc(key);
    if (top && hit[@"index"])
        description=[NSString stringWithFormat:@"%@  ·  %@",FK3VNL(hit[@"group"]),description];
    if (row.notWiredYet) description=FK3VNL(@"fk_not_ready");
    cell.accessoryView=nil;
    cell.accessoryType=UITableViewCellAccessoryNone;
    [cell configureKey:key value:nil hint:description width:CGRectGetWidth(tableView.bounds)-2*tableView.layoutMargins.left];
    cell.nameLabel.font=K37Font(top ? 14.5 : 15,UIFontWeightRegular);
    cell.nameLabel.textColor=quit ? UIColor.systemRedColor : UIColor.labelColor;
    cell.isAccessibilityElement=top || !row.getter;
    cell.nameLabel.isAccessibilityElement=NO;
    cell.hintLabel.isAccessibilityElement=NO;
    cell.tile.isAccessibilityElement=NO;
    cell.accessibilityTraits=UIAccessibilityTraitButton;
    BOOL night=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    cell.backgroundColor=K37Panel(night);
    cell.accessoryView = nil;
    cell.accessibilityValue = nil;
    cell.detailTextLabel.text = nil;
    cell.accessoryType = quit ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    if (top || !row.getter) {
        if (top && [key isEqualToString:@"section_manage"] && FK3VNHasUpdate()) [self showUpdateDot:cell];
        if (!top && [key isEqualToString:@"n_check"] && FK3VNHasUpdate()) [self showUpdateDot:cell];
        return cell;
    }
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UISwitch *sw = [UISwitch new];
    sw.tag = [self flatIndex:indexPath];
    if (FBPEnabled(FBPKeyLemSeasonButtons)) sw.onTintColor=K37Accent(NO);
    sw.accessibilityLabel = title;
    sw.accessibilityHint = description;
    sw.accessibilityIdentifier = [@"fk3vn.toggle." stringByAppendingString:key];
    sw.on = row.getter();
    if ([key isEqualToString:@"k_advanced"] && self.revealAdvanced) sw.on=YES;
    sw.enabled = ![key isEqualToString:@"fk_dividers"] || FBPEnabled(FBPKeyOLED);
    if (row.notWiredYet) {
        sw.enabled = NO;
    }
    [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if (![view isKindOfClass:UITableViewHeaderFooterView.class]) return;
    UITableViewHeaderFooterView *heading=(UITableViewHeaderFooterView *)view;
    heading.textLabel.text=[self tableView:tableView titleForHeaderInSection:section];
    heading.textLabel.textColor=UIColor.labelColor;
    heading.textLabel.font=K37Font(14,UIFontWeightBold);
}
- (void)switchChanged:(UISwitch *)sender {
    if (sender.tag < 0 || (NSUInteger)sender.tag >= self.rows.count) return;
    FK3VNSettingRow *row = self.rows[sender.tag];
    if (!row.setter || row.notWiredYet) return;
    FK19RecordEvent("display");
    row.setter(sender.isOn);
    if ([row.titleKey isEqualToString:@"k_advanced"]) {
        self.revealAdvanced=NO;
        [self prepareSections];
        [self.tableView reloadData];
    }
    [FBPPrefs.shared commit];
    if ([row.titleKey isEqualToString:@"k_calls"] || [row.titleKey isEqualToString:@"k_nav"]) [self message:FK3VNL(@"k_restart")];
    if ([row.titleKey isEqualToString:@"k_logs"] && sender.isOn) FK19RecordEvent("display");
    if ([row.titleKey isEqualToString:@"fk_oled"] || [row.titleKey isEqualToString:@"k_theme_buttons"] || [row.titleKey isEqualToString:@"k_globaltheme"]) {
        [self applyAppearance];
        [self.tableView reloadData];
    }
}
- (void)quitImmediately {
    UINavigationController *nav=self.navigationController;
    UIViewController *host=nav.presentingViewController;
    if (!host || !self.viewIfLoaded.window || self.presentedViewController ||
        nav.isBeingDismissed || nav.isBeingPresented || host.presentedViewController!=nav) return;
    [FBPPrefs.shared commit];
    FK3VNCloseFacebook(host);
}
- (void)openMenuItem:(NSString *)key focus:(NSNumber *)index {
    if ([key isEqualToString:@"fk_quit"]) { [self quitImmediately]; return; }
    if ([key isEqualToString:@"k_telegram"]) {
        NSURL *group=[NSURL URLWithString:@"https://t.me/jtisvietnamrepo"];
        [UIApplication.sharedApplication openURL:group options:@{} completionHandler:^(BOOL opened) {
            if (!opened) [self message:group.absoluteString];
        }];
        return;
    }
    if ([key isEqualToString:@"fk_about"]) {
        FK3VNAboutViewController *about = [[FK3VNAboutViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:about animated:YES];
        return;
    }
    NSArray *rows = self.rowsByGroup[key];
    if (!rows.count) return;
    FK3VNSettingsViewController *page = [[FK3VNSettingsViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.focusIndex=index;
    page.selectedGroup = key;
    page.rows = rows;
    [self.navigationController pushViewController:page animated:YES];
}

- (NSString *)editKey:(NSString *)key {
    if ([key isEqualToString:@"fk_fakefollowercount"]) return FBPKeyFakeFollowerCount;
    if ([key isEqualToString:@"fk_fakefollowingcount"]) return FBPKeyFakeFollowingCount;
    if ([key isEqualToString:@"fk_lemownname"]) return FBPKeyLemOwnName;
    return nil;
}

- (NSString *)actionDetail:(NSString *)key {
    if ([key isEqualToString:@"k_photo_access"]) return K37PhotoStatus();
    if (K37IsNotifyCheck(key))
            return self.notificationValues[key] ?: FK3VNL(@"n_checking");
    if (FK3VNChecking() && [key isEqualToString:@"n_check"]) return FK3VNL(@"n_checking");
    NSString *value = [self preferenceValue:key];
    if (value) return [self labelForChoice:value key:key];
    NSString *setting = [self editKey:key];
    if (setting) {
        NSString *text = [FBPPrefs.shared stringForKey:setting];
        if (text.length) return text;
        if ([setting isEqualToString:FBPKeyLemOwnName]) return LEMOwnName() ?: FK3VNL(@"fk_auto");
        return FK3VNL(@"fk_real");
    }
    if ([key isEqualToString:@"fk_downloadquality"]) {
        NSString *choice = FBPEnabled(FBPKeyDownloadQualityPicker) ? @"ask" :
            ([FBPPrefs.shared stringForKey:@"preferredVideoQuality"] ?: @"fast");
        return FK3VNL([@"fk_quality_" stringByAppendingString:choice]);
    }
    if (self.clearing && [key isEqualToString:@"fk_clearcache"]) return FK3VNL(@"fk_clearing");
    return nil;
}

- (void)editInput:(NSString *)key {
    NSString *setting=[self editKey:key] ?: [self extraPreference:key];
    if (!setting) return;
    BOOL count=[key isEqualToString:@"fk_fakefollowercount"] || [key isEqualToString:@"fk_fakefollowingcount"];
    BOOL numeric=[self numericPreference:key];
    BOOL symbol=[key isEqualToString:@"n_symbol"];
    BOOL name=[key isEqualToString:@"fk_lemownname"];
    NSString *hint=count ? nil : FK3VNLDesc(key);
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:FK3VNL(key) message:hint
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field){
        field.text=numeric ? [self preferenceValue:key] : [FBPPrefs.shared stringForKey:setting];
        field.placeholder=count ? nil : name ? FK3VNL(@"fk_auto") : symbol ? @"checkmark.seal.fill" :
            numeric ? @"0" : [key isEqualToString:@"n_logotext"] ? K37_DEFAULT_WORDMARK : FK3VNL(@"n_default");
        field.clearButtonMode=UITextFieldViewModeWhileEditing;
        field.autocorrectionType=UITextAutocorrectionTypeNo;
        if (symbol) field.autocapitalizationType=UITextAutocapitalizationTypeNone;
        if (numeric) field.keyboardType=UIKeyboardTypeNumbersAndPunctuation;
    }];
    __weak UIAlertController *weakAlert=alert;
    UIAlertAction *save=[UIAlertAction actionWithTitle:FK3VNL(@"fk_save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        NSString *value=[weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:
            NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
        if (!value.length && (numeric || symbol)) { [self restoreItem:key]; return; }
        NSUInteger limit=name ? 100 : count ? 24 : symbol ? 100 : 32;
        if (value.length>limit)
            value=[value substringWithRange:[value rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,limit)]];
        if ([self extraPreference:key]) [self applyExtra:key value:value];
        else {
            [FBPPrefs.shared setString:value forKey:setting];
            [FBPPrefs.shared commit];
            [self.tableView reloadData];
        }
    }];
    // Disable saving invalid offsets and unknown symbols without closing the editor.
    if (numeric || symbol) {
        BOOL size=[key isEqualToString:@"n_size"];
        void (^validate)(UITextField *)=^(UITextField *field){
            NSString *s=[field.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (!s.length) { save.enabled=YES; return; }
            if (numeric) {
                NSInteger n=0;
                NSScanner *parser=[NSScanner scannerWithString:s];
                save.enabled=[parser scanInteger:&n] && parser.isAtEnd && n>=(size?-4:-2) && n<=(size?6:10);
            } else {
                BOOL one=NSEqualRanges([s rangeOfComposedCharacterSequenceAtIndex:0],NSMakeRange(0,s.length));
                BOOL emoji=one && ([s characterAtIndex:0]>=0x2000 || [s containsString:@"\uFE0F"]);
                save.enabled=s.length<=100 && (emoji || [UIImage systemImageNamed:s]!=nil);
            }
        };
        validate(alert.textFields.firstObject);
        [alert.textFields.firstObject addAction:[UIAction actionWithHandler:^(UIAction *action){
            validate((UITextField *)action.sender);
        }] forControlEvents:UIControlEventEditingChanged];
    }
    [alert addAction:save];
    [self addRestoreTo:alert key:key];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)confirmClearCache {
    if (self.clearing) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:FK3VNL(@"fk_clearcache")
        message:FK3VNL(@"fk_confirmcache") preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"fk_clear") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        self.clearing = YES;
        [self.tableView reloadData];
        FK19SweepCache(^(unsigned long long bytes) {
            self.clearing = NO;
            [self.tableView reloadData];
            if (bytes == ULLONG_MAX) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ [self message:FK3VNL(@"n_busy")]; }); return; }
            if (!self.view.window || self.presentedViewController) return;
            UIAlertController *result = [UIAlertController alertControllerWithTitle:FK3VNL(@"fk_cleaned")
                message:[FBPCacheCleaner formattedByteSize:bytes] preferredStyle:UIAlertControllerStyleAlert];
            [result addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:result animated:YES completion:nil];
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!self.selectedGroup) {
        [self.home.search resignFirstResponder];
        if (self.searching) {
            NSDictionary *hit=self.results[indexPath.row];
            [self openMenuItem:hit[@"group"] focus:hit[@"index"]];
        } else [self openMenuItem:self.menuGroups[indexPath.section][indexPath.row] focus:nil];
        return;
    }
    FK3VNSettingRow *row = self.rows[[self flatIndex:indexPath]];
    if (row.getter || [row.titleKey isEqualToString:@"k_wall_visible"]) return;
    NSString *key = row.titleKey;
    if ([self handleExtra:key cell:[tableView cellForRowAtIndexPath:indexPath]]) return;
    NSString *setting = [self editKey:key];
    if (setting) [self editInput:key];
    else if ([key isEqualToString:@"fk_downloadquality"]) [self chooseQuality:[tableView cellForRowAtIndexPath:indexPath]];
    else if ([key isEqualToString:@"fk_manager"]) [self.navigationController pushViewController:[FBPDownloadManagerController new] animated:YES];
    else if ([key isEqualToString:@"fk_appicon"]) [self.navigationController pushViewController:[FBPAppIconController new] animated:YES];
    else if ([key isEqualToString:@"fk_lemwords"]) [self.navigationController pushViewController:[LEMWordsController new] animated:YES];
    else if ([key isEqualToString:@"fk_clearcache"]) [self confirmClearCache];
}


- (void)chooseQuality:(UITableViewCell *)cell {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:FK3VNL(@"fk_downloadquality")
        message:FK3VNL(@"fk_quality_hint") preferredStyle:UIAlertControllerStyleActionSheet];
    sheet.popoverPresentationController.sourceView = cell;
    sheet.popoverPresentationController.sourceRect = cell.bounds;
    for (NSString *choice in @[@"ask", @"best", @"1080", @"720", @"480", @"small", @"fast"]) {
        NSString *label = FK3VNL([@"fk_quality_" stringByAppendingString:choice]);
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [FBPPrefs.shared setString:choice forKey:@"preferredVideoQuality"];
            [FBPPrefs.shared setBool:[choice isEqualToString:@"ask"] forKey:FBPKeyDownloadQualityPicker];
            [FBPPrefs.shared commit];
            [self.tableView reloadData];
        }]];
    }
    [self addRestoreTo:sheet key:@"fk_downloadquality"];
    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}
- (void)installHome {
    K37HomeView *home=[[K37HomeView alloc] initWithFrame:CGRectMake(0,0,self.tableView.bounds.size.width,500)];
    self.home=home;
    __weak FK3VNSettingsViewController *weakSelf=self;
    home.queryChanged=^(NSString *text){ [weakSelf filter:text]; };
    home.onDone=^{ [weakSelf dismissSelf]; };
    home.onLanguage=^(UIView *source){ [weakSelf languageTapped:source]; };
    home.themeChanged=^{
        FK3VNSettingsViewController *page=weakSelf;
        [page applyAppearance];
        [page layoutSummary];
        [page.tableView reloadData];
    };
    self.tableView.tableHeaderView=home;
    self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    [self refreshSummary];
}
- (void)refreshSummary {
    [self.home refresh];
    [self layoutSummary];
}
- (void)layoutSummary {
    if (!self.home || self.selectedGroup) return;
    CGFloat width=CGRectGetWidth(self.tableView.bounds);
    if (width<200) return;
    CGFloat height=[self.home arrange:width margin:MAX(15,self.tableView.layoutMargins.left) collapsed:self.searching];
    if (height<1) return;
    if (fabs(self.home.frame.size.height-height)>.5 || fabs(self.home.frame.size.width-width)>.5) {
        BOOL focused=self.home.search.isFirstResponder;
        self.home.frame=CGRectMake(0,0,width,height);
        self.tableView.tableHeaderView=self.home;
        if (focused && !self.home.search.isFirstResponder) [self.home.search becomeFirstResponder];
    }
}
- (void)filter:(NSString *)raw {
    NSString *query=[K37Fold(raw) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    self.searching=query.length>0;
    NSMutableArray *hits=[NSMutableArray array];
    if (self.searching) {
        NSArray *terms=[query componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        for (NSArray *section in self.menuGroups) {
            for (NSString *group in section) {
                if ([group isEqualToString:@"k_telegram"]) {
                    NSString *hay=K37Fold([NSString stringWithFormat:@"%@ %@",FK3VNL(group),FK3VNLDesc(group)]);
                    BOOL matches=YES;
                    for (NSString *term in terms) if (term.length && ![hay containsString:term]) { matches=NO; break; }
                    if (matches) [hits addObject:@{@"group":group,@"key":group}];
                }
                NSArray *rows=self.rowsByGroup[group];
                for (NSUInteger i=0;i<rows.count;i++) {
                    FK3VNSettingRow *row=rows[i];
                    NSString *hay=K37Fold([NSString stringWithFormat:@"%@ %@ %@ %@",FK3VNL(row.titleKey),FK3VNLDesc(row.titleKey),FK3VNL(group),row.titleKey]);
                    BOOL matches=YES;
                    for (NSString *term in terms) if (term.length && ![hay containsString:term]) { matches=NO;break; }
                    if (matches) [hits addObject:@{@"group":group,@"index":@(i),@"key":row.titleKey}];
                }
            }
        }
    }
    self.results=hits;
    [self layoutSummary];
    [self.tableView reloadData];
    [self.tableView setContentOffset:CGPointMake(0,-self.tableView.adjustedContentInset.top) animated:NO];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.selectedGroup) K37WelcomeFrom(self,NO);
    if (!self.focusIndex || self.focusIndex.unsignedIntegerValue>=self.rows.count) return;
    NSIndexPath *index=[self pathForIndex:self.focusIndex.integerValue];
    if (!index) return;
    self.focusIndex=nil;
    [self.tableView layoutIfNeeded];
    [self.tableView scrollToRowAtIndexPath:index atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
    [self.tableView layoutIfNeeded];
    UITableViewCell *cell=[self.tableView cellForRowAtIndexPath:index];
    if (!cell) return;
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification,cell);
    UIView *flash=[[UIView alloc] initWithFrame:cell.contentView.bounds];
    flash.userInteractionEnabled=NO;
    flash.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    flash.backgroundColor=[self.view.tintColor colorWithAlphaComponent:.17];
    [cell.contentView insertSubview:flash atIndex:0];
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:.8 delay:.5 options:UIViewAnimationOptionAllowUserInteraction animations:^{flash.alpha=0;} completion:^(BOOL end){ [flash removeFromSuperview]; }];
}

- (NSString *)extraPreference:(NSString *)key {
    return @{
        @"k_title":FBPKeyLemTitle,
        @"k_plate":FBPKeyLemPlate, @"k_titlefont":FBPKeyLemTitleFont, @"k_titlemode":FBPKeyLemTitleColor,
        @"n_schedule":@"fk19.schedule",
        @"n_frame":FBPKeyLemFrame, @"n_namefont":FBPKeyLemNameFont,
        @"n_namemode":FBPKeyLemNameColorMode, @"n_namehex":FBPKeyLemNameCustomColor,
        @"fk_fakeverifiedcolor":FBPKeyFakeVerifiedColor, @"n_badgehex":FBPKeyFakeVerifiedCustomColor,
        @"n_tick":FBPKeyFakeVerifiedTickColor, @"n_size":FBPKeyFakeVerifiedSizeOffset,
        @"n_lift":FBPKeyFakeVerifiedLift, @"n_symbol":FBPKeyFakeVerifiedIcon,
        @"n_logotext":FBPKeyLemLogoText, @"n_logofont":FBPKeyLemLogoFont,
        @"n_logomode":FBPKeyLemLogoColor, @"n_logohex":FBPKeyLemLogoCustomColor,
        @"n_font":FBPKeyFont, @"n_scale":FBPKeyFontScale,
        @"n_textmode":FBPKeyLemTextColor, @"n_texthex":FBPKeyLemTextCustomColor
    }[key];
}

- (BOOL)numericPreference:(NSString *)key {
    return [key isEqualToString:@"n_lift"] || [key isEqualToString:@"n_size"];
}
- (NSArray<NSString *> *)choicesFor:(NSString *)key {
    if ([key isEqualToString:@"k_plate"]) return LEMPlateStyles();
    if ([key isEqualToString:@"k_titlemode"]) return @[@"plate",@"theme",@"aurora",@"rainbow",@"gold",@"fire",@"ice",@"candy",@"neon",@"tet",@"sea"];
    if ([key isEqualToString:@"n_frame"]) {
        NSMutableArray *styles = [LEMFrameStyles() mutableCopy];

        return styles;
    }
    if ([key isEqualToString:@"n_schedule"]) return @[@"off",@"launch",@"12",@"24"];
    if ([key isEqualToString:@"fk_fakeverifiedcolor"]) return @[@"blue",@"gold",@"pink",@"rainbow",@"custom"];
    if ([key isEqualToString:@"n_scale"]) return @[@"1.0",@"1.05",@"1.1",@"1.15",@"1.2",@"1.25",@"1.3",@"1.5"];
    if ([key hasSuffix:@"font"]) return [@[@""] arrayByAddingObjectsFromArray:FBPRegisteredFontFamilies() ?: @[]];
    if ([key hasSuffix:@"mode"]) return @[@"default",@"theme",@"aurora",@"rainbow",@"gold",@"fire",@"ice",@"candy",@"neon",@"tet",@"sea",@"custom"];
    return nil;
}
- (NSString *)preferenceValue:(NSString *)key {
    NSString *pref = [self extraPreference:key];
    if (!pref) return nil;
    if ([self numericPreference:key]) return [@([FBPPrefs.shared doubleForKey:pref]) stringValue];
    NSString *value = [FBPPrefs.shared stringForKey:pref];
    if ([key isEqualToString:@"k_plate"] && ![LEMPlateStyles() containsObject:value ?: @""]) return @"plain";
    if (value.length) return value;
    return [self choicesFor:key].firstObject ?: @"";
}
- (NSString *)labelForChoice:(NSString *)value key:(NSString *)key {
    if ([key isEqualToString:@"n_logotext"]) {
        NSString *text = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        return text.length ? text : K37_DEFAULT_WORDMARK;
    }
    if (!value.length) return FK3VNL([key isEqualToString:@"k_title"] ? @"k_unset" : @"n_default");
    if ([key isEqualToString:@"k_title"] || [key isEqualToString:@"n_symbol"] || [self numericPreference:key]) return value;
    if ([key hasSuffix:@"font"] || [key hasSuffix:@"hex"] || [key isEqualToString:@"n_tick"]) return value;
    if ([key isEqualToString:@"n_scale"]) return [NSString stringWithFormat:@"%.0f%%",value.doubleValue*100.0];
    NSString *label = [@"nv_" stringByAppendingString:[value stringByReplacingOccurrencesOfString:@"." withString:@"_"]];
    return FK3VNL(label);
}
- (void)applyExtra:(NSString *)key value:(NSString *)value {
    NSString *pref = [self extraPreference:key];
    if (!pref || !value) return;
    if ([self numericPreference:key]) [FBPPrefs.shared setDouble:value.doubleValue forKey:pref];
    else [FBPPrefs.shared setString:value forKey:pref];
    NSString *mode = [self colorModeForKey:key];
    if (mode) [FBPPrefs.shared setString:@"custom" forKey:mode];
    [FBPPrefs.shared commit];
    [self.tableView reloadData];
}
- (void)message:(NSString *)text {
    if (!self.viewIfLoaded.window || self.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"K37Face" message:text preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)updateDidChange:(NSNotification *)note {
    if (!self.selectedGroup || [self.selectedGroup isEqualToString:@"section_manage"]) {
        [self.tableView reloadData];
    }
}
- (void)showUpdateDot:(UITableViewCell *)cell {
    UIView *badge=[[UIView alloc] initWithFrame:CGRectMake(0,0,34,32)];
    UIView *dot=[[UIView alloc] initWithFrame:CGRectMake(0,11,10,10)];
    dot.backgroundColor=UIColor.systemRedColor;
    dot.layer.cornerRadius=5;
    [badge addSubview:dot];
    UIImageView *chevron=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.forward"
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold]]];
    chevron.tintColor=UIColor.tertiaryLabelColor;
    chevron.center=CGPointMake(27,16);
    [badge addSubview:chevron];
    cell.accessoryType=UITableViewCellAccessoryNone;
    cell.accessoryView=badge;
    cell.accessibilityValue=FK3VNL(@"n_available");
}
- (NSString *)colorModeForKey:(NSString *)key {
    return @{@"n_logohex":FBPKeyLemLogoColor,@"n_texthex":FBPKeyLemTextColor,
             @"n_namehex":FBPKeyLemNameColorMode,@"n_badgehex":FBPKeyFakeVerifiedColor}[key];
}
- (BOOL)isSwatch:(NSString *)key {
    return [key hasSuffix:@"hex"] || [key isEqualToString:@"n_tick"];
}
- (UIColor *)swatchColor:(NSString *)key {
    NSString *hex=[[self preferenceValue:key] stringByReplacingOccurrencesOfString:@"#" withString:@""];
    unsigned rgb=0;
    NSScanner *scanner=[NSScanner scannerWithString:hex ?: @""];
    if (hex.length==6 && [scanner scanHexInt:&rgb] && scanner.isAtEnd)
        return [UIColor colorWithRed:(rgb>>16)/255. green:((rgb>>8)&255)/255. blue:(rgb&255)/255. alpha:1];
    if ([key isEqualToString:@"n_logohex"]) return UIColor.systemPinkColor;
    return UIColor.labelColor;
}
- (void)addRestoreTo:(UIAlertController *)alert key:(NSString *)key {
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"restore_one") style:UIAlertActionStyleDefault
        handler:^(UIAlertAction *action){ [self restoreItem:key]; }]];
}

- (void)restoreItem:(NSString *)key {
    if ([key isEqualToString:@"fk_downloadquality"]) {
        [FBPPrefs.shared removeOverrideForKey:FBPKeyDownloadQualityPicker];
        [FBPPrefs.shared removeOverrideForKey:@"preferredVideoQuality"];
        [FBPPrefs.shared commit];
        [self.tableView reloadData];
        return;
    }
    NSString *pref=[self extraPreference:key] ?: [self editKey:key];
    if (!pref) return;
    [FBPPrefs.shared removeOverrideForKey:pref];
    NSString *mode=[self colorModeForKey:key];
    if (mode && [[FBPPrefs.shared stringForKey:mode] isEqualToString:@"custom"])
        [FBPPrefs.shared removeOverrideForKey:mode];
    [FBPPrefs.shared commit];
    [self.tableView reloadData];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,FK3VNL(@"restored"));
}
- (void)showColorOptions:(NSString *)key cell:(UITableViewCell *)cell {
    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:FK3VNL(key) message:nil
        preferredStyle:UIAlertControllerStyleActionSheet];
    sheet.popoverPresentationController.sourceView=cell ?: self.view;
    sheet.popoverPresentationController.sourceRect=cell ? cell.bounds : self.view.bounds;
    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"k_pick") style:UIAlertActionStyleDefault
        handler:^(UIAlertAction *action){ [self pickColor:key]; }]];
    [self addRestoreTo:sheet key:key];
    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)pickColor:(NSString *)key {
    self.colorKey = key;
    UIColorPickerViewController *picker = [UIColorPickerViewController new];
    picker.delegate = self;
    picker.supportsAlpha = NO;
    picker.selectedColor = [self swatchColor:key];
    self.colorChanged = NO;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)colorPickerViewController:(UIColorPickerViewController *)picker didSelectColor:(UIColor *)color continuously:(BOOL)continuous {
    self.colorChanged = YES;
}
- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)picker {
    NSString *key = self.colorKey;
    self.colorKey = nil;
    CGFloat r,g,b;
    if (!key || !self.colorChanged || ![picker.selectedColor getRed:&r green:&g blue:&b alpha:NULL]) return;
    int (^channel)(CGFloat) = ^int(CGFloat x) {return (int)lround(MAX(0.,MIN(1.,x))*255);};
    [self applyExtra:key value:[NSString stringWithFormat:@"#%02X%02X%02X",channel(r),channel(g),channel(b)]];
}
- (void)importFont {
    UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc]
        initForOpeningContentTypes:@[UTTypeFont] asCopy:YES];
    picker.delegate=self;
    picker.allowsMultipleSelection=NO;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url=urls.firstObject;
    BOOL scope=[url startAccessingSecurityScopedResource];
    NSString *ext=url.pathExtension.lowercaseString;
    NSNumber *size=nil;
    [url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
    NSArray *desc=nil;
    if (url.isFileURL && [@[@"ttf",@"otf"] containsObject:ext] && size.unsignedLongLongValue>0 &&
        size.unsignedLongLongValue<=32ULL*1024*1024) {
        desc=CFBridgingRelease(CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url));
    }
    NSString *family=desc.count ? CFBridgingRelease(CTFontDescriptorCopyAttribute(
        (__bridge CTFontDescriptorRef)desc.firstObject,kCTFontFamilyNameAttribute)) : nil;
    BOOL ok=family.length && [FBPRegisteredFontFamilies() containsObject:family];
    if (family.length && !ok) {
        NSURL *dst=[NSURL fileURLWithPath:[FBPUserFontsDirectoryPath() stringByAppendingPathComponent:
            [NSUUID.UUID.UUIDString stringByAppendingPathExtension:ext]]];
        if ([NSFileManager.defaultManager copyItemAtURL:url toURL:dst error:nil]) {
            FBPReloadFonts();
            ok=[FBPRegisteredFontFamilies() containsObject:family] && [UIFont fontNamesForFamilyName:family].count;
            if (!ok) {
                [NSFileManager.defaultManager removeItemAtURL:dst error:nil];
                FBPReloadFonts();
            }
        }
    }
    if (scope) [url stopAccessingSecurityScopedResource];
    if (ok) [self applyExtra:@"n_font" value:family];
    else [self message:FK3VNL(@"k_import_error")];
}

- (void)clearBasicLog {
    UIAlertController *ask=[UIAlertController alertControllerWithTitle:FK3VNL(@"k_log_clear")
        message:FK3VNL(@"k_log_clear_desc") preferredStyle:UIAlertControllerStyleAlert];
    [ask addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [ask addAction:[UIAlertAction actionWithTitle:FK3VNL(@"k_log_clear") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){
        K37ClearBasicLog();
        [self.tableView reloadData];
    }]];
    [self presentViewController:ask animated:YES completion:nil];
}

- (void)resetSettings {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:FK3VNL(@"n_reset") message:FK3VNL(@"n_reset_hint") preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"n_reset") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){
        K37ClearBasicLog();
        [FK3VNPrefs.shared resetToDefaults];
        FK3VNInvalidateLanguageCache();
        K37WallClear();
        [FBPPrefs.shared resetToDefaults];
        K37ResetUILanguage();
        K37ForgetIcon();
        FK3VNResetUpdates();
        id root = self.navigationController.viewControllers.firstObject;
        if ([root isKindOfClass:FK3VNSettingsViewController.class]) {
            FK3VNSettingsViewController *home = root;
            [home buildSections];
            home.home.search.text=@"";
            [home filter:@""];
            [home buildRightBarButton];
            [home refreshSummary];
            [home.tableView reloadData];
            [self.navigationController popToRootViewControllerAnimated:YES];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (BOOL)handleExtra:(NSString *)key cell:(UITableViewCell *)cell {
    if ([key isEqualToString:@"k_log_clear"]) { [self clearBasicLog]; return YES; }
    if ([key isEqualToString:@"k_log_export"]) { K37ExportBasicLog(self,cell); return YES; }
    if ([key isEqualToString:@"k_gallery"]) {
        [self.navigationController pushViewController:[K37Gallery new] animated:YES]; return YES;
    }
    if ([key isEqualToString:@"k_hearts"]) {
        [self.navigationController pushViewController:[[K37PlusPage alloc] initWithStyle:UITableViewStyleInsetGrouped] animated:YES]; return YES;
    }
    if ([key isEqualToString:@"k_wall"]) {
        [self.navigationController pushViewController:[K37WallpaperController new] animated:YES];
        return YES;
    }
    if ([key isEqualToString:@"k_fonts"]) { [self importFont]; return YES; }

    if ([key isEqualToString:@"k_photo_access"]) {
        __weak FK3VNSettingsViewController *weakSelf=self;
        K37AskPhotos(self,^{ [weakSelf.tableView reloadData]; });
        return YES;
    }
    if (K37IsNotifyCheck(key)) {
        K37ShowCheck(self,key,self.notificationValues);
        return YES;
    }
    if ([key isEqualToString:@"k_test_push"]) { K37TestNotice(self); return YES; }
    if ([key isEqualToString:@"k_notify_export"]) { K37ExportNotificationStatus(self,cell); return YES; }
    if ([key isEqualToString:@"n_reset"]) { [self resetSettings]; return YES; }
    if ([key isEqualToString:@"n_check"]) { FK3VNCheckNow(self); return YES; }
    if ([key isEqualToString:@"k_welcome"]) { K37WelcomeFrom(self,YES); return YES; }
    if ([key isEqualToString:@"n_report"]) { FK19Report(self,cell); return YES; }
    if (![self extraPreference:key]) return NO;
    if ([key isEqualToString:@"n_logotext"] || [key isEqualToString:@"k_title"] ||
        [key isEqualToString:@"n_symbol"] || [self numericPreference:key]) {
        [self editInput:key]; return YES;
    }
    if ([self isSwatch:key]) { [self showColorOptions:key cell:cell]; return YES; }
    NSArray *choices = [self choicesFor:key];
    if (!choices.count) return NO;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:FK3VNL(key) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    sheet.popoverPresentationController.sourceView = cell ?: self.view;
    sheet.popoverPresentationController.sourceRect = cell ? cell.bounds : self.view.bounds;
    NSString *current = [self preferenceValue:key];
    for (NSString *value in choices) {
        NSString *label = [self labelForChoice:value key:key];
        if ([current isEqualToString:value]) label = [@"✓  " stringByAppendingString:label];
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
            [self applyExtra:key value:value];
        }]];
    }
    [self addRestoreTo:sheet key:key];
    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
    return YES;
}

@end
