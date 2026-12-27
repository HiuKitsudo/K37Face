#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^FK3VNDownloadProgress)(float progress);
typedef void (^FK3VNDownloadCompletion)(BOOL success, NSError * _Nullable error);

@interface FK3VNDownloader : NSObject

+ (instancetype)shared;

- (void)downloadVideoAtURL:(NSURL *)url
                   progress:(nullable FK3VNDownloadProgress)progress
                 completion:(nullable FK3VNDownloadCompletion)completion;

@end

NS_ASSUME_NONNULL_END
