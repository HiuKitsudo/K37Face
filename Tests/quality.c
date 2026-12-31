#include "../Plus/Features/Downloads/FK3VNQuality.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    const int all[] = {2160, 1080, 720, 480, 360};
    assert(FKQualityIndex(all,5,1080)==1);
    assert(FKQualityIndex(all,5,720)==2);
    assert(FKQualityIndex(all,5,480)==3);
    const int partial[] = {0,1080,540,360};
    assert(FKQualityIndex(partial,4,720)==2);
    assert(FKQualityIndex(partial,4,480)==3);
    assert(FKQualityIndex(partial,4,2160)==1);
    assert(FKQualityIndex(partial,4,240)==3);
    const int repeated[] = {1080,720,720,480};
    assert(FKQualityIndex(repeated,4,720)==1);
    const int bare[] = {0,0};
    assert(FKQualityIndex(bare,2,720)==-1);
    assert(FKQualityIndex(NULL,0,720)==-1);
    assert(FKQualityIndex(all,1,480)==0);
    assert(FKQualityPreferHD(720,360));
    assert(FKQualityPreferHD(1080,480));
    assert(FKQualityPreferHD(720,0));
    assert(!FKQualityPreferHD(480,360));
    assert(!FKQualityPreferHD(1080,1080));
    assert(!FKQualityPreferHD(720,720));
    assert(K37EncodedRank(1080,1920,720)==1080);
    assert(K37EncodedRank(1920,1080,0)==1080);
    assert(K37EncodedRank(0,0,720)==720);
    assert(K37EncodedRank(0,0,0)==0);
    assert(K37EncodedRank(0,540,720)==540);
    assert(K37RetryCompatible(1,1,1,1080,1080,0));
    assert(K37RetryCompatible(1,1,1,0,0,1));
    assert(!K37RetryCompatible(1,1,1,0,0,0));
    assert(!K37RetryCompatible(0,1,1,1080,1080,1));
    assert(!K37RetryCompatible(1,0,1,1080,1080,1));
    assert(!K37RetryCompatible(1,1,0,1080,1080,1));
    assert(!K37RetryCompatible(1,1,1,720,1080,1));
    assert(!K37NeedsRenewal(0,1000));
    assert(K37NeedsRenewal(999,1000));
    assert(K37NeedsRenewal(1000,1000));
    assert(K37NeedsRenewal(1090,1000));
    assert(!K37NeedsRenewal(1091,1000));
    puts("34 quality selection, expiry and retry cases passed");
    return 0;
}
