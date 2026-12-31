#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Tìm view controller đang hiển thị trên cùng (kể cả sau nhiều lớp present)
/// trên keyWindow hiện tại của app. Trả về nil nếu không có window nào.
FOUNDATION_EXPORT UIViewController * _Nullable FK3VNTopViewController(void);

/// Mở URL bằng UIApplication (Safari/app tương ứng, ví dụ Telegram nếu đã cài).
FOUNDATION_EXPORT void FK3VNOpenURL(NSString *urlString);

FOUNDATION_EXPORT UIColor *FK3VNAccent(void);
FOUNDATION_EXPORT UIColor *FK3VNGroupTint(NSString *key);
FOUNDATION_EXPORT UIImage *K37ProductMark(void);
FOUNDATION_EXPORT UIImage *FK3VNMenuIcon(NSString *key);
FOUNDATION_EXPORT NSDictionary<NSString *,NSString *> *K37DeviceValues(void);
FOUNDATION_EXPORT void FK3VNCloseFacebook(UIViewController *source);
FOUNDATION_EXPORT UITableViewCell *K37CreditCell(UITableView *table, NSString *key, NSString *title, NSString * _Nullable hint);
NS_ASSUME_NONNULL_END
