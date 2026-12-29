#define _POSIX_C_SOURCE 200809L
#include "chunk-draw.h"
#include "lab-mixins.h"
#include <assert.h>
#include <stdio.h>
static int bound=19, issued, instanced;
static uintptr_t offsets[4]={0,8,12,16};
static void get(unsigned p,int *v) { *v=p==0x8894?bound:p==0x8869?16:8; }
static void attr(unsigned i,unsigned p,int *v) {
    switch(p) {
        case 0x8622:*v=i<4;break;
        case 0x889F:*v=15;break;
        case 0x88FE:*v=instanced;break;
        case 0x8623:*v=i==0?2:4;break;
        case 0x8624:*v=20;break;
        case 0x8625:*v=i==0?0x1405:0x1401;break;
        case 0x886A:*v=i==1;break;
        case 0x88FD:*v=i!=1;break;
        default:assert(0);
    }
}
static void ptr(unsigned i,unsigned p,void **v) { assert(p==0x8645); *v=(void *)offsets[i]; }
static void bind(unsigned type,unsigned name) {assert(type==0x8892);bound=(int)name;}
static void integer(unsigned i,int n,unsigned t,int stride,const void *p) {
    assert(i!=1 && bound==15 && stride==20 && n>0 && t!=0);offsets[i]=(uintptr_t)p;
}
static void floating(unsigned i,int n,unsigned t,unsigned char normalized,int stride,const void *p) {
    assert(i==1 && n==4 && t==0x1401 && normalized && stride==20 && bound==15);
    offsets[i]=(uintptr_t)p;
}
static void draw(unsigned mode,int n,unsigned type,const void *p) {
    assert(mode==4 && n==6 && type==0x1405 && (uintptr_t)p==(issued?24U:0U));
    uintptr_t base=(issued?2U:70000U)*20U;
    assert(offsets[0]==base && offsets[1]==base+8 && offsets[2]==base+12 && offsets[3]==base+16);
    ++issued;
}
int main(int argc,char **argv) {
    if (argc==2) {printf("%d\n",seed_legacy_config(argv[1]));return 0;}
    DrawOps ops={NULL,draw,get,attr,ptr,bind,integer,floating};
    const int counts[]={6,0,6};
    int base[]={70000,0,2};
    const void *idx[]={NULL,NULL,(void *)24};
    assert(draw_chunks(&ops,4,counts,0x1405,idx,3,base));
    assert(issued==2 && bound==19 && offsets[0]==0 && offsets[3]==16);
    instanced=1;
    assert(!draw_chunks(&ops,4,counts,0x1405,idx,3,base));
    instanced=0;
    base[2]=-1;
    assert(!draw_chunks(&ops,4,counts,0x1405,idx,3,base));
    assert(issued==2 && bound==19 && offsets[0]==0);
    puts("PASS: vertex base, integer/normalized formats, zero count, state restore and fallback");
}
