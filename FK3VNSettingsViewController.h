#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface FK3VNSettingsViewController : UITableViewController

+ (void)presentFromViewController:(UIViewController *)presenter;

/// Tự tìm view controller đang hiển thị trên cùng của app rồi present lên đó.
/// Dùng khi gọi từ context menu / gesture, nơi ta không có sẵn tham chiếu VC.
+ (void)presentFromTopViewController;

@end

NS_ASSUME_NONNULL_END
