// Alternative Host Guard entry for a loader-owned admission service.
// This build contains no process-lifetime registration or resident callback.
#define HG_BUILD
#include "HostGuard.h"
#include "Admission.h"
extern int OpenGuardTable(lua_State *);
__declspec(dllimport) void lua_pushinteger(lua_State *,int);
__declspec(dllimport) void lua_pushstring(lua_State *,const char *);
__declspec(dllimport) void lua_pushcclosure(lua_State *,int (__cdecl *)(lua_State *),int);
__declspec(dllimport) void lua_rawset(lua_State *,int);

static const C5MLAdmissionService *network;
static unsigned serial;
extern void HG_AbandonSession(void);
int HG_AssignRoom(void){
    unsigned id=network?network->nextRoom():0;
    __atomic_store_n(&serial,id,__ATOMIC_RELEASE);
    return id!=0;
}
static unsigned room(void){
    // HG_BeginLobby invalidates the filter before assigning the next serial.
    // Reject a snapshot if publication changed while reading it.
    unsigned n=HG_LobbyGeneration();
    if(!(n&1u))return 0;
    unsigned id=__atomic_load_n(&serial,__ATOMIC_ACQUIRE);
    return HG_LobbyGeneration()==n?id:0;
}
static int decide(const C5MLJoin *q){
    if(!q || q->size!=sizeof *q)return HG_CONTINUE;
    HG_Attempt request={sizeof request,q->context,q->isHost,q->getVerifiedSteamID};
    return HG_OnJoinAttempt(&request);
}
static const C5MLAdmissionClient client={sizeof client,C5ML_ADMISSION_ABI,room,decide,HG_AbandonSession};
__declspec(dllexport) const C5MLAdmissionClient *__cdecl C5MLBindAdmission(const C5MLAdmissionService *service){
    if(network || !service || service->size!=sizeof *service || service->abi!=C5ML_ADMISSION_ABI ||
       !service->nextRoom || !service->status || service->status(0,0,0)!=C5ML_NETWORK_READY)return 0;
    network=service;
    return &client;
}
HG_API unsigned HG_StartupState(void){
    return network?network->status(0,0,0):HG_FILTER_INITIALIZED;
}
static int info(lua_State *L){
    unsigned seen=0,resolved=0,denied=0;
    unsigned state=network->status(&seen,&resolved,&denied);
    lua_pushinteger(L,(int)state);
    lua_pushinteger(L,(int)seen);
    lua_pushinteger(L,(int)resolved);
    lua_pushinteger(L,(int)denied);
    return 4;
}
HG_API int luaopen_Civ5HostGuard(lua_State *L){
    if(!L || HG_StartupState()!=C5ML_NETWORK_READY || !OpenGuardTable(L))return 0;
    lua_pushstring(L,"HostGuardNetwork");
    lua_pushcclosure(L,info,0);
    lua_rawset(L,-3);
    return 1;
}
int __stdcall DllMain(void *module,unsigned reason,void *reserved){
    (void)module;(void)reserved;
    if(reason==1)HG_InitFilter();
    return 1;
}
