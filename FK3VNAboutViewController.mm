#import "K37HomeView.h"
#import "FK3VNL10n.h"
#import "FK3VNLicense.inc"
#import "FK3VNAboutViewController.h"
#import "FK3VNL10n.h"
#import "FK3VNUIUtils.h"

@interface FK3VNAboutViewController ()
@property(nonatomic, copy) NSArray<NSArray<NSDictionary<NSString *,NSString *> *> *> *groups;
@end

@implementation FK3VNAboutViewController
+ (void)presentFromViewController:(UIViewController *)presenter {
    if (!presenter) return;
    FK3VNAboutViewController *page = [[self alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (presenter.navigationController) {
        [presenter.navigationController pushViewController:page animated:YES];
    } else {
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:page];
        page.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:page action:@selector(dismissSelf)];
        [presenter presentViewController:nav animated:YES completion:nil];
    }
}
+ (void)presentFromTopViewController { [self presentFromViewController:FK3VNTopViewController()]; }
- (void)dismissSelf { [self.navigationController dismissViewControllerAnimated:YES completion:nil]; }

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    K37ShowSectionHeader(self.tableView,FK3VNL(@"fk_about"),@"fk_about");
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.titleView=[UIView new];
    self.title = FK3VNL(@"fk_about");
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 68;
    self.tableView.backgroundColor = self.navigationController.view.backgroundColor ?: UIColor.systemGroupedBackgroundColor;
    self.groups = @[
        @[
            @{@"key":@"fk_author", @"title":@"Kitsudo", @"note":FK3VNL(@"fk_creator"), @"link":@"https://t.me/Kitsudo"},

            @{@"key":@"fk_donate", @"title":FK3VNL(@"fk_support"), @"note":FK3VNL(@"fk_support_note"), @"link":@"https://k37ios.pages.dev/info/depictions/donate"}
        ],
        @[
            @{@"key":@"fk_plus", @"title":@"S. SHAJON", @"note":FK3VNL(@"fk_credit_plus"), @"link":@"https://github.com/shajon-dev/Facebook-Plus"},
            @{@"key":@"fk_lem", @"title":@"LEM  ·  @anhblue1102", @"note":FK3VNL(@"fk_credit_lem"), @"link":@"https://t.me/anhblue1102"}
        ],
        @[
            @{@"key":@"fk_license", @"title":@"GNU GPL v3.0", @"note":FK3VNL(@"license_hint"), @"text":FKLicenseText},
            @{@"key":@"fk_notices", @"title":FK3VNL(@"license_others"), @"note":FK3VNL(@"notices_hint"), @"text":FKNoticesText},

        ]
    ];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return self.groups.count; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.groups[section].count;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? [NSString stringWithFormat:@"K37Face  ·  v%@", FBP_VERSION] : FK3VNL(section==1 ? @"fk_thanks" : @"licenses");
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return section == 1 ? FK3VNL(@"fk_thanks_note") : nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"credit"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"credit"];
        cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
        cell.textLabel.adjustsFontForContentSizeCategory = YES;
        cell.textLabel.numberOfLines = 0;
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
        cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
        cell.detailTextLabel.adjustsFontForContentSizeCategory = YES;
        cell.separatorInset = UIEdgeInsetsMake(0,62,0,0);
        UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.right"]];
        arrow.tintColor = UIColor.tertiaryLabelColor;
        cell.accessoryView = arrow;
        cell.accessibilityTraits |= UIAccessibilityTraitLink;
    }
    NSDictionary *item = self.groups[path.section][path.row];
    UIImageView *linkIndicator=(UIImageView *)cell.accessoryView;
    linkIndicator.image=[UIImage systemImageNamed:item[@"text"] ? @"chevron.forward" : @"arrow.up.right"];
    cell.accessibilityTraits = item[@"text"] ? UIAccessibilityTraitButton : UIAccessibilityTraitLink;
    cell.imageView.image = FK3VNMenuIcon(item[@"key"]);
    cell.textLabel.text = item[@"title"];
    cell.detailTextLabel.text = item[@"note"];
    cell.accessibilityIdentifier = item[@"key"];
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    NSDictionary *item = self.groups[path.section][path.row];
    if (!item[@"text"]) { FK3VNOpenURL(item[@"link"]); return; }
    UIViewController *reader = [UIViewController new];
    reader.title = item[@"title"];
    UITextView *text = [UITextView new];
    text.textContainerInset = UIEdgeInsetsMake(18,16,30,16);
    text.editable = NO;
    text.selectable = YES;
    text.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    text.adjustsFontForContentSizeCategory = YES;
    text.textColor = UIColor.labelColor;
    text.backgroundColor = UIColor.systemBackgroundColor;
    text.text = item[@"text"];
    reader.view = text;
    [self.navigationController pushViewController:reader animated:YES];
}
@end
