// Host Guard owns all Civ V-specific checks. Only the loader writes the slot.
#include "Hooks.h"
#include "C5MLCompatibility.h"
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
typedef struct {void *base,*allocation; U initial,size,state,protect,type;} Page;
WIN U __stdcall VirtualQuery(const void *,Page *,U);
WIN U __stdcall GetTickCount(void);
#define LOAD(x) __atomic_load_n(&(x),__ATOMIC_ACQUIRE)
#define COUNT(x) __atomic_fetch_add(&(x),1u,__ATOMIC_RELAXED)
static U seen,resolved,declined;
static Admission *entry,original;
static void ***manager;
static void **sessionClass;
static Role host;
static Identity identity;
static Admission bridge;
#include "RoomHold.h"
static int current(void *ctx){
    Request *r=ctx;
    if(LOAD(*manager)!=r->owner || r->owner[2]!=r->room ||
       r->owner[0]!=r->game || r->game[0]!=sessionClass ||
       ((U*)r->room)[2]!=2 || ((U*)r->room)[3]!=((U*)r->game)[1] ||
       ((U*)r->game)[2]!=((U*)r->room)[1])return 0;
    return sameRoom(r,HG_LobbyGeneration()) && host(r->game)==1;
}
static int liveWords(void *p,U count){
    Page m;
    if(!p || ((U)p&3) || VirtualQuery(p,&m,sizeof m)!=sizeof m ||
       m.state!=0x1000 || (m.protect&0x100) || !(m.protect&0xee))return 0;
    return m.size>=count*4 && (U)p-(U)m.base<=m.size-count*4;
}
int HG_HoldRoom(void){
    if(!manager || !bridge || LOAD(*entry)!=bridge)return 0;
    void **net=LOAD(*manager);
    if(!liveWords(net,3) || !liveWords(net[0],3) || !liveWords(net[2],4))return 0;
    Request r={net,net[2],net[0],0};
    if(r.game[0]!=sessionClass ||
       ((U*)r.room)[0]!=(U)entry-20 || ((U*)r.room)[2]!=2 ||
       ((U*)r.room)[3]!=((U*)r.game)[1] || ((U*)r.game)[2]!=((U*)r.room)[1])return 0;
    holdRoom(&r,HG_LobbyGeneration());
    return 1;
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
#include "Crypto.h"
static unsigned compatibility;
#define HG_PROFILE_RESULT(ok) (compatibility=(ok)?C5ML_COMPAT_OK:C5ML_COMPAT_NONE)
#include "Compatibility.h"
__declspec(dllexport) unsigned __cdecl C5MLCompatibility(void){return compatibility;}
extern void HG_AbandonSession(void);
static int admission(C5MLCall *f){
    void *room=f->self,*peer=(void *)f->args[0];
    if(room && peer && f->args[2]>4 && HG_Ready()){
        void **owner=LOAD(*manager);
        if(owner && owner[0] && owner[2]==room){
            Request r={owner,room,owner[0],peer};
            HG_Attempt a={sizeof a,&r,current,readAccount};
            U generation=HG_LobbyGeneration();
            COUNT(seen);
            if(HG_OnJoinAttempt(&a)==HG_REFUSE && current(&r) &&
               generation==HG_LobbyGeneration() && LOAD(*entry)==bridge){
                COUNT(declined);
                // Delegate rejection to the original handler, with no payload.
                f->args[1]=0;
                f->args[2]=0;
            }
        }
    }
    return 0;
}
static const C5MLHooks *describeHooks(Byte *image,OriginalSlot lookup){
    static C5MLHook hook;
    static const C5MLHooks set={sizeof set,C5ML_HOOK_ABI,1,&hook,HG_AbandonSession};
    if(bridge || !sharedProfile(image,lookup))return 0;
    void **owner=LOAD(*manager);
    if(owner && owner[0])return 0;
    hook=(C5MLHook){C5ML_INT_PTR_PTR_WORD,(void **)entry,original,admission};
    return &set;
}
__declspec(dllexport) const C5MLHooks *C5MLBindHooks(const C5MLHookService *s){
    if(!s || s->size!=sizeof *s || s->abi!=C5ML_HOOK_ABI)return 0;
    return describeHooks(s->image,0);
}
__declspec(dllexport) const C5MLHooksV2 *C5MLBindHooksV2(const C5MLHookServiceV2 *s){
    // Keep the peer intact. Only the payload and length can be cleared.
    static const C5MLRule rule={C5ML_FILTER,0,(1u<<1)|(1u<<2),0};
    static C5MLHooksV2 shared={sizeof shared,C5ML_SHARED_ABI,1,0,HG_AbandonSession,&rule,0};
    if(!s || s->size!=sizeof *s || s->abi!=C5ML_SHARED_ABI || !s->original)return 0;
    const C5MLHooks *set=describeHooks(s->image,s->original);
    if(!set)return 0;
    shared.items=set->items;
    return &shared;
}
extern int OpenGuardTable(lua_State *);
__declspec(dllimport) void lua_pushinteger(lua_State *,int);
__declspec(dllimport) void lua_pushstring(lua_State *,const char *);
__declspec(dllimport) void lua_pushcclosure(lua_State *,int (__cdecl *)(lua_State *),int);
__declspec(dllimport) void lua_rawset(lua_State *,int);

HG_API unsigned HG_StartupState(void){
    if(!bridge)return HG_FILTER_INITIALIZED;
    return LOAD(*entry)==bridge?6:8;
}
static int info(lua_State *L){
    lua_pushinteger(L,(int)HG_StartupState());
    lua_pushinteger(L,(int)LOAD(seen));
    lua_pushinteger(L,(int)LOAD(resolved));
    lua_pushinteger(L,(int)LOAD(declined));
    return 4;
}
HG_API int luaopen_Civ5HostGuard(lua_State *L){
    if(!L || !entry || !(bridge=LOAD(*entry)) || bridge==original || !OpenGuardTable(L))return 0;
    lua_pushstring(L,"HostGuardNetwork");
    lua_pushcclosure(L,info,0);
    lua_rawset(L,-3);
    lua_pushstring(L,"C5MLSessionInGame");
    lua_pushinteger(L,1);
    lua_rawset(L,-3);
    return 1;
}
int __stdcall DllMain(void *module,unsigned reason,void *reserved){
    (void)module;(void)reserved;
    if(reason==1)HG_InitFilter();
    return 1;
}
