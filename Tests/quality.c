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
    puts("11 quality selection cases passed");
    return 0;
}
