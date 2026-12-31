#pragma once
// The UI can disappear while the network session is still hosting. Retain
// identity values only. Admission always revalidates the live objects first.
typedef struct {void **owner; void *room; void **game; void *peer;} Request;
static struct { U generation,manager,room,session,key,channel,since; } held;
#define HG_SAVE(field,value) __atomic_store_n(&held.field,(U)(value),__ATOMIC_RELEASE)
static void holdRoom(const Request *r,U generation){
    HG_SAVE(manager,r->owner);
    HG_SAVE(room,r->room);
    HG_SAVE(session,r->game);
    HG_SAVE(key,r->game[1]);
    HG_SAVE(channel,r->game[2]);
    HG_SAVE(since,GetTickCount());
    HG_SAVE(generation,generation);
}
#undef HG_SAVE
static int sameRoom(const Request *r,U generation){
    if(LOAD(held.generation)!=generation)return 1; // normal UI-owned list
    return LOAD(held.manager)==(U)r->owner && LOAD(held.room)==(U)r->room &&
        LOAD(held.session)==(U)r->game && LOAD(held.key)==(U)r->game[1] &&
        LOAD(held.channel)==(U)r->game[2] && GetTickCount()-LOAD(held.since)<=600000;
}
