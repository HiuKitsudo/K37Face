#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Trả về key trong FK3VNPrefs (vd "confirmLikeEnabled") nếu selector/target này
// GIỐNG NHƯ MỘT hành động cần xác nhận, dựa trên khớp chuỗi con trong tên
// selector hoặc tên class của target. Đây là suy đoán theo quy ước đặt tên,
// KHÔNG phải selector thật đã xác minh — xem README mục confirm_* trước khi bật.
FOUNDATION_EXPORT NSString *_Nullable FK3VNConfirmKeyForAction(SEL action, id _Nullable target, id _Nullable sender);

NS_ASSUME_NONNULL_END
