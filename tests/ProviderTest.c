// Isolated adapter check. The real game provider is never invoked.
#define HG_BUILD
#include "HostGuard.h"
#include "Admission.h"
int testAdmissionProvider(const C5MLJoin *q){
    if(!HG_Ready())return HG_CONTINUE;
    HG_U32 before=HG_LobbyGeneration();
    HG_Attempt a={sizeof a,q->context,q->isHost,q->getVerifiedSteamID};
    return HG_OnJoinAttempt(&a)==HG_REFUSE && q->isHost(q->context)==1 &&
           HG_LobbyGeneration()==before ? HG_REFUSE : HG_CONTINUE;
}
