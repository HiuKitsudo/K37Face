#import "FK3VNVideoURLTracker.h"

@interface FK3VNVideoURLTracker ()
@property (nonatomic, strong) NSMapTable<AVAsset *, NSURL *> *assetToURL;
@property (nonatomic, strong) NSMapTable<AVPlayerItem *, AVAsset *> *itemToAsset;
@end

@implementation FK3VNVideoURLTracker

+ (instancetype)shared {
    static FK3VNVideoURLTracker *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [FK3VNVideoURLTracker new];
        instance.assetToURL = [NSMapTable weakToStrongObjectsMapTable];
        instance.itemToAsset = [NSMapTable weakToWeakObjectsMapTable];
    });
    return instance;
}

- (void)noteURL:(NSURL *)url forAsset:(AVAsset *)asset {
    if (!asset || !url) return;
    [self.assetToURL setObject:url forKey:asset];
}

- (void)noteAsset:(AVAsset *)asset forItem:(AVPlayerItem *)item {
    if (!asset || !item) return;
    [self.itemToAsset setObject:asset forKey:item];
}

- (nullable NSURL *)urlForPlayer:(AVPlayer *)player {
    AVPlayerItem *item = player.currentItem;
    if (!item) return nil;
    AVAsset *asset = [self.itemToAsset objectForKey:item] ?: item.asset;
    if (!asset) return nil;
    return [self.assetToURL objectForKey:asset];
}

@end
