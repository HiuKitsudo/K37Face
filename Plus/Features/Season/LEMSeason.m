#import "K37LayoutMetrics.h"
#import "K37Gallery.h"
#import "K37WallpaperController.h"
#import "K37HomeView.h"
// See LEMSeason.h. Where the ground goes is decided in FBPOLEDHooks.xm, which already
// knows every dark surface of the app.

#import "LEMSeason.h"
#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPTrace.h"

#import <ImageIO/ImageIO.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

#include "LEMSeasonArt.inc"

NSArray<NSString *> *LEMSeasons(void) { 
    return @[ @"tetdo", @"tetxanh", @"tetdao", @"sen", @"cauvong", @"oaihuong", @"thienha", @"keobong", @"hoanghon", @"cucquang", @"neon", @"hoangkim", @"xuan", @"ha", @"thu", @"dong" ];
}

static NSString *gTheme; // nil: off
static CGFloat gShade = 0.4;

/// By the months people in Vietnam count them.
static NSString *lemByCalendar(void) {
    NSInteger month = [NSCalendar.currentCalendar component:NSCalendarUnitMonth fromDate:NSDate.date];
    if (month >= 2 && month <= 4) return @"xuan";
    if (month >= 5 && month <= 7) return @"ha";
    if (month >= 8 && month <= 10) return @"thu";
    return @"dong";
}

/// As it stands in Settings. nil: off.
static NSString *lemPicked(void) {
    if (FBPEnabled(@"k37.globalTheme")) return K37PaletteName();
    NSString *wanted = [FBPPrefs.shared stringForKey:FBPKeyLemSeason];
    if ([wanted isEqualToString:@"auto"]) return lemByCalendar();
    return wanted && [LEMSeasons() containsObject:wanted] ? wanted : nil;
}

BOOL LEMSeasonRefresh(void) {
    NSString *theme = lemPicked();
    CGFloat shade = 1 - MIN(MAX([FBPPrefs.shared doubleForKey:FBPKeyLemSeasonClear], 0.2), 0.82);
    BOOL global=FBPEnabled(@"k37.globalTheme");
    if (global) shade=K37WallShade();
    static NSString *lastWall;
    NSString *wall=global ? [NSString stringWithFormat:@"%@:%d:%@",
        [FBPPrefs.shared stringForKey:@"k37.wall.revision"],FBPEnabled(@"k37.wall.photo"),[FBPPrefs.shared stringForKey:@"k37.palette"]] : @"";
    BOOL changedWall=![wall isEqualToString:lastWall];
    lastWall=wall;
    BOOL other = !(theme == gTheme || [theme isEqualToString:gTheme]) || (theme && fabs(shade - gShade) > 0.004);
    gTheme = theme;
    gShade = shade;
    return other || changedWall;
}

NSString *LEMSeasonTheme(void) { return gTheme; }
NSString *LEMSeasonNow(void) { return lemPicked() ?: K37PaletteName(); }
CGFloat LEMSeasonShade(void) { return gShade; }

UIColor *LEMSeasonBarColor(void) {
    if (FBPEnabled(@"k37.globalTheme")) return K37BarTone();
    static NSDictionary<NSString *, UIColor *> *colors;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        // Coloured enough not to be taken for one of Facebook's greys again.
        colors = @{ @"xuan" : [UIColor colorWithRed:0.17 green:0.09 blue:0.18 alpha:1],
                    @"ha"   : [UIColor colorWithRed:0.03 green:0.14 blue:0.23 alpha:1],
                    @"thu"  : [UIColor colorWithRed:0.18 green:0.08 blue:0.10 alpha:1],
                    @"dong" : [UIColor colorWithRed:0.04 green:0.08 blue:0.19 alpha:1],
                    @"tetdo"    : [UIColor colorWithRed:0.24 green:0.04 blue:0.05 alpha:1],
                    @"tetxanh"  : [UIColor colorWithRed:0.03 green:0.08 blue:0.24 alpha:1],
                    @"tetdao"   : [UIColor colorWithRed:0.22 green:0.09 blue:0.18 alpha:1],
                    @"sen"      : [UIColor colorWithRed:0.26 green:0.06 blue:0.17 alpha:1],
                    @"cauvong"  : [UIColor colorWithRed:0.13 green:0.09 blue:0.32 alpha:1],
                    @"oaihuong" : [UIColor colorWithRed:0.17 green:0.10 blue:0.33 alpha:1],
                    @"thienha"  : [UIColor colorWithRed:0.08 green:0.04 blue:0.22 alpha:1],
                    @"keobong"  : [UIColor colorWithRed:0.20 green:0.15 blue:0.34 alpha:1],
                    @"hoanghon" : [UIColor colorWithRed:0.22 green:0.08 blue:0.22 alpha:1],
                    @"cucquang" : [UIColor colorWithRed:0.03 green:0.07 blue:0.20 alpha:1],
                    @"neon"     : [UIColor colorWithRed:0.09 green:0.04 blue:0.22 alpha:1],
                    @"hoangkim" : [UIColor colorWithRed:0.13 green:0.09 blue:0.03 alpha:1] };
    });
    return colors[LEMSeasonNow()];
}

#pragma mark - Colours

// Up to six each; none is black, so a nought ends the row.
typedef struct { const char *name; uint32_t fill[6], edge[6], tint, flow[6]; } LEMSeasonColours;

// White words stand on the three of a filled button, so none of them is pale.
static const LEMSeasonColours kColours[] = {
    { "tetdo",    { 0xEF6A3A, 0xDD2A24, 0x9C0F1A }, { 0xFFF3C0, 0xFFC83D, 0xFF7A4A, 0xFFD970 }, 0xFFE08A, { 0xFFD75A, 0xFFF3C0, 0xFF9A3D, 0xFFC83D } },
    { "tetxanh",  { 0x5E9CF2, 0x2F6FE0, 0x123C9E }, { 0xFFF3C0, 0xFFD257, 0xFF9DC4, 0xFFE48A }, 0xFFE9A8, { 0xFFE48A, 0xFFFFFF, 0xFF9DC4, 0x9CC8FF } },
    { "tetdao",   { 0xF780AC, 0xE8528A, 0xB02A68 }, { 0xFFF0F6, 0xFF9CC0, 0xFFD9A0, 0xFF6FA5 }, 0xFFD3E2, { 0xFF9DC2, 0xFFF0F6, 0xFFD58A, 0xFF7FAE } },
    { "sen",      { 0xF77FB0, 0xE84A90, 0xA31F62 }, { 0xFFF3F8, 0xFF9CC4, 0xFFD3E2, 0xFF6FA8 }, 0xFFD3E2, { 0xFF9CC4, 0xFFFFFF, 0xFFC4DC, 0xFF7FB4 } },
    { "cauvong",  { 0xE8465C, 0xE0822A, 0xC79A10, 0x28A860, 0x2F86D8, 0x8252E6 }, { 0xFF5A6E, 0xFFE04A, 0x4FE08A, 0x4FB4FF, 0xA77BFF }, 0xFFFFFF, { 0xFF5A6E, 0xFF9F43, 0xFFE04A, 0x4FE08A, 0x4FB4FF, 0xC79BFF } },
    { "oaihuong", { 0xA67CF0, 0x8456DC, 0x4F2AA0 }, { 0xF3E6FF, 0xC79BFF, 0xFFC4E4, 0xA77BFF }, 0xE0CCFF, { 0xD9B8FF, 0xFFFFFF, 0xB98CF5, 0xFFC4E4 } },
    { "thienha",  { 0x8A6AF5, 0x6A3FD8, 0x2A1F8A }, { 0xFFFFFF, 0xB8A0FF, 0xFF9AE0, 0x8AC4FF }, 0xD3CCFF, { 0xB8D0FF, 0xFFFFFF, 0xFF9AE0, 0x8A9AFF } },
    { "keobong",  { 0xF27DBE, 0xCC64C0, 0x7463D6 }, { 0xFFFFFF, 0xFFC4E4, 0xA9D0FF, 0xD9B8FF }, 0xFFE0F2, { 0xFF9FD0, 0xFFFFFF, 0x9FCBFF, 0xD9B8FF } },
    { "hoanghon", { 0xF58A46, 0xEE4F68, 0x7A2A8A }, { 0xFFF3B8, 0xFF9A4A, 0xFF7AB0, 0xFFD98A }, 0xFFE0B0, { 0xFFD98A, 0xFFFFFF, 0xFF9A6A, 0xFF7AB0 } },
    { "cucquang", { 0x2FB89E, 0x2486CC, 0x5A3FD0 }, { 0xE6FFFA, 0x4AF0C0, 0xB07BFF, 0x7FD8FF }, 0xA8FFE6, { 0x5CFFD0, 0xA8D8FF, 0xC58AFF, 0x5AC8FF } },
    { "neon",     { 0xE057E8, 0xB02FE0, 0x3F1FB0 }, { 0x8AF2FF, 0xFF3DF0, 0x28E0FF, 0xFF8AF7 }, 0x8AF2FF, { 0x28E0FF, 0xFF8AF7, 0x8A7AFF, 0xFF3DF0 } },
    { "hoangkim", { 0xD9A02E, 0xB87A12, 0x6B3F06 }, { 0xFFF6CF, 0xFFC83D, 0xC98412, 0xFFE48A }, 0xFFE08A, { 0xFFD75A, 0xFFF6CF, 0xD99A2A, 0xFFE48A } },
    { "xuan",     { 0xF780AC, 0xF25591, 0xC42A6B }, { 0xFFF0F6, 0xFF9CC0, 0xFFD9A0, 0xFF6FA5 }, 0xFFC2D8, { 0xFF8FB8, 0xFFE0EC, 0xFFC98A, 0xFF6FA5 } },
    { "ha",       { 0x35B4E8, 0x1A8CDC, 0x1262C8 }, { 0xFFF3A8, 0x7FF0FF, 0x2F9DFF, 0xA5FBEA }, 0xA6F2FF, { 0x35DDFF, 0xA5FBEA, 0xFFE36B, 0x4C9DFF } },
    { "thu",      { 0xF28A34, 0xE0601E, 0xAD2F1A }, { 0xFFF0B0, 0xFFB13D, 0xE2491F, 0xFFD36B }, 0xFFD596, { 0xFF9A3D, 0xFFE08A, 0xFF6A3D, 0xF2B04A } },
    { "dong",     { 0x6A9CF0, 0x4A80DC, 0x3558C4 }, { 0xFFFFFF, 0xB9DCFF, 0x7FA8FF, 0xFFFFFF }, 0xD6EBFF, { 0xBFE9FF, 0xFFFFFF, 0x8FB8FF, 0xE0D2FF } },
};

static const LEMSeasonColours *lemColours(NSString *theme) {
    for (size_t at = 0; at < sizeof(kColours) / sizeof(kColours[0]); at++) if ([theme isEqualToString:@(kColours[at].name)]) return &kColours[at];
    return &kColours[0];
}

static UIColor *lemRGB(uint32_t rgb) {
    return [UIColor colorWithRed:((rgb >> 16) & 255) / 255.0 green:((rgb >> 8) & 255) / 255.0 blue:(rgb & 255) / 255.0 alpha:1];
}

static NSArray<UIColor *> *lemRow(const uint32_t *all) {
    NSMutableArray *row = [NSMutableArray array];
    for (int at = 0; at < 6 && all[at]; at++) [row addObject:lemRGB(all[at])];
    return row;
}

// The 16 illustrated seasons use their original ramps. The 19 K37 styles
// have distinct palettes, even when they share a particle asset or season.
static BOOL controlsEnabled;
static NSUInteger currentStyle;
static UIColor *brightInk,*deepInk;
static NSArray<UIColor *> *buttonRamp,*borderRamp;
static UIColor *K37Mix(UIColor *a,UIColor *b,CGFloat t) {
    CGFloat r=0,g=0,b1=0,r2=0,g2=0,b2=0;
    [a getRed:&r green:&g blue:&b1 alpha:NULL]; [b getRed:&r2 green:&g2 blue:&b2 alpha:NULL];
    return [UIColor colorWithRed:r+(r2-r)*t green:g+(g2-g)*t blue:b1+(b2-b1)*t alpha:1];
}
static void K37LoadControls(void) {
    controlsEnabled=FBPEnabled(FBPKeyLemSeasonButtons);
    currentStyle=K37CurrentStyle();
    brightInk=currentStyle<19 ? K37Accent(YES) : lemRGB(lemColours(K37PaletteName())->tint);
    deepInk=K37Accent(NO);
    buttonRamp=@[K37Mix(deepInk,brightInk,.29),deepInk,K37Mix(deepInk,UIColor.blackColor,.25)];
    borderRamp=@[K37Mix(brightInk,UIColor.whiteColor,.38),brightInk,K37Mix(deepInk,brightInk,.48),brightInk];
}
BOOL K37ThemeControlsEnabled(void) {
    static dispatch_once_t once;
    dispatch_once(&once,^{
        K37LoadControls();
        [NSNotificationCenter.defaultCenter addObserverForName:FBPSettingsDidChangeNotification object:nil
            queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){ K37LoadControls(); }];
    });
    return controlsEnabled;
}
UIColor *K37ControlInk(UITraitCollection *traits) {
    K37ThemeControlsEnabled();
    return traits.userInterfaceStyle==UIUserInterfaceStyleLight ? deepInk : brightInk;
}
BOOL K37IsFacebookBlue(UIColor *color,UITraitCollection *traits) {
    if (![color isKindOfClass:UIColor.class]) return NO;
    CGFloat r=0,g=0,b=0,a=0;
    UIColor *shown=traits ? [color resolvedColorWithTraitCollection:traits] : color;
    if (![shown getRed:&r green:&g blue:&b alpha:&a]) return NO;
    return K37BlueComponents(r,g,b,a);
}
NSArray<UIColor *> *LEMSeasonFill(NSString *theme) {
    K37ThemeControlsEnabled();
    if (currentStyle<19 && [theme isEqualToString:K37PaletteName()]) return buttonRamp;
    return lemRow(lemColours(theme)->fill);
}
NSArray<UIColor *> *LEMSeasonEdge(NSString *theme) {
    K37ThemeControlsEnabled();
    if (currentStyle<19 && [theme isEqualToString:K37PaletteName()]) return borderRamp;
    return lemRow(lemColours(theme)->edge);
}
UIColor *LEMSeasonTint(NSString *theme) { return lemRGB(lemColours(theme)->tint); }
NSArray<UIColor *> *LEMSeasonFlow(NSString *theme) {
    if (!theme || (K37CurrentStyle()<19 && [theme isEqualToString:K37PaletteName()]))
        return @[K37Accent(YES), UIColor.whiteColor, K37Accent(YES)];
    return lemRow(lemColours(theme)->flow);
}

NSString *LEMModeNow(NSString *mode) { return [mode isEqualToString:@"theme"] ? [@"theme." stringByAppendingString:LEMSeasonNow()] : mode; }

UIImage *LEMSeasonArt(NSString *name) {
    static NSCache<NSString *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 20; });
    UIImage *image = [cache objectForKey:name];
    if (image) return image;
    NSString *written = LEMSeasonArtBase64(name);
    if (!written) return nil;
    NSData *data = [[NSData alloc] initWithBase64EncodedString:written options:0];
    image = data ? [UIImage imageWithData:data scale:3] : nil;
    if (image) [cache setObject:image forKey:name];
    else FBPTraceLine(@"season · %@ could not be read", name);
    return image;
}

UIImage *LEMSeasonThumb(NSString *name, NSInteger dots) {
    static NSCache<NSString *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 64; });
    NSString *key = [NSString stringWithFormat:@"%@ %ld", name, (long)dots];
    UIImage *image = [cache objectForKey:key];
    if (image) return image;
    NSString *written = LEMSeasonArtBase64(name);
    NSData *data = written ? [[NSData alloc] initWithBase64EncodedString:written options:0] : nil;
    CGImageSourceRef source = data ? CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL) : NULL;
    if (!source) return nil;
    CGImageRef small = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)@{
        (__bridge id)kCGImageSourceCreateThumbnailFromImageAlways : @YES, (__bridge id)kCGImageSourceThumbnailMaxPixelSize : @(dots),
        (__bridge id)kCGImageSourceShouldCacheImmediately : @YES });
    CFRelease(source);
    if (!small) return nil;
    image = [UIImage imageWithCGImage:small scale:3 orientation:UIImageOrientationUp];
    CGImageRelease(small);
    [cache setObject:image forKey:key];
    return image;
}

#pragma mark - The ground

static const void *kGround = &kGround;

@interface LEMSeasonGround : CALayer
@property (nonatomic) BOOL bar;
@property (nonatomic, strong) CALayer *shade;
@property (nonatomic, copy) NSString *season;
@end
@implementation LEMSeasonGround
@end

static NSHashTable<UIView *> *lemGrounds(void) {
    static NSHashTable<UIView *> *views;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ views = [NSHashTable weakObjectsHashTable]; });
    return views;
}

BOOL LEMSeasonHasGround(UIView *view) { return objc_getAssociatedObject(view, kGround) != nil; }
BOOL LEMSeasonGroundIsBar(UIView *view) { return ((LEMSeasonGround *)objc_getAssociatedObject(view, kGround)).bar; }

void LEMSeasonFitGround(UIView *view) {
    LEMSeasonGround *ground = objc_getAssociatedObject(view, kGround);
    if (!ground) return;
    CGRect box = view.bounds;
    CGRect slice = CGRectMake(0, 0, 1, 1);
    CGFloat tall = view.window.bounds.size.height;
    BOOL part = NO;
    if (tall > 1) {
        // The part of the picture that belongs where this stands on the screen, so that all
        // of them make one picture. Pages as well: that of the feed begins fifteen points
        // down, and its picture did not meet the one of the header (1.1.22). What hangs over
        // the upper edge shows the foot of the picture otherwise (pulled down to refresh).
        // The viewport starts at bounds.origin, not at the start of scroll content.
        CGFloat top = [view convertPoint:box.origin toView:view.window].y;
        part = top < tall * 0.98; // not there yet: a page about to come up from below
        if (part) slice = CGRectMake(0, top / tall, 1, box.size.height / tall);
    }
    NSString *gravity = part ? kCAGravityResize : kCAGravityResizeAspectFill;
    if (CGRectEqualToRect(ground.frame, box) && fabs(ground.contentsRect.origin.y - slice.origin.y) < 0.0005 &&
        fabs(ground.contentsRect.size.height - slice.size.height) < 0.0005 && [ground.contentsGravity isEqualToString:gravity] && ground.superlayer == view.layer) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (ground.superlayer != view.layer) [view.layer insertSublayer:ground atIndex:0];
    ground.frame = box;
    ground.contentsRect = slice;
    ground.contentsGravity = gravity;
    ground.shade.frame = CGRectMake(0, 0, box.size.width, box.size.height);
    ground.cornerRadius = view.layer.cornerRadius;
    ground.maskedCorners = view.layer.maskedCorners;
    [CATransaction commit];
}

void LEMSeasonLayGround(UIView *view, BOOL bar) {
    if (!gTheme || LEMSeasonHasGround(view)) return;
    UIImage *picture = FBPEnabled(@"k37.globalTheme") ? K37Wallpaper() :
        LEMSeasonArt([@"bg-" stringByAppendingString:gTheme]);
    if (!picture) return;
    LEMSeasonGround *ground = [LEMSeasonGround layer];
    ground.bar = bar;
    ground.season = gTheme;
    ground.zPosition = -1000; // behind whatever is put in later, wherever that goes
    ground.masksToBounds = YES;
    ground.contents = (__bridge id)picture.CGImage;
    ground.contentsScale = picture.scale;
    CALayer *shade = [CALayer layer];
    // All the darkness there is between the picture and the words.
    shade.backgroundColor = [UIColor colorWithRed:0.02 green:0.02 blue:0.05 alpha:gShade].CGColor;
    [ground addSublayer:shade];
    ground.shade = shade;
    objc_setAssociatedObject(view, kGround, ground, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [lemGrounds() addObject:view];
    LEMSeasonFitGround(view);
    static int told;
    if (told < 24) {
        told++;
        FBPTraceLine(@"season · ground%@ on %@ %@", bar ? @" (bar)" : @"", NSStringFromClass(view.class), NSStringFromCGRect([view convertRect:view.bounds toView:nil]));
    }
}

void K37RefreshVisibleGrounds(UIImage *image) {
    if (!image.CGImage || !gTheme || !FBPEnabled(@"k37.globalTheme")) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *view in lemGrounds().allObjects) {
        LEMSeasonGround *ground=objc_getAssociatedObject(view,kGround);
        ground.contents=(__bridge id)image.CGImage;
        ground.contentsScale=image.scale;
    }
    [CATransaction commit];
}

void LEMSeasonFitGrounds(void) {
    for (UIView *view in lemGrounds().allObjects) if (view.window) LEMSeasonFitGround(view);
}

void LEMSeasonDropGround(UIView *view) {
    CALayer *ground = objc_getAssociatedObject(view, kGround);
    if (!ground) return;
    [ground removeFromSuperlayer];
    objc_setAssociatedObject(view, kGround, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [lemGrounds() removeObject:view];
}

void LEMSeasonDropGrounds(void) {
    for (UIView *view in lemGrounds().allObjects) {
        [(CALayer *)objc_getAssociatedObject(view, kGround) removeFromSuperlayer];
        objc_setAssociatedObject(view, kGround, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [lemGrounds() removeAllObjects];
}

#pragma mark - What falls

@interface LEMSeasonSky : UIView
@end
@implementation LEMSeasonSky
+ (Class)layerClass { return CAEmitterLayer.class; }
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event { return nil; }
@end

static __weak LEMSeasonSky *gSky;

static void lemClearSky(LEMSeasonSky *sky, NSTimeInterval seconds) {
    [UIView animateWithDuration:seconds animations:^{ sky.alpha = 0; } completion:^(BOOL done) { [sky removeFromSuperview]; }];
}

static CAEmitterCell *lemPiece(NSString *season, int kind, CGFloat height, BOOL weak) {
    UIImage *picture = LEMSeasonArt([NSString stringWithFormat:@"fall-%@%d", season, kind]);
    if (!picture) return nil;
    BOOL rises = [season isEqualToString:@"ha"], snow = [season isEqualToString:@"dong"];
    CAEmitterCell *cell = [CAEmitterCell emitterCell];
    cell.contents = (__bridge id)picture.CGImage;
    cell.contentsScale = picture.scale;
    cell.birthRate = (snow ? 5.5 : 3.6) * (weak ? 0.5 : 1);
    cell.velocity = rises ? 105 : snow ? 92 : 118;
    cell.velocityRange = 40;
    cell.lifetime = (float)(height / cell.velocity + 1.5);
    // From a line the way is told from the line, not from the screen: 0 goes up, half a
    // turn goes down. A quarter, as in 1.1.17, blew all of it sideways.
    cell.emissionLongitude = rises ? 0 : M_PI;
    cell.emissionRange = M_PI / 7;
    cell.xAcceleration = snow ? 1.5 : 3;
    cell.yAcceleration = rises ? -4 : 6;
    cell.scale = snow && kind ? 0.42 : 0.62;
    cell.scaleRange = 0.26;
    cell.spin = rises ? 0 : 0.7;
    cell.spinRange = rises ? 0 : 1.8;
    cell.alphaRange = 0.25;
    cell.color = [UIColor colorWithWhite:1 alpha:0.92].CGColor;
    return cell;
}

void LEMSeasonFall(UIWindow *window) {
    if (!gTheme || !window || !FBPEnabled(FBPKeyLemSeasonFall) || UIAccessibilityIsReduceMotionEnabled()) return;
    NSProcessInfo *phone = NSProcessInfo.processInfo;
    if (phone.lowPowerModeEnabled || phone.thermalState >= NSProcessInfoThermalStateSerious) return;
    static CFTimeInterval last;
    CFTimeInterval now = CACurrentMediaTime();
    if (gSky || now - last < 12) return;
    last = now;
    CGSize size = window.bounds.size;
    LEMSeasonSky *sky = [[LEMSeasonSky alloc] initWithFrame:window.bounds];
    sky.userInteractionEnabled = NO;
    sky.accessibilityElementsHidden = YES;
    sky.backgroundColor = UIColor.clearColor;
    CAEmitterLayer *emitter = (CAEmitterLayer *)sky.layer;
    BOOL rises = [gTheme isEqualToString:@"ha"], weak = phone.physicalMemory < 3500000000ULL;
    emitter.emitterShape = kCAEmitterLayerLine;
    emitter.emitterPosition = CGPointMake(size.width / 2, rises ? size.height + 14 : -14);
    emitter.emitterSize = CGSizeMake(size.width * 1.1, 1);
    emitter.renderMode = kCAEmitterLayerUnordered;
    NSMutableArray *cells = [NSMutableArray array];
    for (int kind = 0; kind < 2; kind++) {
        CAEmitterCell *cell = lemPiece(gTheme, kind, size.height, weak);
        if (cell) [cells addObject:cell];
    }
    emitter.emitterCells = cells;
    emitter.beginTime = now;
    [window addSubview:sky];
    gSky = sky;
    // Nothing new after four seconds; gone at once when he starts to scroll.
    __weak LEMSeasonSky *held = sky;
    __block int ticks = 0;
    NSTimer *watch = [NSTimer timerWithTimeInterval:0.15 repeats:YES block:^(NSTimer *timer) {
        LEMSeasonSky *there = held;
        if (!there) { [timer invalidate]; return; }
        ticks++;
        BOOL scrolls = [NSRunLoop.mainRunLoop.currentMode isEqualToString:UITrackingRunLoopMode];
        if (ticks == 27) ((CAEmitterLayer *)there.layer).birthRate = 0;
        if (scrolls || ticks > 78) { [timer invalidate]; lemClearSky(there, scrolls ? 0.35 : 0.6); }
    }];
    [NSRunLoop.mainRunLoop addTimer:watch forMode:NSRunLoopCommonModes];
}
