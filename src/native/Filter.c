#define HG_BUILD
#include "Filter.h"

_Static_assert(sizeof(HG_U32) == 4, "32-bit Steam account word required");
// The build reads the limit shared with the lobby from Policy.lua.
#ifndef HG_BAN_CAPACITY
#error Pass HG_BAN_CAPACITY from Policy.lua
#endif
enum { COUNT = HG_BAN_CAPACITY, PUBLIC_DESKTOP = 0x01100001u };
static HG_U32 accounts[COUNT];
// One writer maintains the exclusive end of the last occupied slot.
// A reader may see holes, but never needs to scan trailing empty slots.
static HG_U32 scanLimit;
// Even = inactive/loading, odd = published. Recheck on match in case the
// current lobby changed while a reader was scanning the old list.
static HG_U32 generation;
static HG_U32 next = COUNT + 1;
#define READ(p) __atomic_load_n((p), __ATOMIC_ACQUIRE)
#define WRITE(p, v) __atomic_store_n((p), (v), __ATOMIC_RELEASE)

int HG_Version(void) { return 1; }
void HG_EndLobby(void) {
    WRITE(&generation, (READ(&generation) + 2u) & ~1u);
    WRITE(&scanLimit, 0);
    next = COUNT + 1;
}
void HG_BeginLobby(void) {
    HG_EndLobby();
    next = 0;
}
HG_U32 HG_LobbyGeneration(void) { return READ(&generation); }
int HG_Ready(void) { return (int)(READ(&generation) & 1u); }
int HG_SetSlot(HG_U32 account, HG_U32 index) {
    if (index >= COUNT || next > COUNT || (next < COUNT && index != next)) return -1;
    WRITE(&accounts[index], account);
    HG_U32 end = READ(&scanLimit);
    if (account && index >= end) {
        WRITE(&scanLimit, index + 1);
    } else if (!account && index + 1 == end) {
        while (end && !READ(&accounts[end - 1])) --end;
        WRITE(&scanLimit, end);
    }
    if (next < COUNT && ++next == COUNT) WRITE(&generation, READ(&generation) | 1u);
    return (int)index;
}
int HG_ShouldDeny(int host, HG_U32 low, HG_U32 high) {
    if (host != 1 || !low || high != PUBLIC_DESKTOP) return 0;
    HG_U32 version = READ(&generation);
    if (!(version & 1u)) return 0;
    const HG_U32 end = READ(&scanLimit);
    for (unsigned i = 0; i < end; ++i) {
        if (READ(&accounts[i]) == low) return READ(&generation) == version;
    }
    return 0;
}
