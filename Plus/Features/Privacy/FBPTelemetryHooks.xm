#import "FBPlus.h"
#import "FBPPrefs.h"
#import "FBPHeaders.h"
#import "FBPTrace.h"

#import <objc/runtime.h>
#pragma mark - Background ad prefetch gates

// Both are one-byte ivar reads of a server config, so NO is a value Facebook
// already ships. They sit on an address four unrelated getters share, which is
// why this is a logos %hook on the class and never a hook on the address.
%group FBPTelemetryPrefetchConfig

%hook FBSnacksAdsDeliveryConfig

- (BOOL)enablePrefetchAdsOnBackground {
    FBPTraceFire("telemetry.FBSnacksAdsDeliveryConfig.enablePrefetchAdsOnBackground");
    if (FBPEnabled(FBPKeyNoTelemetry)) return NO;
    return %orig;
}

- (BOOL)enablePrefetchAdsBackgroundTask {
    FBPTraceFire("telemetry.FBSnacksAdsDeliveryConfig.enablePrefetchAdsBackgroundTask");
    if (FBPEnabled(FBPKeyNoTelemetry)) return NO;
    return %orig;
}

%end

%end // FBPTelemetryPrefetchConfig

// -handlePrefetchAdsAndHeadloadWithSponsoredBuckets:… is deliberately absent:
// the headload half fills the viewer the user is already looking at.
%group FBPTelemetryPrefetchCoordinator

%hook FBSnacksAdsFetchCoordinator

- (void)handlePrefetchAds {
    FBPTraceFire("telemetry.FBSnacksAdsFetchCoordinator.handlePrefetchAds");
    if (FBPEnabled(FBPKeyNoTelemetry)) return;
    %orig;
}

%end

%end // FBPTelemetryPrefetchCoordinator

void FBPInitTelemetryHooks(void) {
    Class deliveryConfig = objc_getClass("FBSnacksAdsDeliveryConfig");
    if (FBPClassDefinesSelector(deliveryConfig,
                                @selector(enablePrefetchAdsOnBackground)) &&
        FBPClassDefinesSelector(deliveryConfig,
                                @selector(enablePrefetchAdsBackgroundTask))) {
        FBP_ONCE(gTelemetryPrefetchConfig) { %init(FBPTelemetryPrefetchConfig); }
    } else {
        FBPLogOnce(@"telemetry: FBSnacksAdsDeliveryConfig prefetch gates not found — "
                   @"background ad prefetch left running");
    }

    Class fetchCoordinator = objc_getClass("FBSnacksAdsFetchCoordinator");
    if (FBPClassDefinesSelector(fetchCoordinator, @selector(handlePrefetchAds))) {
        FBP_ONCE(gTelemetryPrefetchCoordinator) { %init(FBPTelemetryPrefetchCoordinator); }
    } else {
        FBPLogOnce(@"telemetry: FBSnacksAdsFetchCoordinator -handlePrefetchAds not found");
    }
}
