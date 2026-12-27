#pragma once
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
// Pure policy helpers are shared with host-side tests.
static inline bool FK19Ended(double previous, double now, double length) {
    if (!isfinite(previous) || !isfinite(now) || !isfinite(length) || length<1 || previous<0 || now<0) return false;
    return previous>=length-fmin(.75,length*.23) && previous<=length+.5 &&
           (now< fmin(.55,length*.22) || (now>=length-.045 && now<=length+.3 && previous<length-.045));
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
