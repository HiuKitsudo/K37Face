#import "FK3VNL10n.h"
#import <objc/message.h>
#import <sys/utsname.h>
#import <stdlib.h>
#import "FK3VNUIUtils.h"

UIViewController *FK3VNTopViewController(void) {
    UIWindow *keyWindow = nil;
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            UIWindowScene *windowScene = (UIWindowScene *)scene;
            for (UIWindow *w in windowScene.windows) {
                if (w.isKeyWindow) { keyWindow = w; break; }
            }
            if (keyWindow) break;
        }
    }
    if (!keyWindow) {
        keyWindow = [UIApplication sharedApplication].windows.firstObject;
    }
    UIViewController *top = keyWindow.rootViewController;
    if (!top) return nil;
    while (top.presentedViewController) {
        top = top.presentedViewController;
    }
    return top;
}

void FK3VNOpenURL(NSString *urlString) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;
    UIApplication *app = [UIApplication sharedApplication];
    if (@available(iOS 10.0, *)) {
        [app openURL:url options:@{} completionHandler:nil];
    } else {
        [app openURL:url];
    }
}


// All icons use the same grid and can be drawn from public system symbols offline.
UIColor *FK3VNAccent(void) {
    return [UIColor colorWithRed:0.51 green:0.29 blue:0.93 alpha:1];
}

UIColor *FK3VNGroupTint(NSString *key) {
    static NSDictionary *palette, *parents;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        parents = @{
            @"k_version": @"section_type",
            @"k_facebook": @"section_feed",
            @"k_ios": @"section_glass",
            @"k_device": @"section_download",
            @"download_video": @"section_download",
            @"download_reels": @"section_download",
            @"download_story": @"section_download",
            @"long_press_download": @"section_download",
            @"fk_downloadquality": @"section_download",
            @"fk_manager": @"section_download",
            @"n_bg": @"section_play",
            @"video_auto_advance": @"section_play",
            @"fk_lemspeed": @"section_play",
            @"fk_reelspip": @"section_play",
            @"n_hdr": @"section_play",
            @"n_hd": @"section_play",
            @"fk_reelscinema": @"section_reels",
            @"fk_overlay": @"section_reels",
            @"fk_noreelssearchbar": @"section_reels",
            @"fk_noreelsfollow": @"section_reels",
            @"fk_noreelsrecommended": @"section_reels",
            @"fk_noreelscards": @"section_reels",
            @"anonymous_stories": @"section_story",
            @"fk_noautonext": @"section_story",
            @"fk_nomainstories": @"section_story",
            @"fk_nostories": @"section_story",
            @"fk_nostorypymk": @"section_story",
            @"block_ads": @"section_feed",
            @"n_market": @"section_feed",
            @"fk_noautorefresh": @"section_feed",
            @"fk_keepfeedposition": @"section_feed",
            @"fk_noseenposts": @"section_feed",
            @"fk_lemwords": @"section_feed",
            @"hide_pymk": @"section_hide",
            @"hide_group_suggestions": @"section_hide",
            @"hide_suggested_reels": @"section_hide",
            @"fk_norecs": @"section_hide",
            @"fk_nosuggestedpages": @"section_hide",
            @"fk_nothreads": @"section_hide",
            @"fk_nosurveys": @"section_hide",
            @"fk_noailabels": @"section_hide",
            @"fk_hideupgrades": @"section_hide",
            @"fk_hidemeta": @"section_hide",
            @"fk_allcomments": @"section_comments",
            @"fk_nocommentbanner": @"section_comments",
            @"fk_nocommentemojibar": @"section_comments",
            @"n_history": @"section_privacy",
            @"n_metrics": @"section_privacy",
            @"confirm_like": @"section_confirm",
            @"confirm_comment": @"section_confirm",
            @"confirm_share": @"section_confirm",
            @"confirm_follow": @"section_confirm",
            @"confirm_friend_request": @"section_confirm",
            @"confirm_message": @"section_confirm",
            @"confirm_report": @"section_confirm",
            @"confirm_post": @"section_confirm",
            @"fk_lemownname": @"section_profile",
            @"n_frame": @"section_profile",
            @"n_namefont": @"section_profile",
            @"n_namemode": @"section_profile",
            @"n_namehex": @"section_profile",
            @"n_nameshine": @"section_profile",
            @"fk_fakefollowers": @"section_profile",
            @"fk_fakefollowercount": @"section_profile",
            @"fk_fakefollowingcount": @"section_profile",
            @"fk_fakeverified": @"section_profile",
            @"n_symbol": @"section_profile",
            @"fk_fakeverifiedcolor": @"section_profile",
            @"n_badgehex": @"section_profile",
            @"n_tick": @"section_profile",
            @"n_size": @"section_profile",
            @"n_lift": @"section_profile",
            @"n_logotext": @"section_logo",
            @"n_logofont": @"section_logo",
            @"n_logomode": @"section_logo",
            @"n_logohex": @"section_logo",
            @"n_logoshine": @"section_logo",
            @"n_font": @"section_type",
            @"n_scale": @"section_type",
            @"n_textmode": @"section_type",
            @"n_texthex": @"section_type",
            @"n_tabs": @"section_glass",
            @"n_buttons": @"section_glass",
            @"n_composer": @"section_glass",
            @"n_glassreels": @"section_glass",
            @"n_cards": @"section_glass",
            @"fk_appicon": @"section_app",
            @"fk_oled": @"section_app",
            @"fk_dividers": @"section_app",
            @"n_links": @"section_app",
            @"n_notice": @"section_app",
            @"n_newest": @"section_notifications",
            @"k_permission": @"section_notifications",
            @"k_bundleid": @"section_notifications",
            @"k_signing": @"section_notifications",
            @"k_service": @"section_notifications",
            @"k_bridge": @"section_notifications",
            @"k_share": @"section_notifications",
            @"k_ents": @"section_notifications",
            @"k_test_push": @"section_notifications",
            @"k_photo_access": @"section_download",
            @"k_push": @"section_notifications",
            @"k_notify_export": @"section_notifications",
            @"k_hide_reels": @"section_reels",
            @"k_hide_seek": @"section_reels",
            @"k_focus": @"section_play",
            @"k_control": @"section_play",
            @"k_video_hd": @"section_play",
            @"k_nav": @"section_glass",
            @"k_browser": @"section_app",
            @"k_os": @"section_app",
            @"k_calls": @"section_privacy",
            @"k_mark": @"section_story",
            @"k_groups": @"section_hide",
            @"k_pages": @"section_hide",
            @"k_fonts": @"section_type",
            @"k_theme_buttons": @"section_app",
            @"k_gallery": @"section_app", @"k_hearts": @"section_app",
        @"k_wall": @"section_app", @"k_wall_visible": @"section_app",
            @"k_globaltheme": @"section_app",
            @"k_advanced": @"section_profile",
            @"k_title": @"section_profile",
            @"k_logs": @"section_manage",
            @"k_log_export": @"section_manage",
            @"k_log_clear": @"section_manage",
            @"n_flat": @"section_notifications",
            @"fk_clearcache": @"section_manage",
            @"n_schedule": @"section_manage",
            @"k_notify": @"section_manage",
            @"n_check": @"section_manage",
            @"n_report": @"section_manage",
            @"k_latest": @"section_feed",
            @"k_hide_cta": @"section_feed",
            @"k_best_play": @"section_play",
            @"k_plate": @"section_profile",
            @"k_titlefont": @"section_profile",
            @"k_titlemode": @"section_profile",
            @"k_titleshine": @"section_profile",
            @"k_fall": @"section_app",
            @"k_welcome": @"section_manage",
            @"k_countfeed": @"section_manage",
            @"k_countgrey": @"section_manage",
            @"n_reset": @"section_manage",
        };
        palette = @{
            @"section_download": [UIColor colorWithRed:24/255. green:119/255. blue:242/255. alpha:1],
            @"section_reels": [UIColor colorWithRed:222/255. green:52/255. blue:120/255. alpha:1],
            @"section_story": [UIColor colorWithRed:144/255. green:81/255. blue:217/255. alpha:1],
            @"section_feed": [UIColor colorWithRed:24/255. green:119/255. blue:242/255. alpha:1],
            @"section_hide": [UIColor colorWithRed:223/255. green:117/255. blue:27/255. alpha:1],
            @"section_comments": [UIColor colorWithRed:13/255. green:147/255. blue:160/255. alpha:1],
            @"section_profile": [UIColor colorWithRed:144/255. green:81/255. blue:217/255. alpha:1],
            @"section_confirm": [UIColor colorWithRed:19/255. green:157/255. blue:102/255. alpha:1],
            @"section_app": [UIColor colorWithRed:89/255. green:87/255. blue:199/255. alpha:1],
            @"k_telegram": [UIColor colorWithRed:0.12 green:0.61 blue:0.88 alpha:1],
            @"fk_about": [UIColor colorWithRed:24/255. green:119/255. blue:242/255. alpha:1],
            @"fk_quit": [UIColor colorWithRed:219/255. green:65/255. blue:67/255. alpha:1],
            @"fk_author": [UIColor colorWithRed:89/255. green:87/255. blue:199/255. alpha:1],
            @"fk_donate": [UIColor colorWithRed:222/255. green:52/255. blue:120/255. alpha:1],
            @"fk_plus": [UIColor colorWithRed:24/255. green:119/255. blue:242/255. alpha:1],
            @"fk_lem": [UIColor colorWithRed:144/255. green:81/255. blue:217/255. alpha:1],
            @"section_play": [UIColor colorWithRed:231/255. green:94/255. blue:49/255. alpha:1],
            @"section_privacy": [UIColor colorWithRed:13/255. green:149/255. blue:135/255. alpha:1],

            @"section_logo": [UIColor colorWithRed:38/255. green:103/255. blue:209/255. alpha:1],
            @"section_type": [UIColor colorWithRed:157/255. green:69/255. blue:184/255. alpha:1],
            @"section_glass": [UIColor colorWithRed:10/255. green:143/255. blue:188/255. alpha:1],
            @"section_notifications": [UIColor colorWithRed:224/255. green:64/255. blue:86/255. alpha:1],
            @"section_manage": [UIColor colorWithRed:91/255. green:105/255. blue:126/255. alpha:1],
            @"fk_license": [UIColor colorWithRed:89/255. green:87/255. blue:199/255. alpha:1],
            @"fk_notices": [UIColor colorWithRed:13/255. green:147/255. blue:160/255. alpha:1],
        };
    });
    return palette[parents[key] ?: key] ?: FK3VNAccent();
}

#include "K37Brand.inc"

UIImage *K37ProductMark(void) {
    static UIImage *logo;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSData *bytes=[[NSData alloc] initWithBase64EncodedString:K37PlusMark options:0];
        logo=[[UIImage imageWithData:bytes scale:3] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
        if (!logo) logo=[UIImage systemImageNamed:@"crown.fill"];
    });
    return logo;
}

static UIImage *K37VersionImage(NSString *key) {
    UIImage *mark=K37ProductMark();
    if ([key isEqualToString:@"k_facebook"]) {
        NSData *data=[[NSData alloc] initWithBase64EncodedString:K37FBMark options:0];
        mark=[UIImage imageWithData:data];
    }
    if (!mark) return nil;
    UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(27,27)];
    UIImage *tile=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){
        [mark drawInRect:CGRectMake(0,0,27,27)];
    }];
    return [tile imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}
UIImage *FK3VNMenuIcon(NSString *key) {
    static NSDictionary<NSString *, NSString *> *specs;
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cache = [NSMutableDictionary dictionary];
        specs = @{
            @"fk_license": @"doc.text.fill",
            @"fk_notices": @"books.vertical.fill",
            @"section_download": @"arrow.down.circle.fill",
            @"section_reels": @"play.rectangle.fill",
            @"section_story": @"clock.fill",
            @"section_feed": @"newspaper.fill",
            @"section_hide": @"eye.slash.fill",
            @"section_comments": @"bubble.left.and.bubble.right.fill",
            @"section_profile": @"person.crop.circle.fill",
            @"section_confirm": @"checkmark.shield.fill",
            @"section_app": @"paintbrush.fill",
            @"k_telegram": @"paperplane.fill",
            @"k_permission": @"bell.circle.fill",
            @"k_bundleid": @"app.badge.fill",
            @"k_signing": @"signature",
            @"k_service": @"puzzlepiece.extension.fill",
            @"k_bridge": @"link",
            @"k_share": @"key.fill",
            @"k_ents": @"list.bullet.rectangle.fill",
            @"k_test_push": @"bell.badge.fill",
            @"k_photo_access": @"photo.on.rectangle",
            @"k_push": @"checkmark.shield.fill",
            @"k_notify_export": @"square.and.arrow.up.fill",
            @"k_hide_reels": @"rectangle.slash.fill",
            @"k_hide_seek": @"slider.horizontal.3",
            @"k_focus": @"music.note",
            @"k_control": @"play.circle.fill",
            @"k_video_hd": @"video.fill",
            @"k_nav": @"rectangle.topthird.inset.filled",
            @"k_browser": @"safari.fill",
            @"k_os": @"iphone",
            @"k_calls": @"phone.down.fill",
            @"k_mark": @"eye.circle.fill",
            @"k_groups": @"person.3.fill",
            @"k_pages": @"flag.fill",
            @"k_fonts": @"textformat",
            @"k_theme_buttons": @"paintpalette.fill",
            @"k_gallery": @"paintpalette.fill", @"k_hearts": @"crown.fill",
            @"k_wall": @"photo.on.rectangle.angled", @"k_wall_visible": @"sun.max.fill",
            @"k_globaltheme": @"photo.fill",
            @"k_advanced": @"slider.horizontal.3",
            @"k_title": @"rosette",
            @"k_version": @"sparkles",
            @"k_facebook": @"app.fill",
            @"k_ios": @"gearshape.fill",
            @"k_device": @"iphone",
            @"k_logs": @"doc.text.fill",
            @"k_log_export": @"square.and.arrow.up",
            @"k_log_clear": @"trash.fill",
            @"fk_about": @"info.circle.fill",
            @"fk_quit": @"power",
            @"download_video": @"video.fill",
            @"download_reels": @"play.rectangle.fill",
            @"download_story": @"clock.fill",
            @"long_press_download": @"hand.tap.fill",
            @"fk_downloadquality": @"slider.horizontal.3",
            @"fk_manager": @"tray.full.fill",
            @"block_ads": @"nosign",
            @"hide_pymk": @"person.crop.circle.badge.minus",
            @"hide_group_suggestions": @"person.3.fill",
            @"hide_suggested_reels": @"film.fill",
            @"video_auto_advance": @"forward.end.fill",
            @"anonymous_stories": @"eye.slash.fill",
            @"fk_noautonext": @"pause.circle.fill",
            @"fk_nomainstories": @"rectangle.topthird.inset.filled",
            @"fk_nostories": @"rectangle.stack.fill",
            @"fk_nostorypymk": @"person.2.fill",
            @"confirm_like": @"hand.thumbsup.fill",
            @"confirm_comment": @"bubble.left.fill",
            @"confirm_share": @"arrowshape.turn.up.right.fill",
            @"confirm_follow": @"person.crop.circle.badge.checkmark",
            @"confirm_friend_request": @"person.badge.plus",
            @"confirm_message": @"paperplane.fill",
            @"confirm_report": @"flag.fill",
            @"confirm_post": @"square.and.pencil",
            @"fk_reelscinema": @"arrow.up.left.and.arrow.down.right",
            @"fk_overlay": @"eye.slash.fill",
            @"fk_reelspip": @"pip",
            @"fk_lemspeed": @"speedometer",
            @"fk_noreelssearchbar": @"magnifyingglass",
            @"fk_noreelsfollow": @"person.crop.circle.badge.minus",
            @"fk_noreelsrecommended": @"sparkles",
            @"fk_noreelscards": @"rectangle.stack.fill",
            @"fk_noautorefresh": @"arrow.clockwise",
            @"fk_fakeverified": @"checkmark.seal.fill",
            @"fk_fakeverifiedcolor": @"paintpalette.fill",
            @"fk_fakefollowers": @"person.2.fill",
            @"fk_fakefollowercount": @"person.3.fill",
            @"fk_fakefollowingcount": @"person.fill.checkmark",
            @"fk_lemownname": @"person.crop.circle.fill",
            @"fk_hideupgrades": @"arrow.up.circle.fill",
            @"fk_hidemeta": @"square.grid.2x2.fill",
            @"fk_norecs": @"sparkles",
            @"fk_nosuggestedpages": @"flag.fill",
            @"fk_nothreads": @"at",
            @"fk_nosurveys": @"chart.bar.fill",
            @"fk_noailabels": @"wand.and.stars",
            @"fk_noseenposts": @"eye.slash.fill",
            @"fk_lemwords": @"textformat.abc",
            @"fk_keepfeedposition": @"bookmark.fill",
            @"fk_allcomments": @"text.bubble.fill",
            @"fk_nocommentbanner": @"bag.fill",
            @"fk_nocommentemojibar": @"face.smiling.fill",
            @"fk_appicon": @"app.fill",
            @"fk_clearcache": @"trash.fill",
            @"fk_oled": @"moon.fill",
            @"fk_dividers": @"line.horizontal.3",
            @"fk_author": @"person.fill",
            @"fk_donate": @"heart.fill",
            @"fk_plus": @"hand.thumbsup.fill",
            @"fk_lem": @"wand.and.stars",
            @"section_play": @"play.circle.fill",
            @"section_privacy": @"hand.raised.fill",

            @"section_logo": @"textformat.alt",
            @"section_type": @"textformat.size",
            @"section_glass": @"square.stack.3d.up.fill",
            @"section_notifications": @"bell.badge.fill",
            @"section_manage": @"wrench.and.screwdriver.fill",
            @"n_bg": @"play.rectangle.fill",
            @"n_hdr": @"sun.max.fill",
            @"n_hd": @"photo.fill",
            @"n_links": @"link",
            @"n_newest": @"arrow.up.circle.fill",
            @"n_flat": @"list.bullet.rectangle",
            @"n_notice": @"bell.slash.fill",
            @"n_nameshine": @"sparkles",
            @"n_logoshine": @"sparkles",
            @"n_tabs": @"rectangle.bottomthird.inset.filled",
            @"n_buttons": @"circle.grid.2x2.fill",
            @"n_composer": @"bubble.left.fill",
            @"n_glassreels": @"playpause.fill",
            @"n_cards": @"rectangle.stack.fill",
            @"n_history": @"clock.arrow.circlepath",
            @"n_metrics": @"chart.bar.fill",
            @"n_market": @"cart.fill",
            @"n_schedule": @"calendar.badge.clock",

            @"n_frame": @"person.crop.circle",
            @"n_namefont": @"textformat",
            @"n_namemode": @"paintpalette.fill",
            @"n_namehex": @"eyedropper",
            @"n_badgehex": @"paintbrush.fill",
            @"n_tick": @"checkmark.circle.fill",
            @"n_size": @"arrow.up.left.and.arrow.down.right",
            @"n_lift": @"arrow.up.and.down",
            @"n_symbol": @"star.fill",
            @"n_logotext": @"pencil",
            @"n_logofont": @"textformat",
            @"n_logomode": @"paintpalette.fill",
            @"n_logohex": @"eyedropper",
            @"n_font": @"textformat",
            @"n_scale": @"textformat.size",
            @"n_textmode": @"paintpalette.fill",
            @"n_texthex": @"eyedropper",
            @"n_reset": @"arrow.counterclockwise",
            @"k_notify": @"bell.badge.fill",
            @"n_check": @"arrow.triangle.2.circlepath",
            @"n_report": @"doc.text.magnifyingglass",
            @"k_latest": @"clock.arrow.circlepath",
            @"k_hide_cta": @"message.fill",
            @"k_best_play": @"play.rectangle.fill",
            @"k_plate": @"rectangle.fill",
            @"k_titlefont": @"textformat",
            @"k_titlemode": @"paintpalette.fill",
            @"k_titleshine": @"sparkles",
            @"k_fall": @"leaf.fill",
            @"k_welcome": @"book.fill",
            @"k_countfeed": @"chart.bar.fill",
            @"k_countgrey": @"square.grid.2x2.fill",
        };
    });
    if (cache[key]) return cache[key];
    if ([key isEqualToString:@"k_version"] || [key isEqualToString:@"k_facebook"]) {
        UIImage *image=K37VersionImage(key);
        if (image) { cache[key]=image; return image; }
    }
    NSString *name = specs[key];
    UIColor *fill = FK3VNGroupTint(key);
    static NSDictionary<NSString *,UIColor *> *profile;
    static dispatch_once_t profileOnce;
    dispatch_once(&profileOnce,^{
        profile=@{@"fk_fakeverified":UIColor.systemTealColor, @"fk_fakefollowers":UIColor.systemOrangeColor,
            @"fk_fakefollowercount":UIColor.systemPinkColor, @"fk_fakefollowingcount":UIColor.systemIndigoColor,
            @"fk_fakeverifiedcolor":UIColor.systemOrangeColor, @"n_frame":UIColor.systemBlueColor,
            @"k_title":UIColor.systemPinkColor, @"k_advanced":UIColor.systemRedColor,
            @"fk_lemownname":UIColor.systemOrangeColor, @"n_size":UIColor.systemPinkColor,
            @"n_lift":UIColor.systemIndigoColor, @"n_tick":UIColor.systemOrangeColor,
            @"n_symbol":UIColor.systemTealColor};
    });
    fill=profile[key] ?: fill;
    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration
        configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
    UIImage *symbol = [UIImage systemImageNamed:name ?: @"gear" withConfiguration:config];
    if (!symbol) symbol = [UIImage systemImageNamed:@"gear" withConfiguration:config];
    UIImage *glyph = [symbol imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(27,27)];
    UIImage *tile = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [fill setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,27,27) cornerRadius:7] fill];
        CGFloat scale = MIN(1, 18 / MAX(1, MAX(glyph.size.height, glyph.size.width)));
        CGFloat w = glyph.size.width * scale, h = glyph.size.height * scale;
        [glyph drawInRect:CGRectMake((27-w)/2, (27-h)/2, w, h)];
    }];
    cache[key] = [tile imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
    return cache[key];
}

// Hardware model numbers cross-checked with DeviceKit. No network request or persistent ID.
static NSString *FK3VNModelName(void) {
    struct utsname machine = {0};
    if (uname(&machine) != 0) return UIDevice.currentDevice.model;
    NSString *code = [NSString stringWithUTF8String:machine.machine];
    static NSDictionary<NSString *,NSString *> *names;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        names = @{
            @"iPhone8,1": @"iPhone 6s",
            @"iPhone8,2": @"iPhone 6s Plus",
            @"iPhone9,1": @"iPhone 7",
            @"iPhone9,3": @"iPhone 7",
            @"iPhone9,2": @"iPhone 7 Plus",
            @"iPhone9,4": @"iPhone 7 Plus",
            @"iPhone8,4": @"iPhone SE",
            @"iPhone10,1": @"iPhone 8",
            @"iPhone10,4": @"iPhone 8",
            @"iPhone10,2": @"iPhone 8 Plus",
            @"iPhone10,5": @"iPhone 8 Plus",
            @"iPhone10,3": @"iPhone X",
            @"iPhone10,6": @"iPhone X",
            @"iPhone11,2": @"iPhone XS",
            @"iPhone11,4": @"iPhone XS Max",
            @"iPhone11,6": @"iPhone XS Max",
            @"iPhone11,8": @"iPhone XR",
            @"iPhone12,1": @"iPhone 11",
            @"iPhone12,3": @"iPhone 11 Pro",
            @"iPhone12,5": @"iPhone 11 Pro Max",
            @"iPhone12,8": @"iPhone SE (2)",
            @"iPhone13,2": @"iPhone 12",
            @"iPhone13,1": @"iPhone 12 mini",
            @"iPhone13,3": @"iPhone 12 Pro",
            @"iPhone13,4": @"iPhone 12 Pro Max",
            @"iPhone14,5": @"iPhone 13",
            @"iPhone14,4": @"iPhone 13 mini",
            @"iPhone14,2": @"iPhone 13 Pro",
            @"iPhone14,3": @"iPhone 13 Pro Max",
            @"iPhone14,6": @"iPhone SE (3)",
            @"iPhone14,7": @"iPhone 14",
            @"iPhone14,8": @"iPhone 14 Plus",
            @"iPhone15,2": @"iPhone 14 Pro",
            @"iPhone15,3": @"iPhone 14 Pro Max",
            @"iPhone15,4": @"iPhone 15",
            @"iPhone15,5": @"iPhone 15 Plus",
            @"iPhone16,1": @"iPhone 15 Pro",
            @"iPhone16,2": @"iPhone 15 Pro Max",
            @"iPhone17,3": @"iPhone 16",
            @"iPhone17,4": @"iPhone 16 Plus",
            @"iPhone17,1": @"iPhone 16 Pro",
            @"iPhone17,2": @"iPhone 16 Pro Max",
            @"iPhone17,5": @"iPhone 16e",
            @"iPhone18,3": @"iPhone 17",
            @"iPhone18,1": @"iPhone 17 Pro",
            @"iPhone18,2": @"iPhone 17 Pro Max",
            @"iPhone18,4": @"iPhone Air",
            @"iPhone18,5": @"iPhone 17e",
        };
    });
    return names[code] ?: (code.length ? code : UIDevice.currentDevice.model);
}

NSDictionary<NSString *,NSString *> *K37DeviceValues(void) {
    NSString *app = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    if (![app isKindOfClass:NSString.class] || !app.length)
        app = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"];
    UIDevice *device = UIDevice.currentDevice;
    return @{@"k_version":FBP_VERSION, @"k_facebook":app.length ? app : @"—",
             @"k_ios":device.systemVersion, @"k_device":FK3VNModelName()};
}

// A confirmed quit first asks the system for a normal Home transition.
// Do not exit in the foreground, if the transition failed, or after a quick return.
static id fkQuitObserver;
static NSUInteger fkQuitGeneration;
static void FKCancelQuit(void) {
    if (fkQuitObserver) [NSNotificationCenter.defaultCenter removeObserver:fkQuitObserver];
    fkQuitObserver = nil;
    ++fkQuitGeneration;
}
static void FKQuitUnavailable(UIViewController *host) {
    if (!host.viewIfLoaded.window || host.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:FK3VNL(@"fk_quit")
        message:FK3VNL(@"quit_manual") preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [host presentViewController:alert animated:YES completion:nil];
}
void FK3VNCloseFacebook(UIViewController *source) {
    if (!source || !NSThread.isMainThread || fkQuitObserver) return;
    [source dismissViewControllerAnimated:YES completion:^{
        UIApplication *app = UIApplication.sharedApplication;
        SEL suspend = NSSelectorFromString(@"suspend");
        NSMethodSignature *method = [app methodSignatureForSelector:suspend];
        if (app.applicationState!=UIApplicationStateActive) return;
        if (![app respondsToSelector:suspend] || method.numberOfArguments!=2 || method.methodReturnType[0]!='v') {
            FKQuitUnavailable(source);
            return;
        }
        const NSUInteger generation = ++fkQuitGeneration;
        const NSTimeInterval started = NSProcessInfo.processInfo.systemUptime;
        fkQuitObserver = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification
            object:app queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
                if (generation!=fkQuitGeneration) return;
                FKCancelQuit();
                NSTimeInterval delta = NSProcessInfo.processInfo.systemUptime - started;
                if (delta>2.5 || app.applicationState!=UIApplicationStateBackground) return;
                for (UIScene *scene in app.connectedScenes) {
                    if (scene.activationState==UISceneActivationStateForegroundActive ||
                        scene.activationState==UISceneActivationStateForegroundInactive) return;
                }
                exit(EXIT_SUCCESS);
            }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2500*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            if (generation!=fkQuitGeneration) return;
            FKCancelQuit();
            if (app.applicationState==UIApplicationStateActive) FKQuitUnavailable(source);
        });
        @try { ((void(*)(id,SEL))objc_msgSend)(app,suspend); }
        @catch (__unused NSException *e) { FKCancelQuit(); FKQuitUnavailable(source); }
    }];
}
