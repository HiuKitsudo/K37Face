#import "FK3VNL10n.h"
#import "FK3VNPrefs.h"
#import <dlfcn.h>
#import "K37StandaloneResources.h"
#import "FK3VNEmbedded.inc"

#ifndef FK3VN_STANDALONE
// Dùng làm "mốc" để dladdr xác định file .dylib nào đang chạy đoạn code này,
// từ đó suy ra thư mục chứa nó (đường dẫn tuyệt đối của FK3VN.dylib khi đã
// được nạp vào tiến trình Facebook — dù cài qua deb, TrollFools hay nhúng IPA).
static void FK3VNL10nAnchorSymbol(void) {}
#endif

static NSString *const kFK3VNSystemLanguageSentinel = @"system";

static NSBundle *FK3VNBaseResourceBundle(void) {
    static NSBundle *bundle;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
#ifdef FK3VN_STANDALONE
        bundle = K37StandaloneResources(@"FK3VN.bundle", @"com.kitsudo.fk3vn.resources");
#else
        NSMutableArray<NSString *> *candidates = [NSMutableArray array];

        // 1) Cạnh chính file dylib đang chạy — bao phủ TrollFools (dylib +
        //    bundle được tiêm chung 1 thư mục Frameworks) và trường hợp nhúng
        //    thẳng vào IPA (Payload/Facebook.app/FK3VN.bundle cạnh Facebook).
        Dl_info info;
        if (dladdr((const void *)&FK3VNL10nAnchorSymbol, &info) && info.dli_fname) {
            NSString *dylibPath = [NSString stringWithUTF8String:info.dli_fname];
            NSString *dylibDir = [dylibPath stringByDeletingLastPathComponent];
            NSString *base = dylibDir;
            for (int i=0; i<6 && base.length>1; ++i) {
                [candidates addObject:[base stringByAppendingPathComponent:@"Library/Application Support/FK3VN.bundle"]];
                base = base.stringByDeletingLastPathComponent;
            }
            [candidates addObject:[dylibDir stringByAppendingPathComponent:@"FK3VN.bundle"]];
        }

        // 2) Cài qua .deb trên rootless jailbreak (Dopamine / palera1n - procursus)
        [candidates addObject:@"/var/jb/Library/Application Support/FK3VN.bundle"];

        // 3) Cài qua .deb trên rootful jailbreak (unc0ver / checkra1n cũ)
        [candidates addObject:@"/Library/Application Support/FK3VN.bundle"];

        // 4) Bundle chính của app (phòng khi bundle được copy thẳng vào đó)
        [candidates addObject:[[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"FK3VN.bundle"]];

        for (NSString *path in candidates) {
            NSBundle *b = [NSBundle bundleWithPath:path];
            if (b && [[NSFileManager defaultManager] fileExistsAtPath:path]) {
                bundle = b;
                break;
            }
        }

        if (!bundle) {
            NSLog(@"[FK3VN] KHÔNG tìm thấy FK3VN.bundle ở bất kỳ đường dẫn nào đã thử: %@ — giao diện sẽ hiển thị key thô thay vì tiếng Việt/Anh.", candidates);
            bundle = [NSBundle mainBundle];
        }
#endif
    });
    return bundle;
}

NSArray<NSString *> *FK3VNAvailableLanguageCodes(void) {
    static NSArray<NSString *> *codes;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSBundle *base = FK3VNBaseResourceBundle();
        if (base == NSBundle.mainBundle) {
            codes = [[FK3VNEmbeddedLanguages() allKeys] sortedArrayUsingSelector:@selector(compare:)];
            return;
        }
        NSArray<NSString *> *contents = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:base.bundlePath error:nil];
        NSMutableArray<NSString *> *result = [NSMutableArray array];
        for (NSString *entry in contents) {
            if ([entry hasSuffix:@".lproj"]) {
                [result addObject:[entry stringByDeletingPathExtension]];
            }
        }
        // Không hard-code danh sách: bundle có thêm .lproj nào thì bảng chọn
        // ngôn ngữ tự có thêm ngôn ngữ đó, không cần sửa code chỗ nào khác.
        [result sortUsingSelector:@selector(compare:)];
        codes = result.count ? result : @[@"en"];
    });
    return codes;
}

/// Ngôn ngữ đang thật sự áp dụng (đã quy đổi "system" -> mã cụ thể).
static NSString *FK3VNResolveLanguageCode(void) {
    NSString *override = [FK3VNPrefs shared].languageOverride;
    NSArray<NSString *> *available = FK3VNAvailableLanguageCodes();

    if (override.length > 0 && ![override isEqualToString:kFK3VNSystemLanguageSentinel] && [available containsObject:override]) {
        return override;
    }

    // "system" hoặc override không hợp lệ -> chọn theo ngôn ngữ ưu tiên của máy,
    // khớp danh sách .lproj mình thật sự có, không phải hỏi thẳng hệ thống rồi
    // nhận về 1 ngôn ngữ mà bundle chưa dịch.
    NSArray<NSString *> *preferred = [NSBundle preferredLocalizationsFromArray:available
                                                                  forPreferences:[NSLocale preferredLanguages]];
    if (preferred.count > 0) return preferred.firstObject;
    return available.firstObject ?: @"en";
}

static NSMutableDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *sFK3VNStringsCache;

static NSDictionary<NSString *, NSString *> *FK3VNStringsTable(NSString *code) {
    if (!sFK3VNStringsCache) sFK3VNStringsCache = [NSMutableDictionary new];
    NSDictionary<NSString *, NSString *> *cached = sFK3VNStringsCache[code];
    if (cached) return cached;

    NSBundle *base = FK3VNBaseResourceBundle();
    // API chính thức của Apple để lấy resource theo 1 ngôn ngữ CỤ THỂ, bất kể
    // ngôn ngữ ưu tiên hiện tại của hệ thống là gì — đúng thứ cần cho việc tự
    // chọn ngôn ngữ ngay trong app thay vì phải đổi Settings > General > Language.
    if (base == NSBundle.mainBundle) return FK3VNEmbeddedLanguages()[code] ?: FK3VNEmbeddedLanguages()[@"en"];
    NSString *path = [base pathForResource:@"Localizable" ofType:@"strings" inDirectory:nil forLocalization:code];
    if (!path) {
        // Phòng khi forLocalization: không khớp (vd tên .lproj không chuẩn),
        // fallback về cách tìm mặc định của chính bundle.
        path = [base pathForResource:@"Localizable" ofType:@"strings"];
    }

    NSDictionary<NSString *, NSString *> *dict = path ? [NSDictionary dictionaryWithContentsOfFile:path] : nil;
    if (!dict) dict = @{};
    sFK3VNStringsCache[code] = dict;
    return dict;
}

void FK3VNInvalidateLanguageCache(void) {
    [sFK3VNStringsCache removeAllObjects];
}

NSString *FK3VNL(NSString *key) {
    NSString *code = FK3VNResolveLanguageCode();
    NSDictionary<NSString *, NSString *> *table = FK3VNStringsTable(code);
    NSString *result = table[key] ?: FK3VNEmbeddedLanguages()[code][key] ?: FK3VNEmbeddedLanguages()[@"en"][key];
    if (!result) {
        NSLog(@"[FK3VN] Thiếu bản dịch cho key '%@' (ngôn ngữ '%@') trong Localizable.strings", key, code);
        return key;
    }
    return result;
}

NSString *FK3VNLDesc(NSString *key) {
    return FK3VNL([key stringByAppendingString:@"_desc"]);
}

NSString *FK3VNLanguageDisplayName(NSString *code) {
    NSLocale *ownLocale = [[NSLocale alloc] initWithLocaleIdentifier:code];
    NSString *name = [ownLocale localizedStringForLanguageCode:code];
    if (name.length == 0) return code.uppercaseString;
    NSString *firstChar = [name substringToIndex:1].uppercaseString;
    NSString *rest = [name substringFromIndex:1];
    return [firstChar stringByAppendingString:rest];
}

NSString *FK3VNLanguageShortLabel(NSString *code) {
    if (code.length == 0) return @"?";
    NSString *first = [code substringToIndex:1].uppercaseString;
    NSString *rest = code.length > 1 ? [code substringWithRange:NSMakeRange(1, 1)].lowercaseString : @"";
    return [first stringByAppendingString:rest];
}
