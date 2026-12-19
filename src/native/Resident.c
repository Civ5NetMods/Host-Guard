// Compatibility boundary of the existing provider. All subscribers live
// on the loader's common join topic. This adapter has no filter state.
#define HG_BUILD
#include "HostGuard.h"
#include "AdmissionSlot.h"
extern C5MLAdmissionBus admissionBus;
__declspec(dllimport) void lua_createtable(lua_State *,int,int);
void HG_InitFilter(void){}
int OpenGuardTable(lua_State *L){
    if(!L)return 0;
    lua_createtable(L,0,1);
    return 1;
}
void HG_EndLobby(void){
    c5mlEndAdmissionRoom(&admissionBus);
}
HG_U32 HG_LobbyGeneration(void){
    return __atomic_load_n(&admissionBus.epoch,__ATOMIC_ACQUIRE);
}
HG_API int HG_Ready(void){
    return c5mlCaptureAdmission(&admissionBus,0);
}
HG_API int HG_OnJoinAttempt(const HG_Attempt *req){
    if(!req || req->size!=sizeof *req)return HG_CONTINUE;
    C5MLAdmissionFrame frame;
    if(!c5mlCaptureAdmission(&admissionBus,&frame))return HG_CONTINUE;
    C5MLJoin q={sizeof q,req->context,req->isHost,req->getVerifiedSteamID};
    return c5mlAdmissionDecision(&admissionBus,&frame,&q)==C5ML_REFUSE?HG_REFUSE:HG_CONTINUE;
}
