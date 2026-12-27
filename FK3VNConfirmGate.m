#import "FK3VNConfirmGate.h"

// Danh sách selector THẬT tìm được từ string dump của iQFace.dylib (bản mod
// Facebook khác, đã được tác giả gốc class-dump/xác minh trên máy thật) —
// không phải suy đoán theo quy ước đặt tên nữa. Exact match, ưu tiên tuyệt
// đối so với FK3VNKeywordRules() bên dưới.
//
// Riêng "comment" KHÔNG có trong danh sách này: iQFace xử lý xác nhận comment
// ở tầng khác hẳn — hook thẳng vào class FBCommentCreateMutator (lớp thực thi
// mutation tạo comment, không phải nút bấm UI) — xem %group riêng trong
// Tweak.xm và mục "confirm_comment" trong README để biết cách bổ sung.
static NSDictionary<NSString *, NSString *> *FK3VNExactSelectorRules(void) {
    static NSDictionary *rules;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        rules = @{
            @"componentDidSelectLikeAction": @"confirmLikeEnabled",
            @"didTapHotLike": @"confirmLikeEnabled",

            @"didTapShareButton": @"confirmShareEnabled",
            @"didTapShareNowButton": @"confirmShareEnabled",
            @"shareButtonTapped:": @"confirmShareEnabled",
            @"chromeShareButtonTapped:": @"confirmShareEnabled",
            @"didTapReshareUFI": @"confirmShareEnabled",

            @"didTapFollow": @"confirmFollowEnabled",
            @"didTapFollowButton": @"confirmFollowEnabled",
            @"followTapped": @"confirmFollowEnabled",
            @"didTapUnfollow": @"confirmFollowEnabled",
            @"didTapUnfollowButton": @"confirmFollowEnabled",

            @"didTapAddFriendButton": @"confirmFriendRequestEnabled",
            @"handleFriendButtonTapped:": @"confirmFriendRequestEnabled",
            @"didTapDeleteRequest": @"confirmFriendRequestEnabled",

            @"didTapSendMessage:": @"confirmMessageEnabled",
            @"sendMessageButtonTapped:": @"confirmMessageEnabled",
            @"didTapSend": @"confirmMessageEnabled",
            @"onTapSend": @"confirmMessageEnabled",
            @"sendButtonTapped:": @"confirmMessageEnabled",
            @"didTapSendPromptWithText:": @"confirmMessageEnabled",

            @"didTapReportTopic": @"confirmReportEnabled",
            @"didPressReportForAssetId:": @"confirmReportEnabled",
            @"reportTapped": @"confirmReportEnabled",

            @"didTapPostButton": @"confirmPostEnabled",
            @"didTapPublish": @"confirmPostEnabled",
            @"postButtonPressed:": @"confirmPostEnabled",
            @"postButtonTapped": @"confirmPostEnabled",
            @"didTapNavigationBarPost": @"confirmPostEnabled",
        };
    });
    return rules;
}

// Dự phòng cho selector KHÔNG có trong danh sách exact ở trên (vd bản
// Facebook bạn đang test đặt tên khác) — giữ nguyên rủi ro false-positive đã
// ghi ở trên, chỉ nên bật để dò thử rồi tắt lại khi đã có exact match.
static NSDictionary<NSString *, NSArray<NSString *> *> *FK3VNKeywordRules(void) {
    static NSDictionary *rules;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        rules = @{
            @"confirmCommentEnabled": @[@"postcomment", @"submitcomment", @"sendcomment"],
        };
    });
    return rules;
}

NSString *FK3VNConfirmKeyForAction(SEL action, id target, id sender) {
    if (!action) return nil;
    NSString *selName = NSStringFromSelector(action);

    NSString *exact = FK3VNExactSelectorRules()[selName];
    if (exact) return exact;

    NSString *lowerSel = selName.lowercaseString;
    NSString *lowerTargetClass = NSStringFromClass([target class]).lowercaseString;
    NSString *lowerSenderClass = NSStringFromClass([sender class]).lowercaseString;

    NSDictionary<NSString *, NSArray<NSString *> *> *rules = FK3VNKeywordRules();
    for (NSString *key in rules) {
        for (NSString *keyword in rules[key]) {
            if ([lowerSel containsString:keyword] ||
                [lowerTargetClass containsString:keyword] ||
                [lowerSenderClass containsString:keyword]) {
                return key;
            }
        }
    }
    return nil;
}
