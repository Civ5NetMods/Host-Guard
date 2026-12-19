// Included in Aliases.c. Only accept Steam profile identifiers, never arbitrary URLs.
enum { MAX_INPUT=256, MAX_SLUG=32 };
typedef struct { char key[MAX_SLUG+1]; U length; int vanity; } ProfileTarget;
static ProfileTarget target;
static Reply profile;
static char profileBody[131072+1];

static int spaceChar(char c){return c==' ' || c=='\n' || c=='\r' || c=='\t';}
static int prefix(const char *s,U n,const char *pattern){
    U i=0;
    for(;pattern[i];i++){
        if(i>=n)return 0;
        char c=s[i];
        if(c>='A' && c<='Z')c+='a'-'A';
        if(c!=pattern[i])return 0;
    }
    return (int)i;
}
static int parseTarget(const char *s,U n,ProfileTarget *out){
    if(!s || !n || n>MAX_INPUT)return 0;
    while(n && spaceChar(*s)){s++;n--;}
    while(n && spaceChar(s[n-1]))n--;
    int vanity=0;
    if(!valid(s,n)){
        U i=prefix(s,n,"https://");
        if(!i)i=prefix(s,n,"http://");
        i+=prefix(s+i,n-i,"www.");
        int domain=prefix(s+i,n-i,"steamcommunity.com/");
        if(!domain)return 0;
        i+=domain;
        int kind=prefix(s+i,n-i,"profiles/");
        if(!kind){kind=prefix(s+i,n-i,"id/");vanity=1;}
        if(!kind)return 0;
        i+=kind;
        s+=i;n-=i;
        for(U j=0;j<n;j++)if(s[j]=='?' || s[j]=='#'){n=j;break;}
        if(n && s[n-1]=='/')n--;
        if(!vanity && !valid(s,n))return 0;
        if(!n || n>MAX_SLUG)return 0;
        for(U j=0;j<n;j++){
            char c=s[j];
            if(!(c>='0'&&c<='9') && !(c>='A'&&c<='Z') && !(c>='a'&&c<='z') && c!='_' && c!='-')return 0;
        }
    }
    out->length=n;out->vanity=vanity;
    for(U i=0;i<n;i++)out->key[i]=s[i];
    out->key[n]=0;
    return 1;
}

// Check only Ctrl+V on the game's UI thread. A focused EditBox can consume
// KeyDown before it reaches the lobby. VK_V is the same on RU and EN layouts.
API H __stdcall GetActiveWindow(void);
API H __stdcall GetForegroundWindow(void);
API short __stdcall GetKeyState(int);
static int pasteChord(H active,H foreground,short ctrl,short v){
    return active && active==foreground && ctrl<0 && v<0;
}
static int pasteDown(VM *L){
    return number(L,pasteChord(GetActiveWindow(),GetForegroundWindow(),
                               GetKeyState(0x11),GetKeyState(0x56)));
}

// Do not expose the clipboard to Lua. Return only the validated ID or canonical profile URL.
SYS OpenClipboard(H);
SYS CloseClipboard(void);
API H __stdcall GetClipboardData(U);
API U __stdcall GlobalSize(H);
API H __stdcall GlobalLock(H);
SYS GlobalUnlock(H);
static int parseClipboard(const W *w,U size,ProfileTarget *out){
    char input[MAX_INPUT];
    for(U i=0;i<size/sizeof(W) && i<=MAX_INPUT;i++){
        if(!w[i])return parseTarget(input,i,out);
        if(w[i]>127 || i==MAX_INPUT)return 0;
        input[i]=(char)w[i];
    }
    return 0;
}
static int pasteProfile(VM *L){
    ProfileTarget selected;
    if(!OpenClipboard(0))return number(L,ERROR);
    int status=BAD_ID;
    H data=GetClipboardData(13); // CF_UNICODETEXT
    if(data){
        const W *w=GlobalLock(data);
        if(w){
            if(parseClipboard(w,GlobalSize(data),&selected))status=OK;
            GlobalUnlock(data);
        }else status=ERROR;
    }
    CloseClipboard();
    if(status!=OK)return number(L,status);
    lua_pushinteger(L,OK);
    if(selected.vanity){
        char text[]="https://steamcommunity.com/id/00000000000000000000000000000000";
        U start=sizeof(text)-1-MAX_SLUG;
        for(U i=0;i<selected.length;i++)text[start+i]=selected.key[i];
        lua_pushlstring(L,text,start+selected.length);
    }else lua_pushlstring(L,selected.key,selected.length);
    return 2;
}

static void profilePath(W *url){
    const W *base=target.vanity?L"/id/":L"/profiles/";
    while(*base)*url++=*base++;
    for(U i=0;i<target.length;i++)*url++=(W)target.key[i];
    const W *suffix=L"/?xml=1&l=english";
    while(*suffix)*url++=*suffix++;
    *url=0;
}
static int sameTarget(const ProfileTarget *other){
    if(!target.length || target.length!=other->length || target.vanity!=other->vanity)return 0;
    for(U i=0;i<target.length;i++)if(other->key[i]!=target.key[i])return 0;
    return 1;
}
