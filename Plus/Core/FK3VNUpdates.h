#import <UIKit/UIKit.h>
FOUNDATION_EXPORT NSNotificationName const FK3VNUpdateChanged;
FOUNDATION_EXPORT void FK3VNCheckIfDue(void);
FOUNDATION_EXPORT BOOL FK3VNHasUpdate(void);
FOUNDATION_EXPORT BOOL FK3VNChecking(void);
FOUNDATION_EXPORT void FK3VNCheckNow(UIViewController *host);
FOUNDATION_EXPORT void FK3VNResetUpdates(void);
FOUNDATION_EXPORT void FK3VNScheduleUpdates(void);
