// Host Guard, Windows x86, stock Civ V 1.0.3.279 DX9. Ordinary Steam room only.
// Built against the project's existing filter and private Lua module.
#define HG_BUILD
#include "HostGuard.h"
typedef HG_U32 U;
typedef unsigned char Byte;
typedef unsigned short W;
typedef int (__thiscall *Admission)(void *,void *,const void *,U);
typedef Byte (__thiscall *Role)(void *);
typedef void *(__thiscall *Identity)(void *,U *,void *);
_Static_assert(sizeof(void*)==4 && sizeof(int)==4,"Windows x86 required");
#define WIN __declspec(dllimport)
WIN void *__stdcall GetModuleHandleW(const W *);
WIN int __stdcall GetModuleHandleExW(U,const void *,void **);
WIN int __stdcall VirtualProtect(void *,U,U,U *);
typedef struct {void *base,*allocation; U initial,size,state,protect,type;} Page;
WIN U __stdcall VirtualQuery(const void *,Page *,U);
enum { INACTIVE=5, INSTALLED=6, FOREIGN=7, CONFLICT=8, FAILED=9, RESTORE_FAILED=10, BUSY=11, INSTALLING=12 };
#define LOAD(x) __atomic_load_n(&(x),__ATOMIC_ACQUIRE)
#define STORE(x,v) __atomic_store_n(&(x),(v),__ATOMIC_RELEASE)
#define COUNT(x) __atomic_fetch_add(&(x),1u,__ATOMIC_RELAXED)
static U status,seen,resolved,declined;
static Admission *entry,original;
static void ***manager;
static void **sessionClass;
static Role host;
static Identity identity;
static void *module;
typedef struct {void **owner; void *room; void **game; void *peer;} Request;
static int current(void *ctx){
    Request *r=ctx;
    if(LOAD(*manager)!=r->owner || r->owner[2]!=r->room ||
       r->owner[0]!=r->game || r->game[0]!=sessionClass ||
       ((U*)r->room)[2]!=2 || ((U*)r->room)[3]!=((U*)r->game)[1] ||
       ((U*)r->game)[2]!=((U*)r->room)[1])return 0;
    return host(r->game)==1;
}
static int readAccount(void *ctx,U *low,U *high){
    Request *r=ctx;
    U id[2]={0,0};
    identity(r->game,id,r->peer);
    *low=id[0]; *high=id[1];
    if(!id[0] || id[1]!=0x01100001u)return 0;
    COUNT(resolved);
    return 1;
}
static int __thiscall onAdmission(void *room,void *peer,const void *data,U length){
    // No Lua access on this path. Preserve the game's own return value and cleanup.
    if(LOAD(status)==INSTALLED && LOAD(*entry)==onAdmission && room && peer && length>4 && HG_Ready()){
        void **owner=LOAD(*manager);
        if(owner && owner[0] && owner[2]==room){
            Request r={owner,room,owner[0],peer};
            HG_Attempt a={sizeof a,&r,current,readAccount};
            U generation=HG_LobbyGeneration();
            COUNT(seen);
            if(HG_OnJoinAttempt(&a)==HG_REFUSE && current(&r) &&
               generation==HG_LobbyGeneration() && LOAD(status)==INSTALLED){
                // Local zero-length input takes the stock rejection path. No
                // changes to the caller's data, no packet creation by the DLL.
                COUNT(declined);
                return original(room,peer,0,0);
            }
        }
    }
    return original(room,peer,data,length);
}
#ifndef HG_FIXTURE
#include "Crypto.h"
#include "Compatibility.h"
#else
#include "Fixture.inc"
#endif
static U install(void){
    Byte *base=GetModuleHandleW(0);
    if(!profile(base))return FOREIGN;
    Page p;
    if(VirtualQuery(entry,&p,sizeof p)!=sizeof p || p.allocation!=base ||
       p.type!=0x1000000 || p.protect!=2 || ((U)entry&3))return CONFLICT;
    if(LOAD(*entry)!=original)return CONFLICT;
    void **owner=LOAD(*manager);
    if(owner && owner[0])return BUSY;
    // Complete registration outside the loader lock. Keep the module alive
    // even when Civ V closes and recreates its Lua VM.
    void *self=0;
    if(!GetModuleHandleExW(5,&status,&self) || self!=module)return FAILED;
    U old=0,tmp=0;
    if(!VirtualProtect(entry,sizeof *entry,4,&old))return FAILED;
    Admission expected=original;
    int installed=old==2 && __atomic_compare_exchange_n(entry,&expected,onAdmission,0,
                                            __ATOMIC_SEQ_CST,__ATOMIC_SEQ_CST);
    if(!VirtualProtect(entry,sizeof *entry,old,&tmp))return RESTORE_FAILED;
    return installed?INSTALLED:CONFLICT;
}
HG_API U HG_StartupState(void){
    U s=LOAD(status);
    if(s==INSTALLED && LOAD(*entry)!=onAdmission)return CONFLICT;
    return s;
}
typedef int (*LuaFn)(lua_State *);
WIN void lua_pushinteger(lua_State *,int);
WIN void lua_pushstring(lua_State *,const char *);
WIN void lua_pushcclosure(lua_State *,LuaFn,int);
WIN void lua_rawset(lua_State *,int);
WIN void lua_rawget(lua_State *,int);
WIN void lua_pushlightuserdata(lua_State *,void *);
WIN void *lua_newuserdata(lua_State *,U);
WIN void lua_createtable(lua_State *,int,int);
WIN int lua_setmetatable(lua_State *,int);
WIN void lua_settop(lua_State *,int);
WIN int lua_type(lua_State *,int);
extern int OpenGuardTable(lua_State *);
static int info(lua_State *L){
    lua_pushinteger(L,(int)HG_StartupState());
    lua_pushinteger(L,(int)LOAD(seen));
    lua_pushinteger(L,(int)LOAD(resolved));
    lua_pushinteger(L,(int)LOAD(declined));
    return 4;
}
static int closed(lua_State *L){ (void)L; HG_EndLobby();return 0; }
static void lifetime(lua_State *L){
    enum {REGISTRY=-10000};
    lua_pushlightuserdata(L,&status);lua_rawget(L,REGISTRY);
    int missing=lua_type(L,-1)==0;
    lua_settop(L,-2);
    if(!missing)return;
    lua_pushlightuserdata(L,&status);
    lua_newuserdata(L,1);lua_createtable(L,0,1);
    lua_pushstring(L,"__gc");lua_pushcclosure(L,closed,0);lua_rawset(L,-3);
    lua_setmetatable(L,-2);lua_rawset(L,REGISTRY);
}
HG_API int luaopen_Civ5HostGuard(lua_State *L){
    if(!L)return 0;
    lifetime(L);
    if(!OpenGuardTable(L))return 0;
    lua_pushstring(L,"HostGuardNetwork");lua_pushcclosure(L,info,0);lua_rawset(L,-3);
    U s=LOAD(status);
    if((s==INACTIVE || s==BUSY) && __atomic_compare_exchange_n(&status,&s,INSTALLING,0,
                    __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE))STORE(status,install());
    const U result=HG_StartupState();
    if(result==FOREIGN || result==CONFLICT){
        lua_pushstring(L,"C5MLFailure");
        lua_pushstring(L,result==FOREIGN?"incompatible":"conflict");
        lua_rawset(L,-3);
    }

    return 1;
}
int __stdcall DllMain(void *m,U reason,void *reserved){
    (void)reserved;
    if(reason==1){module=m;HG_InitFilter();STORE(status,INACTIVE);}
    return 1;
}