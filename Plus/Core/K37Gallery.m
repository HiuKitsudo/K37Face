#import "K37LayoutMetrics.h"
#import "K37Gallery.h"
#import "K37HomeView.h"
#import "FBPPrefs.h"
#import "FK3VNL10n.h"
#import <objc/runtime.h>

static NSString *styleName(NSUInteger i) {
    return FK3VNL([NSString stringWithFormat:@"k_theme%lu",(unsigned long)i]);
}
static NSArray<NSNumber *> *stylesForSection(NSInteger kind) {
    static NSArray *sections;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSArray *groups=@[@[@6,@7,@8,@9,@10],@[@11,@12,@13,@14],@[@15,@16,@17,@18],
                          @[@19,@20,@21],@[@22,@23,@24,@25,@26],@[@27,@28,@29,@30],
                          @[@31,@32,@33,@34],@[@0,@1,@2,@3,@4,@5]];
        NSMutableArray *all=[NSMutableArray array];
        for (NSArray *group in groups) [all addObjectsFromArray:group];
        sections=[@[all] arrayByAddingObjectsFromArray:groups];
    });
    return sections[kind];
}

@interface K37StyleTile : UICollectionViewCell
@property(nonatomic,strong) UIImageView *art,*mark;
@property(nonatomic,strong) UILabel *name;
@property(nonatomic,strong) UIView *sample;
@property(nonatomic) NSUInteger style;
@end
@implementation K37StyleTile
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self=[super initWithFrame:frame])) {
        _art=[UIImageView new]; _art.layer.cornerRadius=16; _art.clipsToBounds=YES;
        _art.layer.cornerCurve=kCACornerCurveContinuous;
        _art.contentMode=UIViewContentModeScaleAspectFill;
        [self.contentView addSubview:_art];
        _sample=[UIView new]; [_art addSubview:_sample];
        _mark=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];
        _mark.tintColor=UIColor.whiteColor; _mark.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.72];
        _mark.layer.cornerRadius=10; _mark.clipsToBounds=YES; [_art addSubview:_mark];
        _name=[UILabel new]; _name.numberOfLines=2; _name.textAlignment=NSTextAlignmentCenter;
        _name.adjustsFontSizeToFitWidth=YES; _name.minimumScaleFactor=.78;
        _name.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        [self.contentView addSubview:_name];
        self.isAccessibilityElement=YES;
    }
    return self;
}
- (void)fill:(NSUInteger)style {
    self.style=style;
    self.name.text=self.accessibilityLabel=styleName(style);
    for (UIView *v in self.sample.subviews) [v removeFromSuperview];
    self.sample.hidden=style<6 || style>=19;
    if (!self.sample.hidden) {
        // A tiny profile mockup avoids reading the account or profile photo.
        BOOL light=style==9 || style==11 || style==12 || style==13 || style==18;
        UIColor *ink=light?UIColor.blackColor:UIColor.whiteColor;
        UIColor *tint=K37StyleColor(style);
        NSArray *icons=@[@"line.3.horizontal",@"magnifyingglass",@"person.crop.circle.fill",
                         @"house.fill",@"play.rectangle",@"person.2",@"bell",@"ellipsis"];
        CGRect frames[]={CGRectMake(6,10,7,7),CGRectMake(86,10,7,7),CGRectMake(33,28,34,34),CGRectMake(8,131,9,9),CGRectMake(26,131,9,9),
                         CGRectMake(45,131,9,9),CGRectMake(64,131,9,9),CGRectMake(83,131,9,9)};
        for (NSUInteger i=0;i<icons.count;i++) {
            UIImageView *icon=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:icons[i]]];
            icon.contentMode=UIViewContentModeScaleAspectFit;
            icon.frame=frames[i]; icon.tintColor=[ink colorWithAlphaComponent:i==2?.95:.68];
            if (i==2) { icon.backgroundColor=tint; icon.layer.cornerRadius=17; icon.clipsToBounds=YES; }
            [self.sample addSubview:icon];
        }
        UILabel *brand=[[UILabel alloc] initWithFrame:CGRectMake(5,64,90,13)];
        brand.text=@"K37Face"; brand.textAlignment=NSTextAlignmentCenter;
        brand.font=[UIFont boldSystemFontOfSize:9]; brand.textColor=ink; [self.sample addSubview:brand];
        CGRect shapes[]={CGRectMake(32,79,36,3),CGRectMake(6,92,51,13),CGRectMake(60,92,34,13),CGRectMake(6,114,22,4),CGRectMake(32,114,17,4),CGRectMake(53,114,20,4),CGRectMake(77,114,14,4)};
        for (int j=0;j<7;j++) {
            UIView *v=[[UIView alloc] initWithFrame:shapes[j]];
            v.backgroundColor=j==1?tint:[ink colorWithAlphaComponent:j==2?.14:.28];
            v.layer.cornerRadius=shapes[j].size.height/2; [self.sample addSubview:v];
            if (j==1 || j==2) {
                UIImageView *icon=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:j==1?@"plus":@"ellipsis"]];
                icon.frame=CGRectMake((v.bounds.size.width-7)/2,3,7,7); icon.contentMode=UIViewContentModeScaleAspectFit;
                icon.tintColor=j==1?UIColor.whiteColor:ink; [v addSubview:icon];
            }
        }
    }
    BOOL current=style==K37CurrentStyle();
    self.mark.hidden=!current;
    self.art.layer.borderWidth=current?2.5:.6;
    self.art.layer.borderColor=(current?UIColor.whiteColor:[UIColor.whiteColor colorWithAlphaComponent:.18]).CGColor;
    self.accessibilityTraits=UIAccessibilityTraitButton|(current?UIAccessibilityTraitSelected:0);
    static NSCache *cache;
    static dispatch_once_t once;
    dispatch_once(&once,^{ cache=[NSCache new]; cache.totalCostLimit=12*1024*1024; });
    UIImage *picture=[cache objectForKey:@(style)];
    if (!picture) {
        picture=K37StyleImage(style,CGSizeMake(125,185));
        if (picture) [cache setObject:picture forKey:@(style) cost:CGImageGetBytesPerRow(picture.CGImage)*CGImageGetHeight(picture.CGImage)];
    }
    self.art.image=picture;
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height-36;
    self.art.frame=CGRectMake(0,0,w,h); self.mark.frame=CGRectMake(w-26,6,20,20);
    self.name.frame=CGRectMake(0,h+2,w,32);
    self.sample.bounds=CGRectMake(0,0,100,148);
    self.sample.center=CGPointMake(w*.5,h*.5);
    self.sample.transform=CGAffineTransformMakeScale(w/100,h/148);
}
@end

@interface K37Gallery () <UICollectionViewDataSource,UICollectionViewDelegate>
@property(nonatomic,strong) UIScrollView *filters;
@property(nonatomic,strong) UIStackView *chips;
@property(nonatomic,strong) UICollectionView *grid;
@property(nonatomic,strong) UIButton *sync;
@property(nonatomic) NSInteger kind;
@property(nonatomic,copy) NSArray<NSNumber *> *initialOrder;
@end
@implementation K37Gallery
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=FK3VNL(@"k_gallery");
    self.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    self.view.backgroundColor=UIColor.systemGroupedBackgroundColor;
    // Keep the active theme in sight on entry. Further selections never reorder the grid.
    NSMutableArray *order=[stylesForSection(0) mutableCopy];
    NSNumber *first=@(K37CurrentStyle());
    [order removeObject:first]; [order insertObject:first atIndex:0];
    self.initialOrder=order;
    UIImageView *back=[[UIImageView alloc] initWithFrame:self.view.bounds];
    back.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    back.contentMode=UIViewContentModeScaleAspectFill;
    back.clipsToBounds=YES;
    back.image=K37StyleImage(K37CurrentStyle(),CGSizeMake(156,338));
    back.alpha=UIAccessibilityIsReduceTransparencyEnabled()?0:.28;
    [self.view addSubview:back];
    if (back.alpha>0) {
        UIVisualEffectView *veil=[[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
        veil.frame=self.view.bounds; veil.autoresizingMask=back.autoresizingMask;
        [self.view addSubview:veil];
    }
    _filters=[UIScrollView new]; _filters.showsHorizontalScrollIndicator=NO;
    _chips=[UIStackView new]; _chips.spacing=7;
    [_filters addSubview:_chips];
    NSArray *keys=@[@"k_cat0",@"k_cat5",@"k_cat6",@"k_cat7",@"k_cat1",@"k_cat2",@"k_cat3",@"k_cat4",@"K37Face"];
    for (NSUInteger i=0;i<keys.count;i++) {
        UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem]; b.tag=i;
        b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        [b setTitle:i==8?keys[i]:FK3VNL(keys[i]) forState:UIControlStateNormal];
        b.contentEdgeInsets=UIEdgeInsetsMake(8,14,8,14); b.layer.cornerRadius=18;
        [b addTarget:self action:@selector(filter:) forControlEvents:UIControlEventTouchUpInside];
        [_chips addArrangedSubview:b];
    }
    UICollectionViewFlowLayout *flow=[UICollectionViewFlowLayout new];
    flow.minimumLineSpacing=7; flow.minimumInteritemSpacing=10;
    _grid=[[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:flow];
    _grid.dataSource=self; _grid.delegate=self; _grid.backgroundColor=UIColor.clearColor;
    _grid.alwaysBounceVertical=YES; _grid.showsVerticalScrollIndicator=NO;
    _grid.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    [_grid registerClass:K37StyleTile.class forCellWithReuseIdentifier:@"style"];
    _sync=[UIButton buttonWithType:UIButtonTypeSystem]; _sync.layer.cornerRadius=24;
    _sync.titleLabel.numberOfLines=2; _sync.titleLabel.textAlignment=NSTextAlignmentCenter;
    _sync.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    _sync.contentEdgeInsets=UIEdgeInsetsMake(4,12,4,12);
    [_sync setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [_sync addTarget:self action:@selector(syncColors) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_filters]; [self.view addSubview:_grid]; [self.view addSubview:_sync];
    [self updateSelection];

}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect area=self.view.safeAreaLayoutGuide.layoutFrame;
    CGFloat w=MIN(610,MAX(1,area.size.width-32)),x=CGRectGetMidX(area)-w/2;
    CGFloat y=CGRectGetMinY(area);
    self.filters.frame=CGRectMake(x,y,w,48);
    CGSize sz=[self.chips systemLayoutSizeFittingSize:UILayoutFittingCompressedSize];
    self.chips.frame=CGRectMake(0,5,sz.width,37); self.filters.contentSize=CGSizeMake(sz.width,48);
    self.sync.frame=CGRectMake(x,CGRectGetMaxY(area)-56,w,50);
    self.grid.frame=CGRectMake(x,y+55,w,MAX(1,area.size.height-120));
    CGFloat tile=MAX(1,floor((w-20)/3));
    UICollectionViewFlowLayout *layout=(id)self.grid.collectionViewLayout;
    CGSize item=CGSizeMake(tile,round(tile*1.48)+36);
    if (!CGSizeEqualToSize(layout.itemSize,item)) layout.itemSize=item;
}
- (NSArray<NSNumber *> *)visibleStyles {
    return self.kind==0 ? self.initialOrder : stylesForSection(self.kind);
}
- (void)updateSelection {
    UIColor *color=K37StyleColor(K37CurrentStyle());
    for (UIButton *b in self.chips.arrangedSubviews) {
        BOOL on=b.tag==self.kind;
        [b setTitleColor:on?UIColor.whiteColor:UIColor.labelColor forState:UIControlStateNormal];
        b.backgroundColor=on?color:UIColor.tertiarySystemFillColor;
        b.accessibilityTraits=UIAccessibilityTraitButton|(on?UIAccessibilityTraitSelected:0);
    }
    self.sync.backgroundColor=color;
    [self.sync setTitle:FK3VNL(@"k_sync") forState:UIControlStateNormal];
    self.sync.accessibilityValue=styleName(K37CurrentStyle());
    [self.grid reloadData];
}
- (void)filter:(UIButton *)b {
    self.kind=b.tag;
    [self.filters scrollRectToVisible:CGRectInset(b.frame,-6,0) animated:!UIAccessibilityIsReduceMotionEnabled()];
    [self updateSelection];
    [self.grid setContentOffset:CGPointZero animated:NO];
}
- (NSInteger)collectionView:(UICollectionView *)view numberOfItemsInSection:(NSInteger)section {
    return self.visibleStyles.count;
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)view cellForItemAtIndexPath:(NSIndexPath *)path {
    K37StyleTile *tile=[view dequeueReusableCellWithReuseIdentifier:@"style" forIndexPath:path];
    [tile fill:self.visibleStyles[path.item].unsignedIntegerValue];
    return tile;
}
- (void)collectionView:(UICollectionView *)view didSelectItemAtIndexPath:(NSIndexPath *)path {
    [view deselectItemAtIndexPath:path animated:NO];
    K37ApplyStyle(self.visibleStyles[path.item].unsignedIntegerValue,NO);
    [self updateSelection];
    [[UISelectionFeedbackGenerator new] selectionChanged];
}
- (void)syncColors {
    K37ApplyStyle(K37CurrentStyle(),YES);
    [self.navigationController popViewControllerAnimated:YES];
}
@end

static NSString *const heartOn=@"k37.localStoryHearts";
static NSString *const heartStyle=@"k37.heartStyle";
static NSString *const k37Consented=@"k37.storyPreviewAcknowledged";
static BOOL directMode(void) { return FBPEnabled(heartStyle); }
static BOOL previewEnabled(void) {
    return FBPEnabled(k37Consented);
}
static void savePreview(BOOL enabled,BOOL direct) {
    [FBPPrefs.shared setBool:direct forKey:heartStyle];
    [FBPPrefs.shared setBool:enabled forKey:heartOn];
    [FBPPrefs.shared setBool:enabled forKey:k37Consented];
    [FBPPrefs.shared commit];
}

// Local-only faceted artwork. No request is sent to the Story owner.
static UIImage *crystalHeart(void) {
    static UIImage *image;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(84,82)];
        image=[[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){
            const CGPoint vertices[]={{42,13},{53,5},{66,5},{77,12},{82,26},{77,41},{63,58},{42,77},
                {21,58},{7,41},{2,26},{7,12},{18,5},{31,5},{42,39},{60,22},{24,22},{42,62},{67,40},{17,40}};
            const int faces[][4]={{0,1,15,0},{1,2,15,4},{2,3,15,6},{3,4,15,1},{4,18,15,2},
                {4,5,18,8},{5,6,18,3},{6,17,18,5},{6,7,17,1},{7,8,17,2},{8,19,17,0},{8,9,19,6},
                {9,10,19,1},{10,11,16,2},{11,12,16,7},{12,13,16,5},{13,0,16,6},{10,16,19,4},
                {0,15,14,3},{0,14,16,1},{16,14,19,0},{19,14,17,2},{14,15,18,4},{14,18,17,8}};
            const int palette[]={0xFF739C,0x2E3183,0x5BA5FF,0xD42465,0xA88CFE,0xFCBEDF,0x72285F,0xFFFFFF,0x93E5FF};
            for (NSUInteger i=0;i<sizeof(faces)/sizeof(faces[0]);i++) {
                int hex=palette[faces[i][3]];
                UIColor *color=[UIColor colorWithRed:((hex>>16)&255)/255. green:((hex>>8)&255)/255. blue:(hex&255)/255. alpha:1];
                UIBezierPath *path=[UIBezierPath bezierPath];
                [path moveToPoint:vertices[faces[i][0]]];
                [path addLineToPoint:vertices[faces[i][1]]]; [path addLineToPoint:vertices[faces[i][2]]]; [path closePath];
                [color setFill]; [color setStroke]; path.lineWidth=.45; [path fill]; [path stroke];
            }
            [UIColor.whiteColor setFill];
            for (NSValue *spot in @[[NSValue valueWithCGPoint:CGPointMake(19,12)],[NSValue valueWithCGPoint:CGPointMake(68,38)]]) {
                CGPoint p=spot.CGPointValue;
                UIBezierPath *spark=[UIBezierPath bezierPath];
                for (int i=0;i<8;i++) {
                    CGFloat r=i%2?2:8;
                    CGPoint pt=CGPointMake(p.x+r*cos(i*M_PI_4),p.y+r*sin(i*M_PI_4));
                    if (!i) [spark moveToPoint:pt]; else [spark addLineToPoint:pt];
                }
                [spark closePath]; [spark fill];
            }
        }] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
    });
    return image;
}
static CGFloat jitter(void) { return arc4random_uniform(1001)/1000.; }
static void showHearts(UIView *host) {
    if (!host.window || !previewEnabled()) return;
    BOOL reduced=UIAccessibilityIsReduceMotionEnabled();
    CGFloat w=host.bounds.size.width,h=host.bounds.size.height;
    for (NSUInteger i=0;i<(reduced?1:16);i++) {
        CGFloat size=MIN(86,w*(.065+jitter()*.138));
        UIImageView *heart=[[UIImageView alloc] initWithImage:crystalHeart()];
        heart.isAccessibilityElement=NO;
        heart.userInteractionEnabled=NO;
        heart.bounds=CGRectMake(0,0,size,size);
        heart.center=CGPointMake(w*.5,reduced?h*.46:h+size*.45);
        heart.layer.shadowOpacity=.32; heart.layer.shadowRadius=3;
        heart.layer.shadowOffset=CGSizeMake(1,2);
        [host addSubview:heart];
        if (reduced) {
            [UIView animateWithDuration:.38 animations:^{ heart.alpha=0; } completion:^(BOOL done){[heart removeFromSuperview];}];
            return;
        }
        CGFloat drift=(jitter()-.5)*w*.58;
        CGFloat twist=(jitter()-.5)*.88;
        [UIView animateKeyframesWithDuration:1.28+jitter()*.65 delay:i*.052 options:UIViewKeyframeAnimationOptionCalculationModeCubic animations:^{
            [UIView addKeyframeWithRelativeStartTime:0 relativeDuration:.36 animations:^{
                heart.center=CGPointMake(w*.5+drift*.28,h*.61);
                heart.transform=CGAffineTransformMakeRotation(twist);
            }];
            [UIView addKeyframeWithRelativeStartTime:.36 relativeDuration:.4 animations:^{
                heart.center=CGPointMake(w*.5+drift,h*.22);
                heart.transform=CGAffineTransformMakeRotation(-twist*.65);
            }];
            [UIView addKeyframeWithRelativeStartTime:.76 relativeDuration:.24 animations:^{
                heart.center=CGPointMake(w*.5+drift*.8,-size*.6); heart.alpha=0;
            }];
        } completion:^(BOOL done){ [heart removeFromSuperview]; }];
    }
}

// Locate a Story reply row by geometry. ComponentKit often draws several
// elements in one layer, so a UIKit text field is not required.
static NSUInteger replyHits, railHits, noRow, nativePresent, gemTaps;
NSDictionary *K37StorySummary(void) {
    return @{@"enabled":@(previewEnabled()),@"matchedReply":@(replyHits),@"matchedRail":@(railHits),
             @"noVisibleRow":@(noRow),@"nativeVisible":@(nativePresent),@"previewTaps":@(gemTaps)};
}
@interface K37HeartSlot : NSObject
@property(nonatomic,weak) UIView *scope,*pill;
@property(nonatomic,strong) CAShapeLayer *clip;
@property(nonatomic,strong) UIButton *button;
@property(nonatomic) BOOL editing,scheduled;
@property(nonatomic) CFTimeInterval lastTap,lastCheck;
@property(nonatomic) NSUInteger retries;
@end
static BOOL K37FindReply(UIView *host,UIView **result,CGRect *box,BOOL rtl) {
    UIWindow *window=host.window;
    CGFloat width=host.bounds.size.width,height=host.bounds.size.height;
    if (!window || width<240 || height<300 || host.hidden || host.alpha<.1) return NO;
    CGRect area=[host convertRect:host.bounds toView:window];
    if (!CGRectContainsPoint(area,CGPointMake(CGRectGetMidX(window.bounds),CGRectGetMidY(window.bounds)))) return NO;
    CGFloat bottom=MAX(host.safeAreaInsets.bottom,MAX(0,CGRectGetMaxY(area)-window.bounds.size.height+window.safeAreaInsets.bottom));
    CGRect band=CGRectMake(0,height-bottom-90,width,90+bottom);
    UIView *tree=host;
    // Some builds place the toolbar next to the paged media rather than inside it.
    if (area.size.width>=window.bounds.size.width*.90 && area.size.height>=window.bounds.size.height*.85 &&
        host.superview && ![host.superview isKindOfClass:UIWindow.class]) tree=host.superview;
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:tree];
    NSMutableArray<UIView *> *pills=[NSMutableArray array], *controls=[NSMutableArray array];
    for (NSUInteger i=0;i<queue.count && i<1800;i++) {
        UIView *node=queue[i];
        if (node.hidden || node.alpha<.06 || [node.accessibilityIdentifier isEqualToString:@"k37.crystal"]) continue;
        CGRect f=[node convertRect:node.bounds toView:host];
        BOOL intersects=CGRectIntersectsRect(f,band);
        if (!intersects && node.clipsToBounds) continue;
        if (queue.count<1800) [queue addObjectsFromArray:node.subviews];
        if (!intersects || CGRectGetMaxY(f)>height+4 || CGRectGetMaxX(f)<0 || CGRectGetMinX(f)>width) continue;
        NSString *type=NSStringFromClass(node.class);
        if ([type containsString:@"SuperReaction"] && f.size.width>=16 && f.size.width<=72 &&
            ([node isKindOfClass:UIControl.class] || [node isKindOfClass:UIImageView.class] || [type containsString:@"Button"])) {
            nativePresent++; return NO;
        }
        if (f.size.height<17 || f.size.height>67) continue;
        if (f.size.width>=width*.29 && f.size.width<=width*.88 && f.size.height>=25 &&
            CGRectGetMinX(f)>=-2 && CGRectGetMaxX(f)<=width+2 &&
            (node.layer.cornerRadius>6 || [node isKindOfClass:UITextField.class] ||
             [type containsString:@"Reply"] || [type containsString:@"Composer"] || [type containsString:@"Input"] ||
             [type containsString:@"TextField"] || [type containsString:@"Pill"] ||
             (node.backgroundColor && CGColorGetAlpha(node.backgroundColor.CGColor)>.08))) {
            [pills addObject:node];
        } else if (fabs(f.size.width-f.size.height)<16 && f.size.width>=18 && f.size.width<=68) {
            [controls addObject:node];
        }
    }
    CGFloat best=CGFLOAT_MAX;
    for (UIView *pill in pills) {
        CGRect f=[pill convertRect:pill.bounds toView:host];
        CGFloat y=CGRectGetMidY(f);
        CGFloat tail=rtl ? width-CGRectGetMinX(f) : CGRectGetMaxX(f);
        if (tail<width*.45 || tail>width*.90 || !K37GemSize(f.size.width,f.size.height)) continue;
        for (UIView *control in controls) {
            if ([control isDescendantOfView:pill]) continue;
            CGRect r=[control convertRect:control.bounds toView:host];
            CGFloat gap=rtl ? CGRectGetMinX(f)-CGRectGetMaxX(r) : CGRectGetMinX(r)-CGRectGetMaxX(f);
            CGFloat dy=fabs(y-CGRectGetMidY(r));
            CGFloat score=K37ReplyScore(f.size.height,r.size.height,gap,dy,pill.layer.cornerRadius>6);
            if (score<0) {
                if (dy>11 || gap< -8 || gap>32) continue;
                score=26+dy+fabs(gap-6);
            }
            score+=fabs(height-bottom-29-y)*.74;
            if (score>=best) continue;
            *result=pill; *box=f; best=score;
        }
    }
    // Direct mode prefers the composer, trial prefers the reaction row.
    // Both render locally and leave any native Super Reaction untouched.
    BOOL haveReply=best<CGFLOAT_MAX;
    if (haveReply && directMode()) { replyHits++; return YES; }
    best=CGFLOAT_MAX;
    // A flattened reply pill can have no view at all. Require the first
    // two adjacent reaction targets before reserving a slot to their left.
    for (UIView *a in controls) {
        CGRect r=[a convertRect:a.bounds toView:host];
        CGFloat ax=rtl ? width-CGRectGetMidX(r) : CGRectGetMidX(r),y=CGRectGetMidY(r);
        if (ax<width*.56 || ax>width*.89 || fabs(height-bottom-29-y)>30) continue;
        for (UIView *b in controls) {
            CGRect q=[b convertRect:b.bounds toView:host];
            CGFloat bx=rtl ? width-CGRectGetMidX(q) : CGRectGetMidX(q);
            if (!K37RailPair(r.size.width,q.size.width,bx-ax,CGRectGetMidY(q)-y)) continue;
            CGFloat score=ax+fabs(height-bottom-29-y)*2;
            if (score>=best) continue;
            CGFloat diam=MIN(42,MAX(32,bx-ax-6)), end=ax-diam*.5-6;
            if (end<140 || end-diam<width*.31) continue;
            *box=CGRectMake(rtl ? width-end : 0,y-diam*.5,end,diam);
            *result=a; best=score;
        }
    }
    if (best<CGFLOAT_MAX) { railHits++; return YES; }
    if (haveReply) { replyHits++; return YES; }
    // A single explicit composer is sufficient when the reactions are drawn
    // as one image. Never place anything on free-standing Story media.
    for (UIView *pill in pills) {
        NSString *type=NSStringFromClass(pill.class);
        CGRect f=[pill convertRect:pill.bounds toView:host];
        if (!([type containsString:@"Reply"] || [type containsString:@"Composer"] ||
              [type containsString:@"Input"] || [pill isKindOfClass:UITextField.class])) continue;
        if (!K37GemSize(f.size.width,f.size.height) || fabs(height-bottom-29-CGRectGetMidY(f))>30) continue;
        *result=pill; *box=f; replyHits++; return YES;
    }
    noRow++;
    return NO;
}


@implementation K37HeartSlot
- (void)clear {
    if (self.clip && self.pill.layer.mask==self.clip) self.pill.layer.mask=nil;
    self.clip=nil; self.pill=nil;
    [self.button removeFromSuperview];
}
- (void)dealloc { [self clear]; }
- (void)preferences:(NSNotification *)n {
    self.retries=0;
    if (!previewEnabled()) [self clear]; else [self schedule];
}
- (void)keyboard:(NSNotification *)n {
    self.editing=[n.name isEqualToString:UIKeyboardWillShowNotification];
    if (self.editing) [self clear]; else [self schedule];
}
- (void)tap {
    if (!self.pill.window || self.editing || CACurrentMediaTime()-self.lastTap<.42) return;
    self.lastTap=CACurrentMediaTime(); gemTaps++;
    showHearts(self.scope);
}
- (void)schedule {
    if (self.scheduled) return;
    self.scheduled=YES;
    __weak K37HeartSlot *weak=self;
    NSTimeInterval wait=MAX(0,.10-(CACurrentMediaTime()-self.lastCheck));
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(wait*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        weak.scheduled=NO; weak.lastCheck=CACurrentMediaTime(); [weak update];
    });
}
- (void)update {
    UIView *host=self.scope;
    BOOL rtl=host.effectiveUserInterfaceLayoutDirection==UIUserInterfaceLayoutDirectionRightToLeft;
    UIView *pill=nil; CGRect f=CGRectZero;
    if (self.editing || !previewEnabled() || !host.window) { [self clear]; return; }
    if (!K37FindReply(host,&pill,&f,rtl) || pill.isFirstResponder) {
        [self clear];
        if (self.retries<5) {
            self.retries++;
            __weak K37HeartSlot *weak=self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(self.retries*.16*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ [weak schedule]; });
        }
        return;
    }
    self.retries=0;
    CGFloat dia=K37GemSize(f.size.width,f.size.height),slot=dia+6;
    if (dia<=0) { [self clear]; return; }
    if (self.pill!=pill) { [self clear]; self.pill=pill; }
    if (!self.button) {
        self.button=[UIButton buttonWithType:UIButtonTypeCustom];
        self.button.accessibilityIdentifier=@"k37.crystal";
        self.button.accessibilityLabel=FK3VNL(@"k_testheart");
        self.button.accessibilityHint=FK3VNL(@"k_local");
        self.button.imageView.contentMode=UIViewContentModeScaleAspectFit;
        [self.button setImage:crystalHeart() forState:UIControlStateNormal];
        [self.button addTarget:self action:@selector(tap) forControlEvents:UIControlEventTouchUpInside];
    }
    // Only mask an untransformed empty reply background. In a flattened
    // row the reference view is an actual reaction and must remain untouched.
    BOOL canClip=pill.bounds.size.width>slot+82 && (!pill.layer.mask || pill.layer.mask==self.clip)
        && CGAffineTransformIsIdentity(pill.transform) && fabs(pill.bounds.size.width-f.size.width)<2;
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    if (canClip) {
        CGRect visible=pill.bounds;
        visible.size.width-=slot;
        if (rtl) visible.origin.x+=slot;
        if (!self.clip) self.clip=[CAShapeLayer layer];
        self.clip.frame=pill.bounds;
        self.clip.path=[UIBezierPath bezierPathWithRoundedRect:visible cornerRadius:visible.size.height*.5].CGPath;
        if (pill.layer.mask!=self.clip) pill.layer.mask=self.clip;
    } else if (self.clip && pill.layer.mask==self.clip) {
        pill.layer.mask=nil; self.clip=nil;
    }
    self.button.layer.cornerRadius=dia*.5;
    self.button.backgroundColor=canClip ? UIColor.clearColor : [UIColor colorWithWhite:0 alpha:.78];
    self.button.imageEdgeInsets=UIEdgeInsetsMake(1,1,1,1);
    self.button.frame=CGRectMake(rtl?CGRectGetMinX(f):CGRectGetMaxX(f)-dia,CGRectGetMidY(f)-dia/2,dia,dia);
    if (self.button.superview!=host) [host addSubview:self.button];
    else if (host.subviews.lastObject!=self.button) [host bringSubviewToFront:self.button];
    [CATransaction commit];
}
@end

static char k37SlotKey;
void K37EndStoryHeart(UIView *host) {
    K37HeartSlot *slot=objc_getAssociatedObject(host,&k37SlotKey);
    if (slot) {
        [slot clear]; slot.scope=nil;
        objc_setAssociatedObject(host,&k37SlotKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
void K37UpdateStoryHeart(UIView *host) {
    UIView *scope=host;
    if (!host) return;
    for (UIResponder *r=host.nextResponder;r;r=r.nextResponder) {
        if ([r isKindOfClass:UIViewController.class] && [NSStringFromClass(r.class) containsString:@"SnacksViewer"]) {
            scope=((UIViewController *)r).viewIfLoaded ?: host;
            break;
        }
    }
    if (scope!=host) K37EndStoryHeart(host);
    K37HeartSlot *slot=objc_getAssociatedObject(scope,&k37SlotKey);
    if (slot && slot.scheduled) return;
    if (!previewEnabled()) {
        if (slot) { [slot clear]; objc_setAssociatedObject(scope,&k37SlotKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        return;
    }
    if (!slot) {
        slot=[K37HeartSlot new]; slot.scope=scope;
        objc_setAssociatedObject(scope,&k37SlotKey,slot,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        for (NSString *name in @[UIKeyboardWillShowNotification,UIKeyboardDidHideNotification])
            [NSNotificationCenter.defaultCenter addObserver:slot selector:@selector(keyboard:) name:name object:nil];
        [NSNotificationCenter.defaultCenter addObserver:slot selector:@selector(preferences:) name:FBPSettingsDidChangeNotification object:nil];
        __weak K37HeartSlot *weak=slot;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,300*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weak schedule];});
    }
    [slot schedule];
}


@implementation K37PlusPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=FK3VNL(@"k_hearts");
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight=54;
    self.navigationItem.titleView=nil;
    self.tableView.sectionHeaderTopPadding=0;
    self.tableView.contentInset=UIEdgeInsetsMake(0,0,16,0);
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return previewEnabled()?2:1; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 1; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return FK3VNL(section==0 ? @"k_plus_note" : @"k_plus_modes");
}
- (void)toggleHearts:(UISwitch *)sender {
    if (!sender.isOn) {
        savePreview(NO,directMode());
        [self.tableView reloadData];
        return;
    }
    [sender setOn:NO animated:NO];
    if (self.presentedViewController) return;
    NSString *message=[NSString stringWithFormat:@"%@\n\n%@",FK3VNL(@"k_plus_warning"),FK3VNL(@"k_local")];
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:FK3VNL(@"k_plus_question")
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"k_plus_confirm") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        savePreview(YES,directMode());
        [self.tableView reloadData];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.imageView.image=[UIImage systemImageNamed:path.section ? @"slider.horizontal.3" : @"crown.fill"];
    cell.imageView.tintColor=UIColor.systemOrangeColor;
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.textLabel.adjustsFontForContentSizeCategory=YES;
    cell.textLabel.numberOfLines=0;
    cell.textLabel.text=FK3VNL(path.section?@"k_heartstyle":@"k_enableheart");
    cell.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(12,16,12,16);
    if (!path.section) {
        UISwitch *sw=[UISwitch new]; sw.on=previewEnabled();
        sw.accessibilityLabel=cell.textLabel.text;
        sw.onTintColor=K37Accent(NO);
        [sw addTarget:self action:@selector(toggleHearts:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView=sw; cell.selectionStyle=UITableViewCellSelectionStyleNone;
    } else {
        cell.detailTextLabel.text=FK3VNL(directMode()?@"k_plus_direct":@"k_plus_trial");
        cell.detailTextLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
        cell.detailTextLabel.numberOfLines=0;
        cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
        UIImageView *chevron=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.up.chevron.down"]];
        chevron.tintColor=UIColor.tertiaryLabelColor;
        cell.accessoryView=chevron;
        cell.accessibilityTraits|=UIAccessibilityTraitButton;
    }
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
    [tableView deselectRowAtIndexPath:index animated:YES];
    if (!index.section || self.presentedViewController || !previewEnabled()) return;
    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:FK3VNL(@"k_heartstyle")
        message:FK3VNL(@"k_plus_pick") preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *key in @[@"k_plus_direct",@"k_plus_trial"]) {
        [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(key) style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
            savePreview(YES,[key isEqualToString:@"k_plus_direct"]);
            [self.tableView reloadData];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView=tableView;
    sheet.popoverPresentationController.sourceRect=[tableView rectForRowAtIndexPath:index];
    [self presentViewController:sheet animated:YES completion:nil];
}
@end
