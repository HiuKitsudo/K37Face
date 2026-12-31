#pragma once
#include <math.h>

/* All dimensions in points. Story controls must be on the same baseline.
   Leave enough room to keep the reply target usable on narrow screens. */
static inline double K37ReplyScore(double pillHeight, double controlHeight,
                                  double gap, double centerDelta, int rounded) {
    double dy=fabs(centerDelta);
    if (gap< -2 || gap>18 || dy>6) return -1;
    return fabs(gap-6)+dy+fabs(pillHeight-controlHeight)*.5+(rounded?0:4);
}
static inline double K37GemSize(double width, double height) {
    double size=fmin(42,fmax(30,height));
    return width-size-6<88 ? 0 : size;
}
static inline double K37BannerHeight(double width) {
    return fmin(126,fmax(94,round(width*.282)));
}

static inline int K37RailPair(double left,double right,double pitch,double dy) {
    if (left<18 || left>64 || right<18 || right>64 || fabs(left-right)>15) return 0;
    return pitch>=29 && pitch<=64 && fabs(dy)<=8 && pitch>=fmin(left,right)*.75;
}

static inline int K37BlueComponents(double r,double g,double b,double alpha) {
    return alpha>=.07 && b>=.69 && b-r>.34 && g>.21 && g<.79 && b-g>.16 && g-r>.045;
}
