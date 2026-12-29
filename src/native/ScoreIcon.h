#pragma once
#include "ScoreArt.inc"

// Keep the signed package self-contained. Civ V loads DDS images by filename.
typedef unsigned short HGChar;
LUA_API int __stdcall SHGetFolderPathW(void *,int,void *,unsigned,HGChar *);
LUA_API unsigned __stdcall GetShortPathNameW(const HGChar *,HGChar *,unsigned);
LUA_API unsigned __stdcall GetFileAttributesW(const HGChar *);
LUA_API int __stdcall CreateDirectoryW(const HGChar *,void *);
LUA_API void *__stdcall CreateFileW(const HGChar *,unsigned,unsigned,void *,unsigned,unsigned,void *);
LUA_API int __stdcall ReadFile(void *,void *,unsigned,unsigned *,void *);
LUA_API int __stdcall WriteFile(void *,const void *,unsigned,unsigned *,void *);
LUA_API int __stdcall CloseHandle(void *);

static int scorePath(lua_State *L,const HGChar *path){
    char name[260];
    for(unsigned i=0;i<sizeof name;i++){
        if(path[i]>127)return 0;
        name[i]=(char)path[i];
        if(!name[i]){lua_pushstring(L,name);return 1;}
    }
    return 0;
}

static int scoreIcon(lua_State *L){
    HGChar path[260],shortPath[260];
    if(SHGetFolderPathW(0,0x1c,0,0,path)!=0)return 0;
    unsigned n=0;
    while(n<260 && path[n])n++;
    if(!n || n+sizeof scoreName/sizeof *scoreName>260)return 0;
    for(unsigned i=0;i<sizeof scoreName/sizeof *scoreName;i++){
        if(i && scoreName[i]=='\\'){
            path[n]=0;
            CreateDirectoryW(path,0);
            if((GetFileAttributesW(path)&0x410)!=0x10)return 0;
        }
        path[n++]=scoreName[i];
    }
    // Never overwrite an existing cache entry. Verify bytes before returning a path.
    unsigned count=0;
    void *f=CreateFileW(path,0x40000000,0,0,1,0x80,0);
    if(f!=(void *)-1){
        int ok=WriteFile(f,scoreDDS,sizeof scoreDDS,&count,0);
        CloseHandle(f);
        if(!ok || count!=sizeof scoreDDS)return 0;
    }
    if(GetFileAttributesW(path)&0x410)return 0;
    f=CreateFileW(path,0x80000000,1,0,3,0x00200000,0);
    if(f==(void *)-1)return 0;
    static unsigned char data[sizeof scoreDDS+1];
    int ok=ReadFile(f,data,sizeof data,&count,0);
    CloseHandle(f);
    if(!ok || count!=sizeof scoreDDS)return 0;
    for(unsigned i=0;i<count;i++)if(data[i]!=scoreDDS[i])return 0;
    if(scorePath(L,path))return 1;
    n=GetShortPathNameW(path,shortPath,260);
    return n && n<260 ? scorePath(L,shortPath) : 0;
}
