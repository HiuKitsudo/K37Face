#import <UIKit/UIKit.h>
FOUNDATION_EXPORT void K37ReadNotificationStatus(void (^completion)(NSDictionary<NSString *,NSString *> *values));
FOUNDATION_EXPORT void K37OpenNotificationSettings(void);
FOUNDATION_EXPORT void K37ExportNotificationStatus(UIViewController *host, UIView *source);

FOUNDATION_EXPORT NSString *K37PhotoStatus(void);
FOUNDATION_EXPORT void K37AskPhotos(UIViewController *,dispatch_block_t);
FOUNDATION_EXPORT BOOL K37IsNotifyCheck(NSString *);
FOUNDATION_EXPORT void K37ShowCheck(UIViewController *,NSString *,NSDictionary *);
FOUNDATION_EXPORT void K37TestNotice(UIViewController *);
