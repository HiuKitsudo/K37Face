#import "FK3VNPrefs.h"
#import <CoreFoundation/CoreFoundation.h>

// Bundle ID dùng làm "applicationID" cho CFPreferences — PHẢI trùng với
// Package trong control (com.kitsudo.fk3vn), vì đây chính là tên domain mà
// cfprefsd dùng để định danh file plist tương ứng.
static NSString *const kFK3VNAppID = @"com.kitsudo.fk3vn";

@interface FK3VNPrefs ()
@end

@implementation FK3VNPrefs

+ (instancetype)shared {
    static FK3VNPrefs *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [FK3VNPrefs new];
    });
    return instance;
}

#ifdef FK3VN_STANDALONE
// Keep app-signed copies inside the application's own preferences container.
- (void)reload {}
- (NSString *)localKey:(NSString *)key {
    return [kFK3VNAppID stringByAppendingFormat:@".local.%@",key];
}
- (BOOL)boolForKey:(NSString *)key default:(BOOL)fallback {
    id value = [NSUserDefaults.standardUserDefaults objectForKey:[self localKey:key]];
    return [value isKindOfClass:NSNumber.class] ? [value boolValue] : fallback;
}
- (void)setBool:(BOOL)value forKey:(NSString *)key {
    [NSUserDefaults.standardUserDefaults setBool:value forKey:[self localKey:key]];
}
- (NSString *)stringForKey:(NSString *)key default:(NSString *)fallback {
    return [NSUserDefaults.standardUserDefaults stringForKey:[self localKey:key]] ?: fallback;
}
- (void)setString:(NSString *)value forKey:(NSString *)key {
    [NSUserDefaults.standardUserDefaults setObject:value forKey:[self localKey:key]];
}
#else
// Không còn cache tay trong self.values nữa — mọi lần đọc đều hỏi thẳng
// cfprefsd qua CFPreferencesCopyAppValue, nên luôn nhất quán dù có nhiều
// process cùng đọc/ghi (Facebook đang chạy + Facebook mới mở lại sau Apply).
- (void)reload {
    // Giữ lại để tương thích API cũ (không còn cần thiết với CFPreferences,
    // vì mỗi lần đọc là hỏi lại cfprefsd chứ không đọc cache trong RAM).
}

- (BOOL)boolForKey:(NSString *)key default:(BOOL)defaultValue {
    Boolean keyExists = false;
    Boolean value = CFPreferencesGetAppBooleanValue((__bridge CFStringRef)key,
                                                      (__bridge CFStringRef)kFK3VNAppID,
                                                      &keyExists);
    if (!keyExists) return defaultValue;
    return (BOOL)value;
}

- (void)setBool:(BOOL)value forKey:(NSString *)key {
    CFPreferencesSetAppValue((__bridge CFStringRef)key,
                              (value ? kCFBooleanTrue : kCFBooleanFalse),
                              (__bridge CFStringRef)kFK3VNAppID);
    // Đồng bộ NGAY xuống đĩa qua cfprefsd (kCFPreferencesAnyUser/CurrentHost —
    // đúng scope mà iOS dùng cho preferences của app trong /var/mobile).
    // Nếu bỏ bước synchronize, giá trị chỉ nằm trong cache RAM của process
    // hiện tại và có thể KHÔNG kịp ghi xuống đĩa trước khi Apply gọi exit(0)
    // — đây chính là nguyên nhân nhiều khả năng nhất khiến switch "bật xong
    // Apply lại tắt về chưa bật" mà bạn gặp.
    Boolean ok = CFPreferencesAppSynchronize((__bridge CFStringRef)kFK3VNAppID);
    if (!ok) {
        NSLog(@"[FK3VN] CẢNH BÁO: CFPreferencesAppSynchronize thất bại khi lưu key '%@' — giá trị có thể KHÔNG được lưu xuống đĩa.", key);
    }
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                          CFSTR("com.kitsudo.fk3vn/settingschanged"),
                                          NULL, NULL, YES);
}

- (NSString *)stringForKey:(NSString *)key default:(NSString *)defaultValue {
    CFPropertyListRef value = CFPreferencesCopyAppValue((__bridge CFStringRef)key,
                                                          (__bridge CFStringRef)kFK3VNAppID);
    if (!value) return defaultValue;
    NSString *s = nil;
    if (CFGetTypeID(value) == CFStringGetTypeID()) {
        s = (__bridge_transfer NSString *)value;
    } else {
        CFRelease(value);
    }
    return s ?: defaultValue;
}

- (void)setString:(NSString *)value forKey:(NSString *)key {
    CFPreferencesSetAppValue((__bridge CFStringRef)key,
                              (__bridge CFStringRef)value,
                              (__bridge CFStringRef)kFK3VNAppID);
    Boolean ok = CFPreferencesAppSynchronize((__bridge CFStringRef)kFK3VNAppID);
    if (!ok) {
        NSLog(@"[FK3VN] CẢNH BÁO: CFPreferencesAppSynchronize thất bại khi lưu key '%@'.", key);
    }
}

#endif
- (BOOL)downloadVideoEnabled { return [self boolForKey:@"downloadVideoEnabled" default:YES]; }
- (BOOL)downloadReelsEnabled { return [self boolForKey:@"downloadReelsEnabled" default:YES]; }
- (BOOL)downloadStoryEnabled { return [self boolForKey:@"downloadStoryEnabled" default:YES]; }

- (BOOL)blockAdsEnabled { return [self boolForKey:@"blockAdsEnabled" default:YES]; }
- (BOOL)hidePeopleYouMayKnowEnabled { return [self boolForKey:@"hidePeopleYouMayKnowEnabled" default:NO]; }
- (BOOL)hideGroupSuggestionsEnabled { return [self boolForKey:@"hideGroupSuggestionsEnabled" default:NO]; }
- (BOOL)hideSuggestedReelsEnabled { return [self boolForKey:@"hideSuggestedReelsEnabled" default:NO]; }
- (BOOL)videoAutoAdvanceEnabled { return [self boolForKey:@"videoAutoAdvanceEnabled" default:NO]; }
- (BOOL)longPressDownloadEnabled { return [self boolForKey:@"longPressDownloadEnabled" default:YES]; }

- (BOOL)anonymousStoriesEnabled { return [self boolForKey:@"anonymousStoriesEnabled" default:NO]; }

- (BOOL)confirmLikeEnabled { return [self boolForKey:@"confirmLikeEnabled" default:NO]; }
- (BOOL)confirmCommentEnabled { return [self boolForKey:@"confirmCommentEnabled" default:NO]; }
- (BOOL)confirmShareEnabled { return [self boolForKey:@"confirmShareEnabled" default:NO]; }
- (BOOL)confirmFollowEnabled { return [self boolForKey:@"confirmFollowEnabled" default:NO]; }
- (BOOL)confirmFriendRequestEnabled { return [self boolForKey:@"confirmFriendRequestEnabled" default:NO]; }
- (BOOL)confirmMessageEnabled { return [self boolForKey:@"confirmMessageEnabled" default:NO]; }
- (BOOL)confirmReportEnabled { return [self boolForKey:@"confirmReportEnabled" default:NO]; }
- (BOOL)confirmPostEnabled { return [self boolForKey:@"confirmPostEnabled" default:NO]; }

// Mặc định là "vi" (Tiếng Việt) theo yêu cầu — không phải "system" nữa. Người
// dùng vẫn có thể đổi qua "Theo hệ thống" hoặc ngôn ngữ khác trong bảng chọn.
- (NSString *)languageOverride { return [self stringForKey:@"languageOverride" default:@"vi"]; }
- (void)setLanguageOverride:(NSString *)code { [self setString:code forKey:@"languageOverride"]; }


- (void)resetToDefaults {
    NSArray<NSString *> *keys = @[
        @"downloadVideoEnabled",
        @"downloadReelsEnabled",
        @"downloadStoryEnabled",
        @"blockAdsEnabled",
        @"hidePeopleYouMayKnowEnabled",
        @"hideGroupSuggestionsEnabled",
        @"hideSuggestedReelsEnabled",
        @"videoAutoAdvanceEnabled",
        @"longPressDownloadEnabled",
        @"anonymousStoriesEnabled",
        @"confirmLikeEnabled",
        @"confirmCommentEnabled",
        @"confirmShareEnabled",
        @"confirmFollowEnabled",
        @"confirmFriendRequestEnabled",
        @"confirmMessageEnabled",
        @"confirmReportEnabled",
        @"confirmPostEnabled",
        @"languageOverride"
    ];
    for (NSString *key in keys) {
#ifdef FK3VN_STANDALONE
        [NSUserDefaults.standardUserDefaults removeObjectForKey:[self localKey:key]];
#else
        CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL, (__bridge CFStringRef)kFK3VNAppID);
#endif
    }
#ifndef FK3VN_STANDALONE
    CFPreferencesAppSynchronize((__bridge CFStringRef)kFK3VNAppID);
#endif
}
@end
