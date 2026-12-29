#pragma once
#include "Civ5Image.h"

// Win32 ICvGameContext1::GetPreGame and ICvPreGame1::isDLCAvailable.
// Check the SDK methods and the wrapper returned by this particular core.
// No code patching or retained engine objects.
typedef struct { unsigned word[4]; } HGGuid;
typedef struct { void **api; } HGObject;
typedef HGObject *(__cdecl *HGContextFn)(void);
typedef HGObject *(__stdcall *HGPreGameFn)(HGObject *);
typedef unsigned char (__stdcall *HGHasDlcFn)(HGObject *,int,const HGGuid *);
typedef void (__stdcall *HGReleaseFn)(HGObject *);
enum { HG_PRE_GAME=7, HG_RELEASE=1, HG_AVAILABLE=46 };

// Standard content from Assets/DLC/*.Civ5Pkg, in the order used by Dlc.lua.
// System updates, UI packages and the tablet skin are not player content.
static const HGGuid hgPackages[]={
    {{0x293c1ee3,0x44f61176,0x66591fac,0x74de2638}}, // Mongolia
    {{0xb685d5de,0x4e757cca,0x602fb481,0x30634e75}}, // Spain and Inca
    {{0xecf7c605,0x4cacba11,0x13d7808d,0x71c4aa06}}, // Polynesia
    {{0xb3030d39,0x4bc7c0d8,0xd17ab191,0xab85f5ca}}, // Denmark
    {{0x112c22b2,0x42b65308,0x1c1734b7,0x7b03b3ca}}, // Korea
    {{0xbbb0d085,0x4475a0b1,0x543e07b0,0xc3adf39c}}, // Ancient Wonders
    {{0xea67aed5,0x48755859,0x0f363abf,0x1b5de5e9}}, // Complete
    {{0x7459ba32,0x44ae5764,0xad01958e,0x48fd0e0e}}, // Babylon
    {{0x3f49df54,0x44d168b6,0x68a130a9,0x59aa8f62}}, // Maps 1
    {{0x46eaeffc,0x443d7b1d,0x25f8c8bf,0x94b0efdf}}, // Maps 2
    {{0x4255f5f7,0x4e55d3ab,0x7046eeac,0xed402008}}, // Maps 3
    {{0x0e3751a1,0x4e1bf840,0x9b510697,0x9de584f4}}, // Gods & Kings
    {{0x6da07636,0x40184123,0x756543b6,0x6b33ecb4}}  // Brave New World
};
static inline int hgContextExport(const CivImage *im,unsigned fn){
    if(!ciIn(im->code,fn,5))return 0;
    if(im->bytes[fn]==0xe9)fn=ciCall(im,fn);
    static const unsigned short global[]={1};
    return ciShape(im,fn,6,0xed869f7d,CIV_MOVES(global)) &&
           ciIn(im->data,ciAbs(im,fn+1),4);
}
static inline unsigned hgPreGameTable(const CivImage *im,unsigned table){
    if((table&3)||!ciIn(im->ro,table,4*(HG_PRE_GAME+1)))return 0;
    unsigned pre=ciAbs(im,table+4*HG_PRE_GAME);
    static const unsigned short moves[]={3,25,50},init[]={4},drop[]={11,16};
    static const unsigned short read[]={11},list[]={14,44};
    if(!ciShape(im,pre,71,0x40afbd3b,CIV_MOVES(moves)))return 0;
    unsigned ctor=ciCall(im,pre+49);
    if(!ciShape(im,ctor,9,0x1c79539f,CIV_MOVES(init)))return 0;
    unsigned pg=ciAbs(im,ctor+4);
    if((pg&3)||!ciIn(im->ro,pg,4*(HG_AVAILABLE+1)))return 0;
    unsigned release=ciAbs(im,pg+4*HG_RELEASE),fn=ciAbs(im,pg+4*HG_AVAILABLE);
    if(!ciShape(im,release,24,0xe840f0b2,CIV_MOVES(drop)) ||
       ciAbs(im,release+11)!=pg || !ciIn(im->code,ciCall(im,release+15),1) ||
       !ciShape(im,fn,21,0xfb809213,CIV_MOVES(read)))return 0;
    // Distinguish the per-player GUID lookup from other two-argument wrappers.
    unsigned lookup=ciCall(im,fn+10);
    if(!ciShape(im,lookup,73,0x6d9a190e,CIV_MOVES(list)) ||
       !ciIn(im->data,ciAbs(im,lookup+14),4) ||
       !ciIn(im->code,ciCall(im,lookup+43),1))return 0;
    return pg;
}
static inline int hgDlcMask(HGObject *ctx,void **expected,int pid){
    if(!ctx || !expected || pid<0 || pid>=22)return 0;
    HGObject *pg=((HGPreGameFn)ctx->api[HG_PRE_GAME])(ctx);
    if(!pg || pg->api!=expected)return 0;
    HGHasDlcFn available=(HGHasDlcFn)expected[HG_AVAILABLE];
    int mask=0;
    for(unsigned i=0;i<sizeof hgPackages/sizeof *hgPackages;++i){
        unsigned value=available(pg,pid,&hgPackages[i]);
        if(value>1){mask=0;break;}
        if(value)mask|=1<<i;
    }
    ((HGReleaseFn)expected[HG_RELEASE])(pg);
    return mask;
}
