#import <UIKit/UIKit.h>

// Theme art stays independent of the optional photo. Interface accents never
// depend on the pixels in a user's library.
FOUNDATION_EXPORT UIImage *K37BaseScene(void);
FOUNDATION_EXPORT CGFloat K37WallShade(void);
FOUNDATION_EXPORT void K37WallClear(void);
FOUNDATION_EXPORT void K37RefreshVisibleGrounds(UIImage *image);

@interface K37WallpaperController : UIViewController
@end


FOUNDATION_EXPORT void K37SaveVisibility(CGFloat value);
