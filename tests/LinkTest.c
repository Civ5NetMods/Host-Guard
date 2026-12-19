// No Steam or game process needed. Exercise the x86 Steamworks call boundary.
#define HG_TEST_LINK
#include "../src/Aliases.c"
int BaseGuardTable(VM *L){(void)L;return 0;}
API void __stdcall ExitProcess(U);
static int mode,calls,sessions;
static SteamID last;
static int same(const char *a,const char *b){
    while(*a && *a==*b){a++;b++;}
    return *a==*b;
}
static Friends friends;
static Utils utils;
static Client client;
static void __thiscall activate(Friends *self,const char *dialog,SteamID id){
    if(self!=&friends || !same(dialog,"steamid"))ExitProcess(10);
    calls++;
    last=id;
}
static _Bool __thiscall enabled(Utils *self){
    if(self!=&utils)ExitProcess(11);
    return mode!=2;
}
static Friends *__thiscall getFriends(Client *self,int user,int pipe,const char *version){
    if(self!=&client || user!=9 || pipe!=7 || !same(version,"SteamFriends011") || mode==2)ExitProcess(12);
    return mode==3?0:&friends;
}
static Utils *__thiscall getUtils(Client *self,int pipe,const char *version){
    if(self!=&client || pipe!=7 || !same(version,"SteamUtils005"))ExitProcess(13);
    return mode==1?0:&utils;
}
static Client *sessionHandles(int *user,int *pipe){
    sessions++;
    *user=9;*pipe=7;
    return mode?&client:0;
}
void mainCRTStartup(void){
    static const FriendsMethods fm={{0},activate};
    static const UtilsMethods um={{0},enabled};
    static const ClientMethods cm={{0},getFriends,getUtils};
    friends.methods=&fm;utils.methods=&um;client.methods=&cm;
    if(openProfileId("../",3)!=-1 || openProfileId("7656119815754679/",17)!=-1 ||
       openProfileId("00000000000000000",17)!=-1 || sessions)ExitProcess(1);
    for(mode=0;mode<4;mode++){
        if(openProfileId("76561198157546799",17)!=(mode==2?-2:0) || calls)ExitProcess(2);
    }
    if(openProfileId("76561198157546799",17)!=1 || calls!=1 || last!=76561198157546799ULL)ExitProcess(3);
    if(openProfileId("76561198157546798",17)!=1 || calls!=2 || last!=76561198157546798ULL)ExitProcess(4);
    if(!pasteChord(&client,&client,-32768,-32767) || pasteChord(&client,&client,1,-1) ||
       pasteChord(&client,&client,-1,1) || pasteChord(&client,&utils,-1,-1) ||
       pasteChord(0,0,-1,-1))ExitProcess(9);
    ProfileTarget selected;
#define ACCEPT(s) parseClipboard(L##s,sizeof(L##s),&selected)
    if(!ACCEPT(" 76561197968575517\r\n") || selected.vanity || !same(selected.key,"76561197968575517"))ExitProcess(5);
    if(!ACCEPT("https://steamcommunity.com/profiles/76561197968575517/?l=russian") ||
       selected.vanity || !same(selected.key,"76561197968575517"))ExitProcess(6);
    if(!ACCEPT("steamcommunity.com/id/ChetFaliszek") || !selected.vanity || !same(selected.key,"ChetFaliszek"))ExitProcess(7);
    if(ACCEPT("https://steamcommunity.com.evil/id/test") || ACCEPT("https://steamcommunity.com/id/../foo") ||
       ACCEPT("private text") || ACCEPT("76561197960265728") || ACCEPT("76561202255233024") ||
       ACCEPT("https://steamcommunity.com/id/") || ACCEPT("abc76561197968575517") ||
       parseClipboard(L"76561197968575517",34,&selected))ExitProcess(8);
    ExitProcess(0);
}
