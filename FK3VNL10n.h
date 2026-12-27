#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Trả về chuỗi đã dịch cho `key`, theo ngôn ngữ đang chọn trong Cài đặt
/// (FK3VNPrefs.languageOverride — "system" = theo ngôn ngữ máy). Nếu không tìm
/// thấy bundle hoặc không có key này, trả về chính `key` để ít nhất còn nhìn
/// thấy tên khoá thay vì chuỗi rỗng.
FOUNDATION_EXPORT NSString *FK3VNL(NSString *key);

/// Giống FK3VNL nhưng cho phép chỉ định key mô tả riêng (vd "download_video_desc").
FOUNDATION_EXPORT NSString *FK3VNLDesc(NSString *key);

/// Danh sách mã ngôn ngữ đã biên dịch sẵn trong FK3VN.bundle, dò trực tiếp từ
/// các thư mục "*.lproj" có mặt — không hard-code, thêm .lproj mới vào bundle
/// là tự xuất hiện trong bảng chọn ngôn ngữ, không cần sửa code.
FOUNDATION_EXPORT NSArray<NSString *> *FK3VNAvailableLanguageCodes(void);

/// Tên hiển thị đầy đủ của 1 mã ngôn ngữ, bằng chính ngôn ngữ đó
/// (vd "vi" -> "Tiếng Việt", "en" -> "English") để người dùng dễ nhận ra.
FOUNDATION_EXPORT NSString *FK3VNLanguageDisplayName(NSString *code);

/// Viết tắt 2 ký tự dùng để hiển thị cạnh nút Áp dụng (vd "vi" -> "Vi", "en" -> "En").
FOUNDATION_EXPORT NSString *FK3VNLanguageShortLabel(NSString *code);

/// Xoá cache bundle localization đang dùng để lần gọi FK3VNL() kế tiếp đọc lại
/// theo ngôn ngữ mới ngay lập tức, không cần khởi động lại app.
FOUNDATION_EXPORT void FK3VNInvalidateLanguageCache(void);

NS_ASSUME_NONNULL_END
