#import "K37NotificationStatus.h"
#import "FK3VNL10n.h"
#import <UserNotifications/UserNotifications.h>
#import <dlfcn.h>
#import <Photos/Photos.h>
#import <mach-o/loader.h>
#import <mach-o/fat.h>
#import <objc/message.h>
#import "FBPResources.h"
// Adapted from LEM Facebook 1.1.25 / Facebook Plus (shajon-dev),
// FBPNotifyDiagnostics.mm and .h. GPL-3.0, see LICENSE.
typedef NS_ENUM(NSInteger, FBPNotifyState) {
    FBPNotifyStateUnknown = 0,
    FBPNotifyStatePass,
    FBPNotifyStateFail,
};

@interface K37NotificationCheck : NSObject
/// Already localized.
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *value;
@property (nonatomic, readonly) FBPNotifyState state;
/// The row's own page. The same whether the check passed or failed.
@property (nonatomic, copy, readonly) NSString *detail;
/// The rows of this check's page; nil for a check that stands alone.
@property (nonatomic, copy, readonly, nullable) NSArray<K37NotificationCheck *> *children;
@end

@interface K37NotificationChecks : NSObject

/// In display order, and cheap enough to call every time the page is built.
+ (NSArray<K37NotificationCheck *> *)checks;

/// Call at launch and when the page opens: Settings may have changed.


/// The footer sentence, built from these same results.
+ (NSString *)summaryOf:(NSArray<K37NotificationCheck *> *)checks;

 + (NSDictionary *)dictionaryForCheck:(K37NotificationCheck *)check;
@end
@implementation K37NotificationCheck
- (instancetype)initWithTitle:(NSString *)title
                        value:(NSString *)value
                        state:(FBPNotifyState)state
                       detail:(NSString *)detail
                     children:(NSArray<K37NotificationCheck *> *)children {
    self = [super init];
    if (!self) return nil;
    _title = [title copy];
    _value = [value copy];
    _state = state;
    _detail = [detail copy];
    _children = [children copy];
    return self;
}
@end

/// A page's footer: what the check is, then what this particular result means.
/// The second half is composed per result, so a page never explains a state the
/// build is not in.
static NSString *FBPDetail(NSString *base, NSString *outcome) {
    if (!outcome.length) return base;
    return [NSString stringWithFormat:@"%@\n\n%@", base, outcome];
}

static K37NotificationCheck *FBPCheck(NSString *title, NSString *value, FBPNotifyState state,
                                NSString *detail) {
    return [[K37NotificationCheck alloc] initWithTitle:title value:value state:state
                                          detail:detail children:nil];
}

#pragma mark - Permission

// -getNotificationSettings: answers on its own queue, so the page reads the
// last answer rather than waiting for one. Refreshed at launch and whenever the
// page opens, which is as current as a settings screen needs to be.
static UNAuthorizationStatus gFBPNotifyAuthorization = UNAuthorizationStatusNotDetermined;
static BOOL gFBPNotifyAuthorizationKnown = NO;
static UNNotificationSetting gFBPNotifyAlertSetting = UNNotificationSettingNotSupported;

#pragma mark - The service extension

/// The notification service extension inside the installed app, or nil. Named
/// rather than searched for: it is the one extension that rewrites a push, and
/// a build that ships the others without it has exactly this problem.
static NSBundle *FBPNotifyServiceExtension(void) {
    NSURL *folder=NSBundle.mainBundle.builtInPlugInsURL;
    if (!folder) return nil;
    for (NSURL *url in [NSFileManager.defaultManager contentsOfDirectoryAtURL:folder includingPropertiesForKeys:nil options:0 error:nil]) {
        if (![url.pathExtension isEqualToString:@"appex"]) continue;
        NSBundle *plugin=[NSBundle bundleWithURL:url];
        id ext=plugin.infoDictionary[@"NSExtension"];
        if ([ext isKindOfClass:NSDictionary.class] &&
            [ext[@"NSExtensionPointIdentifier"] isEqual:@"com.apple.usernotifications.service"]) return plugin;
    }
    return nil;
}
static BOOL FBPNotifyBinaryIsDecrypted(NSString *path, BOOL *readable) {
    if (readable) *readable = NO;
    NSData *data = [NSData dataWithContentsOfFile:path
                                          options:NSDataReadingMappedIfSafe
                                            error:NULL];
    if (data.length < sizeof(struct mach_header_64)) return NO;


    const uint8_t *bytes = (const uint8_t *)data.bytes;
    NSUInteger length = data.length;

    // A fat binary holds the thin ones at offsets listed in its header; take
    // the first, since every slice of one build is encrypted or not together.
    uint32_t magic = *(const uint32_t *)bytes;
    NSUInteger sliceOffset = 0;
    if (magic==FAT_CIGAM_64) {
        if (length<sizeof(struct fat_header)+sizeof(struct fat_arch_64)) return NO;
        const struct fat_arch_64 *arch=(const struct fat_arch_64 *)(bytes+sizeof(struct fat_header));
        sliceOffset=OSSwapBigToHostInt64(arch->offset);
        if (sliceOffset>length-sizeof(struct mach_header_64)) return NO;
    } else if (magic == FAT_CIGAM) {
        if (length < sizeof(struct fat_header) + sizeof(struct fat_arch)) return NO;
        const struct fat_arch *arch =
            (const struct fat_arch *)(bytes + sizeof(struct fat_header));
        sliceOffset = OSSwapBigToHostInt32(arch->offset);
        if (sliceOffset + sizeof(struct mach_header_64) > length) return NO;
    }

    const struct mach_header_64 *header =
        (const struct mach_header_64 *)(bytes + sliceOffset);
    if (header->magic!=MH_MAGIC_64 || header->sizeofcmds>length-sliceOffset-sizeof(*header)) return NO;
    length=sliceOffset+sizeof(*header)+header->sizeofcmds;

    const uint8_t *cursor = (const uint8_t *)(header + 1);
    for (uint32_t i = 0; i < header->ncmds; i++) {
        if ((NSUInteger)(cursor - bytes) + sizeof(struct load_command) > length) return NO;
        const struct load_command *command = (const struct load_command *)cursor;
        if (command->cmdsize < sizeof(*command) || command->cmdsize > length-(NSUInteger)(cursor-bytes)) return NO;

        if (command->cmd == LC_ENCRYPTION_INFO_64 || command->cmd == LC_ENCRYPTION_INFO) {
            // cryptid 0 is what a decrypted binary carries; anything else means
            // the payload is still wrapped and the extension cannot run.
            if (command->cmdsize < sizeof(struct encryption_info_command)) return NO;
            if (readable) *readable=YES;
            uint32_t cryptid = (command->cmd == LC_ENCRYPTION_INFO_64)
                ? ((const struct encryption_info_command_64 *)command)->cryptid
                : ((const struct encryption_info_command *)command)->cryptid;
            return cryptid == 0;
        }
        cursor += command->cmdsize;
    }
    // No encryption command at all: never wrapped, so nothing to decrypt.
    if ((NSUInteger)(cursor-bytes)!=length) return NO;
    if (readable) *readable=YES;
    return YES;
}

#pragma mark - Push entitlement

/// The aps-environment this build was signed with, or nil. Read off the running
/// process's own signature, so it describes the certificate actually used
/// rather than whichever one was meant to be.
// Only inspect entitlements on our own process. Never access keychain items.
static BOOL signingUnknown;
static id FBPNotifyEntitlement(CFStringRef key) {
    typedef CFTypeRef (*Create)(CFAllocatorRef);
    typedef CFTypeRef (*Copy)(CFTypeRef,CFStringRef,CFErrorRef *);
    Create create=(Create)dlsym(RTLD_DEFAULT,"SecTaskCreateFromSelf");
    Copy copy=(Copy)dlsym(RTLD_DEFAULT,"SecTaskCopyValueForEntitlement");
    CFTypeRef task=(create && copy) ? create(NULL) : NULL;
    if (!task) { signingUnknown=YES; return nil; }
    CFErrorRef error=NULL;
    id value=CFBridgingRelease(copy(task,key,&error));
    CFRelease(task);
    if (error) { signingUnknown=YES; CFRelease(error); }
    return value;
}
static BOOL K37OriginalGroup(void) {
    id groups=FBPNotifyEntitlement(CFSTR("com.apple.security.application-groups"));
    return [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.facebook.Facebook"] &&
        [groups isKindOfClass:NSArray.class] && [groups containsObject:@"group.com.facebook.Facebook"];
}
static NSString *FBPNotifyPushEnvironment(void) {
    id value = FBPNotifyEntitlement(CFSTR("aps-environment"));
    NSString *environment = [value isKindOfClass:NSString.class] ? value : nil;
    return environment.length ? environment : nil;
}

#pragma mark - K37NotificationChecks

@implementation K37NotificationChecks

+ (K37NotificationCheck *)permissionCheck {
    NSString *title = FBPL(@"notifydiag.permission");
    NSString *base = FBPL(@"notifydiag.permission.detail");
    if (!gFBPNotifyAuthorizationKnown) {
        return FBPCheck(title, FBPL(@"notifydiag.checking"), FBPNotifyStateUnknown,
                        FBPDetail(base, FBPL(@"notifydiag.out.checking")));
    }
    switch (gFBPNotifyAuthorization) {
        case UNAuthorizationStatusAuthorized:
        case UNAuthorizationStatusEphemeral:
            // Allowed, but alerts can still be off on their own, and then
            // nothing is shown however well the rest of this works.
            if (gFBPNotifyAlertSetting == UNNotificationSettingDisabled) {
                return FBPCheck(title, FBPL(@"notifydiag.permission.noAlerts"),
                                FBPNotifyStateFail,
                                FBPDetail(base, FBPL(@"notifydiag.out.noAlerts")));
            }
            return FBPCheck(title, FBPL(@"notifydiag.permission.allowed"), FBPNotifyStatePass,
                            FBPDetail(base, FBPL(@"notifydiag.out.permissionOk")));
        case UNAuthorizationStatusProvisional:
            return FBPCheck(title, FBPL(@"notifydiag.permission.quiet"), FBPNotifyStateFail,
                            FBPDetail(base, FBPL(@"notifydiag.out.quiet")));
        case UNAuthorizationStatusDenied:
            return FBPCheck(title, FBPL(@"notifydiag.permission.denied"), FBPNotifyStateFail,
                            FBPDetail(base, FBPL(@"notifydiag.out.denied")));
        case UNAuthorizationStatusNotDetermined:
            return FBPCheck(title, FBPL(@"notifydiag.permission.notAsked"), FBPNotifyStateUnknown,
                            FBPDetail(base, FBPL(@"notifydiag.out.notAsked")));
    }
    return FBPCheck(title, FBPL(@"notifydiag.checking"), FBPNotifyStateUnknown,
                    FBPDetail(base, FBPL(@"notifydiag.out.checking")));
}

#pragma mark - Bundle identifier

/// Whether a push addressed to Facebook can reach this build at all.
///
/// APNs routes by topic, and the topic is the app's bundle identifier — not the
/// application-identifier entitlement, which re-signing does change. A build
/// installed under an identifier of its own, to sit beside the real app,
/// registers for a topic Meta never pushes to, so nothing arrives however well
/// the rest of this page reads.
+ (K37NotificationCheck *)bundleIdentifierCheck {
    NSString *title = FBPL(@"info.bundleID");
    NSString *base = FBPL(@"notifydiag.bundleid.detail");
    NSString *expected = @"com.facebook.Facebook";
    NSString *actual = NSBundle.mainBundle.bundleIdentifier;

    if ([actual isEqualToString:expected]) {
        return FBPCheck(title, actual, FBPNotifyStatePass,
                        FBPDetail(base, FBPL(@"notifydiag.out.bundleIdOk")));
    }
    return FBPCheck(title, actual.length ? actual : FBPL(@"common.unknown"),
                    FBPNotifyStateFail,
                    FBPDetail(base, FBPL(@"notifydiag.out.bundleIdWrong")));
}

/// Which kind of certificate signed this build. It matters more than it looks:
/// a development signature registers the device with Apple's sandbox push
/// gateway, and Facebook's servers push to the production one, so the two never
/// meet and no notification arrives at all.
+ (K37NotificationCheck *)signingCheck {
    NSString *title = FBPL(@"notifydiag.signing");
    NSString *base = FBPL(@"notifydiag.signing.detail");

    NSString *environment = FBPNotifyPushEnvironment();
    id taskAllow = FBPNotifyEntitlement(CFSTR("get-task-allow"));
    BOOL debuggable = [taskAllow isKindOfClass:NSNumber.class] && [taskAllow boolValue];

    if (!environment) {
        return FBPCheck(title, FBPL(@"notifydiag.signing.unsigned"), FBPNotifyStateFail,
                        FBPDetail(base, FBPL(@"notifydiag.out.signUnsigned")));
    }
    if ([environment isEqualToString:@"production"] && !debuggable) {
        return FBPCheck(title, FBPL(@"notifydiag.signing.distribution"), FBPNotifyStatePass,
                        FBPDetail(base, FBPL(@"notifydiag.out.signDistribution")));
    }
    return FBPCheck(title, FBPL(@"notifydiag.signing.development"), FBPNotifyStateFail,
                    FBPDetail(base, FBPL(@"notifydiag.out.signDevelopment")));
}

+ (K37NotificationCheck *)extensionCheck {
    NSString *title = FBPL(@"notifydiag.extension");
    NSString *base = FBPL(@"notifydiag.extension.detail");
    NSBundle *appex = FBPNotifyServiceExtension();
    if (!appex) {
        return FBPCheck(title, FBPL(@"notifydiag.extension.missing"), FBPNotifyStateFail,
                        FBPDetail(base, FBPL(@"notifydiag.out.extMissing")));
    }
    NSString *binary = appex.executablePath;
    if (!binary) {
        return FBPCheck(title, FBPL(@"notifydiag.extension.missing"), FBPNotifyStateFail,
                        FBPDetail(base, FBPL(@"notifydiag.out.extMissing")));
    }

    BOOL readable = NO;
    BOOL decrypted = FBPNotifyBinaryIsDecrypted(binary, &readable);
    if (!readable) {
        return FBPCheck(title, FBPL(@"notifydiag.extension.unreadable"), FBPNotifyStateUnknown,
                        FBPDetail(base, FBPL(@"notifydiag.out.extUnreadable")));
    }
    if (decrypted) {
        return FBPCheck(title, FBPL(@"notifydiag.extension.decrypted"), FBPNotifyStatePass,
                        FBPDetail(base, FBPL(@"notifydiag.out.extOk")));
    }
    // An App Store copy is encrypted and iOS decrypts it at load, so on an
    // install that kept Facebook's own entitlements this is how it should look.
    // It only means a broken extension on a repackaged build, which has no
    // FairPlay ticket to open it with.
    if (K37OriginalGroup()) {
        return FBPCheck(title, FBPL(@"notifydiag.extension.appStore"), FBPNotifyStatePass,
                        FBPDetail(base, FBPL(@"notifydiag.out.extAppStore")));
    }
    return FBPCheck(title, FBPL(@"notifydiag.extension.encrypted"), FBPNotifyStateFail,
                    FBPDetail(base, FBPL(@"notifydiag.out.extEncrypted")));
}

+ (K37NotificationCheck *)pushEntitlementCheck {
    NSString *title = FBPL(@"notifydiag.push");
    NSString *base = FBPL(@"notifydiag.push.detail");
    NSString *environment = FBPNotifyPushEnvironment();
    if (!environment) {
        return FBPCheck(title, FBPL(@"notifydiag.push.missing"), FBPNotifyStateFail,
                        FBPDetail(base, FBPL(@"notifydiag.out.pushMissing")));
    }
    // The value is Apple's own word, "development" or "production"; either one
    // signs for push, so it is shown rather than judged.
    return FBPCheck(title, environment, FBPNotifyStatePass,
                    FBPDetail(base, [NSString stringWithFormat:FBPL(@"notifydiag.out.pushOk"),
                                                               environment]));
}

/// How the extension reaches the signed-in session.
///
/// Reversing the extension settled this: its binary never mentions
/// group.com.facebook.Facebook at all. It reads the session out of the keychain
/// (service com.facebook.graph, group T84QZS65DQ.platformFamily), and a
/// keychain group survives re-signing. So the question is not whether this
/// build holds Facebook's app group, which it cannot and does not need; it is
/// whether the extension has the bridge that points it at the group this
/// signature did get.
+ (K37NotificationCheck *)bridgeCheck {
    NSString *title = FBPL(@"notifydiag.bridge");
    NSString *base = FBPL(@"notifydiag.bridge.detail");

    // An install that kept Facebook's own entitlements needs none of this: the
    // extension already holds the real groups and reads them directly.
    if (K37OriginalGroup()) {
        return FBPCheck(title, FBPL(@"notifydiag.bridge.native"), FBPNotifyStatePass,
                        FBPDetail(base, FBPL(@"notifydiag.out.bridgeNative")));
    }

    NSBundle *appex = FBPNotifyServiceExtension();
    if (!appex) {
        return FBPCheck(title, FBPL(@"notifydiag.extension.missing"), FBPNotifyStateFail,
                        FBPDetail(base, FBPL(@"notifydiag.out.extMissing")));
    }
    // The extension lives inside our own bundle, so its contents are readable.
    NSString *dylib = [appex.bundlePath
        stringByAppendingPathComponent:@"FBPNotifyBridge.dylib"];
    BOOL installed = [NSFileManager.defaultManager fileExistsAtPath:dylib] ||
        [NSFileManager.defaultManager fileExistsAtPath:[appex.bundlePath stringByAppendingPathComponent:@"Frameworks/FBPNotifyBridge.dylib"]];
    return installed
        ? FBPCheck(title, FBPL(@"notifydiag.bridge.installed"), FBPNotifyStatePass,
                   FBPDetail(base, FBPL(@"notifydiag.out.bridgeOk")))
        : FBPCheck(title, FBPL(@"notifydiag.bridge.absent"), FBPNotifyStateFail,
                   FBPDetail(base, FBPL(@"notifydiag.out.bridgeMissing")));
}

+ (K37NotificationCheck *)keychainCheck {
    NSString *title = FBPL(@"notifydiag.keychain");
    NSString *base = FBPL(@"notifydiag.keychain.detail");

    // What the host app itself says it keeps the session under, read from its
    // own Info.plist rather than written down here: a rebranded build carries
    // a different value, and the extension follows the app's.
    NSString *expected =
        [NSBundle.mainBundle objectForInfoDictionaryKey:@"FBKeychainAccessGroup"];
    id groups = FBPNotifyEntitlement(CFSTR("keychain-access-groups"));
    if (![expected isKindOfClass:NSString.class] || !expected.length || ![groups isKindOfClass:NSArray.class]) {
        return FBPCheck(title, FBPL(@"notifydiag.keychain.none"), FBPNotifyStateFail,
                        FBPDetail(base, FBPL(@"notifydiag.out.keychainNone")));
    }

    // Unlike an app group, a keychain group survives re-signing: the team
    // prefix is rewritten but the name after it is kept, and the extension is
    // re-signed with the same one. So the name is what has to match, not the
    // whole string.
    NSRange dot = [expected rangeOfString:@"."];
    NSString *suffix =
        (dot.location == NSNotFound) ? expected : [expected substringFromIndex:dot.location];
    for (NSString *group in groups) {
        if (![group isKindOfClass:NSString.class]) continue;
        // "TEAMID.*" is a wildcard: it grants every group under that team, the
        // extension's included, so it satisfies this as fully as the name does.
        BOOL wildcard = [group hasSuffix:@".*"];
        if ([group hasSuffix:suffix] || wildcard) {
            NSString *outcome =
                [NSString stringWithFormat:FBPL(wildcard ? @"notifydiag.out.keychainWildcard"
                                                         : @"notifydiag.out.keychainOk"),
                                           group, expected];
            return FBPCheck(title, group, FBPNotifyStatePass, FBPDetail(base, outcome));
        }
    }
    NSString *first = [[groups firstObject] isKindOfClass:NSString.class] ? [groups firstObject] : nil;
    NSString *outcome =
        [NSString stringWithFormat:FBPL(@"notifydiag.out.keychainMismatch"),
                                   first.length ? first : FBPL(@"notifydiag.keychain.none"),
                                   expected];
    return FBPCheck(title, first.length ? first : FBPL(@"notifydiag.keychain.none"),
                    FBPNotifyStateFail, FBPDetail(base, outcome));
}

/// The entitlements Facebook's notification path depends on. Named here only as
/// keys to look up; every value reported is read from the signature this build
/// actually carries.
+ (K37NotificationCheck *)entitlementsCheck {
    NSString *title = FBPL(@"notifydiag.entitlements");
    NSString *base = FK3VNL(@"k_ents_desc");

    NSArray<NSArray<NSString *> *> *wanted = @[
        @[ @"aps-environment", FBPL(@"notifydiag.ent.push") ],
        @[ @"com.apple.developer.usernotifications.communication",
           FBPL(@"notifydiag.ent.communication") ],
        @[ @"com.apple.developer.usernotifications.time-sensitive",
           FBPL(@"notifydiag.ent.timeSensitive") ],
    ];

    NSMutableArray<K37NotificationCheck *> *children = [NSMutableArray array];
    NSUInteger granted = 0;
    for (NSArray<NSString *> *entry in wanted) {
        id value = FBPNotifyEntitlement((__bridge CFStringRef)entry[0]);
        BOOL has = [value isKindOfClass:NSString.class] ? [@[@"development",@"production"] containsObject:value] : [value isEqual:@YES];
        if (has) granted++;
        [children addObject:[[K37NotificationCheck alloc]
            initWithTitle:entry[1]
                    value:(has ? FBPL(@"notifydiag.ent.granted") : FBPL(@"notifydiag.ent.missing"))
                    state:(has ? FBPNotifyStatePass : FBPNotifyStateFail)
                   detail:entry[0]
                 children:nil]];
    }

    NSString *value = [NSString stringWithFormat:FBPL(@"notifydiag.entitlements.count"),
                                                 (unsigned long)granted,
                                                 (unsigned long)children.count];
    // Every entitlement listed here is one the app itself needs, so any of
    // them missing is a failure.
    BOOL anyFailed = NO;
    for (K37NotificationCheck *child in children) {
        if (child.state == FBPNotifyStateFail) anyFailed = YES;
    }
    FBPNotifyState state = anyFailed ? FBPNotifyStateFail : FBPNotifyStatePass;

    // Name the ones still outstanding, so the page says which of the four it
    // means rather than leaving the count to be decoded.
    NSMutableArray<NSString *> *outstanding = [NSMutableArray array];
    for (K37NotificationCheck *child in children) {
        if (child.state == FBPNotifyStateFail) [outstanding addObject:child.title];
    }
    NSString *outcome =
        outstanding.count
            ? [NSString stringWithFormat:FBPL(@"notifydiag.out.entMissing"),
                        [outstanding componentsJoinedByString:FBPL(@"notifydiag.summary.separator")]]
            : [NSString stringWithFormat:FBPL(@"notifydiag.entitlements.count"),(unsigned long)granted,(unsigned long)children.count];

    return [[K37NotificationCheck alloc] initWithTitle:title value:value state:state
                                          detail:FBPDetail(base, outcome) children:children];
}

+ (NSString *)summaryOf:(NSArray<K37NotificationCheck *> *)checks {
    NSMutableArray<NSString *> *failed = [NSMutableArray array];
    NSMutableArray<NSString *> *unknown = [NSMutableArray array];
    for (K37NotificationCheck *check in checks) {
        if (check.state == FBPNotifyStateFail) [failed addObject:check.title];
        if (check.state == FBPNotifyStateUnknown) [unknown addObject:check.title];
    }
    if (!failed.count && !unknown.count) {
        // Worth saying even when everything passes: chat is decrypted inside
        // the extension from a container no re-signed build can open, so a
        // green page still does not promise Messenger text.
        return [NSString stringWithFormat:@"%@ %@", FBPL(@"notifydiag.summary.ok"),
                                          FBPL(@"notifydiag.summary.chat")];
    }

    NSString *separator = FBPL(@"notifydiag.summary.separator");
    if (!failed.count) {
        return [NSString stringWithFormat:FBPL(@"notifydiag.summary.unknown"),
                                          [unknown componentsJoinedByString:separator]];
    }
    // Naming the failures is the whole point of the line, so the generic-text
    // warning only follows when something actually failed.
    return [NSString stringWithFormat:FBPL(@"notifydiag.summary.failed"),
                                      [failed componentsJoinedByString:separator]];
}

+ (NSArray<K37NotificationCheck *> *)checks {
    // Asked for again on every build of the page: the permission is the one a
    // user leaves to change in Settings and comes straight back from.

    NSMutableArray *checks=[NSMutableArray array];
    for (NSString *name in @[@"permissionCheck",@"bundleIdentifierCheck",@"signingCheck",@"extensionCheck",
                             @"pushEntitlementCheck",@"bridgeCheck",@"keychainCheck",@"entitlementsCheck"]) {
        signingUnknown=NO;
        SEL sel=NSSelectorFromString(name);
        K37NotificationCheck *check=((id(*)(id,SEL))objc_msgSend)(self,sel);
        if (signingUnknown)
            check=FBPCheck(check.title,FK3VNL(@"ns_unknown"),FBPNotifyStateUnknown,FK3VNL(@"ns_unknown"));
        [checks addObject:check];
    }
    return checks;
}
#pragma mark - Export

+ (NSDictionary *)dictionaryForCheck:(K37NotificationCheck *)check {
    NSString *state = @"unknown";
    if (check.state == FBPNotifyStatePass) state = @"pass";
    if (check.state == FBPNotifyStateFail) state = @"fail";

    NSMutableDictionary *entry = [@{ @"check" : check.title,
                                     @"result" : check.value,
                                     @"state" : state } mutableCopy];
    if (check.children.count) {
        NSMutableArray *children = [NSMutableArray array];
        for (K37NotificationCheck *child in check.children) {
            [children addObject:[self dictionaryForCheck:child]];
        }
        entry[@"entries"] = children;
    } else if (check.detail.length) {
        // A leaf's detail is the entitlement key it read; the parents' is page
        // prose, which a report does not need.
        entry[[check.detail containsString:@" "] ? @"detail" : @"key"] = check.detail;
    }
    return entry;
}


@end

// PHAccessLevelAddOnly is independent of APNs and of the signing identity.
static BOOL K37HasAddDescription(void) {
    id use=[NSBundle.mainBundle objectForInfoDictionaryKey:@"NSPhotoLibraryAddUsageDescription"];
    return [use isKindOfClass:NSString.class] && [use stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length>0;
}
static void K37Info(UIViewController *host,NSString *title,NSString *text,BOOL settings) {
    if (!host.viewIfLoaded.window || host.presentedViewController) return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:title message:text preferredStyle:UIAlertControllerStyleAlert];
    if (settings) [alert addAction:[UIAlertAction actionWithTitle:FK3VNL(@"n_settings") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
        [UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [host presentViewController:alert animated:YES completion:nil];
}
NSString *K37PhotoStatus(void) {
    switch ([PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly]) {
        case PHAuthorizationStatusAuthorized:
        case PHAuthorizationStatusLimited: return FK3VNL(@"kp_granted");
        case PHAuthorizationStatusDenied: return FK3VNL(@"ns_denied");
        case PHAuthorizationStatusRestricted: return FK3VNL(@"kp_restricted");
        case PHAuthorizationStatusNotDetermined: return K37HasAddDescription() ? FK3VNL(@"kp_ask") : FK3VNL(@"kp_unavailable");
        default: return FK3VNL(@"ns_unknown");
    }
}
void K37AskPhotos(UIViewController *host,dispatch_block_t done) {
    static BOOL pending;
    if (pending || !host.viewIfLoaded.window || host.presentedViewController) return;
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if (status==PHAuthorizationStatusNotDetermined && K37HasAddDescription()) {
        pending=YES;
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus result) {
            dispatch_async(dispatch_get_main_queue(),^{ pending=NO; if (done) done(); });
        }];
        return;
    }
    if (done) done();
    NSString *reason=status==PHAuthorizationStatusNotDetermined ? @"NSPhotoLibraryAddUsageDescription" : FK3VNLDesc(@"k_photo_access");
    K37Info(host,FK3VNL(@"k_photo_access"),[NSString stringWithFormat:@"%@\n\n%@",K37PhotoStatus(),reason],
            status==PHAuthorizationStatusDenied || status==PHAuthorizationStatusAuthorized || status==PHAuthorizationStatusLimited);
}
static NSArray<NSString *> *K37CheckKeys(void) {
    return @[@"k_permission",@"k_bundleid",@"k_signing",@"k_service",@"k_push",@"k_bridge",@"k_share",@"k_ents"];
}
BOOL K37IsNotifyCheck(NSString *key) { return [K37CheckKeys() containsObject:key]; }

@interface K37NoticeDetails : UITableViewController
@property(nonatomic,copy) NSArray<NSString *> *rows;
@property(nonatomic,copy) NSString *explanation;
@property(nonatomic) BOOL offerSettings;
@end
@implementation K37NoticeDetails
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {return self.rows.count;}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    UIListContentConfiguration *config=[UIListContentConfiguration cellConfiguration];
    config.text=self.rows[index.row]; config.textProperties.numberOfLines=0;
    config.textProperties.font=[UIFont preferredFontForTextStyle:UIFontTextStyleCallout];
    cell.contentConfiguration=config; cell.selectionStyle=UITableViewCellSelectionStyleNone;
    return cell;
}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section { return self.explanation; }
- (void)viewDidLoad {
    [super viewDidLoad];
    if (self.offerSettings)
        self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:FK3VNL(@"n_settings") style:UIBarButtonItemStylePlain target:self action:@selector(open:)];
}
- (void)open:(id)sender { K37OpenNotificationSettings(); }
@end

void K37ShowCheck(UIViewController *host,NSString *key,NSDictionary *values) {
    if (!host.viewIfLoaded.window || host.presentedViewController) return;
    if (!values[key]) { K37Info(host,FK3VNL(key),FK3VNL(@"n_checking"),NO); return; }
    K37NoticeDetails *vc=[[K37NoticeDetails alloc] initWithStyle:UITableViewStyleInsetGrouped];
    vc.title=FK3VNL(key);
    vc.offerSettings=[key isEqualToString:@"k_permission"];
    vc.rows=[values[[key stringByAppendingString:@".rows"]] componentsSeparatedByString:@"\n"] ?: @[values[key]];
    vc.explanation=values[[key stringByAppendingString:@".detail"]];
    [host.navigationController pushViewController:vc animated:YES];
}
void K37TestNotice(UIViewController *host) {
    UNUserNotificationCenter *center=UNUserNotificationCenter.currentNotificationCenter;
    [center getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings){
        UNAuthorizationStatus s=settings.authorizationStatus;
        if (!settings || (s!=UNAuthorizationStatusAuthorized && s!=UNAuthorizationStatusProvisional && s!=UNAuthorizationStatusEphemeral)) {
            dispatch_async(dispatch_get_main_queue(),^{ K37Info(host,FK3VNL(@"k_test_push"),FK3VNL(s==UNAuthorizationStatusDenied ? @"ns_denied" : @"ns_unasked"),YES); });
            return;
        }
        UNMutableNotificationContent *content=[UNMutableNotificationContent new];
        content.title=@"K37Face";
        content.body=FK3VNL(@"k_test_push_desc");
        content.sound=UNNotificationSound.defaultSound;
        UNNotificationRequest *request=[UNNotificationRequest requestWithIdentifier:@"com.kitsudo.K37Face.local-test" content:content
            trigger:[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:5 repeats:NO]];
        [center addNotificationRequest:request withCompletionHandler:^(NSError *error){
            dispatch_async(dispatch_get_main_queue(),^{
                K37Info(host,FK3VNL(@"k_test_push"),error.localizedDescription ?: FK3VNL(@"kp_sent"),NO);
            });
        }];
    }];
}


// Read only the current application's signing flags. Never read keychain items or APNs tokens.
static NSDictionary *K37SigningStatus(void) {
    typedef CFTypeRef (*CreateTask)(CFAllocatorRef);
    typedef CFTypeRef (*CopyValue)(CFTypeRef,CFStringRef,CFErrorRef *);
    CreateTask create=(CreateTask)dlsym(RTLD_DEFAULT,"SecTaskCreateFromSelf");
    CopyValue copy=(CopyValue)dlsym(RTLD_DEFAULT,"SecTaskCopyValueForEntitlement");
    CFTypeRef task=(create && copy) ? create(NULL) : NULL;
    NSMutableDictionary *result=[NSMutableDictionary dictionary];
    NSDictionary *names=@{@"aps-environment":@"push",
        @"com.apple.developer.usernotifications.communication":@"communication",
        @"com.apple.developer.usernotifications.time-sensitive":@"urgent",
        @"keychain-access-groups":@"sharing"};
    for (NSString *key in names) {
        CFErrorRef failure=NULL;
        id value=task ? CFBridgingRelease(copy(task,(__bridge CFStringRef)key,&failure)) : nil;
        NSString *state=@"unknown";
        if (task && !failure) {
            if ([key isEqualToString:@"aps-environment"]) {
                state=[@[@"development",@"production"] containsObject:value ?: @""] ? value : @"missing";
            } else if ([key isEqualToString:@"keychain-access-groups"]) {
                state=([value isKindOfClass:NSArray.class] && [value count]) ? @"yes" : @"missing";
            } else state=[value isEqual:@YES] ? @"yes" : @"missing";
        }
        if (failure) CFRelease(failure);
        result[names[key]]=state;
    }
    if (task) CFRelease(task);
    return result;
}

static NSString *K37Switch(UNNotificationSetting value) {
    switch (value) {
        case UNNotificationSettingEnabled: return @"yes";
        case UNNotificationSettingDisabled: return @"no";
        case UNNotificationSettingNotSupported: return @"na";
    }
    return @"unknown";
}

static NSDictionary *K37ExtensionStatus(void) {
    NSString *status=@"missing", *bridge=@"missing";
    NSURL *root=NSBundle.mainBundle.builtInPlugInsURL;
    NSError *error=nil;
    NSFileManager *fm=NSFileManager.defaultManager;
    NSArray *urls=root ? [fm contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:&error] : nil;
    if (error && error.code!=NSFileReadNoSuchFileError) status=bridge=@"unknown";
    for (NSURL *url in urls) {
        if (![url.pathExtension isEqualToString:@"appex"]) continue;
        NSDictionary *info=[NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]];
        if (!info) { status=bridge=@"unknown"; continue; }
        if (![info[@"NSExtension"][@"NSExtensionPointIdentifier"] isEqualToString:@"com.apple.usernotifications.service"]) continue;
        status=@"yes";
        bridge=@"missing";
        for (NSString *path in @[@"FBPNotifyBridge.dylib",@"Frameworks/FBPNotifyBridge.dylib"]) {
            if ([fm fileExistsAtPath:[url URLByAppendingPathComponent:path].path]) bridge=@"yes";
        }
        break;
    }
    return @{@"service":status,@"bridge":bridge};
}

static void K37NotificationSnapshot(void (^completion)(NSDictionary *)) {
    BOOL registered=UIApplication.sharedApplication.isRegisteredForRemoteNotifications;
    [UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *s) {
        NSString *permission=@"unknown";
        switch (s.authorizationStatus) {
            case UNAuthorizationStatusAuthorized: permission=@"allowed"; break;
            case UNAuthorizationStatusDenied: permission=@"denied"; break;
            case UNAuthorizationStatusNotDetermined: permission=@"unasked"; break;
            case UNAuthorizationStatusProvisional: permission=@"quiet"; break;
            case UNAuthorizationStatusEphemeral: permission=@"temporary"; break;
        }
        NSString *preview=@"unknown";
        switch (s.showPreviewsSetting) {
            case UNShowPreviewsSettingAlways: preview=@"always"; break;
            case UNShowPreviewsSettingWhenAuthenticated: preview=@"unlocked"; break;
            case UNShowPreviewsSettingNever: preview=@"never"; break;
        }
        NSMutableDictionary *data=[@{@"permission":permission,@"alert":K37Switch(s.alertSetting),
            @"sounds":K37Switch(s.soundSetting),@"badge":K37Switch(s.badgeSetting),
            @"lock":K37Switch(s.lockScreenSetting),@"center":K37Switch(s.notificationCenterSetting),
            @"preview":preview,@"time":K37Switch(s.timeSensitiveSetting),
            @"scheduled":K37Switch(s.scheduledDeliverySetting),
            @"critical":K37Switch(s.criticalAlertSetting),@"siri":K37Switch(s.announcementSetting),
            @"car":K37Switch(s.carPlaySetting),@"registered":registered?@"yes":@"no",
            @"bundle":NSBundle.mainBundle.bundleIdentifier ?: @"unknown"} mutableCopy];
        [data addEntriesFromDictionary:K37SigningStatus()];
        [data addEntriesFromDictionary:K37ExtensionStatus()];
        dispatch_async(dispatch_get_main_queue(),^{
            gFBPNotifyAuthorizationKnown=s!=nil;
            gFBPNotifyAuthorization=s.authorizationStatus;
            gFBPNotifyAlertSetting=s.alertSetting;
            completion(data.copy);
        });
    }];
}

void K37ReadNotificationStatus(void (^completion)(NSDictionary<NSString *,NSString *> *)) {
    K37NotificationSnapshot(^(NSDictionary *data){
        NSMutableDictionary *result=[NSMutableDictionary dictionary];
        NSArray<K37NotificationCheck *> *checks=[K37NotificationChecks checks];
        NSArray *keys=K37CheckKeys();
        for (NSUInteger i=0; i<MIN(checks.count,keys.count); ++i) {
            K37NotificationCheck *check=checks[i];
            NSString *key=keys[i];
            result[key]=check.value ?: FK3VNL(@"ns_unknown");
            result[[key stringByAppendingString:@".detail"]]=check.detail ?: @"";
            NSMutableArray *lines=[NSMutableArray arrayWithObject:result[key]];
            for (K37NotificationCheck *child in check.children)
                [lines addObject:[NSString stringWithFormat:@"%@  ·  %@",child.title,child.value]];
            NSArray *fields=@[];
            if ([key isEqual:@"k_permission"]) fields=@[@"alert",@"sounds",@"badge",@"lock",@"center",@"preview",@"time",@"scheduled",@"critical",@"siri",@"car"];
            if ([key isEqual:@"k_push"]) fields=@[@"registered"];
            for (NSString *field in fields)
                [lines addObject:[NSString stringWithFormat:@"%@  ·  %@",FK3VNL([@"ns_" stringByAppendingString:field]),FK3VNL([@"ns_" stringByAppendingString:data[field]])]];
            result[[key stringByAppendingString:@".rows"]]=[lines componentsJoinedByString:@"\n"];
        }
        result[@"footer"]=[NSString stringWithFormat:@"%@\n\n%@",[K37NotificationChecks summaryOf:checks],FBPL(@"footer.notifyexport")];
        completion(result.copy);
    });
}

void K37OpenNotificationSettings(void) {
    UIApplication *app=UIApplication.sharedApplication;
    NSString *url=UIApplicationOpenSettingsURLString;
    if (@available(iOS 16.0,*)) url=UIApplicationOpenNotificationSettingsURLString;
    [app openURL:[NSURL URLWithString:url] options:@{} completionHandler:^(BOOL opened){
        if (!opened && ![url isEqualToString:UIApplicationOpenSettingsURLString])
            [app openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];
    }];
}

void K37ExportNotificationStatus(UIViewController *host, UIView *source) {
    K37NotificationSnapshot(^(NSDictionary *values) {
        if (!host.viewIfLoaded.window || host.presentedViewController) return;
        NSMutableArray *report=[NSMutableArray array];
        for (K37NotificationCheck *check in [K37NotificationChecks checks])
            [report addObject:[K37NotificationChecks dictionaryForCheck:check]];
        NSDictionary *info=@{@"checks":report,@"schema":@2,@"version":FBP_VERSION,@"iOS":UIDevice.currentDevice.systemVersion,
                             @"notifications":values};
        NSData *data=[NSJSONSerialization dataWithJSONObject:info options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:nil];
        NSString *name=[NSString stringWithFormat:@"K37Face-notifications-%@.json",NSUUID.UUID.UUIDString];
        NSURL *path=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
        if (![data writeToURL:path options:NSDataWritingAtomic|NSDataWritingFileProtectionComplete error:nil]) {
            UIAlertController *error=[UIAlertController alertControllerWithTitle:FK3VNL(@"section_notifications")
                message:FK3VNL(@"n_report_error") preferredStyle:UIAlertControllerStyleAlert];
            [error addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
            [host presentViewController:error animated:YES completion:nil];
            return;
        }
        UIActivityViewController *share=[[UIActivityViewController alloc] initWithActivityItems:@[path] applicationActivities:nil];
        UIView *anchor=source.window ? source : host.view;
        share.popoverPresentationController.sourceView=anchor;
        share.popoverPresentationController.sourceRect=anchor.bounds;
        share.completionWithItemsHandler=^(UIActivityType type, BOOL sent, NSArray *items, NSError *error){
            [NSFileManager.defaultManager removeItemAtURL:path error:nil];
        };
        [host presentViewController:share animated:YES completion:nil];
    });
}
