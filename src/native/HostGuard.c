#define HG_BUILD
#include "HostGuard.h"

int HG_OnJoinAttempt(const HG_Attempt *r) {
    if (!r || r->size != sizeof *r || !r->isHost || !r->getVerifiedSteamID) return HG_CONTINUE;
    const HG_U32 room=HG_LobbyGeneration();
    if (!(room & 1u) || r->isHost(r->context) != 1) return HG_CONTINUE;
    HG_U32 low=0, high=0;
    if (r->getVerifiedSteamID(r->context, &low, &high) != 1) return HG_CONTINUE;
    // The host may have opened a different room while resolving this peer.
    if (!HG_ShouldDeny(1, low, high) || HG_LobbyGeneration()!=room) return HG_CONTINUE;
    return HG_REFUSE;
}

// Only the public Lua 5.1 C ABI, as used by the DX9 UI. No CRT dependency.
typedef int (__cdecl *LuaFunction)(lua_State *);
#define LUA_API __declspec(dllimport)
LUA_API int __cdecl lua_gettop(lua_State *);
LUA_API void __cdecl lua_createtable(lua_State *,int,int);
LUA_API void __cdecl lua_settop(lua_State *,int);
LUA_API int __cdecl lua_type(lua_State *,int);
LUA_API int __cdecl lua_tointeger(lua_State *,int);
LUA_API double __cdecl lua_tonumber(lua_State *,int);
LUA_API LuaFunction __cdecl lua_tocfunction(lua_State *,int);
LUA_API void __cdecl lua_pushinteger(lua_State *,int);
LUA_API void __cdecl lua_pushstring(lua_State *,const char *);
LUA_API void __cdecl lua_pushcclosure(lua_State *,LuaFunction,int);
LUA_API void __cdecl lua_rawget(lua_State *,int);
LUA_API void __cdecl lua_rawset(lua_State *,int);
enum { GLOBALS=-10002, NIL=0, NUMBER=3, TABLE=5 };
int _fltused=0;

// Only the UI thread manages this session. A stale UI must not close or
// overwrite a newer lobby. No VM pointers are retained.
static HG_U32 sessionCounter, owner, detached;

void HG_InitFilter(void) {
    // Publishing a ban list still requires an explicit lobby and all configured slots.
    // Initializing a DLL must never make an empty or partial list authoritative.
    owner = 0;
    sessionCounter = 0;
    HG_EndLobby();
}

static int result(lua_State *L,int n) {
    lua_pushinteger(L,n);
    return 1;
}
static int exact(lua_State *L,int i,int *n) {
    if (lua_type(L,i)!=NUMBER) return 0;
    double d=lua_tonumber(L,i);
    if (!(d>=-2147483648.0 && d<=2147483647.0)) return 0;
    *n=lua_tointeger(L,i);
    return d==(double)*n;
}
static int owns(lua_State *L,int i) {
    int id;
    return owner && exact(L,i,&id) && (HG_U32)id==owner;
}
#if defined(HG_MANAGED) || defined(HG_HOOKS)

void HG_AbandonSession(void) {
    HG_EndLobby();
    owner=0;
}
#endif
static int begin(lua_State *L) {
    if (lua_gettop(L)!=0) return 0;
    HG_BeginLobby();
#ifdef HG_MANAGED
    extern int HG_AssignRoom(void);
    if(!HG_AssignRoom()){HG_AbandonSession();return 0;}
#endif
    if (++sessionCounter>0x7fffffffu) sessionCounter=1;
    owner=sessionCounter;
    return result(L,(int)owner);
}
static int finish(lua_State *L) {
    if (lua_gettop(L)!=1 || !owns(L,1)) return result(L,0);
    HG_EndLobby();
    owner=0;
    return result(L,1);
}
#ifdef HG_HOOKS
extern int HG_HoldRoom(void);
static int detach(lua_State *L){
    if(lua_gettop(L)!=1 || !owns(L,1) || !HG_Ready() || !HG_HoldRoom())return result(L,0);
    // The old UI must neither edit nor end the inherited list.
    detached=HG_LobbyGeneration();
    owner=0;
    return result(L,1);
}
#endif
// A detached view has no active editor. A partial list still belongs to
// the current UI even though HG_Ready() is false.
static int canToggle(lua_State *L) {
    return result(L,lua_gettop(L)==0 && !owner && (!HG_Ready() || detached==HG_LobbyGeneration()));
}
static int ready(lua_State *L) {
    return result(L,lua_gettop(L)==1 && owns(L,1) && HG_Ready());
}
static int slot(lua_State *L) {
    int account,index;
    if (lua_gettop(L)!=3 || !owns(L,3) || !exact(L,1,&account) ||
        !exact(L,2,&index)) return result(L,-1);
    return result(L,HG_SetSlot((HG_U32)account,(HG_U32)index));
}

#ifdef HG_HOOKS
#include "Dlc.h"
#include "ScoreIcon.h"
__declspec(dllimport) void *__stdcall GetModuleHandleA(const char *);
__declspec(dllimport) void *__stdcall GetProcAddress(void *,const char *);
static int dlcMask(lua_State *L){
    int pid;
    if(lua_gettop(L)!=2 || !owns(L,2) || !HG_Ready() ||
       !exact(L,1,&pid) || pid<0 || pid>=22)return 0;
    void *core=GetModuleHandleA("CvGameCore_Expansion2.dll");
    CivImage image;
    if(!core || !ciLoaded(&image,core))return 0;
    HGContextFn get=(HGContextFn)GetProcAddress(core,"DllGetGameContext");
    if(!get || !hgContextExport(&image,(unsigned)get-image.origin))return 0;
    HGObject *ctx=get();
    if(!ctx)return 0;
    unsigned pg=hgPreGameTable(&image,(unsigned)ctx->api-image.origin);
    if(!pg)return 0;
    int mask=hgDlcMask(ctx,(void **)(image.bytes+pg),pid);
    return mask?result(L,mask):0;
}
#endif
typedef struct { const char *name; LuaFunction fn; } Binding;
static const Binding api[]={
    {"HostGuardSlot",slot}, {"HostGuardBegin",begin},
    {"HostGuardReady",ready}, {"HostGuardEnd",finish}
};
static void publish(lua_State *L) {
    for (unsigned i=0;i<sizeof api/sizeof api[0];++i) {
        lua_pushstring(L,api[i].name);
        lua_pushcclosure(L,api[i].fn,0);
        lua_rawset(L,-3);
    }
}

// Standard Lua 5.1 entry. Return a private module table. No globals, no
// engine pointers. A second open must not reset an existing session.
int __cdecl luaopen_Civ5HostGuard(lua_State *L) {
    if (!L) return 0;
    lua_createtable(L,0,1+(int)(sizeof api/sizeof api[0]));
    publish(L);
#ifdef HG_HOOKS
    lua_pushstring(L,"HostGuardDetach");
    lua_pushcclosure(L,detach,0);
    lua_rawset(L,-3);
    lua_pushstring(L,"HostGuardUIAtlas");
    lua_pushcclosure(L,scoreIcon,0);
    lua_rawset(L,-3);
    lua_pushstring(L,"HostGuardDlcMask");
    lua_pushcclosure(L,dlcMask,0);
    lua_rawset(L,-3);
#endif
    lua_pushstring(L,"C5MLCanToggle");
    lua_pushcclosure(L,canToggle,0);
    lua_rawset(L,-3);
    return 1;
}

int HG_BindLobby(lua_State *L) {
    if (!L) return 0;
    const int top=lua_gettop(L);
    int ok=0;
    lua_pushstring(L,"Steam");
    lua_rawget(L,GLOBALS);
    if (lua_type(L,-1)!=TABLE) goto done;
    // Preflight the entire table before writing any entry. Lua functions
    // and unfamiliar C functions belong to a different provider.
    for (unsigned i=0;i<sizeof api/sizeof api[0];++i) {
        lua_pushstring(L,api[i].name);
        lua_rawget(L,-2);
        if (lua_type(L,-1)!=NIL && lua_tocfunction(L,-1)!=api[i].fn) goto done;
        lua_settop(L,top+1);
    }
    publish(L);
    ok=1;
done:
    lua_settop(L,top);
    return ok;
}
