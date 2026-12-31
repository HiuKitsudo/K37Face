#import "FBPlus.h"
#import "FBPAlert.h"
#import "FBPHeaders.h"
#import "FBPPrefs.h"
#import "FBPResources.h"
#import "FBPDownloadVariants.h"
#import "FBPDashDownload.h"
#import "FBPDownloadStore.h"
#import "FBPPhotoSave.h"
#import "FK3VNL10n.h"
#import <AVFoundation/AVFoundation.h>
extern "C" NSArray<FBPDownloadVariant *> *K37VariantsForStory(id, NSString **);
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <Photos/Photos.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <substrate.h>
#import <stdarg.h>
#import <string.h>

// Story Downloader
// iOS 17 / Facebook 578.1.0 discovery path:
// FBSnacksNewVideoView -> playbackController
// -> currentVideoPlaybackItem -> HDPlaybackURL (fallback SDPlaybackURL)
//
// Downloads current Story video/photo media and saves it to Photos.

static void (*gOrigStoryDidStartPlaying)(id, SEL, id, id) = NULL;
static BOOL gStoryHookInstalled = NO;

static __weak UIViewController *gStoryController = nil;
static __weak UIView *gStoryMediaView = nil;
// Every rendition of the current story, best first — from the shared resolver
// in FBPDownloadVariants.m, the same one Reels uses. A photo story has exactly
// one, so it takes the same path with no special case.
static NSArray<FBPDownloadVariant *> *gStoryVariants = nil;
static NSString *gStoryVideoID = nil;
// Facebook's own title for the current story and its poster frame, when the
// playback item published them. Presentation only: they label the manager row,
// and nil there means the row says "Story".
static NSString *gStoryMediaTitle = nil;
static NSURL *gStoryThumbnailURL = nil;
static BOOL gStoryMediaIsVideo = NO;
static UIButton *gStoryDownloadButton = nil;
static UIProgressView *gStoryProgress = nil;
static BOOL gStoryDownloading = NO;
// The two-stream flow for a DASH rung, nil when the single-file path is
// running. Non-nil also turns the download button into a stop button: a story
// that is two transfers plus a merge is no longer instant, and whoever started
// one needs a way out.
static FBPDashDownload *gStoryDashDownload = nil;

static const NSInteger kFBPStoryDownloadTag = 0x53444C31; // SDL1
static const NSInteger kFBPStoryProgressTag = 0x53445031; // SDP1

// Signed CDN URLs can carry access parameters. Do not persist them.
static void FBPStoryLog(NSString *format, ...) { (void)format; }

static Method FBPStoryObjectGetterMethod(id obj, NSString *name) {
    if (!obj || !name.length) return NULL;
    SEL sel = NSSelectorFromString(name);
    Method m = class_getInstanceMethod(object_getClass(obj), sel);
    if (!m || method_getNumberOfArguments(m) != 2) return NULL;

    char ret[32] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    return ret[0] == '@' ? m : NULL;
}

static id FBPStoryObjectGetter(id obj, NSString *name) {
    if (!FBPStoryObjectGetterMethod(obj, name)) return nil;
    @try {
        id (*sendObj)(id, SEL) = (id (*)(id, SEL))objc_msgSend;
        return sendObj(obj, NSSelectorFromString(name));
    } @catch (__unused NSException *e) {
        return nil;
    }
}

static BOOL FBPStoryControllerVisible(UIViewController *vc) {
    if (!vc || !vc.isViewLoaded || !vc.view.window) return NO;
    UIView *v = vc.view;
    for (UIView *p = v; p; p = p.superview) {
        if (p.hidden || p.alpha < 0.05) return NO;
        if ([p isKindOfClass:UIWindow.class]) break;
    }
    return YES;
}

static BOOL FBPStoryDownloaderEnabled(void) {
    return [FBPPrefs.shared boolForKey:FBPKeyStoryDownloaderEnabled];
}

static void FBPStoryHideButton(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (FBPStoryDownloaderEnabled()) return;
        gStoryDownloadButton.hidden=YES; gStoryDownloadButton.userInteractionEnabled=NO;
        gStoryProgress.hidden=YES;
    });
}

static void FBPStorySetButtonState(BOOL enabled) {
    dispatch_async(dispatch_get_main_queue(), ^{
        gStoryDownloadButton.enabled = enabled;
        gStoryDownloadButton.alpha = enabled ? 1.0 : 0.45;
    });
}

static void FBPStorySetProgress(CGFloat value, BOOL visible) {
    // V1.1: Story files are small; user requested no visible "downloading" UI.
    // Keep the progress object hidden for compatibility with the existing flow.
    (void)value;
    (void)visible;
    dispatch_async(dispatch_get_main_queue(), ^{
        gStoryProgress.hidden = YES;
    });
}

static void FBPShowStoryMessage(NSString *message) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *vc = gStoryController;
        if (!vc || !vc.view.window || vc.presentedViewController) return;

        // A two-part message ("headline\ndetail", which the save-failed string is)
        // becomes a bold, centred title over a smaller detail line — the alert's
        // own hierarchy — rather than one flat block at message size. A single
        // line stays a plain message with no title.
        NSString *title = nil;
        NSString *body = message;
        NSRange nl = [message rangeOfString:@"\n"];
        if (nl.location != NSNotFound) {
            NSCharacterSet *trim = [NSCharacterSet whitespaceAndNewlineCharacterSet];
            NSString *head = [[message substringToIndex:nl.location]
                                 stringByTrimmingCharactersInSet:trim];
            NSString *rest = [[message substringFromIndex:NSMaxRange(nl)]
                                 stringByTrimmingCharactersInSet:trim];
            if (head.length && rest.length) { title = head; body = rest; }
        }

        [FBPAlert showWithTitle:title
                        message:body
                    cancelTitle:nil
                   confirmTitle:FBPL(@"common.ok")
                    destructive:NO
                      onConfirm:nil
                       onCancel:nil];
    });
}

static void FBPStoryShowSavedPopup(void) {
    FBPShowStoryMessage(FBPL(@"download.story.saved"));
}

static void FBPStoryFlashSymbol(NSString *symbol) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gStoryDownloadButton) return;
        UIImage *old = [gStoryDownloadButton imageForState:UIControlStateNormal];
        UIImage *img = [UIImage systemImageNamed:symbol];
        if (img) [gStoryDownloadButton setImage:img forState:UIControlStateNormal];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.1 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (gStoryDownloadButton && old)
                [gStoryDownloadButton setImage:old forState:UIControlStateNormal];
        });
    });
}

// Hand a finished local file to Photos, then clean up.
//
// Lifted out of the single-file delegate unchanged, so the two-stream path
// lands in the same place: same PHAssetChangeRequest, album behaviour,
// temporary-file deletion, feedback. @c then runs once the save is attempted,
// where the single-file path invalidates its session.
static void FBPStorySaveToPhotos(NSURL *fileURL,
                                 BOOL isVideo,
                                 FBPDownloadJob *job,
                                 void (^then)(void)) {
    [FBPDownloadStore.shared job:job didEnterStage:FBPDownloadJobStageSaving];

    // Kept so the manager's row can offer "View in Photos". Only valid to read
    // once the change block has been handed over.
    __block NSString *assetIdentifier = nil;

    FBPPhotoSavePerformChanges(^{
        PHAssetChangeRequest *request = isVideo
            ? [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:fileURL]
            : [PHAssetChangeRequest creationRequestForAssetFromImageAtFileURL:fileURL];
        assetIdentifier = request.placeholderForCreatedAsset.localIdentifier;
    }, ^(BOOL success, NSError *error) {
        FBPStoryLog(@"Photos save success=%d type=%@ error=%@",
                    success, isVideo ? @"video" : @"photo", error);

        [[NSFileManager defaultManager] removeItemAtURL:fileURL error:nil];

        success=success && assetIdentifier.length>0;
        if (success) {
            [FBPDownloadStore.shared job:job didFinishWithAssetIdentifier:assetIdentifier];
        } else {
            [FBPDownloadStore.shared job:job didFailWithError:error ?: [NSError errorWithDomain:@"K37Face.Photos" code:2 userInfo:@{NSLocalizedDescriptionKey:FBPL(@"download.error.unknown")}]];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            gStoryDownloading = NO;
            FBPStorySetButtonState(YES);
            FBPStorySetProgress(0, NO);
            FBPStoryFlashSymbol(success ? @"checkmark" : @"xmark");
            if (success) {
                FBPStoryShowSavedPopup();
            } else {
                // Previously a silent xmark. A save Photos refused is not to be
                // flashed past: it is the one failure whose reason (permissions,
                // storage, an unplayable file) is actionable.
                FBPShowStoryMessage(
                    [NSString stringWithFormat:FBPL(@"download.reel.saveFailed"),
                              error.localizedDescription
                                  ?: FBPL(@"download.error.unknown")]);
            }
        });

        if (then) then();
    });
}

/// An error whose localizedDescription is already the sentence to show.
///
/// This file's wording for each failure is unchanged; wrapping it in an NSError
/// is only how it reaches the store, which reads -localizedDescription for
/// anything outside FBPDashDownload's domain.
static NSError *FBPStoryError(NSString *message) {
    return [NSError errorWithDomain:@"com.shajon.fbplus.downloads"
                               code:1
                           userInfo:@{
        NSLocalizedDescriptionKey : message ?: FBPL(@"download.reel.failed"),
    }];
}

@interface FBPStoryDownloadDelegate : NSObject <NSURLSessionDownloadDelegate>
@property(nonatomic, copy) NSURL *sourceURL;
/// The manager's record of this transfer. Everything reported to it is on top
/// of what this file already did; the existing feedback (glyph flash, saved
/// popup, hidden progress view) is unchanged.
@property(nonatomic, strong) FBPDownloadJob *job;
/// Whether *this* transfer is a video, captured when it started.
///
/// It used to read gStoryMediaIsVideo at completion time — the story on screen
/// when the download lands, not the one it belongs to. Already wrong if the user
/// swiped on mid-transfer, and the manager's Retry makes it reachable on
/// purpose: a photo retried later would be handed to Photos as a video and
/// refused.
@property(nonatomic, assign) BOOL isVideo;
@end

@implementation FBPStoryDownloadDelegate

- (void)URLSession:(NSURLSession *)session
      downloadTask:(NSURLSessionDownloadTask *)downloadTask
      didWriteData:(int64_t)bytesWritten
 totalBytesWritten:(int64_t)totalBytesWritten
totalBytesExpectedToWrite:(int64_t)totalBytesExpectedToWrite {
    FBPDownloadStore *store = FBPDownloadStore.shared;
    [store job:self.job
        didReceiveBytes:totalBytesWritten
               expected:(totalBytesExpectedToWrite > 0) ? totalBytesExpectedToWrite : 0];

    if (totalBytesExpectedToWrite > 0) {
        CGFloat p = (CGFloat)totalBytesWritten / (CGFloat)totalBytesExpectedToWrite;
        // Stories still shows no bar of its own (FBPStorySetProgress swallows
        // this); the manager is where the number is visible.
        FBPStorySetProgress(p, YES);
        [store job:self.job didProgress:(float)p];
    }
}

- (void)URLSession:(NSURLSession *)session
      downloadTask:(NSURLSessionDownloadTask *)downloadTask
didFinishDownloadingToURL:(NSURL *)location {
    // A refused transfer still "finishes", with the CDN's error body as its
    // payload, so without this an expired link saved to Photos as a seconds-long
    // broken .mp4. 403 means the signed URL's `oe=` expiry has passed, which
    // tapping download again fixes.
    NSHTTPURLResponse *response =
        [downloadTask.response isKindOfClass:NSHTTPURLResponse.class]
        ? (NSHTTPURLResponse *)downloadTask.response : nil;
    NSInteger status = response ? response.statusCode : 0;

    if (response && (status < 200 || status >= 300)) {
        FBPStoryLog(@"download rejected HTTP %ld", (long)status);
        NSString *message = (status == 403)
            ? FBPL(@"download.reel.expired")
            : [NSString stringWithFormat:FBPL(@"download.reel.httpError"), (long)status];
        [FBPDownloadStore.shared job:self.job didFailWithError:FBPStoryError(message)];

        dispatch_async(dispatch_get_main_queue(), ^{
            gStoryDownloading = NO;
            FBPStorySetButtonState(YES);
            FBPStorySetProgress(0, NO);
            FBPStoryFlashSymbol(@"xmark");
            if (status == 403) {
                FBPShowStoryMessage(FBPL(@"download.reel.expired"));
            }
        });
        [session finishTasksAndInvalidate];
        return;
    }

    NSString *extension = self.isVideo ? @"mp4" : @"jpg";
    NSString *tmpName = [NSString stringWithFormat:@"FBP-Story-%@-%@.%@",
                         self.isVideo ? @"video" : @"photo",
                         NSUUID.UUID.UUIDString,
                         extension];
    NSString *dst = [NSTemporaryDirectory() stringByAppendingPathComponent:tmpName];
    NSURL *dstURL = [NSURL fileURLWithPath:dst];

    [[NSFileManager defaultManager] removeItemAtURL:dstURL error:nil];
    NSError *moveError = nil;
    if (![[NSFileManager defaultManager] moveItemAtURL:location
                                                 toURL:dstURL
                                                 error:&moveError]) {
        FBPStoryLog(@"move failed: %@", moveError);
        [FBPDownloadStore.shared job:self.job
                    didFailWithError:FBPStoryError(FBPL(@"download.reel.tmpFailed"))];

        dispatch_async(dispatch_get_main_queue(), ^{
            gStoryDownloading = NO;
            FBPStorySetButtonState(YES);
            FBPStorySetProgress(0, NO);
            FBPStoryFlashSymbol(@"xmark");
        });
        [session finishTasksAndInvalidate];
        return;
    }

    FBPStoryLog(@"download complete: %@", dst);

    FBPStorySaveToPhotos(dstURL, self.isVideo, self.job, ^{
        [session finishTasksAndInvalidate];
    });
}

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
didCompleteWithError:(NSError *)error {
    if (!error) return;

    FBPStoryLog(@"download error: %@", error);
    // A transfer cancelled from the manager arrives here as NSURLErrorCancelled;
    // the store knows it was asked for and files the job as cancelled, not
    // failed.
    [FBPDownloadStore.shared job:self.job didFailWithError:error];

    dispatch_async(dispatch_get_main_queue(), ^{
        gStoryDownloading = NO;
        FBPStorySetButtonState(YES);
        FBPStorySetProgress(0, NO);
        FBPStoryFlashSymbol(@"xmark");
    });
    [session finishTasksAndInvalidate];
}

@end

static NSMutableSet *gStoryDownloadDelegates = nil;

/// @param job The manager's record of this download.
/// @param isRetry YES when the manager restarted a finished job rather than the
///   user tapping the story's button. A retry leaves the on-screen button alone
///   — it belongs to whatever story is showing now, not the one being retried —
///   and is not blocked by another download in flight, since each transfer has
///   its own delegate and session.
/// @param isVideo What this media is, decided by the caller when the download
///   first started — never re-read from the globals, which by then describe
///   whatever story is on screen.
static void FBPStoryStartDownload(NSURL *sourceURL,
                                  FBPDownloadJob *job,
                                  BOOL isRetry,
                                  BOOL isVideo) {
    if (!FBPStoryDownloaderEnabled()) { FBPStoryHideButton(); return; }
    if (!sourceURL || (!isRetry && gStoryDownloading)) return;

    NSURL *url = [sourceURL copy];
    if (![url.scheme.lowercaseString hasPrefix:@"http"]) return;

    if (!isRetry) {
        gStoryDownloading = YES;
        FBPStorySetButtonState(NO);
        FBPStorySetProgress(0.01, YES);
    }

    [FBPDownloadStore.shared job:job didEnterStage:FBPDownloadJobStageFetching];

    FBPStoryLog(@"download start mediaID=%@ type=%@ url=%@", gStoryVideoID, gStoryMediaIsVideo ? @"video" : @"photo", url.absoluteString);

    FBPStoryDownloadDelegate *delegate = [FBPStoryDownloadDelegate new];
    delegate.sourceURL = url;
    delegate.job = job;
    delegate.isVideo = isVideo;

    if (!gStoryDownloadDelegates) gStoryDownloadDelegates = [NSMutableSet set];
    [gStoryDownloadDelegates addObject:delegate];

    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
    cfg.timeoutIntervalForRequest = 30.0;
    cfg.timeoutIntervalForResource = 300.0;

    NSOperationQueue *queue = [NSOperationQueue new];
    queue.maxConcurrentOperationCount = 1;

    NSURLSession *session = [NSURLSession sessionWithConfiguration:cfg
                                                         delegate:delegate
                                                    delegateQueue:queue];

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    [request setValue:@"Mozilla/5.0" forHTTPHeaderField:@"User-Agent"];

    NSURLSessionDownloadTask *task = [session downloadTaskWithRequest:request];
    [task resume];

    // The single-file story path had no cancel before, since a story file was
    // small enough that there was nothing to back out of. The manager asks for
    // one anyway — a job with no way to stop it is what this feature set out to
    // remove — and a download task has always had one.
    [FBPDownloadStore.shared setCancelWork:^(__unused FBPDownloadJob *cancelled) {
        [task cancel];
    } forJob:job];

    // Keep delegate alive for the transfer; release it after the max resource
    // window.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(310.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [gStoryDownloadDelegates removeObject:delegate];
    });
}

// Turn the download button into a stop button, and back.
//
// Stories shows no progress bar (story files are small, and the maintainer
// asked for no visible downloading UI), but a two-stream DASH save is two
// transfers and a merge — neither small nor instant. Rather than add a bar, the
// one control already on screen carries the state: while a two-stream save runs
// the button is a stop glyph, and tapping it cancels. Stays silent, still gives
// cancel a route.
static void FBPStorySetStopGlyph(BOOL stop) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIButton *button = gStoryDownloadButton;
        if (!button) return;

        UIImage *image = stop ? [UIImage systemImageNamed:@"stop.circle"]
                              : [UIImage fk3vn_fbp_imageNamed:@"download"];
        if (image) [button setImage:image forState:UIControlStateNormal];

        // Stays enabled while a two-stream save runs: the only way out of one.
        // The single-file path still greys the button out.
        button.enabled = YES;
        button.alpha = 1.0;
    });
}

/// Map the two-stream flow's stage onto the store's. Same reasoning as the
/// Reels copy: with three stages a ternary would report a conversion as a fetch.
static FBPDownloadJobStage FBPStoryStageForDashStage(FBPDashDownloadStage stage) {
    switch (stage) {
        case FBPDashDownloadStageMerging:    return FBPDownloadJobStageMerging;
        case FBPDashDownloadStageConverting: return FBPDownloadJobStageConverting;
        case FBPDashDownloadStageFetching:   break;
    }
    return FBPDownloadJobStageFetching;
}

static void FBPStoryStartDashDownload(FBPDownloadVariant *variant,
                                      FBPDownloadJob *job,
                                      BOOL isRetry) {
    if (!FBPStoryDownloaderEnabled()) { FBPStoryHideButton(); return; }
    // A missing audio URL is only a refusal when there is nothing else to do.
    // An AV1 rung with no soundtrack still comes through here, because this is
    // the path that converts it.
    if (!variant.url || (!variant.audioURL && !variant.needsConversion)) return;
    if (!isRetry && gStoryDownloading) return;

    if (!isRetry) gStoryDownloading = YES;

    [FBPDownloadStore.shared job:job didEnterStage:FBPDownloadJobStageFetching];

    // Same name shape and directory as the single-file story path, so the asset
    // Photos ends up with is indistinguishable from one saved before the DASH
    // tier existed.
    NSString *tmpName = [NSString stringWithFormat:@"FBP-Story-%@-%@.mp4",
                         @"video", NSUUID.UUID.UUIDString];
    NSURL *output = [NSURL fileURLWithPath:
        [NSTemporaryDirectory() stringByAppendingPathComponent:tmpName]];

    FBPStoryLog(@"dash download start mediaID=%@ video=%@ audio=%@ retry=%d",
                gStoryVideoID, variant.url.absoluteString,
                variant.audioURL.absoluteString, isRetry);

    FBPDashDownload *flow = [FBPDashDownload
        startWithVideoURL:variant.url
                 audioURL:variant.audioURL
                outputURL:output
             convertVideo:variant.needsConversion
            sourceBitRate:variant.bitRate
                 progress:^(FBPDashDownloadStage stage, float fraction) {
        // Driven even though FBPStorySetProgress swallows it, so that function
        // stays the only thing between Stories and a visible bar if the
        // maintainer ever wants one. The manager shows the real number.
        FBPStorySetProgress(fraction, YES);

        FBPDownloadStore *store = FBPDownloadStore.shared;
        [store job:job didProgress:fraction];
        [store job:job didEnterStage:FBPStoryStageForDashStage(stage)];
    } completion:^(NSURL *merged, NSError *error) {
        // A retry from the manager never owned the on-screen button or the
        // global flow handle — the story it belongs to left the screen long ago
        // — so it touches neither on the way out.
        if (!isRetry) {
            gStoryDashDownload = nil;
            // Before the save, so the checkmark/xmark flash restores the
            // download glyph, not the stop one.
            FBPStorySetStopGlyph(NO);
        }

        if (merged) {
            FBPStoryLog(@"dash download merged -> %@", merged.path);
            FBPStorySaveToPhotos(merged, YES, job, nil);
            return;
        }

        // The flow's errors travel in its own domain, so the store's message
        // builder keeps folding a 403 on either stream into the expired-link
        // wording, and records a cancellation as one, not a failure.
        [FBPDownloadStore.shared job:job didFailWithError:error];

        if (isRetry) return;

        gStoryDownloading = NO;
        FBPStorySetButtonState(YES);
        FBPStorySetProgress(0, NO);

        NSString *message = FBPDashDownloadMessageForError(error);
        if (!message) {
            // Cancelled by the user. Nothing saved, nothing left behind, and no
            // need to report back what they just asked for.
            FBPStoryLog(@"dash download cancelled");
            return;
        }

        // Unmistakable on purpose: with no progress bar, a silent xmark was the
        // only sign a story download failed, and easy to miss.
        FBPStoryLog(@"dash download failed: %@", error);
        FBPStoryFlashSymbol(@"xmark");
        FBPShowStoryMessage(message);
    }];

    [FBPDownloadStore.shared setCancelWork:^(__unused FBPDownloadJob *cancelled) {
        [flow cancel];
    } forJob:job];

    if (!isRetry) {
        gStoryDashDownload = flow;
        FBPStorySetStopGlyph(YES);
    }
}

/// The one way a story download starts, from a tap or the manager's Retry.
///
/// Creating the job here, not inside either path, lets the retry work be a block
/// that captures only the variant: it re-enters this function with the job it is
/// retrying, and the two paths below attach to it.
static void FBPStoryBeginDownload(FBPDownloadVariant *variant,
                                  FBPDownloadJob *existing,
                                  BOOL isVideo, FBPDownloadVariantRefresher refresh) {
    if (!variant.url) return;

    FBPDownloadStore *store = FBPDownloadStore.shared;
    BOOL isRetry = (existing != nil);
    FBPDownloadJob *job = existing;

    if (!job) {
        job = [store addJobWithSurface:FBPDownloadJobSurfaceStory
                                 title:gStoryMediaTitle
                               quality:variant.title
                          thumbnailURL:gStoryThumbnailURL
                              needsMux:variant.needsMux
                       needsConversion:variant.needsConversion
                         expectedBytes:variant.byteSize];

        // Keep the chosen quality, and refresh both links only for the same Story.
        FBPDownloadVariant *retryVariant = variant;
        BOOL retryIsVideo = isVideo;
        [store setRetryWork:^(FBPDownloadJob *retried) {
            FBPStoryBeginDownload(K37RenewVariant(retryVariant,refresh), retried, retryIsVideo, nil);
        } forJob:job];
    }

    // A DASH rung is a video-only file plus a separate audio file, so it takes
    // the two-stream path and is merged before saving. An AV1 rung takes it too,
    // soundtrack or not, because that is where the re-encode happens and Photos
    // refuses AV1 as-is. Everything else is one complete MP4 — or a photo — and
    // goes down the path it always has.
    if (variant.needsMux || variant.needsConversion) {
        FBPStoryStartDashDownload(variant, job, isRetry);
    } else {
        FBPStoryStartDownload(variant.url, job, isRetry, isVideo);
    }
}

static NSInteger K37StoryRank(FBPDownloadVariant *v) {
    if ([v.title isEqual:FBPL(@"download.quality.progressive.hd")]) return 720;
    if ([v.title isEqual:FBPL(@"download.quality.progressive.sd")]) return 1;
    NSInteger label=v.title.integerValue;
    return label>=100 && label<=8192 && [v.title.lowercaseString containsString:@"p"] ? label : MAX(2,v.pixelHeight);
}

// Only look at media belonging to the visible Story. Never fall back to a
// global list of recently played feed videos or construct another CDN URL.
static NSUInteger storyEpoch;
static __weak id storyInfo;
static __weak id storyBoundItem;
static BOOL K37StoryOnScreen(UIViewController *vc, UIView *media) {
    if (!FBPStoryControllerVisible(vc) || !media.window || media.window!=vc.view.window ||
        ![media isDescendantOfView:vc.view]) return NO;
    for (UIView *v=media; v && v!=vc.view; v=v.superview) if (v.hidden || v.alpha<.05) return NO;
    CGRect box=[media convertRect:media.bounds toView:media.window];
    CGRect area=CGRectIntersection(box,media.window.bounds);
    return !CGRectIsEmpty(area) && area.size.width>box.size.width*.45 && area.size.height>box.size.height*.35;
}
static BOOL K37VideoView(UIView *view) {
    NSString *type=NSStringFromClass(view.class);
    if ([type containsString:@"PhotoView"]) return NO;
    Class video=objc_getClass("FBSnacksNewVideoView");
    return (video && [view isKindOfClass:video]) ||
        (([type containsString:@"Snacks"] || [type containsString:@"Story"]) &&
         ([type containsString:@"VideoView"] || [type containsString:@"VideoPlayer"] ||
          FBPStoryObjectGetterMethod(view,@"playbackController")));
}
static id K37PlaybackForStory(UIView *view) {
    return FBPStoryObjectGetter(view,@"playbackController") ?: FBPStoryObjectGetter(view,@"videoPlaybackController")
        ?: FBPStoryObjectGetter(view,@"activePlaybackController");
}
static id K37CurrentStoryItem(id playback, UIView *view) {
    return FBPStoryObjectGetter(playback,@"currentVideoPlaybackItem") ?: FBPStoryObjectGetter(playback,@"videoPlaybackItem")
        ?: FBPStoryObjectGetter(view,@"videoPlaybackItem") ?: FBPStoryObjectGetter(playback,@"currentItem");
}
static NSURL *K37StoryURL(id value) {
    NSURL *url=[value isKindOfClass:NSURL.class] ? value :
        ([value isKindOfClass:NSString.class] ? [NSURL URLWithString:value] : nil);
    if (!url.host.length || ![@[@"http",@"https"] containsObject:url.scheme.lowercaseString] ||
        [@[@"m3u8",@"mpd",@"jpg",@"jpeg",@"png",@"webp",@"m4s"] containsObject:url.pathExtension.lowercaseString]) return nil;
    return url;
}
static NSArray<FBPDownloadVariant *> *K37StoryLadder(UIView *view, id playback, id item, NSString **outID) {
    NSMutableArray<FBPDownloadVariant *> *all=[NSMutableArray array];
    NSMutableSet *urls=[NSMutableSet set];
    NSMutableSet *rungs=[NSMutableSet set];
    NSString *identifier=nil;
    id info=storyInfo;
    NSHashTable *visited=[NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
    for (id node in @[item ?: NSNull.null,FBPStoryObjectGetter(item,@"video") ?: NSNull.null,
                      FBPStoryObjectGetter(view,@"videoPlaybackItem") ?: NSNull.null,
                      FBPStoryObjectGetter(info,@"videoPlaybackItem") ?: NSNull.null,
                      view, playback ?: NSNull.null]) {
        if (node==NSNull.null || [visited containsObject:node]) continue;
        [visited addObject:node];
        NSString *vid=nil;
        NSArray *found=K37VariantsForStory(node,&vid);
        if (identifier.length && vid.length && ![identifier isEqual:vid]) continue;
        if (!identifier.length && vid.length) identifier=vid;
        for (FBPDownloadVariant *v in found) {
            if (!K37StoryURL(v.url) || [urls containsObject:v.url.absoluteString] || [rungs containsObject:v.title]) continue;
            [urls addObject:v.url.absoluteString]; [rungs addObject:v.title]; [all addObject:v];
        }
    }
    if (outID) *outID=identifier;
    if (!all.count) {
        AVPlayerItem *native=[item isKindOfClass:AVPlayerItem.class] ? item : nil;
        AVPlayer *player=FBPStoryObjectGetter(playback,@"player");
        if (!native && [player isKindOfClass:AVPlayer.class]) native=player.currentItem;
        NSURL *url=[native.asset isKindOfClass:AVURLAsset.class] ? ((AVURLAsset *)native.asset).URL : nil;
        url=K37StoryURL(url) ?: K37StoryURL(FBPStoryObjectGetter(item,@"playbackURL")) ?:
            K37StoryURL(FBPStoryObjectGetter(view,@"videoURL"));
        if (url) return FBPDownloadSingleVariant(url,nil);
    }
    [all sortUsingComparator:^NSComparisonResult(FBPDownloadVariant *a,FBPDownloadVariant *b) {
        NSInteger left=K37StoryRank(a),right=K37StoryRank(b);
        if (left==right) return NSOrderedSame;
        return left>right ? NSOrderedAscending : NSOrderedDescending;
    }];
    return all.copy;
}
static NSArray *K37RefreshStory(UIViewController *vc,UIView *view,NSUInteger epoch) {
    if (epoch!=storyEpoch || vc!=gStoryController || view!=gStoryMediaView ||
        !K37StoryOnScreen(vc,view) || !FBPStoryDownloaderEnabled()) return nil;
    id playback=K37PlaybackForStory(view);
    id item=K37CurrentStoryItem(playback,view);
    NSString *identifier=nil;
    NSArray *variants=K37StoryLadder(view,playback,item,&identifier);
    if (gStoryVideoID.length && identifier.length && ![gStoryVideoID isEqual:identifier]) return nil;
    if (gStoryVideoID.length && !identifier.length && (!item || item!=storyBoundItem)) return nil;
    if ((!identifier.length || !gStoryVideoID.length) && storyBoundItem && item && item!=storyBoundItem) return nil;
    if (variants.count) {
        if (item) storyBoundItem=item;
        if (identifier.length) gStoryVideoID=identifier.copy;
        gStoryVariants=variants;
        id title=FBPStoryObjectGetter(item,@"title");
        if ([title isKindOfClass:NSString.class]) gStoryMediaTitle=[title copy];
        id thumb=FBPStoryObjectGetter(item,@"thumbnailURL");
        if ([thumb isKindOfClass:NSURL.class]) gStoryThumbnailURL=[thumb copy];
    }
    return variants;
}


@interface FBPStoryDownloadTarget : NSObject
+ (instancetype)shared;
- (void)downloadTapped:(UIButton *)sender;
@end

@implementation FBPStoryDownloadTarget
+ (instancetype)shared {
    static FBPStoryDownloadTarget *obj;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ obj = [FBPStoryDownloadTarget new]; });
    return obj;
}
- (void)downloadTapped:(UIButton *)sender {
    FBPStoryLog(@"button tapped currentVideoID=%@", gStoryVideoID);

    // While a two-stream save runs this button is a stop button — see
    // FBPStorySetStopGlyph. Checked before any re-resolution: the tap means
    // "stop", not "start another".
    if (gStoryDashDownload) {
        [gStoryDashDownload cancel];
        return;
    }

    UIViewController *owner=gStoryController;
    UIView *media=gStoryMediaView;
    const NSUInteger epoch=storyEpoch;
    const BOOL video=gStoryMediaIsVideo;
    if (sender!=gStoryDownloadButton || !K37StoryOnScreen(owner,media) || gStoryDownloading || !FBPStoryDownloaderEnabled()) return;
    NSArray<FBPDownloadVariant *> *variants=gStoryVariants;
    if (video) {
        NSArray *live=K37RefreshStory(owner,media,epoch);
        id current=K37CurrentStoryItem(K37PlaybackForStory(media),media);
        if (live.count) variants=live;
        else if (!current || current!=storyBoundItem) variants=nil;
    }
    if (!variants.count) { FBPShowStoryMessage(FK3VNL(@"kp_story")); return; }
    NSString *videoID=gStoryVideoID.copy;
    __weak id boundAtTap=storyBoundItem;
    __weak UIView *weakMedia=media;
    __weak UIViewController *weakOwner=owner;
    FBPDownloadVariantRefresher refresh=^NSArray<FBPDownloadVariant *> *{
        if (!video || epoch!=storyEpoch || (videoID.length && ![videoID isEqual:gStoryVideoID])) return nil;
        UIView *surface=weakMedia;
        if (!surface || (!videoID.length && (!boundAtTap ||
            boundAtTap!=K37CurrentStoryItem(K37PlaybackForStory(surface),surface)))) return nil;
        NSArray *updated=K37RefreshStory(weakOwner,surface,epoch);
        if (videoID.length && ![videoID isEqual:gStoryVideoID]) return nil;
        return updated;
    };
    FBPDownloadPresentPicker(variants,owner,sender,refresh,^(FBPDownloadVariant *variant) {
        if (epoch!=storyEpoch || !weakMedia || weakMedia!=gStoryMediaView || weakOwner!=gStoryController ||
            (videoID.length && ![videoID isEqual:gStoryVideoID]) || !FBPStoryDownloaderEnabled()) {
            FBPShowStoryMessage(FK3VNL(@"kp_story")); return;
        }
        FBPStoryBeginDownload(variant,nil,video,video ? refresh : (FBPDownloadVariantRefresher)nil);
    });
}
@end

static void FBPStoryInstallOrUpdateButton(UIViewController *vc) {
    if (!FBPStoryDownloaderEnabled()) { FBPStoryHideButton(); return; }
    if (!vc || vc!=gStoryController || !K37StoryOnScreen(vc,gStoryMediaView) || (!gStoryMediaIsVideo && !gStoryVariants.count)) return;

    UIView *host = vc.view;
    if (!host) return;

    UIButton *button = (UIButton *)[host viewWithTag:kFBPStoryDownloadTag];
    if (![button isKindOfClass:UIButton.class]) {
        button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.tag = kFBPStoryDownloadTag;
        button.tintColor = UIColor.whiteColor;
        button.backgroundColor = UIColor.clearColor;
        button.frame = CGRectMake(0, 0, 38, 38);
        button.accessibilityLabel = FBPL(@"download.story.a11y");
        [button setImage:[UIImage fk3vn_fbp_imageNamed:@"download"]
                forState:UIControlStateNormal];
        button.imageView.contentMode = UIViewContentModeScaleAspectFit;
        // Match the eye (mark-as-seen) button's glyph size in FBPStoryHooks.xm,
        // which in turn matches Facebook's own header controls.
        button.contentEdgeInsets = UIEdgeInsetsMake(8, 8, 8, 8);
        [button addTarget:[FBPStoryDownloadTarget shared]
                   action:@selector(downloadTapped:)
         forControlEvents:UIControlEventTouchUpInside];
        [host addSubview:button];
    }

    UIProgressView *progress = (UIProgressView *)[host viewWithTag:kFBPStoryProgressTag];
    if (![progress isKindOfClass:UIProgressView.class]) {
        progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        progress.tag = kFBPStoryProgressTag;
        progress.hidden = YES;
        [host addSubview:progress];
    }

    // Directly under the eye (mark-as-seen) button, same right-hand axis, one
    // row-gap below. Mirrors the eye button's grid in FBPStoryHooks.xm: centre =
    // safe-area top + header row (41) + one gap (44) per row. The eye is at row 1
    // (safeTop + 41 + 44); Download is the next row.
    static const CGFloat kHeaderRowCentre = 41.0;
    static const CGFloat kCloseCentreFromRight = 24.0;
    static const CGFloat kRowGap = 44.0;
    CGFloat cx = CGRectGetWidth(host.bounds) - host.safeAreaInsets.right - kCloseCentreFromRight;
    CGFloat cy = host.safeAreaInsets.top + kHeaderRowCentre + kRowGap * 2.0;
    button.center = CGPointMake(cx, cy);
    progress.frame = CGRectMake(cx - 15.0, cy + 21.0, 30.0, 2.0);

    [host bringSubviewToFront:button];
    [host bringSubviewToFront:progress];

    button.hidden = NO;
    button.userInteractionEnabled = YES;
    // A running two-stream save keeps the button live: it is that download's
    // stop control for as long as it lasts, including across a layout pass from
    // the next story starting to play.
    button.enabled = !gStoryDownloading || gStoryDashDownload != nil;
    button.alpha = button.enabled ? 1.0 : 0.45;

    gStoryDownloadButton = button;
    gStoryProgress = progress;

    if (gStoryDashDownload) FBPStorySetStopGlyph(YES);
}

static void K37AwaitStory(UIViewController *vc,UIView *mediaView,NSUInteger epoch,NSUInteger attempt) {
    if (epoch!=storyEpoch || !mediaView || !vc || !FBPStoryDownloaderEnabled()) return;
    BOOL visible=K37StoryOnScreen(vc,mediaView);
    if (visible && K37RefreshStory(vc,mediaView,epoch).count) {
        FBPStoryInstallOrUpdateButton(vc);
        return;
    }
    static const unsigned delays[]={100,220,420,780,1300,2200};
    if (attempt>=sizeof(delays)/sizeof(delays[0])) {
        if (visible) FBPStoryInstallOrUpdateButton(vc);
        return;
    }
    __weak UIView *weakView=mediaView;
    __weak UIViewController *weakOwner=vc;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,delays[attempt]*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        K37AwaitStory(weakOwner,weakView,epoch,attempt+1);
    });
}


static void FBPStoryCaptureCurrentPhoto(id controller, id mediaView) {
    Class photoClass = objc_getClass("FBSnacksPhotoView");
    if (!photoClass || !mediaView || ![mediaView isKindOfClass:photoClass]) return;

    // V0.2 proved _getMediaUrl returns the real image URL for photo Stories.
    id raw = FBPStoryObjectGetter(controller, @"_getMediaUrl");
    NSURL *url = nil;
    if ([raw isKindOfClass:NSURL.class]) url = raw;
    else if ([raw isKindOfClass:NSString.class]) url = [NSURL URLWithString:raw];

    if (!url || ![url.scheme.lowercaseString hasPrefix:@"http"]) {
        FBPStoryLog(@"photo Story has no direct HTTP media URL: %@", raw);
        return;
    }

    gStoryController = controller;
    gStoryMediaView = mediaView;
    gStoryMediaIsVideo = NO;
    // One rendition, so the picker is skipped and the tap behaves as it did
    // before quality selection existed.
    gStoryVariants = FBPDownloadSingleVariant(url, nil);
    gStoryVideoID = [NSString stringWithFormat:@"photo-%lu",
                     (unsigned long)url.absoluteString.hash];
    gStoryMediaTitle = nil;
    // A photo story's media URL *is* its thumbnail, so the manager's row gets a
    // real preview for free — no extra getter, no second request.
    gStoryThumbnailURL = url;

    FBPStoryLog(@"captured PHOTO url=%@", url.absoluteString);

    dispatch_async(dispatch_get_main_queue(), ^{
        FBPStoryInstallOrUpdateButton((UIViewController *)controller);
    });
}

static void K37BindStory(UIViewController *vc,UIView *view,id info) {
    if (!FBPStoryDownloaderEnabled() || ![vc isKindOfClass:UIViewController.class] || ![view isKindOfClass:UIView.class]) return;
    if (gStoryController && gStoryController!=vc && K37StoryOnScreen(gStoryController,gStoryMediaView) &&
        !K37StoryOnScreen(vc,view)) return;
    ++storyEpoch;
    gStoryDownloadButton.hidden=YES; gStoryProgress.hidden=YES;
    gStoryVariants=nil; gStoryMediaTitle=nil; gStoryThumbnailURL=nil; gStoryVideoID=nil;
    storyBoundItem=nil; storyInfo=info;
    gStoryController=vc; gStoryMediaView=view;
    gStoryMediaIsVideo=K37VideoView(view);
    if (gStoryMediaIsVideo) K37AwaitStory(vc,view,storyEpoch,0);
    else FBPStoryCaptureCurrentPhoto(vc,view);
}
static void FBPStoryDidStartPlayingHook(id self, SEL _cmd, id mediaView, id info) {
    FBPTraceFire("downloads.story.didStartPlaying");
    if (gOrigStoryDidStartPlaying) gOrigStoryDidStartPlaying(self, _cmd, mediaView, info);
    if (!FBPStoryDownloaderEnabled()) { FBPStoryHideButton(); return; }
    dispatch_async(dispatch_get_main_queue(),^{ K37BindStory(self,mediaView,info); });
}
// Some profile Stories never call the playback delegate. Fall back only to
// a visible Story video within the current bucket, after its layout settles.
void K37StoryLayout(UIViewController *vc) {
    if (!FBPStoryDownloaderEnabled() || !vc.viewIfLoaded.window || !FBPStoryControllerVisible(vc)) return;
    if (gStoryController==vc && !K37StoryOnScreen(vc,gStoryMediaView)) gStoryDownloadButton.hidden=YES;
    if (vc==gStoryController && K37StoryOnScreen(vc,gStoryMediaView) && !gStoryMediaIsVideo && gStoryVariants.count) {
        if (gStoryDownloadButton.hidden || gStoryDownloadButton.superview!=vc.view) FBPStoryInstallOrUpdateButton(vc);
        return;
    }
    if (vc==gStoryController && K37StoryOnScreen(vc,gStoryMediaView) && gStoryMediaIsVideo) {
        id now=K37CurrentStoryItem(K37PlaybackForStory(gStoryMediaView),gStoryMediaView);
        NSString *newID=now!=storyBoundItem ? FBPStoryObjectGetter(now,@"videoID") : nil;
        BOOL sameID=gStoryVideoID.length && [newID isKindOfClass:NSString.class] && [newID isEqual:gStoryVideoID];
        if (storyBoundItem && now && now!=storyBoundItem && !sameID) {
            K37BindStory(vc,gStoryMediaView,nil);
        } else if (gStoryVariants.count && (gStoryDownloadButton.hidden || gStoryDownloadButton.superview!=vc.view)) {
            FBPStoryInstallOrUpdateButton(vc);
        }
        return;
    }
    CGRect bounds=[vc.view convertRect:vc.view.bounds toView:vc.view.window];
    if (!CGRectContainsPoint(bounds,CGPointMake(CGRectGetMidX(vc.view.window.bounds),CGRectGetMidY(vc.view.window.bounds)))) return;
    static char scanKey;
    CFTimeInterval now=CACurrentMediaTime();
    if ([objc_getAssociatedObject(vc,&scanKey) doubleValue]+.35>now) return;
    objc_setAssociatedObject(vc,&scanKey,@(now),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:vc.view];
    for (NSUInteger i=0;i<queue.count && i<300;i++) {
        UIView *node=queue[i];
        if (node.hidden || node.alpha<.05) continue;
        if (node.bounds.size.width>=vc.view.bounds.size.width*.55 && K37VideoView(node) &&
            K37StoryOnScreen(vc,node) && K37PlaybackForStory(node)) {
            K37BindStory(vc,node,nil); return;
        }
        if (queue.count<300) [queue addObjectsFromArray:node.subviews];
    }
}



static void FBPInstallStoryDownloader(void) {
    if (gStoryHookInstalled) return;

    Class cls = objc_getClass("FBSnacksBucketViewController");
    if (!cls) return;

    SEL sel = NSSelectorFromString(@"mediaView:didStartPlayingWithInfo:");
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;

    const char *enc = method_getTypeEncoding(m);
    if (!enc || strcmp(enc, "v32@0:8@16@24") != 0) {
        FBPStoryLog(@"REFUSED hook unexpected encoding=%s", enc ?: "(null)");
        return;
    }

    @synchronized (cls) {
        if (gStoryHookInstalled) return;
        MSHookMessageEx(cls, sel,
                        (IMP)FBPStoryDidStartPlayingHook,
                        (IMP *)&gOrigStoryDidStartPlaying);
        gStoryHookInstalled = YES;
    }

    FBPStoryLog(@"Story Downloader V1.0 installed");
}

void FK3VNInstallStories(void) {
    FBPInstallStoryDownloader();
    FBP_ONCE(fkStoryPreferences) {
        [NSNotificationCenter.defaultCenter addObserverForName:FBPSettingsDidChangeNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            if (!FBPStoryDownloaderEnabled()) FBPStoryHideButton();
        }];
    }
}
