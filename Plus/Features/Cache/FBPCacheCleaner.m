#import "FBPCacheCleaner.h"
#import "FBPPrefs.h"

#import <WebKit/WebKit.h>

#import "FBPTrace.h"

// Manual cleanup of this application’s Library/Caches only.
static BOOL FBPIsProtectedComponent(NSString *name) {
    static NSSet<NSString *> *protected;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        protected = [NSSet setWithArray:@[
            // Session and credential stores. HTTPStorages is where iOS 13+
            // keeps cookies and URL-session state, so losing it signs out.
            @"Cookies",
            @"Cookies.binarycookies",
            @"HTTPStorages",
            @"Keychains",
            @"WebKit",
            @"WebsiteData",
            @"FBAPISessionLoggedInUserIDCache",
            @"AppAttestationStorageReinstallationFlagKey",

            // Preferences, in both the system spelling and Facebook's own.
            @"Preferences",
            @"metaUserDefaults",
            @"com.facebook.Facebook.preferences",

            // This tweak's own state, the log mirror included: deleting a file
            // an open descriptor is writing to leaves it logging to nothing.
            @"FacebookPlus",
            @"FacebookPlusFonts",
            @"facebook-plus-trace.log",
            @"facebook-plus-trace.log.day",

            @".com.apple.mobile_container_manager.metadata.plist",
        ]];
    });

    if (!name.length) {
        return YES;
    }
    if ([protected containsObject:name]) {
        return YES;
    }
    // App-Group containers hold the session the app and the extension share,
    // and a re-signed build's redirect puts them under Documents.
    if ([name hasPrefix:@"group.com.facebook."] || [name hasPrefix:@"group.com.metaplatforms."]) {
        return YES;
    }
    return [name hasSuffix:@".plist"];
}

/// YES when any component of this path is protected.
static BOOL FBPIsProtectedPath(NSString *path) {
    if (!path.length) {
        return YES;
    }
    for (NSString *component in path.pathComponents) {
        if (FBPIsProtectedComponent(component)) {
            return YES;
        }
    }
    return NO;
}
static unsigned long long FBPSizeOfPath(NSString *path, NSFileManager *fm) {
    if (!path.length) {
        return 0;
    }
    BOOL isDirectory = NO;
    if (![fm fileExistsAtPath:path isDirectory:&isDirectory]) {
        return 0;
    }
    if (!isDirectory) {
        return [fm attributesOfItemAtPath:path error:NULL].fileSize;
    }

    unsigned long long total = 0;
    NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:path];
    // The loop variable is unused on purpose: -fileAttributes describes the
    // item just produced, so there is no second stat.
    for (NSString *__unused relative in enumerator) {
        NSDictionary *attributes = enumerator.fileAttributes;
        if (![attributes[NSFileType] isEqual:NSFileTypeDirectory]) {
            total += attributes.fileSize;
        }
    }
    return total;
}

/// Disposes of one item known to be safe to lose: renamed into @c staging when
/// one was given, unlinked otherwise. Only the unlinking path measures, because
/// staging runs on the main thread during launch and a size is a second walk.
static unsigned long long FBPReclaimItem(NSString *path,
                                         NSFileManager *fm,
                                         NSString *_Nullable staging) {
    if (staging.length) {
        NSString *destination =
            [staging stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        [fm moveItemAtPath:path toPath:destination error:NULL];
        return 0;
    }
    unsigned long long size = FBPSizeOfPath(path, fm);
    return [fm removeItemAtPath:path error:NULL] ? size : 0;
}

/// Reclaims a file, or the unprotected parts of a directory, reporting bytes
/// freed. A directory is taken outright only once it is known to hold nothing
/// protected; otherwise its children are handled one by one and it stays.
static unsigned long long FBPReclaimPath(NSString *path,
                                         NSFileManager *fm,
                                         NSString *_Nullable staging) {
    if (!path.length || FBPIsProtectedPath(path) || [fm destinationOfSymbolicLinkAtPath:path error:NULL]) {
        return 0;
    }

    BOOL isDirectory = NO;
    if (![fm fileExistsAtPath:path isDirectory:&isDirectory]) {
        return 0;
    }

    if (!isDirectory) {
        return FBPReclaimItem(path, fm, staging);
    }

    // Nothing in the tree has to survive, so one operation does it atomically.
    BOOL holdsProtected = NO;
    NSDirectoryEnumerator *scan = [fm enumeratorAtPath:path];
    for (NSString *relative in scan) {
        if (FBPIsProtectedPath(relative) || [scan.fileAttributes.fileType isEqualToString:NSFileTypeSymbolicLink]) {
            holdsProtected = YES;
            break;
        }
    }

    if (!holdsProtected) {
        return FBPReclaimItem(path, fm, staging);
    }

    unsigned long long freed = 0;
    for (NSString *child in [fm contentsOfDirectoryAtPath:path error:NULL]) {
        freed += FBPReclaimPath([path stringByAppendingPathComponent:child], fm, staging);
    }
    return freed;
}

static unsigned long long FBPReclaimContentsOfDirectory(NSString *directory,
                                                        NSFileManager *fm,
                                                        NSString *_Nullable staging) {
    if (!directory.length) {
        return 0;
    }
    BOOL isDirectory = NO;
    if (![fm fileExistsAtPath:directory isDirectory:&isDirectory] || !isDirectory) {
        return 0;
    }

    unsigned long long freed = 0;
    for (NSString *child in [fm contentsOfDirectoryAtPath:directory error:NULL]) {
        freed += FBPReclaimPath([directory stringByAppendingPathComponent:child], fm, staging);
    }
    return freed;
}

/// Facebook's CASK stores **under a caches directory only**: one outside is not
/// a cache but account-scoped state, and the App-Group container is what the
/// notification extension reads the session from.
@implementation FBPCacheCleaner
+ (void)clearAllCachesWithCompletion:(void (^)(unsigned long long))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSFileManager *fm = NSFileManager.defaultManager;
        NSString *cache = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
        unsigned long long freed = 0;
        if (cache.length && ![fm destinationOfSymbolicLinkAtPath:cache error:nil]) {
            freed = FBPReclaimContentsOfDirectory(cache, fm, nil);
        }
        [NSURLCache.sharedURLCache removeAllCachedResponses];
        dispatch_async(dispatch_get_main_queue(), ^{
            NSSet *types = [NSSet setWithObjects:WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache, nil];
            [WKWebsiteDataStore.defaultDataStore removeDataOfTypes:types modifiedSince:NSDate.distantPast completionHandler:^{
                if (completion) completion(freed);
            }];
        });
    });
}

+ (NSString *)formattedByteSize:(unsigned long long)bytes {
    return [NSByteCountFormatter stringFromByteCount:(long long)bytes
                                          countStyle:NSByteCountFormatterCountStyleFile];
}

@end
