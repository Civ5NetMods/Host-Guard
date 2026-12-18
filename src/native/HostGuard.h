#pragma once
#include "Filter.h"

#ifdef __cplusplus
extern "C" {
#endif

// The caller owns all arguments. No pointers to a request survive this call.
// Sources must use the current request, never a nickname or occupied slot.
typedef struct HG_Attempt {
    HG_U32 size;
    void *context;
    int (__cdecl *isHost)(void *context);
    int (__cdecl *getVerifiedSteamID)(void *context, HG_U32 *low, HG_U32 *high);
} HG_Attempt;
enum { HG_CONTINUE = 0, HG_REFUSE = 1 };

// Call once per incoming game admission, including retries on an open P2P session.
// CONTINUE delegates to the original checks. REFUSE asks for the game's own
// refusal response. The DLL never sends its own packets or kicks a requester.
HG_API int __cdecl HG_OnJoinAttempt(const HG_Attempt *request);

// The lobby owner explicitly supplies its initialized Lua 5.1 state.
// Return 1 on success. Never replace a foreign provider's functions.
typedef struct lua_State lua_State;
HG_API int __cdecl HG_BindLobby(lua_State *L);

// The module is initialized, but there is no engine integration claim.
enum { HG_FILTER_INITIALIZED=5 };
HG_API HG_U32 __cdecl HG_StartupState(void);
HG_API int __cdecl luaopen_Civ5HostGuard(lua_State *L);
#ifdef HG_BUILD
// Only on first process attach. No Lua, OS loader, file or engine calls.
void HG_InitFilter(void);
#endif

#ifdef __cplusplus
}
#endif
