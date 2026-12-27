#import "FK3VNVideoQualityCache.h"
#import "FK3VNL10n.h"

@interface FK3VNVideoQualityCache ()
@property (nonatomic, strong) NSMutableArray<NSDictionary<NSString *, NSURL *> *> *recent;
@property (nonatomic, strong) NSMutableArray<NSDate *> *recentTimestamps;
@end

@implementation FK3VNVideoQualityCache

static const NSUInteger kFK3VNQualityCacheLimit = 12;

+ (instancetype)shared {
    static FK3VNVideoQualityCache *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [FK3VNVideoQualityCache new];
        instance.recent = [NSMutableArray array];
        instance.recentTimestamps = [NSMutableArray array];
    });
    return instance;
}

- (void)noteQualitySet:(NSDictionary<NSString *, NSURL *> *)qualitySet {
    if (qualitySet.count == 0) return;
    @synchronized (self.recent) {
        [self.recent insertObject:qualitySet atIndex:0];
        [self.recentTimestamps insertObject:[NSDate date] atIndex:0];
        while (self.recent.count > kFK3VNQualityCacheLimit) {
            [self.recent removeLastObject];
            [self.recentTimestamps removeLastObject];
        }
    }
}

- (nullable NSDictionary<NSString *, NSURL *> *)mostRecentQualitySet {
    @synchronized (self.recent) {
        return self.recent.firstObject;
    }
}

static NSString *FK3VNTimeAgoLabel(NSDate *date) {
    NSTimeInterval seconds = -[date timeIntervalSinceNow];
    if (seconds < 3) return FK3VNL(@"time_just_now");
    if (seconds < 60) return [NSString stringWithFormat:FK3VNL(@"time_seconds_ago"), (int)seconds];
    NSInteger minutes = (NSInteger)(seconds / 60);
    return [NSString stringWithFormat:FK3VNL(@"time_minutes_ago"), (long)minutes];
}

- (NSArray<NSDictionary<NSString *, id> *> *)recentQualitySetsWithTimeLabels:(NSUInteger)limit {
    NSMutableArray<NSDictionary<NSString *, id> *> *result = [NSMutableArray array];
    @synchronized (self.recent) {
        NSUInteger count = MIN(limit, self.recent.count);
        for (NSUInteger i = 0; i < count; i++) {
            result[i] = @{
                @"qualitySet": self.recent[i],
                @"timeLabel": FK3VNTimeAgoLabel(self.recentTimestamps[i]),
            };
        }
    }
    return result;
}

@end
