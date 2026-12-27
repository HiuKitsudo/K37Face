#pragma once
// The manifest has already ranked the representations from highest to lowest.
// Prefer the best named tier at or below the target, then the next available tier.
// Known labels take precedence over encoded dimensions for same-size CRF variants.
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
