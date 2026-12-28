#import <UIKit/UIKit.h>
FOUNDATION_EXPORT void FK19InstallServices(void);
FOUNDATION_EXPORT void FK19SweepCache(void (^completion)(unsigned long long));
FOUNDATION_EXPORT void FK19Report(UIViewController *host, UIView *anchor);
FOUNDATION_EXPORT void FK19RecordEvent(const char *scope);

FOUNDATION_EXPORT void K37ClearBasicLog(void);
FOUNDATION_EXPORT void K37ExportBasicLog(UIViewController *host, UIView *anchor);
