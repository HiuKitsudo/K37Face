#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface FK3VNPrefs : NSObject

+ (instancetype)shared;

- (BOOL)boolForKey:(NSString *)key default:(BOOL)defaultValue;
- (void)setBool:(BOOL)value forKey:(NSString *)key;
- (NSString *)stringForKey:(NSString *)key default:(NSString *)defaultValue;
- (void)setString:(NSString *)value forKey:(NSString *)key;
- (void)reload;

@property (nonatomic, readonly) BOOL downloadVideoEnabled;
@property (nonatomic, readonly) BOOL downloadReelsEnabled;
@property (nonatomic, readonly) BOOL downloadStoryEnabled;

@property (nonatomic, readonly) BOOL blockAdsEnabled;
@property (nonatomic, readonly) BOOL hidePeopleYouMayKnowEnabled;
@property (nonatomic, readonly) BOOL hideGroupSuggestionsEnabled;
@property (nonatomic, readonly) BOOL hideSuggestedReelsEnabled;
@property (nonatomic, readonly) BOOL videoAutoAdvanceEnabled;
@property (nonatomic, readonly) BOOL longPressDownloadEnabled;

@property (nonatomic, readonly) BOOL anonymousStoriesEnabled;

@property (nonatomic, readonly) BOOL confirmLikeEnabled;
@property (nonatomic, readonly) BOOL confirmCommentEnabled;
@property (nonatomic, readonly) BOOL confirmShareEnabled;
@property (nonatomic, readonly) BOOL confirmFollowEnabled;
@property (nonatomic, readonly) BOOL confirmFriendRequestEnabled;
@property (nonatomic, readonly) BOOL confirmMessageEnabled;
@property (nonatomic, readonly) BOOL confirmReportEnabled;
@property (nonatomic, readonly) BOOL confirmPostEnabled;

/// "system" = theo ngôn ngữ máy; hoặc 1 mã cụ thể như "vi"/"en" khi người dùng
/// tự chọn trong màn Cài đặt.
@property (nonatomic, readonly) NSString *languageOverride;
- (void)setLanguageOverride:(NSString *)code;

- (void)resetToDefaults;
@end

NS_ASSUME_NONNULL_END
