// An optional read-only Steam Community client for the private Lua module.
// All WinHTTP work stays on one worker. Only the calling Lua thread touches Lua.
typedef unsigned int U;
typedef unsigned short W;
typedef void *H;
typedef struct lua_State VM;
typedef int (__cdecl *Function)(VM *);
#define API __declspec(dllimport)
#define SYS API int __stdcall
API int __cdecl lua_type(VM *,int);
API const char *__cdecl lua_tolstring(VM *,int,U *);
API void __cdecl lua_pushinteger(VM *,int);
API void __cdecl lua_pushstring(VM *,const char *);
API void __cdecl lua_pushlstring(VM *,const char *,U);
API void __cdecl lua_pushcclosure(VM *,Function,int);
API void __cdecl lua_rawset(VM *,int);
API U __stdcall GetTickCount(void);
SYS GetModuleHandleExW(U,const void *,H *);
SYS FreeLibrary(H);
API __declspec(noreturn) void __stdcall FreeLibraryAndExitThread(H,U);
API H __stdcall CreateThread(H,U,U (__stdcall *)(H),H,U,U *);
SYS CloseHandle(H);

API H __stdcall WinHttpOpen(const W *,U,const W *,const W *,U);
API H __stdcall WinHttpConnect(H,const W *,W,U);
API H __stdcall WinHttpOpenRequest(H,const W *,const W *,const W *,const W *,const W **,U);
SYS WinHttpSetTimeouts(H,int,int,int,int);
SYS WinHttpSetOption(H,U,void *,U);
SYS WinHttpSendRequest(H,const W *,U,void *,U,U,U);
SYS WinHttpReceiveResponse(H,void *);
SYS WinHttpQueryHeaders(H,U,const W *,void *,U *,U *);
SYS WinHttpReadData(H,void *,U,U *);
SYS WinHttpCloseHandle(H);
enum { CAP=16384, COUNT=16, OK=1, WAIT=0, ERROR=-1, LIMIT=-2, BAD_ID=-3 };
typedef struct {
    char id[17],body[CAP+1];
    U length,stamp;
    int result;
} Reply;
static Reply cache[COUNT];
static U cursor,lock,blockedAt;
static int limited;
static Reply *pending;
static int number(VM *,int);
static int valid(const char *,U);
#include "SteamLookup.h"
static int fetch(Reply *r){
    int search=r==&profile;
    W aliasPath[]=L"/profiles/00000000000000000/ajaxaliases/?l=english";
    W searchPath[80];
    W *url=search?searchPath:aliasPath;
    if(search)profilePath(searchPath);
    else for(U i=0;i<17;i++)aliasPath[10+i]=(W)r->id[i];
    char *body=search?profileBody:r->body;
    U capacity=search?sizeof(profileBody):sizeof(r->body);
    int status=ERROR;
    U start=GetTickCount(),code=0,size=sizeof code,features=1|2|4;
    H server=0,request=0;
    H client=WinHttpOpen(L"Civ5HostGuard/3",0,0,0,0);
    if(!client)return ERROR;
    if(!WinHttpSetTimeouts(client,3000,3500,3500,4500))goto done;
    server=WinHttpConnect(client,L"steamcommunity.com",443,0);
    if(!server)goto done;
    request=WinHttpOpenRequest(server,search?L"GET":L"POST",url,0,0,0,0x00800000u);
    if(!request)goto done;
    // No cookies, automatic redirects or authentication. Use normal TLS checks.
    if(!WinHttpSetOption(request,63,&features,sizeof features))goto done;
    if(!WinHttpSendRequest(request,search?L"Accept: application/xml\r\n":L"Content-Type: application/x-www-form-urlencoded\r\nAccept: application/json\r\n",
                          (U)-1,0,0,0,0) || !WinHttpReceiveResponse(request,0))goto done;
    if(!WinHttpQueryHeaders(request,19|0x20000000u,0,&code,&size,0))goto done;
    if(code==429){status=LIMIT;goto done;}
    if(code!=200)goto done;
    r->length=0;
    while(GetTickCount()-start<11500u){
        U n=0;
        if(!WinHttpReadData(request,body+r->length,capacity-r->length,&n))goto done;
        if(!n){if(r->length)status=OK;break;}
        r->length+=n;
        if(r->length>=capacity)goto done;
    }
done:
    if(request)WinHttpCloseHandle(request);
    if(server)WinHttpCloseHandle(server);
    WinHttpCloseHandle(client);
    return status;
}
static U __stdcall worker(H module){
    Reply *r=pending;
    r->result=fetch(r);
    r->stamp=GetTickCount();
    if(r->result==LIMIT){blockedAt=r->stamp;limited=1;}
    __atomic_store_n(&lock,0,__ATOMIC_RELEASE);
    FreeLibraryAndExitThread(module,0);
}
static int number(VM *L,int n){lua_pushinteger(L,n);return 1;}
static int valid(const char *id,U n){
    if(n!=17)return 0;
    int lo=0,hi=0;
    for(U i=0;i<17;i++){
        if(id[i]<'0'||id[i]>'9')return 0;
        if(!lo)lo=id[i]-"76561197960265729"[i];
        if(!hi)hi=id[i]-"76561202255233023"[i];
    }
    return lo>=0 && hi<=0;
}
// Caller owns lock. On success the worker releases it.
static int startRequest(Reply *r){
    pending=r;
    H module=0;
    if(!GetModuleHandleExW(4,&cache,&module))return 0;
    H thread=CreateThread(0,0,worker,module,0,0);
    if(thread){CloseHandle(thread);return 1;}
    FreeLibrary(module);
    return 0;
}
static int findProfile(VM *L){
    U n=0;
    if(lua_type(L,1)!=4)return number(L,BAD_ID);
    const char *input=lua_tolstring(L,1,&n);
    ProfileTarget wanted;
    if(!parseTarget(input,n,&wanted))return number(L,BAD_ID);
    if(__atomic_exchange_n(&lock,1,__ATOMIC_ACQUIRE))return number(L,WAIT);
    U now=GetTickCount();
    if(sameTarget(&wanted) && now-profile.stamp<5000u){
        int result=profile.result;
        // Only the UI thread starts another request. The worker has finished.
        __atomic_store_n(&lock,0,__ATOMIC_RELEASE);
        if(result!=OK)return number(L,result);
        lua_pushinteger(L,OK);
        lua_pushlstring(L,profileBody,profile.length);
        if(wanted.vanity)return 2;
        lua_pushlstring(L,wanted.key,wanted.length);
        return 3;
    }
    if(limited && now-blockedAt<60000u){
        __atomic_store_n(&lock,0,__ATOMIC_RELEASE);
        return number(L,LIMIT);
    }
    limited=0;
    parseTarget(input,n,&target);
    if(startRequest(&profile))return number(L,WAIT);
    target.length=0;
    __atomic_store_n(&lock,0,__ATOMIC_RELEASE);
    return number(L,ERROR);
}
static int lookup(VM *L,int allowRequest){
    U n=0;
    if(lua_type(L,1)!=4)return number(L,BAD_ID);
    const char *id=lua_tolstring(L,1,&n);
    if(!id || !valid(id,n))return number(L,BAD_ID);
    // Never block a frame waiting for another lookup, even after the UI closes.
    if(__atomic_exchange_n(&lock,1,__ATOMIC_ACQUIRE))return number(L,WAIT);
    U now=GetTickCount();
    for(U i=0;i<COUNT;i++){
        Reply *r=cache+i;
        U j=0;
        while(j<17 && id[j]==r->id[j])j++;
        if(j!=17)continue;
        if(now-r->stamp<(r->result==OK?300000u:5000u)){
            int result=r->result;
            __atomic_store_n(&lock,0,__ATOMIC_RELEASE);
            if(result!=OK)return number(L,result);
            lua_pushinteger(L,OK);
            lua_pushlstring(L,r->body,r->length);
            return 2;
        }
        r->id[0]=0;
    }
    if(!allowRequest){
        __atomic_store_n(&lock,0,__ATOMIC_RELEASE);
        return number(L,-4); // No result available. Never start a background request here.
    }
    if(limited && now-blockedAt<60000u){
        __atomic_store_n(&lock,0,__ATOMIC_RELEASE);
        return number(L,LIMIT);
    }
    limited=0;
    Reply *r=cache+(cursor++%COUNT);
    for(U i=0;i<17;i++)r->id[i]=id[i];
    if(startRequest(r))return number(L,WAIT);
    r->id[0]=0;
    __atomic_store_n(&lock,0,__ATOMIC_RELEASE);
    return number(L,ERROR);
}
static int aliases(VM *L){return lookup(L,1);}
static int cachedAliases(VM *L){return lookup(L,0);}
// UI thread only. Borrow Civ V's existing Steam session. Do not initialize
// or shut down Steam, load libraries, or hand the click to the OS.
// Win32 Steamworks ABI (ISteamClient012, ISteamFriends011, ISteamUtils005).
// Request the named versions explicitly so a newer Friends layout cannot
// silently move the profile method. CSteamID is an eight-byte value.
typedef unsigned long long SteamID;
typedef struct Friends Friends;
typedef struct Utils Utils;
typedef struct Client Client;
typedef struct {
    H throughActivateGameOverlay[22];
    void (__thiscall *activateUser)(Friends *,const char *,SteamID);
} FriendsMethods;
typedef struct {
    H throughSetWarningMessageHook[17];
    _Bool (__thiscall *overlayEnabled)(Utils *);
} UtilsMethods;
typedef struct {
    H throughSetLocalIPBinding[8];
    Friends *(__thiscall *friends)(Client *,int,int,const char *);
    Utils *(__thiscall *utils)(Client *,int,const char *);
} ClientMethods;
struct Friends { const FriendsMethods *methods; };
struct Utils { const UtilsMethods *methods; };
struct Client { const ClientMethods *methods; };
#ifndef HG_TEST_LINK
API H __stdcall GetModuleHandleA(const char *);
API H __stdcall GetProcAddress(H,const char *);
typedef Client *(__cdecl *ClientFn)(void);
typedef int (__cdecl *HandleFn)(void);
static Client *sessionHandles(int *user,int *pipe){
    H dll=GetModuleHandleA("steam_api.dll");
    if(!dll)return 0;
    ClientFn client=(ClientFn)GetProcAddress(dll,"SteamClient");
    HandleFn getUser=(HandleFn)GetProcAddress(dll,"SteamAPI_GetHSteamUser");
    HandleFn getPipe=(HandleFn)GetProcAddress(dll,"SteamAPI_GetHSteamPipe");
    if(!client || !getUser || !getPipe)return 0;
    *user=getUser();
    *pipe=getPipe();
    return client();
}
#else
static Client *sessionHandles(int *,int *);
#endif
static int openProfileId(const char *id,U n){
    if(!id || !valid(id,n))return -1;
    int user=0,pipe=0;
    Client *client=sessionHandles(&user,&pipe);
    if(!client || !user || !pipe || !client->methods ||
       !client->methods->utils || !client->methods->friends)return 0;
    Utils *utils=client->methods->utils(client,pipe,"SteamUtils005");
    if(!utils || !utils->methods || !utils->methods->overlayEnabled)return 0;
    if(!utils->methods->overlayEnabled(utils))return -2;
    Friends *friends=client->methods->friends(client,user,pipe,"SteamFriends011");
    if(!friends || !friends->methods || !friends->methods->activateUser)return 0;
    SteamID target=0;
    for(U i=0;i<17;i++)target=target*10+(U)(id[i]-'0');
    friends->methods->activateUser(friends,"steamid",target);
    return 1; // Steam accepts a void request. Visibility is not reported.
}
static int openProfile(VM *L){
    U n=0;
    if(lua_type(L,1)!=4)return number(L,-1);
    const char *id=lua_tolstring(L,1,&n);
    return number(L,openProfileId(id,n));
}
extern int BaseGuardTable(VM *);
int OpenGuardTable(VM *L){
    if(!BaseGuardTable(L))return 0;
    lua_pushstring(L,"HostGuardFindProfile");
    lua_pushcclosure(L,findProfile,0);
    lua_rawset(L,-3);
    lua_pushstring(L,"HostGuardPasteDown");
    lua_pushcclosure(L,pasteDown,0);
    lua_rawset(L,-3);
    lua_pushstring(L,"HostGuardPasteProfile");
    lua_pushcclosure(L,pasteProfile,0);
    lua_rawset(L,-3);
    lua_pushstring(L,"HostGuardOpenProfile");
    lua_pushcclosure(L,openProfile,0);
    lua_rawset(L,-3);
    lua_pushstring(L,"HostGuardCachedAliases");
    lua_pushcclosure(L,cachedAliases,0);
    lua_rawset(L,-3);
    lua_pushstring(L,"HostGuardAliases");
    lua_pushcclosure(L,aliases,0);
    lua_rawset(L,-3);
    return 1;
}