// Adapted for K37Face from shajon-dev/Facebook-Plus (8e385622f5e4). GPL-3.0, see LICENSE.
#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPTrace.h"

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

/// The Home tab's FBMenuItem.bookmarkID, the server's number for the section.
static NSString *const kHomeTab = @"4748854339";
/// Make the page; the other value switches tabs to a page that already exists.
static const NSInteger kTabSwitchNone = 0;

static const NSInteger kStackTries = 10;
static const NSTimeInterval kStackWait = 0.2;

@interface K37LatestFeedProbe : NSObject
- (instancetype)initWithSession:(id)session;
- (UIViewController *)viewControllerForMenuItem:(id)menuItem
                           viewportSizeEstimate:(CGSize)viewport
                               tabSwitchingType:(NSInteger)switching;
- (id)session;
- (NSString *)selectedTabID;
- (UIViewController *)contentViewController;
// Facebook's own way from a bookmark id to the button, and from the button to
// the switch a tap would make.
- (id)tabBarItemForBookmarkID:(NSString *)bookmarkID;
- (void)tabBar:(id)bar didSelectItem:(id)item;
- (NSArray *)items;
- (id)selectedItem;
- (void)setSelectedItem:(id)item;
- (NSString *)identifier;
@end

/// The app was opened to show something in particular, which goes first.
static BOOL k37ExternalLaunch = NO;

static void FBPNoteLaunch(NSNotification *note) {
    // A silent push starts the process with the same key a tapped one does, but
    // in the background, and what the user opens later is just the app.
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateBackground) { k37ExternalLaunch=YES; return; }
    for (NSString *key in @[UIApplicationLaunchOptionsURLKey,
                            UIApplicationLaunchOptionsUserActivityDictionaryKey,
                            UIApplicationLaunchOptionsShortcutItemKey,
                            UIApplicationLaunchOptionsRemoteNotificationKey,
                            @"UIApplicationLaunchOptionsLocalNotificationKey"]) {
        if (note.userInfo[key]) k37ExternalLaunch = YES;
    }
}

/// The first navigation stack at or below @c controller. Facebook's own is not a
/// UINavigationController, so it is known by what it answers to.
static UIViewController *FBPNavigationStackIn(UIViewController *controller, int depth) {
    if (!controller || depth > 4) return nil;
    if ([controller respondsToSelector:@selector(pushViewController:animated:)] &&
        [controller respondsToSelector:@selector(viewControllers)]) return controller;
    for (UIViewController *child in controller.childViewControllers) {
        UIViewController *found = FBPNavigationStackIn(child, depth + 1);
        if (found) return found;
    }
    return nil;
}

/// Facebook's own handler for the Feeds row of the menu, asked for the page that
/// row would open. Building the page here instead was what put a chooser holding
/// one pill, and the empty band it reserves, above the posts: read in the binary,
/// this handler only reaches for that chooser where the account has more than one
/// feed to choose between, and hands back the plain page otherwise.
static UIViewController *FBPMakeFeedsPage(id session) {
    Class handler = objc_getClass("FBNewsFeedMostRecentMenuItemHandler");
    SEL make = @selector(viewControllerForMenuItem:viewportSizeEstimate:tabSwitchingType:);
    if (!session || ![handler instancesRespondToSelector:@selector(initWithSession:)] ||
        ![handler instancesRespondToSelector:make]) return nil;

    // shortcut: no menu item, which the handler reads only to ask the server
    // whether this account has the feeds chooser; without one it asks the
    // defaults already on the phone. Pass the real row if that ever diverges.
    UIViewController *made = [[(K37LatestFeedProbe *)[handler alloc] initWithSession:session]
        viewControllerForMenuItem:nil
             viewportSizeEstimate:UIScreen.mainScreen.bounds.size
                 tabSwitchingType:kTabSwitchNone];
    return [made isKindOfClass:UIViewController.class] ? made : nil;
}

/// The Feeds page that is up, the bar it was opened from and the button that
/// was lit before it.
static void FBPOpenFeeds(__weak UIViewController *weakRoot, NSInteger triesLeft) {
    UIViewController *root = weakRoot;
    if (!root || !root.viewIfLoaded.window || k37ExternalLaunch || !FBPEnabled(K37KeyLatestFeed)) return;

    @try {
        id tabBar = [root valueForKey:@"_tabBarViewController"];
        id manager = [tabBar valueForKey:@"_appSectionManager"];
        UIViewController *stack =
            FBPNavigationStackIn([(K37LatestFeedProbe *)root contentViewController], 0);
        NSArray *pages = [(UINavigationController *)stack viewControllers];
        if (!manager || pages.count == 0) {
            if (triesLeft <= 0) return;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kStackWait * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ FBPOpenFeeds(weakRoot, triesLeft - 1); });
            return;
        }
        if (![[(K37LatestFeedProbe *)manager selectedTabID] isEqualToString:kHomeTab]) return;
        if (pages.count > 1 || root.presentedViewController) return;

        UIViewController *feeds = FBPMakeFeedsPage([(K37LatestFeedProbe *)tabBar session]);
        if (feeds) {
            [(UINavigationController *)stack pushViewController:feeds animated:NO];
            FBPTraceFire("feed.latest.opened");
        }
        FBPLog(@"startup feed: %@", feeds ? @"opened" : @"could not be made");
    } @catch (NSException *exception) {
        FBPLog(@"startup feed: %@", exception.name);
    }
}

/// The same page, for the tab bar's own Feeds button. The stack is found from
/// the topmost parent rather than from the window, so a Facebook presented over
/// something else still pushes into its own navigation.

extern "C" void K37WelcomeFrom(UIViewController *,BOOL);
static BOOL k37RootSeen;
%group K37SceneLaunch
%hook K37LaunchDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    if ([options isKindOfClass:UISceneConnectionOptions.class] && (options.URLContexts.count ||
        options.userActivities.count || options.notificationResponse || options.shortcutItem)) k37ExternalLaunch=YES;
    %orig;
}
%end
%end
%group K37LatestFeed
%hook FBTabBarAndContentViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (k37RootSeen || k37ExternalLaunch) return;
    k37RootSeen=YES;
    __weak UIViewController *root=(UIViewController *)self;
    dispatch_async(dispatch_get_main_queue(),^{
        if (k37ExternalLaunch) return;
        if (FBPEnabled(K37KeyLatestFeed)) FBPOpenFeeds(root,kStackTries);
        else dispatch_after(dispatch_time(DISPATCH_TIME_NOW,800*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            UIViewController *host=root;
            if (k37ExternalLaunch || !host.viewIfLoaded.window || host.presentedViewController) return;
            @try {
                id tab=[host valueForKey:@"_tabBarViewController"];
                K37LatestFeedProbe *manager=[tab valueForKey:@"_appSectionManager"];
                if (![kHomeTab isEqualToString:manager.selectedTabID]) return;
                UIViewController *stack=FBPNavigationStackIn([(K37LatestFeedProbe *)host contentViewController],0);
                if ([(UINavigationController *)stack viewControllers].count==1) K37WelcomeFrom(host,NO);
            } @catch (__unused NSException *exception) {}
        });
    });
}
%end
%end

void K37InitLatestFeed(void) {
    FBP_ONCE(k37Launch) {
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification
            object:nil queue:nil usingBlock:^(NSNotification *note) { FBPNoteLaunch(note); }];
    }
    for (NSString *name in @[@"FBSceneDelegate",@"FBApplicationSceneDelegate",@"Facebook.SceneDelegate"]) {
        Class cls=NSClassFromString(name);
        Method method=class_getInstanceMethod(cls,@selector(scene:willConnectToSession:options:));
        if (!method || method_getNumberOfArguments(method)!=5) continue;
        FBP_ONCE(k37SceneStartup) { %init(K37SceneLaunch,K37LaunchDelegate=cls); }
        break;
    }
    Class root=objc_getClass("FBTabBarAndContentViewController");
    if (root && class_getInstanceMethod(root,@selector(contentViewController)) &&
        class_getInstanceMethod(root,@selector(viewDidAppear:))) {
        FBP_ONCE(k37StartFeed) { %init(K37LatestFeed); }
    }
}
