#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Ghi nhớ các "bộ chất lượng video" (label hiển thị -> URL) được phát hiện
/// từ JSON response thật của Facebook khi app tải feed/story/reel — KHÔNG
/// suy ra từ việc dịch ngược logic của bất kỳ tweak nào khác, mà từ chính
/// tên field GraphQL công khai của Facebook (browser_native_hd_url,
/// playable_url_dash...) mà app tự nhận được qua mạng trong lúc dùng bình
/// thường. Xem FK3VNKnownVideoQualityKeys() trong FK3VNVideoQualityCache.m.
@interface FK3VNVideoQualityCache : NSObject

+ (instancetype)shared;

/// Gọi mỗi khi quét được 1 JSON object có chứa >=1 field chất lượng video đã
/// biết — lưu lại thành 1 "bộ" mới kèm thời điểm quét được (mới nhất lên
/// đầu, giới hạn kích thước).
- (void)noteQualitySet:(NSDictionary<NSString *, NSURL *> *)qualitySet;

/// Bộ chất lượng được phát hiện GẦN NHẤT. KHÔNG đảm bảo đúng video đang xem —
/// Facebook (nhất là Reels) prefetch sẵn video kế tiếp trong lúc bạn đang
/// xem video hiện tại, nên "gần nhất" đôi khi là của video đã tải ngầm
/// trước, không phải video trên màn hình. Giữ lại để tương thích ngược,
/// nhưng nên dùng recentQualitySetsWithTimeLabels ở dưới để người dùng tự
/// chọn đúng thay vì đoán tự động.
- (nullable NSDictionary<NSString *, NSURL *> *)mostRecentQualitySet;

/// Trả về tối đa `limit` bộ gần đây nhất, mỗi bộ kèm nhãn thời gian dạng
/// "vài giây trước"/"1 phút trước" để hiện trong popup cho người dùng tự
/// chọn đúng video vừa xem — vì không có cách nào tự động khớp chắc chắn
/// 100% do vấn đề prefetch nói trên.
- (NSArray<NSDictionary<NSString *, id> *> *)recentQualitySetsWithTimeLabels:(NSUInteger)limit;

@end

NS_ASSUME_NONNULL_END
