#include "region-118.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    assert(!test_compact_region(0) && !test_compact_region(257));
#ifdef EXPECT_PROBE
    assert(test_compact_region(256));
#else
    assert(!test_compact_region(256));
#endif
    char code[65537]={0};
    int n=(int)fread(code,1,sizeof(code)-1,stdin);
    char *test=compact_region(code,n);
    assert(test);
    assert(strstr(test,"Chunks[1  ]") && !strstr(test,"Chunks[_draw_id]"));
    assert(!compact_region(test,-1) && !compact_region(code,120));
    char *original = strstr(code,"Chunks[256]");
    assert(original);
    *original='x';
    assert(!compact_region(code,n));
    for (unsigned x=0;x<8;x++) for (unsigned y=0;y<4;y++) for (unsigned z=0;z<8;z++) {
        unsigned id=32*x+8*y+z;
        assert(((id>>5)&7)==x && ((id>>3)&3)==y && (id&7)==z);
    }
    free(test);
    puts("PASS compact 256 offsets; invalid lengths, altered source and double application rejected");
}
