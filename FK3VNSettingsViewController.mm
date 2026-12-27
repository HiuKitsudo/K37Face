#import "K37HomeView.h"
#import "FK3VNUpdates.h"
#import "FK19Services.h"
#import "LEMDecor.h"
#import <limits.h>

#import "FBPDownloadStore.h"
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

typedef void (^FK3VNToggleHandler)(BOOL value);

@interface FK3VNSettingRow : NSObject
@property (nonatomic, copy) NSString *titleKey;
@property (nonatomic, assign) BOOL notWiredYet;
@property (nonatomic, copy) BOOL (^getter)(void);
@property (nonatomic, copy) FK3VNToggleHandler setter;
@end
@implementation FK3VNSettingRow @end

@interface FK3VNSettingsViewController () <UIColorPickerViewControllerDelegate>
@property (nonatomic, copy) NSString *colorKey;
@property (nonatomic) BOOL colorChanged;
@property(nonatomic,strong) K37HomeView *home;
@property(nonatomic,copy) NSArray<NSDictionary *> *results;
@property(nonatomic,strong) NSNumber *focusIndex;
@property(nonatomic) BOOL searching;
@property (nonatomic) BOOL clearing;
@property (nonatomic,copy) NSString *selectedGroup;
@property (nonatomic,copy) NSArray<FK3VNSettingRow *> *rows;
@property (nonatomic,copy) NSDictionary<NSString *, NSArray<FK3VNSettingRow *> *> *rowsByGroup;
@property (nonatomic,copy) NSArray<NSArray<NSString *> *> *menuGroups;
@property (nonatomic,strong) UILabel *versionLabel;
@end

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
    self.tableView.estimatedRowHeight = self.selectedGroup ? 72 : 50;
    self.tableView.cellLayoutMarginsFollowReadableWidth = YES;
    self.tableView.sectionHeaderTopPadding = 4;
    self.navigationItem.backButtonDisplayMode = UINavigationItemBackButtonDisplayModeMinimal;
    if (self.selectedGroup) {
        self.title = FK3VNL(self.selectedGroup);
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
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:FK3VNL(@"fk_language")
                                                                     message:nil
                                                              preferredStyle:UIAlertControllerStyleActionSheet];
    sheet.popoverPresentationController.sourceView=sender;
    sheet.popoverPresentationController.sourceRect=sender.bounds;

    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"fk_system")
                                               style:UIAlertActionStyleDefault
                                             handler:^(UIAlertAction * _Nonnull action) {
        [self selectLanguage:@"system"];
    }]];

    for (NSString *code in FK3VNAvailableLanguageCodes()) {
        [sheet addAction:[UIAlertAction actionWithTitle:FK3VNLanguageDisplayName(code)
                                                   style:UIAlertActionStyleDefault
                                                 handler:^(UIAlertAction * _Nonnull action) {
            [self selectLanguage:code];
        }]];
    }

    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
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
    ];
    NSArray *group_play = @[
        toggle(@"n_bg", @"fk19.bg"),
        row(@"video_auto_advance", NO, ^{ return p.videoAutoAdvanceEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"videoAutoAdvanceEnabled"]; }),
        toggle(@"fk_lemspeed", FBPKeyLemKeepSpeed),
        toggle(@"fk_reelspip", FBPKeyReelsPiPEnabled),
        toggle(@"n_hdr", FBPKeyDisableHDR),
        toggle(@"n_hd", FBPKeyLemPhotoHD),
    ];
    NSArray *group_reels = @[
        toggle(@"fk_reelscinema", FBPKeyReelsCinema),
        toggle(@"fk_overlay", FBPKeyReelsHideOverlay),
        toggle(@"fk_noreelssearchbar", FBPKeyNoReelsSearchBar),
        toggle(@"fk_noreelsfollow", FBPKeyNoReelsFollow),
        toggle(@"fk_noreelsrecommended", FBPKeyNoReelsRecommended),
        toggle(@"fk_noreelscards", FBPKeyNoReelsCards),
    ];
    NSArray *group_story = @[
        row(@"anonymous_stories", NO, ^{ return p.anonymousStoriesEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"anonymousStoriesEnabled"]; }),
        toggle(@"fk_noautonext", FBPKeyNoAutoNext),
        toggle(@"fk_nomainstories", FBPKeyNoMainStories),
        toggle(@"fk_nostories", FBPKeyNoStories),
        toggle(@"fk_nostorypymk", FBPKeyNoStoryPYMK),
    ];
    NSArray *group_feed = @[
        row(@"block_ads", NO, ^{ return p.blockAdsEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"blockAdsEnabled"]; }),
        toggle(@"n_market", @"fk19.market"),
        toggle(@"fk_noautorefresh", FBPKeyNoAutoRefresh),
        toggle(@"fk_keepfeedposition", FBPKeyKeepFeedPosition),
        toggle(@"fk_noseenposts", FBPKeyNoSeenPosts),
        row(@"fk_lemwords", NO, nil, nil),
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
    ];
    NSArray *group_comments = @[
        toggle(@"fk_allcomments", FBPKeyAllComments),
        toggle(@"fk_nocommentbanner", FBPKeyNoCommentProductBanner),
        toggle(@"fk_nocommentemojibar", FBPKeyNoCommentEmojiBar),
    ];
    NSArray *group_privacy = @[
        toggle(@"n_history", FBPKeyNoWatchHistory),
        toggle(@"n_metrics", FBPKeyNoTelemetry),
    ];
    NSArray *group_confirm = @[
        row(@"confirm_like", NO, ^{ return p.confirmLikeEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmLikeEnabled"]; }),
        row(@"confirm_comment", NO, ^{ return p.confirmCommentEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmCommentEnabled"]; }),
        row(@"confirm_share", NO, ^{ return p.confirmShareEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmShareEnabled"]; }),
        row(@"confirm_follow", NO, ^{ return p.confirmFollowEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmFollowEnabled"]; }),
        row(@"confirm_friend_request", NO, ^{ return p.confirmFriendRequestEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmFriendRequestEnabled"]; }),
        row(@"confirm_message", NO, ^{ return p.confirmMessageEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmMessageEnabled"]; }),
        row(@"confirm_report", NO, ^{ return p.confirmReportEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmReportEnabled"]; }),
        row(@"confirm_post", NO, ^{ return p.confirmPostEnabled; }, ^(BOOL v){ [p setBool:v forKey:@"confirmPostEnabled"]; }),
    ];
    NSArray *group_profile = @[
        row(@"fk_lemownname", NO, nil, nil),
        row(@"n_frame", NO, nil, nil),
        row(@"n_namefont", NO, nil, nil),
        row(@"n_namemode", NO, nil, nil),
        row(@"n_namehex", NO, nil, nil),
        toggle(@"n_nameshine", FBPKeyLemNameShimmer),
        toggle(@"fk_fakefollowers", FBPKeyFakeFollowers),
        row(@"fk_fakefollowercount", NO, nil, nil),
        row(@"fk_fakefollowingcount", NO, nil, nil),
    ];
    NSArray *group_badge = @[
        toggle(@"fk_fakeverified", FBPKeyFakeVerifiedBadge),
        row(@"n_symbol", NO, nil, nil),
        row(@"fk_fakeverifiedcolor", NO, nil, nil),
        row(@"n_badgehex", NO, nil, nil),
        row(@"n_tick", NO, nil, nil),
        row(@"n_size", NO, nil, nil),
        row(@"n_lift", NO, nil, nil),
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
        row(@"n_scale", NO, nil, nil),
        row(@"n_textmode", NO, nil, nil),
        row(@"n_texthex", NO, nil, nil),
    ];
    NSArray *group_glass = @[
        toggle(@"n_tabs", FBPKeyGlassTabBar),
        toggle(@"n_buttons", FBPKeyLemGlassButtons),
        toggle(@"n_composer", FBPKeyLemGlassComposer),
        toggle(@"n_glassreels", FBPKeyLemGlassReels),
        toggle(@"n_cards", FBPKeyLemGlassMenu),
    ];
    NSArray *group_app = @[
        row(@"fk_appicon", NO, nil, nil),
        toggle(@"fk_oled", FBPKeyOLED),
        toggle(@"fk_dividers", FBPKeyOLEDDividers),
        toggle(@"n_links", @"fk19.links"),
        toggle(@"n_notice", FBPKeyHideAppNotice),
    ];
    NSArray *group_notifications = @[
        toggle(@"n_newest", FBPKeyNotifNewestFirst),
        toggle(@"n_flat", FBPKeyNotifFlatList),
    ];
    NSArray *group_manage = @[
        row(@"fk_clearcache", NO, nil, nil),
        row(@"n_schedule", NO, nil, nil),
        toggle(@"k_notify", FBPKeyNotifyUpdates),
        row(@"n_check", NO, nil, nil),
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
        @"section_badge": group_badge,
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
        @[@"section_profile", @"section_badge", @"section_logo", @"section_type", @"section_glass"],
        @[@"section_app", @"section_notifications", @"section_manage"],
        @[@"fk_about", @"fk_quit"]
    ];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.selectedGroup || self.searching ? 1 : self.menuGroups.count;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.searching ? self.results.count : self.selectedGroup ? self.rows.count : self.menuGroups[section].count;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.selectedGroup) return nil;
    if (self.searching) return self.results.count ? [NSString stringWithFormat:@"%@  ·  %lu",FK3VNL(@"k_results"),(unsigned long)self.results.count] : FK3VNL(@"k_empty");
    NSArray *headers = @[@"fk_media", @"fk_content", @"fk_personal", @"n_utilities"];
    return section < (NSInteger)headers.count ? FK3VNL(headers[section]) : nil;
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (self.searching && !self.results.count) return FK3VNL(@"k_hint");
    if (!self.selectedGroup) return nil;
    if ([self.selectedGroup isEqualToString:@"section_confirm"]) return FK3VNL(@"confirm_note");
    if ([self.selectedGroup isEqualToString:@"section_glass"]) return FK3VNL(@"n_glass_note");
    if ([self.selectedGroup isEqualToString:@"section_manage"]) return FK3VNL(@"n_manage_note");
    if ([self.selectedGroup isEqualToString:@"section_type"]) return FK3VNL(@"n_type_note");
    if ([self.selectedGroup isEqualToString:@"section_profile"] || [self.selectedGroup isEqualToString:@"section_badge"]) return FK3VNL(@"fk_profile_note");
    for (FK3VNSettingRow *r in self.rows) {
        if (r.notWiredYet) return FK3VNL(@"footer_not_wired_hint");
    }
    return nil;
}

- (void)refreshVersionFooter {
    if (self.selectedGroup) return;
    if (self.searching) {
        if (self.tableView.tableFooterView) self.tableView.tableFooterView=nil;
        return;
    }
    UILabel *footer = self.versionLabel;
    if (!footer) {
        footer = [[UILabel alloc] initWithFrame:CGRectZero];
        footer.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        footer.adjustsFontForContentSizeCategory = YES;
        footer.textColor = UIColor.secondaryLabelColor;
        footer.textAlignment = NSTextAlignmentCenter;
        footer.numberOfLines = 0;
        footer.accessibilityIdentifier = @"fk3vn.version";
        self.versionLabel = footer;
    }
    if (!footer.text.length) footer.text = FK3VNVersionFooter();
    CGFloat width = CGRectGetWidth(self.tableView.bounds);
    CGFloat height = ceil([footer sizeThatFits:CGSizeMake(MAX(1, width-48), CGFLOAT_MAX)].height)+36;
    if (self.tableView.tableFooterView != footer ||
        fabs(CGRectGetHeight(footer.bounds)-height) > 0.5 || fabs(CGRectGetWidth(footer.bounds)-width) > 0.5) {
        footer.frame = CGRectMake(0,0,width,height);
        self.tableView.tableFooterView = footer;
    }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self refreshVersionFooter];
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
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:!self.selectedGroup animated:animated];
    [self applyAppearance];
    self.versionLabel.text = FK3VNVersionFooter();
    [self.tableView reloadData];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    BOOL top = self.selectedGroup == nil;
    FK3VNSettingRow *row = top ? nil : self.rows[indexPath.row];
    NSDictionary *hit=self.searching ? self.results[indexPath.row] : nil;
    NSString *key = hit ? hit[@"key"] : top ? self.menuGroups[indexPath.section][indexPath.row] : row.titleKey;
    NSString *reuse = top ? @"category" : @"option";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuse];
        cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        cell.textLabel.adjustsFontForContentSizeCategory = YES;
        cell.textLabel.numberOfLines = 0;
        cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        cell.detailTextLabel.adjustsFontForContentSizeCategory = YES;
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
        cell.separatorInset = UIEdgeInsetsMake(0,62,0,0);
    }
    NSString *title = FK3VNL(key);
    BOOL quit = [key isEqualToString:@"fk_quit"];
    cell.accessibilityIdentifier = [@"fk3vn." stringByAppendingString:key];
    cell.imageView.image = FK3VNMenuIcon(key);
    cell.textLabel.text = title;
    cell.textLabel.textColor = quit ? UIColor.systemRedColor : UIColor.labelColor;
    BOOL night=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    cell.backgroundColor=K37Panel(night);
    cell.accessoryView = nil;
    cell.accessibilityValue = nil;
    cell.detailTextLabel.text = nil;
    cell.accessoryType = quit ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    NSString *description = FK3VNLDesc(key);
    if (top) {
        cell.textLabel.font=[[UIFontMetrics defaultMetrics] scaledFontForFont:[UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold]];
        cell.detailTextLabel.text = hit ? [NSString stringWithFormat:@"%@  ·  %@",FK3VNL(hit[@"group"]),description] : description;
        if ([key isEqualToString:@"section_manage"] && FK3VNHasUpdate()) [self showUpdateDot:cell];
        return cell;
    }
    if (!row.getter) {
        NSString *value = [self actionDetail:key];
        if (value.length) {
            NSMutableAttributedString *note=[[NSMutableAttributedString alloc] initWithString:description ?: @""];
            [note appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n" stringByAppendingString:value]
                attributes:@{NSForegroundColorAttributeName:UIColor.labelColor,
                    NSFontAttributeName:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]}]];
            cell.detailTextLabel.attributedText=note;
        } else cell.detailTextLabel.text=description;
        if ([key isEqualToString:@"n_check"] && FK3VNHasUpdate()) [self showUpdateDot:cell];
        [self decorateAction:cell key:key];
        return cell;
    }
    cell.detailTextLabel.text = description;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UISwitch *sw = [UISwitch new];
    sw.tag = indexPath.row;
    sw.accessibilityLabel = title;
    sw.accessibilityHint = description;
    sw.accessibilityIdentifier = [@"fk3vn.toggle." stringByAppendingString:key];
    sw.on = row.getter();
    sw.enabled = ![key isEqualToString:@"fk_dividers"] || FBPEnabled(FBPKeyOLED);
    if (row.notWiredYet) {
        cell.detailTextLabel.text = FK3VNL(@"fk_not_ready");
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
    heading.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
}
- (void)switchChanged:(UISwitch *)sender {
    if (sender.tag < 0 || (NSUInteger)sender.tag >= self.rows.count) return;
    FK3VNSettingRow *row = self.rows[sender.tag];
    if (!row.setter || row.notWiredYet) return;
    row.setter(sender.isOn);
    [FBPPrefs.shared commit];
    if ([row.titleKey isEqualToString:@"fk_oled"]) {
        [self applyAppearance];
        [self.tableView reloadData];
    }
}
- (void)askToQuit {
    if (self.presentedViewController) return;
    BOOL busy = FBPDownloadStore.shared.activeCount > 0;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:FK3VNL(@"fk_quit_question")
        message:FK3VNL(busy ? @"fk_quit_busy" : @"fk_quit_hint") preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *cancel = [UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil];
    [alert addAction:cancel];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"quit_confirm") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [FBPPrefs.shared commit];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *host = self.navigationController.presentingViewController;
            if (host) FK3VNCloseFacebook(host);
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)openMenuItem:(NSString *)key focus:(NSNumber *)index {
    if ([key isEqualToString:@"fk_quit"]) { [self askToQuit]; return; }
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
    if (FK3VNChecking() && [key isEqualToString:@"n_check"]) return FK3VNL(@"n_checking");
    NSString *value = [self preferenceValue:key];
    if (value) return [self labelForChoice:value key:key];
    NSString *setting = [self editKey:key];
    if (setting) {
        NSString *text = [FBPPrefs.shared stringForKey:setting];
        if (text.length) return text;
        return FK3VNL([setting isEqualToString:FBPKeyLemOwnName] ? @"fk_auto" : @"fk_real");
    }
    if ([key isEqualToString:@"fk_downloadquality"]) {
        NSString *choice = FBPEnabled(FBPKeyDownloadQualityPicker) ? @"ask" :
            ([FBPPrefs.shared stringForKey:@"preferredVideoQuality"] ?: @"fast");
        return FK3VNL([@"fk_quality_" stringByAppendingString:choice]);
    }
    if (self.clearing && [key isEqualToString:@"fk_clearcache"]) return FK3VNL(@"fk_clearing");
    return nil;
}

- (void)editValue:(NSString *)setting title:(NSString *)title {
    BOOL name = [setting isEqualToString:FBPKeyLemOwnName];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
        message:FK3VNL(name ? @"fk_own_hint" : @"fk_count_hint") preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = [FBPPrefs.shared stringForKey:setting];
        field.placeholder = FK3VNL(name ? @"fk_auto" : @"fk_real");
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"fk_save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *value = [weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
        NSUInteger limit = name ? 100 : 24;
        if (value.length > limit) value = [value substringWithRange:[value rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, limit)]];
        [FBPPrefs.shared setString:value forKey:setting];
        [FBPPrefs.shared commit];
        [self.tableView reloadData];
    }]];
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
    FK3VNSettingRow *row = self.rows[indexPath.row];
    if (row.getter) return;
    NSString *key = row.titleKey;
    if ([self handleExtra:key cell:[tableView cellForRowAtIndexPath:indexPath]]) return;
    NSString *setting = [self editKey:key];
    if (setting) [self editValue:setting title:FK3VNL(key)];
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
    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}
- (FK3VNSettingRow *)rowForQuickKey:(NSString *)key {
    for (NSArray *items in self.rowsByGroup.allValues)
        for (FK3VNSettingRow *row in items) if ([row.titleKey isEqualToString:key]) return row;
    return nil;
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
    home.quickValue=^BOOL(NSString *key){
        FK3VNSettingRow *row=[weakSelf rowForQuickKey:key];
        return row.getter ? row.getter() : NO;
    };
    home.quickAction=^(NSString *key, BOOL value){
        FK3VNSettingsViewController *page=weakSelf;
        FK3VNSettingRow *row=[page rowForQuickKey:key];
        if (!row.setter || row.notWiredYet) return;
        row.setter(value);
        [FBPPrefs.shared commit];
        if ([key isEqualToString:@"fk_oled"]) [page applyAppearance];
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
    CGFloat height=[self.home arrange:width margin:MAX(18,self.tableView.layoutMargins.left) collapsed:self.searching];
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
    [self refreshVersionFooter];
    [self layoutSummary];
    [self.tableView reloadData];
    [self.tableView setContentOffset:CGPointMake(0,-self.tableView.adjustedContentInset.top) animated:NO];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.focusIndex || self.focusIndex.unsignedIntegerValue>=self.rows.count) return;
    NSIndexPath *index=[NSIndexPath indexPathForRow:self.focusIndex.integerValue inSection:0];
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
    if ([key isEqualToString:@"n_frame"]) {
        NSMutableArray *styles = [LEMFrameStyles() mutableCopy];
        [styles removeObject:@"season"];
        return styles;
    }
    if ([key isEqualToString:@"n_schedule"]) return @[@"off",@"launch",@"12",@"24"];
    if ([key isEqualToString:@"fk_fakeverifiedcolor"]) return @[@"blue",@"gold",@"pink",@"rainbow",@"custom"];
    if ([key isEqualToString:@"n_symbol"]) return @[@"checkmark.seal.fill",@"star.fill",@"crown.fill",@"heart.fill",@"bolt.fill",@"diamond.fill"];
    if ([self numericPreference:key]) return @[@"-4",@"-2",@"0",@"2",@"4"];
    if ([key isEqualToString:@"n_scale"]) return @[@"1.0",@"1.05",@"1.1",@"1.15",@"1.2",@"1.25",@"1.3",@"1.5"];
    if ([key hasSuffix:@"font"]) return [@[@""] arrayByAddingObjectsFromArray:FBPRegisteredFontFamilies() ?: @[]];
    if ([key hasSuffix:@"mode"]) return @[@"default",@"aurora",@"rainbow",@"gold",@"fire",@"ice",@"candy",@"neon",@"tet",@"sea",@"custom"];
    return nil;
}
- (NSString *)preferenceValue:(NSString *)key {
    NSString *pref = [self extraPreference:key];
    if (!pref) return nil;
    if ([self numericPreference:key]) return [@([FBPPrefs.shared doubleForKey:pref]) stringValue];
    NSString *value = [FBPPrefs.shared stringForKey:pref];
    if (value.length) return value;
    return [self choicesFor:key].firstObject ?: @"";
}
- (NSString *)labelForChoice:(NSString *)value key:(NSString *)key {
    if (!value.length) return FK3VNL(@"n_default");
    if ([key isEqualToString:@"n_logotext"] || [key hasSuffix:@"font"] || [key hasSuffix:@"hex"] || [key isEqualToString:@"n_tick"]) return value;
    if ([self numericPreference:key]) return [NSString stringWithFormat:@"%+ld pt",(long)value.integerValue];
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
- (BOOL)showResetFor:(NSString *)key {
    NSString *pref=[self extraPreference:key] ?: [self editKey:key];
    if (!pref || [key isEqualToString:@"n_schedule"]) return NO;
    if ([self numericPreference:key]) return [FBPPrefs.shared doubleForKey:pref]!=0;
    NSString *mode=[self colorModeForKey:key];
    if (mode && [[FBPPrefs.shared stringForKey:mode] isEqualToString:@"custom"]) return YES;
    NSString *current = [FBPPrefs.shared stringForKey:pref] ?: @"";
    NSString *initial = @{@"fk_fakefollowercount":@"1 triệu", @"fk_fakefollowingcount":@"199",
        @"n_badgehex":@"#1877F2",@"n_tick":@"#FFFFFF"}[key] ?: [self choicesFor:key].firstObject ?: @"";
    if (!current.length && ![self editKey:key]) return NO;
    return ![current isEqualToString:initial];
}
- (void)restoreItem:(NSString *)key {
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
- (void)decorateAction:(UITableViewCell *)cell key:(NSString *)key {
    BOOL restore=[self showResetFor:key], color=[self isSwatch:key];
    if (!restore && !color) return;
    __weak FK3VNSettingsViewController *weakSelf=self;
    UIView *accessory=[[UIView alloc] initWithFrame:CGRectMake(0,0,restore && color ? 88 : 44,44)];
    if (restore) {
        UIButton *reset=[UIButton buttonWithType:UIButtonTypeSystem];
        reset.frame=CGRectMake(0,0,44,44);
        reset.tintColor=FK3VNGroupTint(self.selectedGroup);
        [reset setImage:[UIImage systemImageNamed:@"arrow.counterclockwise.circle"
                withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22]] forState:UIControlStateNormal];
        reset.accessibilityIdentifier=[@"fk3vn.restore." stringByAppendingString:key];
        reset.accessibilityLabel=[NSString stringWithFormat:@"%@ · %@",FK3VNL(@"restore_one"),FK3VNL(key)];
        [reset addAction:[UIAction actionWithHandler:^(UIAction *a){ [weakSelf restoreItem:key]; }] forControlEvents:UIControlEventTouchUpInside];
        [accessory addSubview:reset];
    }
    if (color) {
        UIButton *button=[UIButton buttonWithType:UIButtonTypeCustom];
        button.frame=CGRectMake(restore ? 44 : 0,0,44,44);
        UIView *circle=[[UIView alloc] initWithFrame:CGRectMake(7,7,30,30)];
        circle.backgroundColor=[self swatchColor:key];
        circle.layer.cornerRadius=15;
        circle.layer.borderWidth=1;
        circle.layer.borderColor=UIColor.separatorColor.CGColor;
        circle.userInteractionEnabled=NO;
        [button addSubview:circle];
        button.accessibilityIdentifier=[@"fk3vn.swatch." stringByAppendingString:key];
        button.accessibilityLabel=FK3VNL(key);
        button.accessibilityValue=[self actionDetail:key];
        [button addAction:[UIAction actionWithHandler:^(UIAction *a){ [weakSelf pickColor:key]; }] forControlEvents:UIControlEventTouchUpInside];
        [accessory addSubview:button];
    }
    cell.accessoryType=UITableViewCellAccessoryNone;
    cell.accessoryView=accessory;
}
- (void)editWordmark {
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:FK3VNL(@"n_logotext")
        message:FK3VNL(@"n_logotext_desc") preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field){
        field.text=[self preferenceValue:@"n_logotext"];
        field.placeholder=@"facebook";
        field.autocorrectionType=UITextAutocorrectionTypeNo;
        field.clearButtonMode=UITextFieldViewModeWhileEditing;
    }];
    __weak UIAlertController *weakAlert=alert;
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"fk_save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        NSString *v=[weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
        if (v.length>32) v=[v substringWithRange:[v rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,32)]];
        [self applyExtra:@"n_logotext" value:v];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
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
- (void)resetSettings {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:FK3VNL(@"n_reset") message:FK3VNL(@"n_reset_hint") preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"n_reset") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){
        [FK3VNPrefs.shared resetToDefaults];
        FK3VNInvalidateLanguageCache();
        [FBPPrefs.shared resetToDefaults];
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
    if ([key isEqualToString:@"n_reset"]) { [self resetSettings]; return YES; }
    if ([key isEqualToString:@"n_check"]) { FK3VNCheckNow(self); return YES; }
    if ([key isEqualToString:@"n_report"]) { FK19Report(self,cell); return YES; }
    if (![self extraPreference:key]) return NO;
    if ([key isEqualToString:@"n_logotext"]) { [self editWordmark]; return YES; }
    if ([key hasSuffix:@"hex"] || [key isEqualToString:@"n_tick"]) { [self pickColor:key]; return YES; }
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
    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
    return YES;
}

@end
