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
@property(nonatomic,strong) UILabel *brand,*version,*themeTitle,*quickTitle,*logo;
@property(nonatomic,strong) UIButton *lang,*close;
@property(nonatomic,strong) UIScrollView *strip;
@property(nonatomic,copy) NSArray<UIButton *> *choices;
@property(nonatomic,copy) NSArray<UILabel *> *captions;
@property(nonatomic,copy) NSArray<UIView *> *cards;
@property(nonatomic,copy) NSArray<NSString *> *keys;
@property(nonatomic) NSUInteger lastPalette;
@end
@implementation K37HomeView
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    _lastPalette=NSNotFound;
    _banner=[UIView new]; capsule(_banner,25);
    _banner.layer.borderColor=[UIColor.whiteColor colorWithAlphaComponent:.35].CGColor;
    [self addSubview:_banner];
    _sky=[UIImageView new]; [_banner addSubview:_sky];
    _logo=titleLabel(26,UIFontWeightBlack); _logo.text=@"K";
    _logo.textAlignment=NSTextAlignmentCenter;
    _logo.backgroundColor=[UIColor.whiteColor colorWithAlphaComponent:.96];
    _logo.transform=CGAffineTransformMakeRotation(-.105);
    capsule(_logo,15); _logo.layer.borderWidth=0;
    [_banner addSubview:_logo];
    _brand=titleLabel(23,UIFontWeightHeavy); _brand.text=@"K37Face"; _brand.textColor=UIColor.whiteColor;
    _brand.numberOfLines=1; _brand.adjustsFontSizeToFitWidth=YES; _brand.minimumScaleFactor=.72;
    _version=titleLabel(12,UIFontWeightMedium); _version.textColor=[UIColor.whiteColor colorWithAlphaComponent:.9];
    [_banner addSubview:_brand]; [_banner addSubview:_version];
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
    _themeTitle=titleLabel(16,UIFontWeightBold); _quickTitle=titleLabel(16,UIFontWeightBold);
    [self addSubview:_themeTitle]; [self addSubview:_quickTitle];
    _strip=[UIScrollView new]; _strip.showsHorizontalScrollIndicator=NO;
    _strip.alwaysBounceHorizontal=YES; [self addSubview:_strip];
    NSMutableArray *tiles=[NSMutableArray array], *names=[NSMutableArray array];
    for (NSUInteger i=0;i<K37Count;i++){
        UIButton *tile=[UIButton buttonWithType:UIButtonTypeCustom]; tile.tag=i;
        [tile setBackgroundImage:K37Scene(CGSizeMake(76,88),i,NO) forState:UIControlStateNormal];
        capsule(tile,18);
        [tile addTarget:self action:@selector(selectTheme:) forControlEvents:UIControlEventTouchUpInside];
        UIImageView *check=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];
        check.frame=CGRectMake(47,7,22,22);check.tintColor=UIColor.whiteColor;
        check.backgroundColor=rgb(themes[i].ink);check.layer.cornerRadius=11;check.clipsToBounds=YES;
        check.tag=902; [tile addSubview:check];
        UILabel *caption=titleLabel(11,UIFontWeightMedium); caption.textAlignment=NSTextAlignmentCenter;
        caption.isAccessibilityElement=NO;
        [_strip addSubview:tile]; [_strip addSubview:caption];
        [tiles addObject:tile]; [names addObject:caption];
    }
    _choices=tiles; _captions=names;
    _keys=@[@"block_ads",@"anonymous_stories",@"download_story",@"fk_oled"];
    NSArray *symbols=@[@"shield.slash",@"eye.slash",@"arrow.down.circle",@"moon.stars.fill"];
    NSMutableArray *cards=[NSMutableArray array];
    for (NSUInteger i=0;i<_keys.count;i++){
        UIView *card=[UIView new];capsule(card,19);
        UIImageView *glyph=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbols[i]]];
        glyph.contentMode=UIViewContentModeScaleAspectFit; glyph.tag=901; [card addSubview:glyph];
        UILabel *label=titleLabel(13,UIFontWeightSemibold); label.tag=902; label.numberOfLines=0;
        label.isAccessibilityElement=NO; [card addSubview:label];
        UISwitch *sw=[UISwitch new]; sw.tag=903;
        sw.accessibilityIdentifier=[@"k37.quick." stringByAppendingString:_keys[i]];
        [sw addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
        [card addSubview:sw]; [cards addObject:card]; [self addSubview:card];
    }
    _cards=cards;
    return self;
}
- (void)done { if (self.onDone) self.onDone(); }
- (void)language { if (self.onLanguage) self.onLanguage(self.lang); }
- (void)changed { if (self.queryChanged) self.queryChanged(self.search.text ?: @""); }
- (BOOL)textFieldShouldReturn:(UITextField *)textField { [textField resignFirstResponder]; return YES; }
- (void)toggle:(UISwitch *)sw {
    NSUInteger i=[self.cards indexOfObject:sw.superview];
    if (i>=self.keys.count || !self.quickAction) return;
    self.quickAction(self.keys[i],sw.on);
    [self refreshValues];
}
- (void)selectTheme:(UIButton *)sender {
    NSUInteger i=sender.tag; if (i>=K37Count) return;
    [FBPPrefs.shared setString:[@(i) stringValue] forKey:@"k37.palette"];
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
    self.quickTitle.text=FK3VNL(@"k_quick");
    NSString *fb=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    self.version.text=[NSString stringWithFormat:@"v%@   ·   Facebook %@",FBP_VERSION,fb ?: @"—"];
    for (NSUInteger i=0;i<K37Count;i++){
        UILabel *caption=self.captions[i];
        caption.text=FK3VNL([NSString stringWithFormat:@"k_theme%lu",(unsigned long)i]);
        self.choices[i].accessibilityLabel=caption.text;
    }
    for (NSUInteger i=0;i<self.cards.count;i++){
        UILabel *name=[self.cards[i] viewWithTag:902];
        name.text=FK3VNL([@"kq_" stringByAppendingString:self.keys[i]]);
        UIView *toggle=[self.cards[i] viewWithTag:903];
        toggle.accessibilityLabel=name.text;
        toggle.accessibilityHint=FK3VNLDesc(self.keys[i]);
    }
    [self refreshValues];
}
- (void)refreshValues {
    BOOL dark=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    UIColor *accent=K37Accent(dark);
    self.logo.textColor=rgb(themes[selected()].ink);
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
    for (NSUInteger i=0;i<self.cards.count;i++) {
        UIView *v=self.cards[i]; UISwitch *sw=[v viewWithTag:903];
        if (self.quickValue) sw.on=self.quickValue(self.keys[i]);
        sw.onTintColor=nil;
        v.backgroundColor=sw.on?[accent colorWithAlphaComponent:dark?.15:.11]:K37Panel(dark);
        v.layer.borderColor=(sw.on?[accent colorWithAlphaComponent:.55]:edge).CGColor;
        [(UIImageView *)[v viewWithTag:901] setTintColor:accent];
    }
}
- (CGFloat)arrange:(CGFloat)width margin:(CGFloat)inset collapsed:(BOOL)collapsed {
    CGFloat w=width-2*inset;
    if (w<160) return 0;
    BOOL small=w<310 || UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory);
    CGFloat h=small?126:110;
    self.banner.frame=CGRectMake(inset,10,w,h);
    if (self.lastPalette!=selected() || !CGSizeEqualToSize(self.sky.bounds.size,self.banner.bounds.size)){
        self.lastPalette=selected(); self.sky.frame=self.banner.bounds;
        self.sky.image=K37Scene(self.sky.bounds.size,self.lastPalette,YES);
    }
    self.logo.bounds=CGRectMake(0,0,44,44); self.logo.center=CGPointMake(38,h/2);
    self.brand.frame=CGRectMake(73,small?24:26,w-135,36);
    self.close.frame=CGRectMake(w-54,10,44,44);
    self.lang.frame=CGRectMake(w-54,h-54,44,44);
    self.version.frame=CGRectMake(73,small?59:58,w-135,small?50:41);
    CGFloat y=h+23;
    self.search.frame=CGRectMake(inset,y,w,44);
    y+=52;
    self.strip.hidden=self.themeTitle.hidden=self.quickTitle.hidden=collapsed;
    for (UIView *v in self.cards) v.hidden=collapsed;
    if (collapsed) return y;
    self.themeTitle.frame=CGRectMake(inset+3,y,w-6,38);y+=39;
    CGFloat heading=UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory)?50:34;
    self.strip.frame=CGRectMake(inset,y,w,88+heading);
    for (NSUInteger i=0;i<K37Count;i++){
        self.choices[i].frame=CGRectMake(i*86,0,76,88);
        self.captions[i].frame=CGRectMake(i*86,88,76,heading);
    }
    self.strip.contentSize=CGSizeMake(86*K37Count-10,88+heading);
    y+=88+heading;
    self.quickTitle.frame=CGRectMake(inset+3,y,w-6,38);y+=40;
    NSUInteger cols=small?1:2;
    CGFloat cardWidth=(w-(cols-1)*10)/cols;
    CGFloat labelWidth=cardWidth-103;
    CGFloat rowHeight=67;
    for (UIView *v in self.cards) {
        UILabel *name=[v viewWithTag:902];
        rowHeight=MAX(rowHeight,ceil([name sizeThatFits:CGSizeMake(labelWidth,CGFLOAT_MAX)].height)+22);
    }
    for (NSUInteger i=0;i<self.cards.count;i++) {
        UIView *v=self.cards[i];
        v.frame=CGRectMake(inset+(i%cols)*(cardWidth+10),y+(i/cols)*(rowHeight+10),cardWidth,rowHeight);
        [v viewWithTag:901].frame=CGRectMake(10,rowHeight/2-10,20,20);
        [v viewWithTag:902].frame=CGRectMake(36,4,labelWidth,rowHeight-8);
        [v viewWithTag:903].center=CGPointMake(cardWidth-35,rowHeight/2);
    }
    return y+(self.cards.count/cols)*(rowHeight+10);
}
@end
