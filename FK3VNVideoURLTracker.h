#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface FK3VNVideoURLTracker : NSObject

+ (instancetype)shared;

- (void)noteURL:(NSURL *)url forAsset:(AVAsset *)asset;
- (void)noteAsset:(AVAsset *)asset forItem:(AVPlayerItem *)item;
- (nullable NSURL *)urlForPlayer:(AVPlayer *)player;

@end

NS_ASSUME_NONNULL_END
