#import "FK3VNUIUtils.h"
#import "K37HomeView.h"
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
    {0x1C2340,0x5A698C,0xE0E9FF,0x111729,0xBCCFFD,0x425579}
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
    return dark ? [wash(t.dusk,.107,.080) colorWithAlphaComponent:.93] : [UIColor.whiteColor colorWithAlphaComponent:.91];
}
void K37PaintBackground(UITableView *table,BOOL dark,BOOL oled) {
    K37Palette t=themes[selected()];
    UIColor *base=dark?(oled ? UIColor.blackColor : wash(t.sky,.12,.034)):wash(t.dusk,.055,.935);
    UIView *back=[[UIView alloc] initWithFrame:table.bounds];
    back.backgroundColor=base;
    CAGradientLayer *layer=[CAGradientLayer layer];
    UIColor *top=dark?wash(t.dusk,oled?.20:.32,.036):wash(t.dusk,.15,.835);
    layer.colors=@[(id)top.CGColor,(id)base.CGColor];
    layer.frame=CGRectMake(0,0,MAX(table.bounds.size.width,table.bounds.size.height)*2,560);
    [back.layer addSublayer:layer];
    table.backgroundColor=base;
    table.backgroundView=back;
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
    CGFloat w=size.width,h=size.height;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *r){
        CGContextRef ctx=r.CGContext;
        CGPoint sun=CGPointMake(w*(banner?.70:.36+.075*(style%5)),h*(banner?.49:.41));
        skyGradient(ctx,rgb(p.sky),rgb(p.dusk),CGPointZero,CGPointMake(w*.10,h*.85),0);
        skyGradient(ctx,[rgb(p.glow) colorWithAlphaComponent:.92],[rgb(p.glow) colorWithAlphaComponent:0],sun,sun,h*.64);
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
    dispatch_once(&once,^{ names=@[@"cucquang",@"ha",@"tetdao",@"sen",@"hoanghon",@"dong"]; });
    return names[selected()];
}
UIColor *K37BarTone(void) { return wash(themes[selected()].sky,.53,.018); }
UIImage *K37Wallpaper(void) {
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

// A double ridge and a tilted orbit echo the six landscape illustrations.
static UIImage *K37Emblem(NSUInteger index) {
    K37Palette p=themes[index];
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(44,44)] imageWithActions:^(UIGraphicsImageRendererContext *r) {
        skyGradient(r.CGContext,rgb(p.sky),rgb(p.ink),CGPointZero,CGPointMake(38,44),0);
        [rgb(p.glow) setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(24,8,10,10)] fill];
        UIBezierPath *orbit=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(-9,-1.6,18,3.2)];
        [orbit applyTransform:CGAffineTransformRotate(CGAffineTransformMakeTranslation(29,13),-.37)];
        [UIColor.whiteColor setStroke]; orbit.lineWidth=1.1; [orbit stroke];
        UIBezierPath *ridge=[UIBezierPath bezierPath];
        [ridge moveToPoint:CGPointMake(6,31)];
        [ridge addLineToPoint:CGPointMake(16,16)];
        [ridge addLineToPoint:CGPointMake(23,27)];
        [ridge addLineToPoint:CGPointMake(28,21)];
        [ridge addLineToPoint:CGPointMake(38,32)];
        ridge.lineCapStyle=kCGLineCapRound; ridge.lineJoinStyle=kCGLineJoinRound;
        ridge.lineWidth=3.4; [ridge stroke];
        [rgb(p.glow) setStroke];
        UIBezierPath *lake=[UIBezierPath bezierPath];
        [lake moveToPoint:CGPointMake(13,35)];
        [lake addQuadCurveToPoint:CGPointMake(31,34) controlPoint:CGPointMake(23,32)];
        lake.lineWidth=1.7; lake.lineCapStyle=kCGLineCapRound; [lake stroke];
    }];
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
@implementation K37HomeView
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    _lastPalette=NSNotFound;
    _banner=[UIView new]; capsule(_banner,20);
    _banner.layer.borderColor=[UIColor.whiteColor colorWithAlphaComponent:.35].CGColor;
    [self addSubview:_banner];
    _sky=[UIImageView new]; [_banner addSubview:_sky];
    _logo=[UIImageView new];
    _logo.isAccessibilityElement=NO;
    _logo.contentMode=UIViewContentModeScaleAspectFill;
    capsule(_logo,13);
    _logo.layer.borderWidth=1.4;
    _logo.layer.borderColor=[UIColor.whiteColor colorWithAlphaComponent:.82].CGColor;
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
    for (NSUInteger i=0;i<K37Count;i++){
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
    [FBPPrefs.shared setBool:YES forKey:@"k37.globalTheme"];
    [FBPPrefs.shared commit];
    [self.strip scrollRectToVisible:CGRectInset(sender.frame,-4,0) animated:!UIAccessibilityIsReduceMotionEnabled()];
    if (self.themeChanged) self.themeChanged();
}
- (void)refresh {
    self.lang.accessibilityLabel=FK3VNL(@"fk_language");
    self.close.accessibilityLabel=FK3VNL(@"fk_done");
    self.search.placeholder=FK3VNL(@"k_search");
    self.search.clearButtonMode=UITextFieldViewModeAlways;
    self.search.accessibilityLabel=self.search.placeholder;
    self.themeTitle.text=FK3VNL(@"k_themes");
    for (NSUInteger i=0;i<K37Count;i++){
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
    for (NSUInteger i=0;i<K37Count;i++) {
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
    CGFloat h=compact ? 100 : 78;
    self.banner.frame=CGRectMake(inset,7,w,h);
    if (self.lastPalette!=selected() || !CGSizeEqualToSize(self.sky.bounds.size,self.banner.bounds.size)){
        self.lastPalette=selected();
        self.sky.frame=self.banner.bounds;
        self.sky.image=K37Scene(self.sky.bounds.size,self.lastPalette,YES);
        self.logo.image=K37Emblem(self.lastPalette);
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
    for (NSUInteger i=0;i<K37Count;i++){
        CGFloat x=i*(tileWidth+8);
        self.choices[i].frame=CGRectMake(x,0,tileWidth,tileHeight);
        [self.choices[i] viewWithTag:902].frame=CGRectMake(tileWidth-25,5,20,20);
        self.captions[i].frame=CGRectMake(x,tileHeight,tileWidth,heading);
    }
    self.strip.contentSize=CGSizeMake((tileWidth+8)*K37Count-8,tileHeight+heading);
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
    _scene=[UIImageView new];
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
    CGFloat h=MAX(74,th+26);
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
