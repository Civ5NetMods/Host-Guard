// Read the installed PE as non-executable data. Never call any game methods.
#include "Hooks.h"
#include "C5MLCompatibility.h"
#define CIV5_OFFLINE_LAYOUT
#include "../src/native/Dlc.h"
typedef unsigned U;
typedef unsigned short W;
#define WIN __declspec(dllimport)
WIN void __stdcall ExitProcess(U);
WIN U __stdcall GetEnvironmentVariableW(const W *,W *,U);
WIN void *__stdcall LoadLibraryW(const W *);
WIN int __stdcall FreeLibrary(void *);
WIN void *__stdcall GetProcAddress(void *,const char *);
WIN void *__stdcall CreateFileW(const W *,U,U,void *,U,U,void *);
WIN void *__stdcall CreateFileMappingW(void *,void *,U,U,U,const W *);
WIN void *__stdcall MapViewOfFileEx(void *,U,U,U,U,void *);
WIN int __stdcall UnmapViewOfFile(void *);
WIN int __stdcall CloseHandle(void *);
#define CHECK(x) if(!(x))ExitProcess(__LINE__)
static U now;
#define GetTickCount() now
#define LOAD(x) (x)
#include "../src/native/RoomHold.h"
#undef LOAD
#undef GetTickCount
static void checkReload(void){
    void *session[3]={0,(void *)7,(void *)8}, *net[3]={0}, *room[4]={0};
    Request r={net,room,session,0};
    now=~0u-1000;
    holdRoom(&r,3);
    now+=12000;
    CHECK(sameRoom(&r,3));
    session[1]=(void *)9;
    CHECK(!sameRoom(&r,3));
    session[1]=(void *)7;
    r.room=net;
    CHECK(!sameRoom(&r,3));
    r.room=room;
    now+=600000;
    CHECK(!sameRoom(&r,3));
    CHECK(sameRoom(&r,5));
}
static W name[1024];
static W *path(const W *var){
    U n=GetEnvironmentVariableW(var,name,1024);
    CHECK(n && n<1024);
    return name;
}
WIN int __stdcall VirtualProtect(void *,U,U,U *);
typedef unsigned char Byte;
static U word(const Byte *b){return b[0]|(U)b[1]<<8|(U)b[2]<<16|(U)b[3]<<24;}
// SEC_IMAGE_NO_EXECUTE views have no runtime relocations. Apply HIGHLOW to
// private, non-executable copies of the mapped pages for the installed builds.
static void relocate(Byte *base){
    U offset=word(base+60);
    CHECK(offset<2048);
    Byte *pe=base+offset;
    U size=word(pe+80),delta=(U)base-word(pe+52);
    CHECK(size>=4096 && size<=0x10000000);
    if(!delta)return;
    U p=word(pe+160),n=word(pe+164);
    CHECK(n && n<=size && p<=size-n);
    while(n){
        CHECK(n>=8);
        U page=word(base+p),length=word(base+p+4);
        CHECK(page<=size-4096 && !(page&4095) && length>=8 && length<=n && !(length&1));
        U old,span=4096;
        CHECK(VirtualProtect(base+page,4096,8,&old));
        for(U j=8;j<length;j+=2){
            U item=base[p+j]|(U)base[p+j+1]<<8;
            if(!(item>>12))continue;
            CHECK((item>>12)==3 && page+(item&4095)<=size-4);
            if((item&4095)>4092){
                span=4097;
                CHECK(VirtualProtect(base+page,span,8,&old));
            }
            Byte *q=base+page+(item&4095);
            U addr=word(q)+delta;
            for(U b=0;b<4;b++)q[b]=(Byte)(addr>>(b*8));
        }
        CHECK(VirtualProtect(base+page,span,2,&old));
        n-=length;p+=length;
    }
}
static void *pgSlots[47],*ctxSlots[8];
static HGObject pg={pgSlots},ctx={ctxSlots};
static U releases;
static HGObject *__stdcall preGame(HGObject *p){CHECK(p==&ctx);return &pg;}
static void __stdcall drop(HGObject *p){CHECK(p==&pg);releases++;}
static Byte __stdcall has(HGObject *p,int pid,const HGGuid *g){
    CHECK(p==&pg);
    if(pid==1)return g->word[0]==0x293c1ee3;
    if(pid==2)return 0;
    return 1;
}
static void checkDlc(void){
    ctxSlots[HG_PRE_GAME]=preGame;
    pgSlots[HG_RELEASE]=drop;
    pgSlots[HG_AVAILABLE]=has;
    CHECK(hgDlcMask(&ctx,pgSlots,0)==8191 && hgDlcMask(&ctx,pgSlots,1)==1);
    CHECK(!hgDlcMask(&ctx,pgSlots,2) && !hgDlcMask(&ctx,pgSlots,22) && releases==3);
    void *file=CreateFileW(path(L"HG_CORE"),0x80000000,1,0,3,0,0);
    CHECK(file!=(void*)-1);
    void *map=CreateFileMappingW(file,0,0x11000002,0,0,0);
    CHECK(map);
    Byte *data=MapViewOfFileEx(map,4,0,0,0,0);
    CHECK(data);
    relocate(data);
    CivImage image;
    CHECK(ciSections(&image,data,(U)data,0x10000000));
    // Locate the SDK entry in the non-executable view; no preferred addresses.
    U exp=word(data+word(data+60)+120),entry=0;
    for(U i=0;i<word(data+exp+24);i++){
        const Byte *s=data+word(data+word(data+exp+32)+4*i);
        const char *name="DllGetGameContext";
        while(*name && *s==*name){s++;name++;}
        if(!*s && !*name){
            U index=word(data+word(data+exp+36)+2*i)&65535;
            entry=word(data+word(data+exp+28)+4*index);
        }
    }
    CHECK(entry && hgContextExport(&image,entry));
    U matches=0,table=0;
    for(U i=image.ro.start;i+32<=image.ro.end;i+=4){
        if(hgPreGameTable(&image,i)){matches++;table=i;}
    }
    CHECK(matches==1);
    U pgTable=hgPreGameTable(&image,table);
    U method=ciAbs(&image,pgTable+HG_AVAILABLE*4),old;
    CHECK(VirtualProtect(data+method,1,8,&old));
    data[method]^=1;
    CHECK(!hgPreGameTable(&image,table));
    data[method]^=1;
    CHECK(hgPreGameTable(&image,table)==pgTable);
    CHECK(!hgPreGameTable(&image,table+4));
    CHECK(UnmapViewOfFile(data) && CloseHandle(map) && CloseHandle(file));
}
// Stand-in for the loader pointer, never called.
static void marker(void){}
static void **boundSlot,*boundOriginal;
static U lookup(U address,U observed){
    if(address==(U)boundSlot && observed==(U)marker)return (U)boundOriginal;
    return observed;
}
static void exercise(void *lua,void *dll,const C5MLHooks *h){
    void *(*create)(void)=GetProcAddress(lua,"luaL_newstate");
    void (*close)(void *)=GetProcAddress(lua,"lua_close");
    void (*get)(void *,int,const char *)=GetProcAddress(lua,"lua_getfield");
    int (*call)(void *,int,int,int)=GetProcAddress(lua,"lua_pcall");
    int (*number)(void *,int)=GetProcAddress(lua,"lua_tointeger");
    int (*init)(void *)=GetProcAddress(dll,"luaopen_Civ5HostGuard");
    CHECK(create && close && get && call && number && init);
    void *L=create();
    CHECK(L);
    U old;
    void **slot=h->items->entry;
    CHECK(VirtualProtect(slot,4,8,&old));
    *slot=marker;
    CHECK(init(L)==1);
    get(L,1,"HostGuardNetwork");
    CHECK(!call(L,0,4,0) && number(L,2)==6);
    get(L,1,"C5MLSessionInGame");
    CHECK(number(L,-1)==1);
    int (*type)(void *,int)=GetProcAddress(lua,"lua_type");
    get(L,1,"HostGuardUIAtlas");
    CHECK(type && type(L,-1)==6); // LUA_TFUNCTION, no cache writes in the profile test
    get(L,1,"HostGuardDetach");
    CHECK(type(L,-1)==6 && !call(L,0,1,0) && !number(L,-1));
    get(L,1,"HostGuardBegin");
    CHECK(!call(L,0,1,0) && number(L,-1)>0);
    get(L,1,"C5MLCanToggle");
    CHECK(!call(L,0,1,0) && !number(L,-1));
    h->ownerGone();
    get(L,1,"C5MLCanToggle");
    CHECK(!call(L,0,1,0) && number(L,-1)==1);
    close(L);
    *slot=h->items->original;
    CHECK(VirtualProtect(slot,4,old,&old));
}
void start(void){
    checkReload();
    checkDlc();
    void *file=CreateFileW(path(L"HG_PROFILE"),0x80000000,1,0,3,0,0);
    CHECK(file!=(void*)-1);
    void *map=CreateFileMappingW(file,0,0x11000002,0,0,0); // SEC_IMAGE_NO_EXECUTE | PAGE_READONLY
    CHECK(map);
    void *data=MapViewOfFileEx(map,4,0,0,0,0);
    CHECK(data);
    relocate(data);
    void *lua=LoadLibraryW(path(L"HG_LUA"));
    CHECK(lua);
    for(U i=0;i<3;i++){
        void *dll=LoadLibraryW(path(L"HG_CLIENT"));
        CHECK(dll);
        C5MLBindHooksFn bind=GetProcAddress(dll,"C5MLBindHooks");
        C5MLCompatibilityFn status=GetProcAddress(dll,"C5MLCompatibility");
        CHECK(bind && status && status()==C5ML_COMPAT_UNKNOWN);
        C5MLHookService service={sizeof service,0,data,0};
        CHECK(!bind(&service) && status()==C5ML_COMPAT_UNKNOWN);
        service.abi=C5ML_HOOK_ABI;
        const C5MLHooks *h=bind(&service);
        CHECK(status()==C5ML_COMPAT_OK);
        CHECK(h && h->size==sizeof *h && h->abi==service.abi && h->count==1);
        CHECK(h->items && h->items->shape==C5ML_INT_PTR_PTR_WORD && h->items->handle);
        CHECK(h->items->entry && *h->items->entry==h->items->original && h->items->original);
        CHECK(h->ownerGone);
        C5MLBindHooksV2Fn shared=GetProcAddress(dll,"C5MLBindHooksV2");
        C5MLHookServiceV2 v2={sizeof v2,C5ML_SHARED_ABI,data,0};
        CHECK(shared && !shared(0) && !shared(&v2));
        boundSlot=h->items->entry;boundOriginal=h->items->original;
        U old;
        CHECK(VirtualProtect(boundSlot,4,8,&old));
        *boundSlot=marker;
        v2.original=lookup;
        const C5MLHooksV2 *set=shared(&v2);
        CHECK(set && set->count==1 && set->items->entry==boundSlot && set->items->original==boundOriginal);
        CHECK(set->rules[0].phase==C5ML_FILTER && set->rules[0].writes==6 && set->ownerGone==h->ownerGone);
        *boundSlot=boundOriginal;
        CHECK(VirtualProtect(boundSlot,4,old,&old));
        exercise(lua,dll,h);
        CHECK(FreeLibrary(dll));
    }
    CHECK(FreeLibrary(lua) && UnmapViewOfFile(data) && CloseHandle(map) && CloseHandle(file));
    ExitProcess(0);
}
