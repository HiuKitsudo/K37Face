#include "../Plus/Core/FK19Policy.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    assert(FK19Compare("v1.10.0","1.9.9")==1);
    assert(FK19Compare("v1.10.0","1.10.0")==0);
    assert(FK19Compare("1.9.9","1.10")==-1);
    assert(FK19Compare("v1.10.1","1.10.0")==1);
    assert(FK19Compare("v1.10.1-beta","1.10.0")==-2);
    assert(!FK19Due(24,1000,1000+86399));
    assert(FK19Due(24,1000,1000+86400));
    assert(FK19Compare("1.10.0","1.9.0")==1);
    assert(FK19Compare("v1.9","1.9.0")==0);
    assert(FK19Compare("1.8.9","1.9.0")==-1);
    assert(FK19Compare("1.9.0.1","1.9.0")==1);
    const char *bad[] = { NULL, "", "1.", "1.9.0b", "2.3.4.5.6", "1.2.3.4.", "1.100000000", "v", "-3", "1..2" };
    for (size_t i=0;i<sizeof bad/sizeof *bad;i++) assert(FK19Compare(bad[i],"1.0")==-2);
    assert(!FK19Due(0,0,1000) && !FK19Due(13,0,1000));
    assert(FK19Due(12,100,43300) && !FK19Due(12,100,43299));
    assert(FK19Due(24,100,86500) && !FK19Due(24,100,86499));
    assert(!FK19Due(24,300,200) && !FK19Due(12,0,NAN));
    assert(FK19Ended(29.7,30,30) && FK19Ended(29.8,.05,30));
    assert(!FK19Ended(5,0,30) && !FK19Ended(5,30,30));
    assert(!FK19Ended(1,0,NAN) && !FK19Ended(0,0,0) && !FK19Ended(-1,0,20));
    assert(!FK19ValidClock(NAN,4) && !FK19ValidClock(0,INFINITY));
    assert(!FK19ValidClock(-1,9) && !FK19ValidClock(31,30));
    assert(FK19ValidClock(0,1) && FK19ValidClock(9.95,10));
    for (int duration=2; duration<=120; duration++) {
        int ends=0;
        double previous=-1;
        for (int tick=0; tick<duration*5; tick++) {
            double time=tick*.2;
            ends+=FK19Ended(previous,time,duration);
            previous=time;
        }
        ends+=FK19Ended(previous,.04,duration);
        assert(ends==1);
    }
    assert(K37MenuPriority("FBPSettingsGesture",false,false,true)==K37PressPlusFirst);
    assert(K37MenuPriority("FBPSettingsGesture",true,true,true)==K37PressMenuFirst);
    assert(K37MenuPriority("FBPSettingsGesture",true,false,true)==K37PressMenuFirst);
    assert(K37MenuPriority("FBPSettingsGesture",false,true,false)==K37PressUnrelated);
    assert(K37MenuPriority("AnotherSettingsGesture",false,true,true)==K37PressMenuFirst);
    assert(K37MenuPriority("UILongPressGestureRecognizer",false,true,true)==K37PressMenuFirst);
    assert(K37MenuPriority("UILongPressGestureRecognizer",false,false,true)==K37PressUnrelated);
    assert(K37MenuPriority("OtherMenuPress",false,true,false)==K37PressUnrelated);
    assert(K37MenuPriority(NULL,false,true,true)==K37PressUnrelated);
    puts("Playback, cache schedule, version comparisons and menu priority passed.");

    // Native player finishes, polling fallback and simultaneous AVPlayer signals.
    assert(K37CanScheduleReel(true,true,false,false,12,10));
    assert(!K37CanScheduleReel(false,true,false,false,12,10));
    assert(K37CanScheduleReel(true,true,true,false,12,10));
    assert(!K37CanScheduleReel(true,false,true,true,12,10));
    assert(!K37CanScheduleReel(true,true,true,true,12,10));
    assert(!K37CanScheduleReel(true,true,false,false,9.99,10));
    assert(!K37CanScheduleReel(true,false,false,false,9.99,10));
    assert(!K37CanScheduleReel(true,true,false,false,NAN,10));
    assert(K37SamePage(12,13,720,720,false,false,false));
    assert(!K37SamePage(0,4,800,800,false,false,false));
    assert(!K37SamePage(0,0,800,430,false,false,false));
    assert(!K37SamePage(0,0,800,800,true,false,false));
    assert(!K37SamePage(0,0,800,800,false,true,false));
    assert(!K37SamePage(0,0,800,800,false,false,true));
    // Native vertical and adjusted-inset layouts, last page and non-paged rows.
    assert(K37ReelDestination(0,800,2400,0,0,false,0,0,0)==800);
    assert(K37ReelDestination(800,800,2400,0,0,false,0,0,0)==1600);
    assert(K37ReelDestination(-44,844,2400,44,0,true,800,0,800)==756);
    assert(K37ReelDestination(756,844,2400,44,0,true,800,800,1600)==1556);
    assert(!isfinite(K37ReelDestination(1600,800,2400,0,0,false,0,0,0)));
    assert(!isfinite(K37ReelDestination(0,800,2400,0,0,true,240,0,800)));
    assert(!isfinite(K37ReelDestination(0,800,2400,0,0,true,800,0,0)));
    assert(!isfinite(K37ReelDestination(0,800,2400,0,0,true,800,0,1650)));
    assert(!isfinite(K37ReelDestination(0,800,2400,0,0,true,800,0,NAN)));
    assert(!isfinite(K37ReelDestination(0,800,1050,0,0,false,0,0,0)));
    puts("24 Reels event, guard and page geometry cases passed.");
    return 0;
}
