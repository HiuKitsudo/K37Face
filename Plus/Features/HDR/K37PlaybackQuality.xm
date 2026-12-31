// Adapted for K37Face from shajon-dev/Facebook-Plus (8e385622f5e4). GPL-3.0, see LICENSE.
#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPTrace.h"

#import <objc/runtime.h>
#import <os/lock.h>

@interface FBPDashRungProbe : NSObject
- (id)trackMetadata;
- (CGSize)videoSize;
- (NSInteger)width;
- (NSInteger)height;
- (NSInteger)bandwidth;
- (NSString *)representationId;
@end

/// Zero where a rung has none, which keeps sound and subtitle rungs out.
static NSInteger FBPVideoRungHeight(id rung) {
    if (![rung respondsToSelector:@selector(trackMetadata)]) return 0;
    id metadata = [(FBPDashRungProbe *)rung trackMetadata];
    if (![metadata respondsToSelector:@selector(height)]) return 0;
    return [(FBPDashRungProbe *)metadata height];
}

static NSInteger FBPVideoRungWidth(id rung) {
    if (![rung respondsToSelector:@selector(trackMetadata)]) return 0;
    id metadata = [(FBPDashRungProbe *)rung trackMetadata];
    if (![metadata respondsToSelector:@selector(width)]) return 0;
    return [(FBPDashRungProbe *)metadata width];
}

/// How good a rung is: the frame's shorter edge, which is what reaches the
/// screen. Not FBQualityLabel — that names the tier the upload was graded into,
/// so a ladder whose every stream is 1080x1920 still carries a rung called
/// "2160p", and a "1280p" rung is 720x1280 sitting under a 1080x1920 one.
/// Ranking by the label chose the smaller picture and called it the bigger.
static NSInteger FBPVideoRungRank(id rung) {
    NSInteger height = FBPVideoRungHeight(rung);
    NSInteger width = FBPVideoRungWidth(rung);
    return (width > 0 && height > 0) ? MIN(width, height) : height;
}

/// Separates two rungs of the same size.
static NSInteger FBPVideoRungBandwidth(id rung) {
    return [rung respondsToSelector:@selector(bandwidth)]
               ? [(FBPDashRungProbe *)rung bandwidth] : 0;
}

%group FBPVideoQualityLadder

%hook FNFDashPlaylist

- (NSArray *)representationsForTrack:(NSInteger)track {
    NSArray *rungs = %orig;
    FBPTraceFire("video.quality.representationsAsked");
    if (!FBPEnabled(K37KeyMaxPlayback) || ![rungs isKindOfClass:NSArray.class] || rungs.count < 2) return rungs;

    id best = nil;
    NSInteger bestRank = 0;
    NSInteger bestBandwidth = 0;
    NSInteger videoRungs = 0;
    for (id rung in rungs) {
        if (FBPVideoRungHeight(rung) <= 0) continue;
        videoRungs += 1;
        NSInteger bandwidth = FBPVideoRungBandwidth(rung);
        NSInteger rank = FBPVideoRungRank(rung);
        // The biggest frame, and of those the one carrying the most bits. The
        // rung Facebook named after the upload itself needs no case of its own:
        // it is the largest frame at the fattest bitrate, so it wins here.
        if (rank < bestRank || (rank == bestRank && bandwidth <= bestBandwidth)) continue;
        bestRank = rank;
        bestBandwidth = bandwidth;
        best = rung;
    }
    // Sound and subtitle ladders come through here too: nothing to choose
    // between, so they pass without a word.
    if (!best || videoRungs < 2) return rungs;

    // The sound and subtitle rungs stay, in Facebook's own order; of the picture
    // rungs only the best does, so no selector has anything lower to fall to.
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:rungs.count];
    for (id rung in rungs) {
        NSInteger height = FBPVideoRungHeight(rung);
        if (height <= 0 || rung == best) [kept addObject:rung];
    }

    FBPTraceFire("video.quality.forcedToTallest");
    return kept;
}
%end
%end

void K37InitBestPlayback(void) {
    Method method=class_getInstanceMethod(objc_getClass("FNFDashPlaylist"),@selector(representationsForTrack:));
    if (!method || method_getNumberOfArguments(method)!=3) return;
    char result[16]={}, track[16]={};
    method_getReturnType(method,result,sizeof(result));
    method_getArgumentType(method,2,track,sizeof(track));
    if (result[0]!='@' || !track[0] || !strchr("qQiI",track[0])) return;
    FBP_ONCE(k37BestPlayback) { %init(FBPVideoQualityLadder); }
}
