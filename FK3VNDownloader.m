#import "FK3VNDownloader.h"
#import <AVFoundation/AVFoundation.h>

@implementation FK3VNDownloader

+ (instancetype)shared {
    static FK3VNDownloader *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ instance = [FK3VNDownloader new]; });
    return instance;
}

- (void)downloadVideoAtURL:(NSURL *)url
                   progress:(FK3VNDownloadProgress)progress
                 completion:(FK3VNDownloadCompletion)completion {
    NSURLSessionDownloadTask *task = [[NSURLSession sharedSession] downloadTaskWithURL:url completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
        if (error || !location) {
            if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(NO, error); });
            return;
        }
        NSString *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent:[[NSUUID UUID].UUIDString stringByAppendingPathExtension:@"mp4"]];
        NSURL *tmpURL = [NSURL fileURLWithPath:tmp];
        [[NSFileManager defaultManager] removeItemAtURL:tmpURL error:nil];
        NSError *moveError = nil;
        [[NSFileManager defaultManager] moveItemAtURL:location toURL:tmpURL error:&moveError];
        if (moveError) {
            if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(NO, moveError); });
            return;
        }
        [self exportAndSaveAsset:tmpURL completion:completion];
    }];
    [task resume];
}

- (void)exportAndSaveAsset:(NSURL *)fileURL completion:(FK3VNDownloadCompletion)completion {
    AVAsset *asset = [AVAsset assetWithURL:fileURL];
    AVAssetExportSession *export = [[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetHighestQuality];
    export.outputFileType = AVFileTypeMPEG4;
    NSString *outPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[[NSUUID UUID].UUIDString stringByAppendingPathExtension:@"mp4"]];
    export.outputURL = [NSURL fileURLWithPath:outPath];
    [export exportAsynchronouslyWithCompletionHandler:^{
        if (export.status != AVAssetExportSessionStatusCompleted) {
            if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(NO, export.error); });
            return;
        }
        [self saveToPhotos:export.outputURL completion:completion];
    }];
}

- (void)saveToPhotos:(NSURL *)fileURL completion:(FK3VNDownloadCompletion)completion {
    Class phPhotoLibrary = NSClassFromString(@"PHPhotoLibrary");
    if (!phPhotoLibrary) {
        if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(NO, nil); });
        return;
    }
    id library = [phPhotoLibrary performSelector:@selector(sharedPhotoLibrary)];
    [library performSelector:@selector(performChanges:completionHandler:)
                   withObject:^{
                       Class request = NSClassFromString(@"PHAssetCreationRequest");
                       [request performSelector:@selector(creationRequestForAssetFromVideoAtFileURL:) withObject:fileURL];
                   }
                   withObject:^(BOOL success, NSError *error) {
                       dispatch_async(dispatch_get_main_queue(), ^{
                           if (completion) completion(success, error);
                       });
                   }];
}

@end
