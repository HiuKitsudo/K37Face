#import "K37WallpaperController.h"
#import "K37HomeView.h"
#import "FK3VNL10n.h"
#import "FBPPrefs.h"
#import <PhotosUI/PhotosUI.h>
#import <ImageIO/ImageIO.h>
#import <CoreImage/CoreImage.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSString *const photoKey=@"k37.wall.photo";
static NSString *const contrastKey=@"k37.wall.visibility";
static NSString *const blurKey=@"k37.wall.blur";
static NSString *const revisionKey=@"k37.wall.revision";

static NSURL *wallURL(void) {
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    return [[support URLByAppendingPathComponent:@"K37Face" isDirectory:YES] URLByAppendingPathComponent:@"background.jpg"];
}
static CGFloat percent(NSString *key, CGFloat fallback) {
    NSString *s=[FBPPrefs.shared stringForKey:key];
    return s.length ? MIN(100,MAX(0,s.integerValue)) : fallback;
}
CGFloat K37WallShade(void) { return 1.0-percent(contrastKey,51)/100.0; }
void K37SaveVisibility(CGFloat value) {
    NSInteger v=(NSInteger)lround(MIN(100,MAX(0,value)));
    if (v==(NSInteger)percent(contrastKey,51)) return;
    [FBPPrefs.shared setString:@(v).stringValue forKey:contrastKey];
    [FBPPrefs.shared commit];
}
static dispatch_queue_t renderQueue(void) {
    static dispatch_queue_t q;
    static dispatch_once_t once;
    dispatch_once(&once,^{ q=dispatch_queue_create("com.kitsudo.k37face.wall",DISPATCH_QUEUE_SERIAL); });
    return q;
}
// Use the temporary item-provider URL only inside its completion block.
// Decode at a bounded size and bake orientation before the private JPEG copy.
static UIImage *readPhoto(NSURL *url) {
    if (!url) return nil;
    CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
    if (!src) return nil;
    NSDictionary *options=@{(id)kCGImageSourceThumbnailMaxPixelSize:@2048,
        (id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
        (id)kCGImageSourceCreateThumbnailWithTransform:@YES,
        (id)kCGImageSourceShouldCacheImmediately:@YES};
    CGImageRef cg=CGImageSourceCreateThumbnailAtIndex(src,0,(__bridge CFDictionaryRef)options);
    CFRelease(src);
    if (!cg) return nil;
    UIImage *image=[UIImage imageWithCGImage:cg];
    CGImageRelease(cg);
    return image;
}

static UIImage *compose(UIImage *source, CGSize screen, CGFloat blur, CGFloat pixels) {
    if (!source.CGImage || screen.height<1 || screen.width<1) return source;
    CGFloat scale=pixels/MAX(screen.width,screen.height);
    CGRect target=CGRectMake(0,0,round(screen.width*scale),round(screen.height*scale));
    CIImage *input=[CIImage imageWithCGImage:source.CGImage];
    CGFloat factor=MAX(target.size.width/input.extent.size.width,target.size.height/input.extent.size.height);
    CIImage *fit=[input imageByApplyingTransform:CGAffineTransformMakeScale(factor,factor)];
    fit=[fit imageByApplyingTransform:CGAffineTransformMakeTranslation(
        (target.size.width-fit.extent.size.width)*.5,(target.size.height-fit.extent.size.height)*.5)];
    CIImage *frame=[fit imageByCroppingToRect:target];
    if (blur>0) {
        frame=[frame.imageByClampingToExtent imageByApplyingFilter:@"CIGaussianBlur"
            withInputParameters:@{kCIInputRadiusKey:@(blur*.26*scale)}];
    }
    static CIContext *ctx;
    static dispatch_once_t once;
    dispatch_once(&once,^{ ctx=[CIContext contextWithOptions:@{kCIContextCacheIntermediates:@NO}]; });
    CGImageRef cg=[ctx createCGImage:frame fromRect:target];
    if (!cg) return nil;
    UIImage *result=[UIImage imageWithCGImage:cg scale:scale orientation:UIImageOrientationUp];
    CGImageRelease(cg);
    return result;
}

// Main-thread cache. Older jobs cannot replace newer choices. The original
// theme is available while the image queue prepares a photo or a blur.
static UIImage *cachedPicture;
static NSString *cacheStamp;
static NSUInteger ticket;
static void invalidateWallpaper(void) {
    ticket++;
    cachedPicture=nil;
    cacheStamp=nil;
}
void K37WallClear(void) {
    invalidateWallpaper();
    NSURL *url=wallURL();
    if (url) [NSFileManager.defaultManager removeItemAtURL:url error:nil];
}
UIImage *K37Wallpaper(void) {
    NSCAssert(NSThread.isMainThread,@"Wallpaper composition must start on the main thread");
    FBPPrefs *prefs=FBPPrefs.shared;
    BOOL custom=[prefs boolForKey:photoKey];
    CGFloat blur=percent(blurKey,0);
    CGSize screen=UIScreen.mainScreen.bounds.size;
    NSString *stamp=[NSString stringWithFormat:@"%@/%@/%d/%.0f/%@",[prefs stringForKey:@"k37.palette"],
                     [prefs stringForKey:revisionKey],custom,blur,NSStringFromCGSize(screen)];
    if ([stamp isEqualToString:cacheStamp] && cachedPicture) return cachedPicture;
    cacheStamp=stamp;
    NSUInteger pending=++ticket;
    UIImage *base=K37BaseScene();
    cachedPicture=base;
    if (!custom && !blur) return base;
    dispatch_async(renderQueue(),^{
        @autoreleasepool {
            UIImage *photo=custom ? readPhoto(wallURL()) : nil;
            UIImage *image=compose(photo ?: base,screen,blur,1800);
            dispatch_async(dispatch_get_main_queue(),^{
                if (!image || pending!=ticket) return;
                cachedPicture=image;
            [NSNotificationCenter.defaultCenter postNotificationName:@"K37WallpaperReady" object:image];
                if (FBPEnabled(@"k37.globalTheme")) K37RefreshVisibleGrounds(image);
            });
        }
    });
    return base;
}

@interface K37WallpaperController () <PHPickerViewControllerDelegate>
@property(nonatomic,strong) UIImageView *preview;
@property(nonatomic,strong) UIView *shade;
@property(nonatomic,strong) NSLayoutConstraint *previewRatio,*previewHeight;
@property(nonatomic,strong) UISlider *blur;
@property(nonatomic,strong) UILabel *blurValue;
@property(nonatomic,strong) UIButton *choose;
@property(nonatomic,strong) UIImage *photo;
@property(nonatomic) BOOL newPhoto,erase,busy;
@property(nonatomic) NSUInteger revision;
@end
@implementation K37WallpaperController
- (UILabel *)label:(NSString *)text {
    UILabel *label=[UILabel new]; label.text=text;
    label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    label.adjustsFontForContentSizeCategory=YES;
    label.numberOfLines=0;
    return label;
}
- (UIButton *)button:(NSString *)key action:(SEL)action {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:FK3VNL(key) forState:UIControlStateNormal];
    b.titleLabel.numberOfLines=0;
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
    return b;
}
- (UISlider *)addSlider:(UIStackView *)stack title:(NSString *)key output:(UILabel *)value initial:(CGFloat)initial {
    UILabel *name=[self label:FK3VNL(key)];
    value.font=[UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightRegular];
    value.textColor=UIColor.secondaryLabelColor;
    [value setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [name setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [value setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *caption=[[UIStackView alloc] initWithArrangedSubviews:@[name,value]];
    caption.spacing=8;
    [stack addArrangedSubview:caption];
    UISlider *slider=[UISlider new];
    slider.minimumValue=0; slider.maximumValue=100; slider.value=initial;
    slider.accessibilityLabel=name.text;
    [slider addTarget:self action:@selector(changed:) forControlEvents:UIControlEventValueChanged];
    [stack addArrangedSubview:slider];
    return slider;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=FK3VNL(@"k_wall");
    self.view.backgroundColor=UIColor.systemGroupedBackgroundColor;
    self.view.tintColor=K37Accent(self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark);
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:FK3VNL(@"fk_save")
        style:UIBarButtonItemStyleDone target:self action:@selector(apply)];
    UIScrollView *scroll=[UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:scroll];
    scroll.backgroundColor=UIColor.systemGroupedBackgroundColor;
    UIStackView *stack=[UIStackView new]; stack.axis=UILayoutConstraintAxisVertical;
    stack.translatesAutoresizingMaskIntoConstraints=NO; stack.spacing=11;
    [scroll addSubview:stack];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide,*content=scroll.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor constant:12],
        [stack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-20],
        [stack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-24],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-40]]];
    _preview=[UIImageView new]; _preview.contentMode=UIViewContentModeScaleAspectFill;
    _preview.clipsToBounds=YES; _preview.layer.cornerRadius=20;
    _preview.backgroundColor=UIColor.blackColor;
    _shade=[UIView new]; _shade.backgroundColor=[UIColor colorWithRed:.02 green:.02 blue:.05 alpha:1];
    _shade.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    _shade.frame=_preview.bounds; [_preview addSubview:_shade];
    // Keep the preview at the same aspect ratio as the composed wallpaper.
    UIView *stage=[UIView new];
    [stack addArrangedSubview:stage];
    [stage addSubview:_preview];
    _preview.translatesAutoresizingMaskIntoConstraints=NO;
    _preview.layer.cornerCurve=kCACornerCurveContinuous;
    _preview.layer.borderWidth=1.0/UIScreen.mainScreen.scale;
    _preview.layer.borderColor=UIColor.separatorColor.CGColor;
    self.previewRatio=[_preview.widthAnchor constraintEqualToAnchor:_preview.heightAnchor multiplier:1];
    self.previewHeight=[stage.heightAnchor constraintEqualToConstant:342];
    [NSLayoutConstraint activateConstraints:@[
        [_preview.centerXAnchor constraintEqualToAnchor:stage.centerXAnchor],
        [_preview.centerYAnchor constraintEqualToAnchor:stage.centerYAnchor],
        [_preview.heightAnchor constraintEqualToAnchor:stage.heightAnchor],
        self.previewHeight,self.previewRatio]];
    [self fitPreview];
    _choose=[self button:@"k_wall_choose" action:@selector(pick)];
    _choose.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor;
    _choose.layer.cornerRadius=14;
    [_choose setImage:[UIImage systemImageNamed:@"photo.badge.plus"] forState:UIControlStateNormal];
    _choose.titleEdgeInsets=UIEdgeInsetsMake(0,10,0,0);
    _choose.contentEdgeInsets=UIEdgeInsetsMake(8,12,8,22);
    [stack addArrangedSubview:_choose];
    [stack setCustomSpacing:19 afterView:_choose];
    [stack addArrangedSubview:[self button:@"restore_one" action:@selector(defaults)]];
    _blurValue=[self label:@""];
    _blur=[self addSlider:stack title:@"k_wall_blur" output:_blurValue initial:percent(blurKey,0)];
    [self updatePreview];
    if (FBPEnabled(photoKey) && wallURL() && [NSFileManager.defaultManager fileExistsAtPath:wallURL().path]) {
        [self loading:YES];
        dispatch_async(renderQueue(),^{
            UIImage *prior=readPhoto(wallURL());
            dispatch_async(dispatch_get_main_queue(),^{
                self.photo=prior;
                [self loading:NO];
                [self updatePreview];
            });
        });
    }
}
- (void)fitPreview {
    CGSize screen=UIScreen.mainScreen.bounds.size;
    CGFloat aspect=screen.width/MAX(1,screen.height);
    CGFloat width=MAX(1,self.view.bounds.size.width-self.view.safeAreaInsets.left-self.view.safeAreaInsets.right-40);
    CGFloat h=MIN(width/MAX(.1,aspect),MIN(440,MAX(282,screen.height*.435)));
    if (fabs(self.previewHeight.constant-h)>.2) self.previewHeight.constant=h;
    if (fabs(self.previewRatio.multiplier-aspect)>.001) {
        self.previewRatio.active=NO;
        self.previewRatio=[self.preview.widthAnchor constraintEqualToAnchor:self.preview.heightAnchor multiplier:aspect];
        self.previewRatio.active=YES;
        [self updatePreview];
    }
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self fitPreview];
}
- (void)loading:(BOOL)loading {
    self.busy=loading;
    self.navigationItem.rightBarButtonItem.enabled=!loading;
    self.view.userInteractionEnabled=!loading;
    self.choose.enabled=!loading;
}
- (void)changed:(UISlider *)slider {
    slider.value=round(slider.value);
    [self updateLabels];
    if (slider==self.blur) [self updatePreview];
}
- (void)updateLabels {
    self.shade.alpha=K37WallShade();
    self.blurValue.text=[NSString stringWithFormat:@"%.0f%%",self.blur.value];
    self.blur.accessibilityValue=self.blurValue.text;
}
- (void)updatePreview {
    [self updateLabels];
    UIImage *image=self.photo ?: K37BaseScene();
    NSUInteger generation=++self.revision;
    CGFloat blur=self.blur.value;
    CGSize size=UIScreen.mainScreen.bounds.size;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 45*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if (generation!=self.revision) return;
        dispatch_async(renderQueue(),^{
            UIImage *preview=compose(image,size,blur,960);
            dispatch_async(dispatch_get_main_queue(),^{
                if (generation==self.revision) self.preview.image=preview ?: image;
            });
        });
    });
}
- (void)defaults {
    self.blur.value=0;
    self.photo=nil; self.newPhoto=NO; self.erase=YES;
    [self updatePreview];
}
- (void)pick {
    if (self.busy || self.presentedViewController) return;
    PHPickerConfiguration *configuration=[PHPickerConfiguration new];
    configuration.filter=PHPickerFilter.imagesFilter;
    configuration.selectionLimit=1;
    PHPickerViewController *picker=[[PHPickerViewController alloc] initWithConfiguration:configuration];
    picker.delegate=self;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)failure {
    if (!self.view.window || self.presentedViewController) return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:FK3VNL(@"k_wall_error")
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    NSItemProvider *item=results.firstObject.itemProvider;
    [picker dismissViewControllerAnimated:YES completion:^{
        if (!item) return;
        [self loading:YES];
        [item loadFileRepresentationForTypeIdentifier:UTTypeImage.identifier completionHandler:^(NSURL *url,NSError *error){
            UIImage *image=error ? nil : readPhoto(url);
            dispatch_async(dispatch_get_main_queue(),^{
                [self loading:NO];
                if (!image) { [self failure]; return; }
                self.photo=image; self.newPhoto=YES; self.erase=NO;
                [self updatePreview];
            });
        }];
    }];
}
- (void)apply {
    if (self.busy) return;
    BOOL active=self.photo!=nil;
    UIImage *write=self.newPhoto ? self.photo : nil;
    BOOL erase=self.erase;
    [self loading:YES];
    BOOL popEnabled=self.navigationController.interactivePopGestureRecognizer.enabled;
    BOOL wasModal=self.navigationController.modalInPresentation;
    self.navigationItem.hidesBackButton=YES;
    self.navigationController.interactivePopGestureRecognizer.enabled=NO;
    self.navigationController.modalInPresentation=YES;
    dispatch_async(renderQueue(),^{
        NSURL *url=wallURL();
        NSFileManager *fm=NSFileManager.defaultManager;
        BOOL ok=YES;
        if (write) {
            NSData *jpeg=UIImageJPEGRepresentation(write,.9);
            ok=jpeg.length && url && [fm createDirectoryAtURL:url.URLByDeletingLastPathComponent
                withIntermediateDirectories:YES attributes:nil error:nil] &&
                [jpeg writeToURL:url options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:nil];
            if (ok) [url setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
        } else if (erase && url && [fm fileExistsAtPath:url.path]) {
            ok=[fm removeItemAtURL:url error:nil];
        }
        dispatch_async(dispatch_get_main_queue(),^{
            self.navigationItem.hidesBackButton=NO;
            self.navigationController.interactivePopGestureRecognizer.enabled=popEnabled;
            self.navigationController.modalInPresentation=wasModal;
            [self loading:NO];
            if (!ok) { [self failure]; return; }
            FBPPrefs *prefs=FBPPrefs.shared;
            [prefs setBool:active forKey:photoKey];
            [prefs setString:@((NSInteger)self.blur.value).stringValue forKey:blurKey];
            [prefs setString:NSUUID.UUID.UUIDString forKey:revisionKey];
            [prefs setBool:YES forKey:@"k37.globalTheme"];
            invalidateWallpaper();
            [prefs commit];
            [self.navigationController popViewControllerAnimated:YES];
        });
    });
}
@end
