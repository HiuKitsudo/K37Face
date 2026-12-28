extern BOOL K37UserConfirmedStory(void);
thread_local BOOL K37ActionReplaying=NO;
#import <UIKit/UIKit.h>
#import "FK3VNPrefs.h"
#import "FK3VNSettingsViewController.h"
#import "FK3VNAboutViewController.h"
#import "FK3VNL10n.h"
#import "FK3VNUIUtils.h"
#import <objc/runtime.h>
#import "FBPPrefs.h"
#import <AVFoundation/AVFoundation.h>


static BOOL FK3VNCanHook(NSString *name, SEL sel) {
    return class_getInstanceMethod(NSClassFromString(name),sel) != NULL;
}
%group FK3VNAds

%hook FBVideoFeedAdsPool

- (id)nextAd {
    if ([FK3VNPrefs shared].blockAdsEnabled) return nil;
    return %orig;
}

%end

%end

#pragma mark - Xem story ẩn danh

%group FK3VNStories

%hook FBSnacksUnifiedSeenStateMutator

- (void)markStoryAsSeen:(id)story {
    if ([FK3VNPrefs shared].anonymousStoriesEnabled && !K37UserConfirmedStory()) return;
    %orig;
}

%end

%end

#pragma mark - Ẩn gợi ý trong feed

%group FK3VNSuggestPeople

%hook FBPYMKFeedUnitPersonComponent

- (CGSize)sizeThatFits:(CGSize)size {
    if ([FK3VNPrefs shared].hidePeopleYouMayKnowEnabled) return CGSizeZero;
    return %orig;
}

%end

%end

%group FK3VNSuggestGroups

%hook FBMemGroupsYouShouldJoinFeedUnit

- (NSUInteger)numberOfItems {
    if ([FK3VNPrefs shared].hideGroupSuggestionsEnabled) return 0;
    return %orig;
}

%end

%end

#pragma mark - Xác nhận hành động (like/comment/share/follow/kết bạn/nhắn tin/report/đăng bài)
//
// QUAN TRỌNG — đọc trước khi bật kỳ vọng: đây là cách làm TỔNG QUÁT, không
// dựa vào tên class riêng (private) của Facebook, vì mình không có bản build
// Facebook thật của bạn để class-dump chính xác nút Like/Comment/Share...
// nằm ở class nào (README cũ đã nói rõ điều này). Cách làm ở đây là chặn
// thẳng -[UIControl sendAction:to:forEvent:] — đây là điểm DUY NHẤT mọi
// UIButton/UIControl trong toàn bộ UIKit đi qua khi người dùng bấm — rồi
// đoán loại hành động qua accessibilityLabel/accessibilityIdentifier/tiêu đề
// nút. Ưu điểm: không vỡ khi Facebook đổi tên class private giữa các bản.
// Nhược điểm: CHỈ hoạt động với những nút Facebook có gắn accessibility text
// khớp từ khoá bên dưới — nhiều nút nội bộ của Facebook không set nhãn này,
// nên tỉ lệ bắt trúng sẽ không tuyệt đối 100%. Nếu vẫn không thấy hộp thoại
// hiện lên ở 1 hành động cụ thể, gửi mình accessibilityLabel thật của đúng
// nút đó (bật VoiceOver hoặc dùng công cụ Accessibility Inspector/Reveal) để
// mình bổ sung từ khoá, hoặc gửi class-dump để viết hook chính xác 100% theo
// đúng khuôn README đã hướng dẫn.

// Trả về "loại hành động" ngắn gọn (vd "like", "share"...) thay vì thẳng ra
// nội dung hiển thị — để nơi gọi (%hook UIControl bên dưới) tự ghép thành
// key "confirm_<type>_alert" / "confirm_<type>_action" cho CẢ message ngắn
// lẫn tên nút riêng theo từng hành động, tách biệt hẳn với phần mô tả dài
// "confirm_<type>_desc" chỉ dùng trong màn Cài đặt.
static NSString * _Nullable FK3VNConfirmTypeForControl(UIControl *control) {
    FK3VNPrefs *p = [FK3VNPrefs shared];
    if (!(p.confirmLikeEnabled || p.confirmCommentEnabled || p.confirmShareEnabled ||
          p.confirmFollowEnabled || p.confirmFriendRequestEnabled || p.confirmMessageEnabled ||
          p.confirmReportEnabled || p.confirmPostEnabled)) {
        return nil; // bail sớm — không có mục confirm nào đang bật, khỏi tốn công so khớp
    }

    NSString *label = [control.accessibilityLabel ?: @"" lowercaseString];
    NSString *ident = [control.accessibilityIdentifier ?: @"" lowercaseString];
    NSString *title = @"";
    if ([control isKindOfClass:[UIButton class]]) {
        title = [[(UIButton *)control currentTitle] ?: @"" lowercaseString];
    }
    NSString *hay = [NSString stringWithFormat:@"%@ %@ %@", label, ident, title];
    if (hay.length <= 2) return nil; // không có chút text nào để so khớp

    BOOL (^has)(NSArray<NSString *> *) = ^BOOL(NSArray<NSString *> *words) {
        for (NSString *w in words) {
            if ([hay containsString:w]) return YES;
        }
        return NO;
    };

    // Thứ tự so khớp có chủ đích: kiểm tra các nhãn "hẹp" (report, friend
    // request, comment) trước "like"/"post" vì các từ khoá rộng dễ trùng lẫn.
    if (p.confirmReportEnabled && has(@[@"report", @"báo cáo"]))
        return @"report";
    if (p.confirmFriendRequestEnabled && has(@[@"add friend", @"friend request", @"kết bạn", @"lời mời kết bạn"]))
        return @"friend_request";
    if (p.confirmFollowEnabled && (has(@[@"follow", @"theo dõi", @"tham gia nhóm", @"join group"]) || [label hasPrefix:@"join "] || [label isEqualToString:@"join"] || [title isEqualToString:@"join"] || [title isEqualToString:@"tham gia"] || [label isEqualToString:@"tham gia"]) && !has(@[@"unfollow", @"bỏ theo dõi"]))
        return @"follow";
    if (p.confirmMessageEnabled && has(@[@"send message", @"gửi tin nhắn", @"nhắn tin"]))
        return @"message";
    if (p.confirmCommentEnabled && has(@[@"post comment", @"send comment", @"gửi bình luận", @"đăng bình luận"]))
        return @"comment";
    if (p.confirmShareEnabled && has(@[@"share", @"chia sẻ"]))
        return @"share";
    if (p.confirmLikeEnabled && has(@[@"like", @"thích", @"reaction_button", @"bày tỏ cảm xúc"]) && !has(@[@"unlike", @"bỏ thích", @"liked"]))
        return @"like";
    if (p.confirmPostEnabled && has(@[@"post", @"đăng bài", @"share to feed"]) && !has(@[@"comment", @"bình luận"]))
        return @"post";

    return nil;
}

/// Gọi lại đúng target/action sau khi người dùng bấm "Đồng ý", tự dò đúng số
/// tham số của selector (0, 1 hoặc 2 tham số: sender / sender+event) bằng
/// NSInvocation thay vì giả định cứng — tránh crash khi chữ ký khác nhau.
static void FK3VNInvokeOriginalAction(id target, SEL action, UIControl *sender, UIEvent *event) {
    if (!target || !action || ![target respondsToSelector:action]) return;
    NSMethodSignature *sig = [target methodSignatureForSelector:action];
    if (!sig || sig.numberOfArguments>4) return;
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    inv.selector = action;
    if (sig.numberOfArguments >= 3) [inv setArgument:&sender atIndex:2];
    if (sig.numberOfArguments >= 4) [inv setArgument:&event atIndex:3];
    [inv invokeWithTarget:target];
}

%group FK3VNConfirmActions
%hook UIControl

- (void)sendAction:(SEL)action to:(id)target forEvent:(UIEvent *)event {
    if (K37ActionReplaying || FBPConfirmPromptVisible() || [self isKindOfClass:UISwitch.class] || [target isKindOfClass:FK3VNSettingsViewController.class]) {
        %orig;
        return;
    }
    if (action==@selector(handleControlEventFromSender:withEvent:) &&
        [target isKindOfClass:NSClassFromString(@"CKComponentActionControlForwarder")]) {
        %orig;
        return;
    }
    NSString *type = FK3VNConfirmTypeForControl(self);
    if (!type) {
        %orig;
        return;
    }

    UIViewController *top = FK3VNTopViewController();
    if (!top || [top isKindOfClass:UIAlertController.class] || !target || !action) {
        // không tìm được nơi present -> để hành vi gốc chạy, tránh im lặng
        // nuốt mất thao tác của người dùng
        %orig;
        return;
    }

    // Message NGẮN + tên nút riêng theo từng loại hành động (vd "like" ->
    // "Bạn có chắc muốn xác nhận thích bài viết này không?" / nút "Thích"),
    // KHÁC với "confirm_<type>_desc" dài dùng ở màn Cài đặt — để người dùng
    // biết ngay mình đang xác nhận đúng hành động nào (thích/kết bạn/theo
    // dõi/chia sẻ...) thay vì đọc 1 câu giải thích chung chung dài dòng.
    NSString *message = FK3VNL([NSString stringWithFormat:@"confirm_%@_alert", type]);
    NSString *actionTitle = FK3VNL([NSString stringWithFormat:@"confirm_%@_action", type]);

    __weak UIControl *weakSelf = self;
    NSString *heading = FK3VNL([NSString stringWithFormat:@"confirm_%@_title",type]);
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:heading
                                                                       message:message
                                                                preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *cancelAction = [UIAlertAction actionWithTitle:FK3VNL(@"cancel") style:UIAlertActionStyleCancel handler:nil];
    UIAlertAction *proceedAction = [UIAlertAction actionWithTitle:actionTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        UIControl *strongSelf = weakSelf;
        if (!strongSelf.window || !strongSelf.enabled) return;
        K37ActionReplaying=YES;
        @try { FK3VNInvokeOriginalAction(target, action, strongSelf, event); }
        @finally { K37ActionReplaying=NO; }
    }];
    // UIAlertAction không có API chính thức để đổi màu chữ nút — dùng KVC lên
    // key private "titleTextColor" (cách làm phổ biến, không đụng private
    // API bị App Store review chặn vì tweak này vốn không lên App Store).
    // Nếu tương lai Apple đổi tên key nội bộ này, setValue:forKey: chỉ log
    // ra lỗi KVC âm thầm bị nuốt bởi try/catch bên dưới, KHÔNG crash app.
    @try {
        [cancelAction setValue:[UIColor systemRedColor] forKey:@"titleTextColor"];
        [proceedAction setValue:[UIColor systemBlueColor] forKey:@"titleTextColor"];
    } @catch (__unused NSException *e) {}
    [confirm addAction:cancelAction];
    [confirm addAction:proceedAction];
    [top presentViewController:confirm animated:YES completion:nil];
    // KHÔNG gọi %orig ở đây — hành động gốc chỉ được gọi (thủ công, ở trên)
    // nếu người dùng bấm nút xác nhận.
}

%end

%end

void FK3VNInstallLegacy(void) {
    FBP_ONCE(fkConfirmation) { %init(FK3VNConfirmActions); }
    if (FK3VNCanHook(@"FBVideoFeedAdsPool", @selector(nextAd))) {
        FBP_ONCE(didFK3VNAds) { %init(FK3VNAds); }
    }

    if (FK3VNCanHook(@"FBSnacksUnifiedSeenStateMutator", @selector(markStoryAsSeen:))) {
        FBP_ONCE(didFK3VNStories) { %init(FK3VNStories); }
    }

    if (FK3VNCanHook(@"FBPYMKFeedUnitPersonComponent", @selector(sizeThatFits:))) {
        FBP_ONCE(didFK3VNSuggestPeople) { %init(FK3VNSuggestPeople); }
    }

    if (FK3VNCanHook(@"FBMemGroupsYouShouldJoinFeedUnit", @selector(numberOfItems))) {
        FBP_ONCE(didFK3VNSuggestGroups) { %init(FK3VNSuggestGroups); }
    }
}
