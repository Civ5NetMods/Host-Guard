#pragma once
// Civ V Host Guard research ABI v1. Export names are undecorated cdecl on x86.
#ifdef __cplusplus
extern "C" {
#endif
#ifdef HG_BUILD
#define HG_API __declspec(dllexport)
// Internal snapshot for the duration of a request. Not part of the public ABI.
unsigned int HG_LobbyGeneration(void);
#else
#define HG_API __declspec(dllimport)
#endif
typedef unsigned int HG_U32;

HG_API int __cdecl HG_Version(void);
// A single lobby/UI thread owns all updates. Begin disables decisions until
// all configured slots (including empty ones) have been supplied from index 0 in order.
HG_API void __cdecl HG_BeginLobby(void);
HG_API void __cdecl HG_EndLobby(void);
HG_API int __cdecl HG_Ready(void);
// As in Steam.HostGuardSlot(account, index). Account 0 clears a slot.
// Returns the supplied index on success and -1 on invalid input.
HG_API int __cdecl HG_SetSlot(HG_U32 account, HG_U32 index);
// May be called concurrently. 1 = ask the game to refuse. 0 = game decides.
// The caller supplies the current role and a verified SteamID split into words.
HG_API int __cdecl HG_ShouldDeny(int host, HG_U32 low, HG_U32 high);
#ifdef __cplusplus
}
#endif
