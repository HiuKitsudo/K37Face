#import "K37LayoutMetrics.h"
#import "K37WallpaperController.h"
#import "FK3VNUIUtils.h"
#import "K37HomeView.h"
#import "K37Gallery.h"
#import "LEMSeason.h"
#import "FK3VNL10n.h"
#import "FBPPrefs.h"
#import <QuartzCore/QuartzCore.h>

typedef struct { int sky, dusk, glow, ridge, light, ink; } K37Palette;
static const K37Palette themes[] = {
    {0x18205A,0x7851DB,0x61E6DF,0x241451,0xC5B3FF,0x6340CB},
    {0x102C44,0x137CB5,0x71E3FF,0x073151,0x74D9FF,0x006FA7},
    {0x4A1B48,0xCC4779,0xFFC184,0x5D1844,0xFFA7C8,0xB5225C},
    {0x192B2D,0x097E70,0xB4ED85,0x073D3D,0x71E7BB,0x00785C},
    {0x412344,0xD55E4C,0xFFDB68,0x662441,0xFFB391,0xB64324},
    {0x1C2340,0x5A698C,0xE0E9FF,0x111729,0xBCCFFD,0x425579},
    {0x14151C,0x202028,0xCACDD8,0x4F566E,0xCACDD8,0x4F566E},
    {0x102342,0x111622,0x8DB7FF,0x284FA4,0x8DB7FF,0x284FA4},
    {0x441B28,0x190E18,0xFFABB6,0x922D49,0xFFABB6,0x922D49},
    {0xF3E4D2,0xFFFAF4,0xF2C89F,0x8A5336,0xF2C89F,0x8A5336},
    {0x431B05,0x130E0D,0xFF9E51,0xAE4606,0xFF9E51,0xAE4606},
    {0xFAD2E3,0xFFF1F7,0xFFA5BE,0xB5386D,0xFFA5BE,0xB5386D},
    {0xE9DDFB,0xF9F6FF,0xD6AFFA,0x805CB4,0xD6AFFA,0x805CB4},
    {0xFFD9C4,0xFFF5EF,0xFFB599,0xB4482F,0xFFB599,0xB4482F},
    {0x3E2131,0x160E16,0xFF97C3,0x9C3465,0xFF97C3,0x9C3465},
    {0x231B22,0x100E16,0xF6CC86,0x805B23,0xF6CC86,0x805B23},
    {0x30353F,0x11141B,0xC5D4EA,0x465B7C,0xC5D4EA,0x465B7C},
    {0x123C32,0x061816,0x80E8BC,0x176D58,0x80E8BC,0x176D58},
    {0xF4E6C9,0xFFF9E9,0xE8C585,0x91672C,0xE8C585,0x91672C},
    {0x9C0F1A,0xEF6A3A,0xFFF3C0,0x9C0F1A,0xFFF3C0,0x9C0F1A},
    {0x123C9E,0x5E9CF2,0xFFF3C0,0x123C9E,0xFFF3C0,0x123C9E},
    {0xB02A68,0xF780AC,0xFFF0F6,0xB02A68,0xFFF0F6,0xB02A68},
    {0xA31F62,0xF77FB0,0xFFF3F8,0xA31F62,0xFFF3F8,0xA31F62},
    {0xC79A10,0xE8465C,0x28A860,0xC79A10,0x28A860,0xC79A10},
    {0x4F2AA0,0xA67CF0,0xF3E6FF,0x4F2AA0,0xF3E6FF,0x4F2AA0},
    {0x2A1F8A,0x8A6AF5,0xFFFFFF,0x2A1F8A,0xFFFFFF,0x2A1F8A},
    {0x7463D6,0xF27DBE,0xFFFFFF,0x7463D6,0xFFFFFF,0x7463D6},
    {0x7A2A8A,0xF58A46,0xFFF3B8,0x7A2A8A,0xFFF3B8,0x7A2A8A},
    {0x5A3FD0,0x2FB89E,0xE6FFFA,0x5A3FD0,0xE6FFFA,0x5A3FD0},
    {0x3F1FB0,0xE057E8,0x8AF2FF,0x3F1FB0,0x8AF2FF,0x3F1FB0},
    {0x6B3F06,0xD9A02E,0xFFF6CF,0x6B3F06,0xFFF6CF,0x6B3F06},
    {0xC42A6B,0xF780AC,0xFFF0F6,0xC42A6B,0xFFF0F6,0xC42A6B},
    {0x1262C8,0x35B4E8,0xFFF3A8,0x1262C8,0xFFF3A8,0x1262C8},
    {0xAD2F1A,0xF28A34,0xFFF0B0,0xAD2F1A,0xFFF0B0,0xAD2F1A},
    {0x3558C4,0x6A9CF0,0xFFFFFF,0x3558C4,0xFFFFFF,0x3558C4}
};
enum { K37Count=sizeof(themes)/sizeof(themes[0]) };
static NSUInteger selected(void) {
    NSInteger index=[FBPPrefs.shared stringForKey:@"k37.palette"].integerValue;
    return (index>=0 && index<K37Count) ? (NSUInteger)index : 0;
}
static UIColor *rgb(int c) {
    return [UIColor colorWithRed:((c>>16)&255)/255. green:((c>>8)&255)/255. blue:(c&255)/255. alpha:1];
}
static UIColor *wash(int c, CGFloat intensity, CGFloat base) {
    return [UIColor colorWithRed:base+intensity*((c>>16)&255)/255.
        green:base+intensity*((c>>8)&255)/255. blue:base+intensity*(c&255)/255. alpha:1];
}
UIColor *K37Accent(BOOL dark) {
    K37Palette t=themes[selected()];
    return rgb(dark?t.light:t.ink);
}
UIColor *K37Panel(BOOL dark) {
    K37Palette t=themes[selected()];
    return dark ? [wash(t.dusk,.107,.080) colorWithAlphaComponent:FBPEnabled(@"k37.globalTheme")?.72:.93] : [UIColor.whiteColor colorWithAlphaComponent:.91];
}
// UITableView keeps backgroundView pinned to its viewport, even during bounce.
// Keep the gradient and photo inside that view, never on the scrolling layer.
@interface K37FixedBackdrop : UIView
@property(nonatomic,strong) UIImageView *picture;
@property(nonatomic,strong) UIView *shade;
@property(nonatomic,strong) CAGradientLayer *fade;
@end

@implementation K37FixedBackdrop
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    self.clipsToBounds=YES;
    self.userInteractionEnabled=NO;
    _fade=[CAGradientLayer layer];
    [self.layer addSublayer:_fade];
    _picture=[UIImageView new];
    _picture.contentMode=UIViewContentModeScaleAspectFill;
    _picture.clipsToBounds=YES;
    [self addSubview:_picture];
    _shade=[UIView new];
    _shade.backgroundColor=[UIColor colorWithRed:.02 green:.02 blue:.05 alpha:1];
    [self addSubview:_shade];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(ready:) name:@"K37WallpaperReady" object:nil];
    return self;
}
- (void)ready:(NSNotification *)note {
    if (!self.picture.hidden) self.picture.image=note.object;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    self.fade.frame=self.picture.frame=self.shade.frame=self.bounds;
    [CATransaction commit];
}
@end

void K37PaintBackground(UITableView *table,BOOL dark,BOOL oled) {
    K37Palette t=themes[selected()];
    UIColor *base=dark?(oled ? UIColor.blackColor : wash(t.sky,.12,.034)):wash(t.dusk,.055,.935);
    UIColor *top=dark?wash(t.dusk,oled?.20:.32,.036):wash(t.dusk,.15,.835);
    K37FixedBackdrop *back=[table.backgroundView isKindOfClass:K37FixedBackdrop.class]
        ? (K37FixedBackdrop *)table.backgroundView : [[K37FixedBackdrop alloc] initWithFrame:table.bounds];
    BOOL active=dark && FBPEnabled(@"k37.globalTheme");
    back.backgroundColor=base;
    back.fade.colors=@[(id)top.CGColor,(id)base.CGColor];
    back.fade.hidden=active;
    back.picture.hidden=back.shade.hidden=!active;
    back.picture.image=active ? K37Wallpaper() : nil;
    back.shade.alpha=K37WallShade();
    table.backgroundColor=base;
    if (table.backgroundView!=back) table.backgroundView=back;
    [back setNeedsLayout];
}
void K37PreviewVisibility(UITableView *table,CGFloat visibility) {
    if (![table.backgroundView isKindOfClass:K37FixedBackdrop.class]) return;
    ((K37FixedBackdrop *)table.backgroundView).shade.alpha=1-MIN(1,MAX(0,visibility/100.0));
}


NSString *K37Fold(NSString *text) {
    NSString *plain=[(text ?: @"") stringByFoldingWithOptions:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch|NSWidthInsensitiveSearch locale:[NSLocale localeWithLocaleIdentifier:@"vi_VN"]];
    return [plain.lowercaseString stringByReplacingOccurrencesOfString:@"đ" withString:@"d"];
}
static void skyGradient(CGContextRef ctx, UIColor *a, UIColor *b, CGPoint start, CGPoint end, CGFloat radius) {
    CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
    NSArray *colors=@[(id)a.CGColor,(id)b.CGColor];
    CGGradientRef grad=CGGradientCreateWithColors(space,(__bridge CFArrayRef)colors,NULL);
    if (grad) {
        if (radius>0) CGContextDrawRadialGradient(ctx,grad,start,0,start,radius,0);
        else CGContextDrawLinearGradient(ctx,grad,start,end,kCGGradientDrawsAfterEndLocation|kCGGradientDrawsBeforeStartLocation);
        CGGradientRelease(grad);
    }
    CGColorSpaceRelease(space);
}
// Vector sky, orbit, mountains and water drawn at the device's screen scale.
static UIImage *K37Scene(CGSize size,NSUInteger style,BOOL banner) {
    if (size.width<1 || size.height<1) return nil;
    K37Palette p=themes[style];
    if (style>=19 && style<K37Count) {
        NSString *name=[@"bg-" stringByAppendingString:@[@"tetdo",@"tetxanh",@"tetdao",@"sen",@"cauvong",@"oaihuong",@"thienha",@"keobong",@"hoanghon",@"cucquang",@"neon",@"hoangkim",@"xuan",@"ha",@"thu",@"dong"][style-19]];
        UIImage *art=MAX(size.width,size.height)<260 ? LEMSeasonThumb(name,480) : LEMSeasonArt(name);
        if (art) {
            return [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *r){
                CGFloat s=MAX(size.width/art.size.width,size.height/art.size.height);
                CGFloat w=art.size.width*s,h=art.size.height*s;
                [art drawInRect:CGRectMake((size.width-w)/2,(size.height-h)*(banner?.78:.5),w,h)];
            }];
        }
    }
    CGFloat w=size.width,h=size.height;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *r){
        CGContextRef ctx=r.CGContext;
        CGPoint sun=CGPointMake(w*(banner?.70:.36+.075*(style%5)),h*(banner?.49:.41));
        skyGradient(ctx,rgb(p.sky),rgb(p.dusk),CGPointZero,CGPointMake(w*.10,h*.85),0);
        skyGradient(ctx,[rgb(p.glow) colorWithAlphaComponent:.92],[rgb(p.glow) colorWithAlphaComponent:0],sun,sun,h*.64);
        if (style>=6 && style<19) {
        skyGradient(ctx,[rgb(p.sky) colorWithAlphaComponent:.95],rgb(p.dusk),CGPointZero,CGPointMake(0,h*.8),0);
        if (style>=15) {
            [[rgb(p.glow) colorWithAlphaComponent:.09] setStroke];
            for (CGFloat x=-h;x<w;x+=MAX(6,w/20)) {
                CGContextMoveToPoint(ctx,x,0); CGContextAddLineToPoint(ctx,x+h,h);
            }
            CGContextStrokePath(ctx);
        }
        return;
    }
    for (int i=0;i<(banner?70:23);i++) {
            CGFloat x=w*fmod((i+3)*.618034+.2*style,1.), y=h*(.02+fmod(i*i*.073+style*.131,.53));
            CGFloat d=(i%9==0)?2.2:1.;
            [[UIColor.whiteColor colorWithAlphaComponent:.28+(i%4)*.15] setFill];
            UIRectFill(CGRectMake(x,y,d,d));
        }
        CGFloat radius=h*(banner?.13:.105);
        [[UIColor.whiteColor colorWithAlphaComponent:.91] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(sun.x-radius,sun.y-radius,radius*2,radius*2)] fill];
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx,sun.x,sun.y);
        CGContextRotateCTM(ctx,-.30);
        [[UIColor.whiteColor colorWithAlphaComponent:.41] setStroke];
        CGFloat a=radius*(banner?5:2.6);
        UIBezierPath *ring=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(-a,-radius*.47,2*a,radius*.94)];
        ring.lineWidth=.7; [ring stroke];
        CGContextRestoreGState(ctx);
        for (int row=0;row<3;row++) {
            UIBezierPath *path=[UIBezierPath bezierPath];
            [path moveToPoint:CGPointMake(0,h)];
            for (int k=0;k<=60;k++){
                CGFloat x=k/60.;
                CGFloat curve=sin(x*10+row*2.7+style)+.46*cos(x*21+row+style*1.3)+.16*sin(x*40+style);
                CGFloat y=h*(.635+row*.123+curve*.067);
                [path addLineToPoint:CGPointMake(x*w,y)];
            }
            [path addLineToPoint:CGPointMake(w,h)]; [path closePath];
            [[rgb(p.ridge) colorWithAlphaComponent:.42+.23*row] setFill]; [path fill];
        }
        if (banner) skyGradient(ctx,[rgb(p.sky) colorWithAlphaComponent:.98],[rgb(p.sky) colorWithAlphaComponent:0],CGPointZero,CGPointMake(w*.76,0),0);
    }];
}
// A single shared canvas keeps the feed, bars and sheets on the same scene.
NSString *K37PaletteName(void) {
    static NSArray<NSString *> *names;
    static dispatch_once_t once;
    dispatch_once(&once,^{ names=@[@"cucquang",@"ha",@"tetdao",@"sen",@"hoanghon",@"dong",@"dong",@"ha",@"tetdo",@"hoangkim",@"thu",@"sen",@"oaihuong",@"tetdao",@"sen",@"hoangkim",@"dong",@"cucquang",@"hoangkim",@"tetdo",@"tetxanh",@"tetdao",@"sen",@"cauvong",@"oaihuong",@"thienha",@"keobong",@"hoanghon",@"cucquang",@"neon",@"hoangkim",@"xuan",@"ha",@"thu",@"dong"]; });
    return names[selected()];
}
UIColor *K37BarTone(void) { return wash(themes[selected()].sky,.53,.018); }
NSUInteger K37CurrentStyle(void) { return selected(); }
UIColor *K37StyleColor(NSUInteger style) { return rgb(themes[style<K37Count?style:0].ink); }
UIImage *K37StyleImage(NSUInteger style,CGSize size) { return K37Scene(size,style<K37Count?style:0,NO); }
void K37ApplyStyle(NSUInteger style,BOOL sync) {
    if (style>=K37Count) return;
    FBPPrefs *prefs=FBPPrefs.shared;
    [prefs setString:@(style).stringValue forKey:@"k37.palette"];
    [prefs setBool:NO forKey:@"k37.wall.photo"];
    [prefs setBool:YES forKey:@"k37.globalTheme"];
    if (sync) {
        [prefs setBool:YES forKey:FBPKeyLemSeasonButtons];
        [prefs setString:@"theme" forKey:FBPKeyLemNameColorMode];
        [prefs setString:@"theme" forKey:FBPKeyLemLogoColor];
        [prefs setString:@"season" forKey:FBPKeyLemFrame];
        [prefs setString:@"season" forKey:FBPKeyLemPlate];
    }
    [prefs commit];
}
UIImage *K37BaseScene(void) {
    NSCAssert(NSThread.isMainThread,@"Render wallpaper on the main thread");
    static UIImage *picture;
    static NSUInteger previous=NSNotFound;
    static CGSize last;
    NSUInteger index=selected();
    CGSize screen=UIScreen.mainScreen.bounds.size;
    CGFloat factor=MIN(1.0,900.0/MAX(1,MAX(screen.width,screen.height)));
    CGSize size=CGSizeMake(ceil(screen.width*factor),ceil(screen.height*factor));
    if (!picture || index!=previous || !CGSizeEqualToSize(size,last)) {
        previous=index; last=size;
        picture=K37Scene(size,index,NO);
    }
    return picture;
}

// The same original-colour badge is used in the menu, welcome and release UI.
static UIImage *K37Emblem(void) {
    return K37ProductMark();
}
static UILabel *titleLabel(CGFloat size,UIFontWeight weight) {
    UILabel *l=[UILabel new];
    l.font=[[UIFontMetrics defaultMetrics] scaledFontForFont:[UIFont systemFontOfSize:size weight:weight] maximumPointSize:size+7];
    l.adjustsFontForContentSizeCategory=YES;
    l.numberOfLines=2;
    return l;
}
static void capsule(UIView *v,CGFloat radius) {
    v.layer.cornerRadius=radius; v.layer.cornerCurve=kCACornerCurveContinuous;
    v.layer.masksToBounds=YES;
    v.layer.borderWidth=.7;
}
static UIButton *actionButton(NSString *symbol,NSString *label) {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
    b.tintColor=UIColor.whiteColor;
    [b setImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    b.accessibilityLabel=label;
    b.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.22];
    capsule(b,21); b.layer.borderColor=[UIColor.whiteColor colorWithAlphaComponent:.32].CGColor;
    return b;
}
@interface K37HomeView ()
@property(nonatomic,strong) UISearchTextField *search;
@property(nonatomic,strong) UIView *banner;
@property(nonatomic,strong) UIImageView *sky;
@property(nonatomic,strong) UILabel *brand,*themeTitle;
@property(nonatomic,strong) UIImageView *logo;
@property(nonatomic,strong) UIButton *lang,*close;
@property(nonatomic,strong) UIScrollView *strip;
@property(nonatomic,copy) NSArray<UIButton *> *choices;
@property(nonatomic,copy) NSArray<UILabel *> *captions;
@property(nonatomic) NSUInteger lastPalette;
@end
// Keep the original art below the title. Only the small foreground objects move.
@interface K37Cover : UIImageView
@end
@implementation K37Cover {
    CAEmitterLayer *_motifs;
    CAGradientLayer *_contrast;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    self.clipsToBounds=YES;
    _motifs=[CAEmitterLayer layer];
    _motifs.emitterShape=kCAEmitterLayerLine;
    [self.layer addSublayer:_motifs];
    _contrast=[CAGradientLayer layer];
    _contrast.colors=@[(id)[UIColor colorWithWhite:0 alpha:.64].CGColor,
                       (id)[UIColor colorWithWhite:0 alpha:.45].CGColor,
                       (id)[UIColor colorWithWhite:0 alpha:.08].CGColor];
    _contrast.locations=@[@0,@.48,@1];
    [self.layer addSublayer:_contrast];
    NSNotificationCenter *center=NSNotificationCenter.defaultCenter;
    for (NSString *name in @[UIAccessibilityReduceMotionStatusDidChangeNotification,
                             UIApplicationDidBecomeActiveNotification,UIApplicationWillResignActiveNotification])
        [center addObserver:self selector:@selector(motion:) name:name object:nil];
    return self;
}
- (void)motion:(NSNotification *)note {
    BOOL pause=!self.window || self.hidden || UIAccessibilityIsReduceMotionEnabled() ||
        UIApplication.sharedApplication.applicationState!=UIApplicationStateActive ||
        [note.name isEqualToString:UIApplicationWillResignActiveNotification];
    _motifs.hidden=pause;
    _motifs.birthRate=pause ? 0 : 1;
}
- (void)didMoveToWindow { [super didMoveToWindow]; [self motion:nil]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    BOOL rtl=self.effectiveUserInterfaceLayoutDirection==UIUserInterfaceLayoutDirectionRightToLeft;
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    _contrast.frame=_motifs.frame=self.bounds;
    _contrast.startPoint=CGPointMake(rtl?1:0,.5);
    _contrast.endPoint=CGPointMake(rtl?0:1,.5);
    _motifs.emitterPosition=CGPointMake(CGRectGetMidX(self.bounds),-8);
    _motifs.emitterSize=CGSizeMake(self.bounds.size.width,1);
    [CATransaction commit];
}
- (void)setImage:(UIImage *)image {
    [super setImage:image];
    NSMutableArray *cells=[NSMutableArray array];
    for (int i=0;i<2;i++) {
        UIImage *motif=LEMSeasonThumb([NSString stringWithFormat:@"fall-%@%d",K37PaletteName(),i],64);
        if (!motif.CGImage) continue;
        CAEmitterCell *c=[CAEmitterCell emitterCell];
        c.contents=(__bridge id)motif.CGImage;
        c.scale=(i?10:15)/MAX(1.,CGImageGetWidth(motif.CGImage));
        c.scaleRange=c.scale*.27;
        c.birthRate=i?1.05:.77; c.lifetime=8;
        c.velocity=21; c.velocityRange=4;
        c.emissionLongitude=M_PI_2; c.emissionRange=.38;
        c.spin=i?.53:-.44; c.spinRange=.22; c.alphaSpeed=-.095;
        [cells addObject:c];
    }
    _motifs.emitterCells=cells;
    [self motion:nil]; [self setNeedsLayout];
}
@end


@implementation K37HomeView
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    _lastPalette=NSNotFound;
    _banner=[UIView new]; capsule(_banner,20);
    _banner.layer.borderColor=[UIColor.whiteColor colorWithAlphaComponent:.35].CGColor;
    [self addSubview:_banner];
    _sky=[[K37Cover alloc] initWithFrame:CGRectZero]; [_banner addSubview:_sky];
    _logo=[UIImageView new];
    _logo.isAccessibilityElement=NO;
    _logo.contentMode=UIViewContentModeScaleAspectFit;
    [_banner addSubview:_logo];
    _brand=titleLabel(20,UIFontWeightHeavy); _brand.text=@"K37Face"; _brand.textColor=UIColor.whiteColor;
    _brand.numberOfLines=1; _brand.adjustsFontSizeToFitWidth=YES; _brand.minimumScaleFactor=.72;
    [_banner addSubview:_brand];
    _lang=actionButton(@"globe",@""); _close=actionButton(@"xmark",@"");
    [_lang addTarget:self action:@selector(language) forControlEvents:UIControlEventTouchUpInside];
    [_close addTarget:self action:@selector(done) forControlEvents:UIControlEventTouchUpInside];
    [_banner addSubview:_lang]; [_banner addSubview:_close];
    _search=[UISearchTextField new]; _search.delegate=self;
    _search.returnKeyType=UIReturnKeySearch; _search.autocorrectionType=UITextAutocorrectionTypeNo;
    _search.autocapitalizationType=UITextAutocapitalizationTypeNone;
    _search.clearButtonMode=UITextFieldViewModeWhileEditing;
    _search.accessibilityIdentifier=@"k37.search";
    [_search addTarget:self action:@selector(changed) forControlEvents:UIControlEventEditingChanged];
    capsule(_search,16); [self addSubview:_search];
    _themeTitle=titleLabel(15,UIFontWeightBold);
    [self addSubview:_themeTitle];
    _strip=[UIScrollView new]; _strip.showsHorizontalScrollIndicator=NO;
    _strip.alwaysBounceHorizontal=YES; [self addSubview:_strip];
    NSMutableArray *tiles=[NSMutableArray array], *names=[NSMutableArray array];
    for (NSUInteger i=0;i<6;i++){
        UIButton *tile=[UIButton buttonWithType:UIButtonTypeCustom]; tile.tag=i;
        [tile setBackgroundImage:K37Scene(CGSizeMake(76,70),i,NO) forState:UIControlStateNormal];
        capsule(tile,15);
        [tile addTarget:self action:@selector(selectTheme:) forControlEvents:UIControlEventTouchUpInside];
        UIImageView *check=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];
        check.frame=CGRectMake(47,7,22,22);check.tintColor=UIColor.whiteColor;
        check.backgroundColor=rgb(themes[i].ink);check.layer.cornerRadius=10;check.clipsToBounds=YES;
        check.tag=902; [tile addSubview:check];
        UILabel *caption=titleLabel(11,UIFontWeightMedium); caption.textAlignment=NSTextAlignmentCenter;
        caption.isAccessibilityElement=NO;
        [_strip addSubview:tile]; [_strip addSubview:caption];
        [tiles addObject:tile]; [names addObject:caption];
    }
    _choices=tiles; _captions=names;
    return self;
}
- (void)done { if (self.onDone) self.onDone(); }
- (void)language { if (self.onLanguage) self.onLanguage(self.lang); }
- (void)changed { if (self.queryChanged) self.queryChanged(self.search.text ?: @""); }
- (BOOL)textFieldShouldReturn:(UITextField *)textField { [textField resignFirstResponder]; return YES; }
- (void)selectTheme:(UIButton *)sender {
    NSUInteger i=sender.tag; if (i>=K37Count) return;
    [FBPPrefs.shared setString:[@(i) stringValue] forKey:@"k37.palette"];
    [FBPPrefs.shared setBool:NO forKey:@"k37.wall.photo"];
    [FBPPrefs.shared setBool:YES forKey:@"k37.globalTheme"];
    [FBPPrefs.shared commit];
    [self.strip scrollRectToVisible:CGRectInset(sender.frame,-4,0) animated:!UIAccessibilityIsReduceMotionEnabled()];
    [self refresh];
    if (self.themeChanged) self.themeChanged();
}
- (void)refresh {
    self.lang.accessibilityLabel=FK3VNL(@"fk_language");
    self.close.accessibilityLabel=FK3VNL(@"fk_done");
    self.search.placeholder=FK3VNL(@"k_search");
    self.search.clearButtonMode=UITextFieldViewModeAlways;
    self.search.accessibilityLabel=self.search.placeholder;
    self.themeTitle.text=selected()<6 ? FK3VNL(@"k_themes") : [NSString stringWithFormat:@"%@ · %@",FK3VNL(@"k_themes"),FK3VNL([NSString stringWithFormat:@"k_theme%lu",(unsigned long)selected()])];
    for (NSUInteger i=0;i<6;i++){
        UILabel *caption=self.captions[i];
        caption.text=FK3VNL([NSString stringWithFormat:@"k_theme%lu",(unsigned long)i]);
        self.choices[i].accessibilityLabel=caption.text;
    }
    [self refreshValues];
}
- (void)refreshValues {
    BOOL dark=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    UIColor *accent=K37Accent(dark);
    BOOL synced=FBPEnabled(FBPKeyLemSeasonButtons);
    UIColor *control=synced ? [rgb(themes[selected()].ink) colorWithAlphaComponent:.90] : [UIColor.blackColor colorWithAlphaComponent:.24];
    self.lang.backgroundColor=self.close.backgroundColor=control;
    UIColor *edge=[UIColor.labelColor colorWithAlphaComponent:.13];
    self.search.layer.borderColor=edge.CGColor;self.search.tintColor=accent;
    self.search.backgroundColor=K37Panel(dark);
    for (NSUInteger i=0;i<6;i++) {
        BOOL on=i==selected();
        UIButton *b=self.choices[i];
        b.layer.borderWidth=on?2.5:.6;b.layer.borderColor=(on?accent:edge).CGColor;
        [b viewWithTag:902].hidden=!on;
        b.accessibilityTraits=UIAccessibilityTraitButton|(on?UIAccessibilityTraitSelected:0);
        self.captions[i].textColor=on?accent:UIColor.secondaryLabelColor;
    }
}
- (CGFloat)arrange:(CGFloat)width margin:(CGFloat)inset collapsed:(BOOL)collapsed {
    CGFloat w=width-2*inset;
    if (w<160) return 0;
    BOOL rtl=self.effectiveUserInterfaceLayoutDirection==UIUserInterfaceLayoutDirectionRightToLeft;
    BOOL large=UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory);
    BOOL compact=w<266 || (large && w<320);
    CGFloat h=compact ? 108 : K37BannerHeight(w);
    self.banner.frame=CGRectMake(inset,7,w,h);
    if (self.lastPalette!=selected() || !CGSizeEqualToSize(self.sky.bounds.size,self.banner.bounds.size)){
        self.lastPalette=selected();
        self.sky.frame=self.banner.bounds;
        self.sky.image=K37Scene(self.sky.bounds.size,self.lastPalette,YES);
        self.logo.image=K37Emblem();
    }
    CGFloat mid=compact ? 27 : h/2;
    self.logo.frame=CGRectMake(rtl?w-52:12,mid-20,40,40);
    self.brand.frame=CGRectMake(rtl?(compact?8:110):62,mid-21,MAX(1,w-(compact?70:172)),42);
    self.brand.textAlignment=rtl?NSTextAlignmentRight:NSTextAlignmentLeft;
    CGFloat buttonsY=compact?50:mid-22;
    self.close.frame=CGRectMake(rtl?9:w-53,buttonsY,44,44);
    self.lang.frame=CGRectMake(rtl?61:w-105,buttonsY,44,44);
    CGFloat y=h+17;
    self.search.frame=CGRectMake(inset,y,w,44);
    y+=48;
    self.strip.hidden=self.themeTitle.hidden=collapsed;
    if (collapsed) return y;
    self.themeTitle.frame=CGRectMake(inset+2,y,w-4,large?38:31);
    y=CGRectGetMaxY(self.themeTitle.frame)+2;
    CGFloat tileWidth=large?86:MIN(76,MAX(62,floor((w-32)/5)));
    CGFloat tileHeight=large?74:64;
    CGFloat heading=large?49:32;
    self.strip.frame=CGRectMake(inset,y,w,tileHeight+heading);
    for (NSUInteger i=0;i<6;i++){
        CGFloat x=i*(tileWidth+8);
        self.choices[i].frame=CGRectMake(x,0,tileWidth,tileHeight);
        [self.choices[i] viewWithTag:902].frame=CGRectMake(tileWidth-25,5,20,20);
        self.captions[i].frame=CGRectMake(x,tileHeight,tileWidth,heading);
    }
    self.strip.contentSize=CGSizeMake((tileWidth+8)*6-8,tileHeight+heading);
    return CGRectGetMaxY(self.strip.frame);
}
@end

// The detail header shares the home artwork, without allocating a second set of theme tiles.
@interface K37SectionBanner : UIView
@property(nonatomic,strong) UIImageView *scene;
@property(nonatomic,strong) UIImageView *mark;
@property(nonatomic,strong) UILabel *heading;
@property(nonatomic) NSUInteger palette;
@end

@implementation K37SectionBanner
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    _palette=NSNotFound;
    _scene=[[K37Cover alloc] initWithFrame:CGRectZero];
    capsule(_scene,20);
    _scene.layer.borderColor=[UIColor.whiteColor colorWithAlphaComponent:.35].CGColor;
    [self addSubview:_scene];
    _mark=[UIImageView new];
    _mark.isAccessibilityElement=NO;
    _mark.contentMode=UIViewContentModeScaleAspectFit;
    capsule(_mark,10);
    _mark.layer.borderColor=[UIColor.whiteColor colorWithAlphaComponent:.48].CGColor;
    [_scene addSubview:_mark];
    _heading=titleLabel(20,UIFontWeightHeavy);
    _heading.textColor=UIColor.whiteColor;
    _heading.numberOfLines=0;
    _heading.accessibilityTraits=UIAccessibilityTraitHeader;
    [_scene addSubview:_heading];
    return self;
}
- (void)sizeForTable:(UITableView *)table title:(NSString *)title {
    CGFloat width=CGRectGetWidth(table.bounds), inset=MAX(18,table.layoutMargins.left);
    CGFloat w=width-2*inset;
    if (w<140) return;
    self.heading.text=title;
    BOOL rtl=self.effectiveUserInterfaceLayoutDirection==UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat available=w-79;
    CGFloat th=ceil([self.heading sizeThatFits:CGSizeMake(available,CGFLOAT_MAX)].height);
    CGFloat h=MAX(K37BannerHeight(w),th+26);
    self.scene.frame=CGRectMake(inset,6,w,h);
    self.mark.bounds=CGRectMake(0,0,38,38);
    self.mark.center=CGPointMake(rtl?w-33:33,h/2);

    self.heading.textAlignment=rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
    self.heading.frame=CGRectMake(rtl?15:64,floor((h-th)/2),available,th);
    if (self.palette!=selected() || !CGSizeEqualToSize(self.scene.image.size,self.scene.bounds.size)) {
        self.palette=selected();
        self.scene.image=K37Scene(self.scene.bounds.size,self.palette,YES);
    }
    if (table.tableHeaderView!=self || fabs(self.bounds.size.width-width)>.5 || fabs(self.bounds.size.height-h-12)>.5) {
        self.frame=CGRectMake(0,0,width,h+12);
        table.tableHeaderView=self;
    }
}
@end

void K37ShowSectionHeader(UITableView *table, NSString *title, NSString *iconKey) {
    if (!table || !title.length) return;
    K37SectionBanner *banner=[table.tableHeaderView isKindOfClass:K37SectionBanner.class]
        ? (K37SectionBanner *)table.tableHeaderView : [[K37SectionBanner alloc] initWithFrame:CGRectZero];
    banner.mark.image=FK3VNMenuIcon(iconKey);
    [banner sizeForTable:table title:title];
}

UIImage *K37WelcomeEmblem(void) { return K37Emblem(); }
