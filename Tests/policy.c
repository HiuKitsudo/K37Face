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
    puts("Playback, cache schedule and version comparisons passed.");
    return 0;
}
