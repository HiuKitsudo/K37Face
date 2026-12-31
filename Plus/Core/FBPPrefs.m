#import "FBPPrefs.h"
#import "FK3VNPrefs.h"

// Existing FK3VN switches remain the single source of truth, including upgrades.
static NSString *FKLegacyKey(NSString *key) {
    static NSDictionary *map;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        map = @{FBPKeyFeedLike: @"confirmLikeEnabled",
                FBPKeyConfirmComment: @"confirmCommentEnabled",
                FBPKeyConfirmShare: @"confirmShareEnabled",
                FBPKeyConfirmFollow: @"confirmFollowEnabled",
                FBPKeyConfirmFriend: @"confirmFriendRequestEnabled",
                FBPKeyConfirmPost: @"confirmPostEnabled",
                FBPKeyReelsDownloaderEnabled: @"downloadReelsEnabled",
                FBPKeyStoryDownloaderEnabled: @"downloadStoryEnabled",
                FBPKeyNoAds: @"blockAdsEnabled", FBPKeyNoReels: @"hideSuggestedReelsEnabled",
                FBPKeyNoPYMK: @"hidePeopleYouMayKnowEnabled",
                FBPKeyNoGroupSuggestions: @"hideGroupSuggestionsEnabled",
                FBPKeyAnonymousStories: @"anonymousStoriesEnabled"};
    });
    return map[key];
}

static NSString *FKPlusKey(NSString *key) {
    return [@"com.kitsudo.fk3vn.plus." stringByAppendingString:key];
}

@implementation FBPPrefs
+ (instancetype)shared {
    static FBPPrefs *prefs;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        prefs = [FBPPrefs new];
        NSDictionary *defaults = @{
            FBPKeyNotifyUpdates:@YES, FBPKeyDownloadQualityPicker:@YES, FBPKeyReelsHideOverlay:@YES,
            FBPKeyLemSpeed:@1, FBPKeyLemFrame:@"none", FBPKeyLemPlate:@"none",
            FBPKeyLemTitle:@"", FBPKeyLemNameFont:@"", FBPKeyLemNameColorMode:@"default",
            FBPKeyFakeFollowerCount:@"1 triệu", FBPKeyFakeFollowingCount:@"199",
            FBPKeyFakeVerifiedColor:@"blue", FBPKeyFakeVerifiedIcon:@"checkmark.seal.fill",
            FBPKeyFakeVerifiedCustomColor:@"#1877F2", FBPKeyFakeVerifiedTickColor:@"#FFFFFF"
        };
        NSMutableDictionary *values = [NSMutableDictionary dictionary];
        for (NSString *key in defaults) values[FKPlusKey(key)] = defaults[key];
        [NSUserDefaults.standardUserDefaults registerDefaults:values];
    });
    return prefs;
}
- (BOOL)boolForKey:(NSString *)key {
    // Preserve an explicit opt-out across theme changes and upgrades.
    if ([key isEqualToString:FBPKeyLemSeasonButtons] && ![NSUserDefaults.standardUserDefaults objectForKey:FKPlusKey(key)])
        return [NSUserDefaults.standardUserDefaults boolForKey:FKPlusKey(@"k37.globalTheme")];
    NSString *legacy = FKLegacyKey(key);
    if (legacy) {
        BOOL fallback = [legacy isEqualToString:@"downloadReelsEnabled"] ||
            [legacy isEqualToString:@"downloadStoryEnabled"] || [legacy isEqualToString:@"blockAdsEnabled"];
        return [[FK3VNPrefs shared] boolForKey:legacy default:fallback];
    }
    return [NSUserDefaults.standardUserDefaults boolForKey:FKPlusKey(key)];
}
- (void)setBool:(BOOL)value forKey:(NSString *)key {
    NSString *legacy = FKLegacyKey(key);
    if (legacy) [[FK3VNPrefs shared] setBool:value forKey:legacy];
    else [NSUserDefaults.standardUserDefaults setBool:value forKey:FKPlusKey(key)];
}
- (double)doubleForKey:(NSString *)key {
    return [NSUserDefaults.standardUserDefaults doubleForKey:FKPlusKey(key)];
}
- (void)setDouble:(double)value forKey:(NSString *)key {
    [NSUserDefaults.standardUserDefaults setDouble:value forKey:FKPlusKey(key)];
}
- (NSString *)stringForKey:(NSString *)key {
    if ([key isEqualToString:FBPKeyLanguage]) {
        NSString *code = [FK3VNPrefs shared].languageOverride;
        if (!code.length || [code isEqualToString:@"system"]) return nil;
        return [code isEqualToString:@"en"] ? @"" : code;
    }
    return [NSUserDefaults.standardUserDefaults stringForKey:FKPlusKey(key)];
}
- (void)setString:(NSString *)value forKey:(NSString *)key {
    [NSUserDefaults.standardUserDefaults setObject:value forKey:FKPlusKey(key)];
}
- (void)commit {
    [NSUserDefaults.standardUserDefaults synchronize];
    [NSNotificationCenter.defaultCenter postNotificationName:FBPSettingsDidChangeNotification object:self];
}
- (void)removeOverrideForKey:(NSString *)key {
    if (key.length && !FKLegacyKey(key)) [NSUserDefaults.standardUserDefaults removeObjectForKey:FKPlusKey(key)];
}
- (void)resetToDefaults {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    for (NSString *key in defaults.dictionaryRepresentation) {
        if ([key hasPrefix:FKPlusKey(@"")]) [defaults removeObjectForKey:key];
    }
    [self commit];
}
@end
