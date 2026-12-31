#import <UIKit/UIKit.h>
@interface K37Gallery : UIViewController
@end

@interface K37PlusPage : UITableViewController
@end

FOUNDATION_EXPORT NSUInteger K37CurrentStyle(void);
FOUNDATION_EXPORT UIColor *K37StyleColor(NSUInteger style);
FOUNDATION_EXPORT UIImage *K37StyleImage(NSUInteger style,CGSize size);
FOUNDATION_EXPORT void K37ApplyStyle(NSUInteger style,BOOL sync);
FOUNDATION_EXPORT void K37UpdateStoryHeart(UIView *host);


FOUNDATION_EXPORT void K37EndStoryHeart(UIView *host);
FOUNDATION_EXPORT NSDictionary *K37StorySummary(void);
