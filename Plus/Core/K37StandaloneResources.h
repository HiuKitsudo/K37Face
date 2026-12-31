#pragma once
#import <Foundation/Foundation.h>
#import <dlfcn.h>

#ifdef FK3VN_STANDALONE
// A TrollFools install can put resources alongside the dylib or at the app root.
// Reject leftovers from older installs. A bare dylib uses its built-in tables.
static inline NSBundle *K37StandaloneResources(NSString *name, NSString *identifier) {
    NSString *app = NSBundle.mainBundle.bundlePath;
    NSMutableOrderedSet<NSString *> *folders = [NSMutableOrderedSet orderedSet];
    Dl_info info;
    if (dladdr((const void *)&K37StandaloneResources, &info) && info.dli_fname) {
        NSString *image = [NSString stringWithUTF8String:info.dli_fname];
        if (image.length) [folders addObject:image.stringByDeletingLastPathComponent];
    }
    [folders addObject:app];
    [folders addObject:[app stringByAppendingPathComponent:@"Frameworks"]];
    for (NSString *folder in folders) {
        NSBundle *bundle = [NSBundle bundleWithPath:[folder stringByAppendingPathComponent:name]];
        if ([bundle.bundleIdentifier isEqualToString:identifier] &&
            [[bundle objectForInfoDictionaryKey:@"CFBundleVersion"] isEqualToString:FBP_VERSION]) {
            return bundle;
        }
    }
    return NSBundle.mainBundle;
}
#endif
