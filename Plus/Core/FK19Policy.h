#pragma once
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
// Pure policy helpers are shared with host-side tests.
static inline bool FK19ValidClock(double time,double duration) {
    return isfinite(time) && isfinite(duration) && duration>=1 && time>=0 && time<=duration+.5;
}
static inline bool FK19Ended(double previous, double now, double length) {
    if (!isfinite(previous) || !isfinite(now) || !isfinite(length) || length<1 || previous<0 || now<0) return false;
    return previous>=length-fmin(.75,length*.23) && previous<=length+.5 &&
           (now< fmin(.55,length*.22) || (now>=length-.045 && now<=length+.3 && previous<length-.045));
}
// Geometry shared by the native completion callback and clock fallback.
// A negative result means that there is no safe next page.
static inline double K37ReelDestination(double offset, double height, double content,
                                        double top, double bottom, bool collection,
                                        double rowHeight, double rowMin, double nextMin) {
    if (!isfinite(offset) || !isfinite(height) || !isfinite(content) ||
        !isfinite(top) || !isfinite(bottom) || height<180 || offset < -top-2) return -INFINITY;
    const double limit=content-height+bottom;
    double next=offset+height;
    if (collection) {
        if (!isfinite(rowHeight) || rowHeight<.70*height || !isfinite(rowMin) ||
            !isfinite(nextMin) || nextMin-rowMin<.60*height || nextMin-rowMin>1.60*height) return -INFINITY;
        next=nextMin-top;
    }
    if (!isfinite(next) || !isfinite(limit) || next>limit+2 || next-offset<height*.50 ||
        next-offset>height*1.60) return -INFINITY;
    return fmin(limit,next);
}
static inline bool K37CanScheduleReel(bool enabled, bool nativeEvent, bool pending, bool pendingNative,
                                      double now, double cooldownUntil) {
    return enabled && isfinite(now) && now>=cooldownUntil &&
           (!pending || (nativeEvent && !pendingNative));
}
static inline bool K37SamePage(double originalY, double offset, double height, double currentHeight,
                               bool tracking, bool dragging, bool decelerating) {
    return !tracking && !dragging && !decelerating && fabs(originalY-offset)<=3.0 &&
           fabs(height-currentHeight)<=1.0;
}
static inline bool FK19Due(int hours,double last,double now) {
    if (hours!=12 && hours!=24) return false;
    return isfinite(now) && isfinite(last) && now>=0 && (last<=0 || (now-last)>=hours*3600.0);
}
static inline bool FK19VersionParts(const char *v,int out[4]) {
    if (!v || !*v) return false;
    if (*v=='v' || *v=='V') v++;
    for (int i=0;i<4;i++) out[i]=0;
    for (int i=0;i<4;i++){
        if (*v<'0'||*v>'9') return false;
        while (*v>='0'&&*v<='9'){
            if (out[i]>99999) return false;
            out[i]=out[i]*10+(*v++-'0');
        }
        if (!*v) return true;
        if (*v++!='.') return false;
    }
    return false;
}
static inline int FK19Compare(const char *candidate,const char *current) {
    int a[4],b[4];
    if (!FK19VersionParts(candidate,a)||!FK19VersionParts(current,b)) return -2;
    for (int i=0;i<4;i++) if(a[i]!=b[i]) return a[i]>b[i]?1:-1;
    return 0;
}

// Only arbitrate matching one-finger holds at a settings entry point.
// Plus and LEM share the class name *and* the dylib name. A LEM marker
// must come from the competing recognizer's own image.
typedef enum {
    K37PressUnrelated,
    K37PressMenuFirst,
    K37PressPlusFirst
} K37PressOrder;

static inline K37PressOrder K37MenuPriority(const char *className, bool lemImage,
                                            bool menuGesture, bool singleHold) {
    if (!singleHold || !className) return K37PressUnrelated;
    if (!strcmp(className,"FBPSettingsGesture"))
        return lemImage ? K37PressMenuFirst : K37PressPlusFirst;
    return menuGesture ? K37PressMenuFirst : K37PressUnrelated;
}
