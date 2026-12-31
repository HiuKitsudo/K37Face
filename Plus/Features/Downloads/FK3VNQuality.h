#pragma once
// The manifest has already ranked the representations from highest to lowest.
// Prefer the best named tier at or below the target, then the next available tier.
// Use the encoded short edge when available, with a label fallback for incomplete manifests.
static inline int FKQualityIndex(const int *levels, int count, int target) {
    int below = -1, above = -1;
    for (int i=0; i<count; ++i) {
        if (levels[i] <= 0) continue;
        if (levels[i] <= target) {
            if (below < 0 || levels[i] > levels[below]) below = i;
        } else if (above < 0 || levels[i] < levels[above]) above = i;
    }
    return below >= 0 ? below : above;
}
static inline int FKQualityPreferHD(int requested,int selected) {
    return requested>=720 && (selected<720 || selected>requested);
}

// Keep these pure functions usable by host tests and the iOS resolver.
static inline long K37EncodedRank(long width,long height,long label) {
    if (width>0 && height>0) return width<height ? width : height;
    if (height>0) return height;
    return label>0 ? label : (width>0 ? width : 0);
}
static inline int K37RetryCompatible(int sameTier,int sameMux,int sameConversion,
                                     long prior,long next,int sameTitle) {
    if (!sameTier || !sameMux || !sameConversion) return 0;
    if (prior>0 && next>0) return prior==next;
    return sameTitle && prior==next;
}
// A short-lived CDN link may be renewed immediately before a direct download.
static inline int K37NeedsRenewal(unsigned long long expiry, unsigned long long now) {
    return expiry>0 && (expiry<=now || expiry-now<=90);
}
