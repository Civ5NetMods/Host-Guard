// Read-only compatibility checks for Host Guard. Game data is never executed here.
// Logical addresses are separate from the byte buffer so the same checks can run
// on non-executable test data with simulated ASLR.
typedef struct {U offset,kind;} Operand;
typedef struct {U length,count; Byte sha[32]; Operand operands[96];} Evidence;
typedef struct {int displacement; U length,lead; Byte sha[32];} Label;
typedef struct {U constructor,factory,layout,role; Evidence proof[8];} Family;
typedef struct {U start,size;} Span;
typedef U (*OriginalSlot)(U,U);
typedef struct {Byte *image; U at,limit; Span part[4]; void *provider; OriginalSlot original;} View;
typedef struct {U slot,handler,role,account,session,owner;} Match;
#include "Evidence.h"
#define NEL(x) (sizeof(x)/sizeof((x)[0]))
static U word(const Byte *x){
    return (U)x[0] | (U)x[1]<<8 | (U)x[2]<<16 | (U)x[3]<<24;
}
static U lead(const Byte *x){return word(x)^word(x+4);}
static int inside(Span s,U a,U n){return n<=s.size && a-s.start<=s.size-n;}
static Byte *bytes(const View *v,U a){return v->image+(a-v->at);}
static U value(const View *v,U a){return word(bytes(v,a));}
// Only consult the loader for the verified class table during registration.
static U method(const View *v,U a){
    U observed=value(v,a);
    return v->original?v->original(a,observed):observed;
}
static int sameHash(const View *v,Byte *p,U n,const Byte *expected){
    Byte sum[32];void *hash=0;
    if(BCryptCreateHash(v->provider,&hash,0,0,0,0,0)<0)return 0;
    int ok=BCryptHashData(hash,p,n,0)>=0 && BCryptFinishHash(hash,sum,32,0)>=0;
    BCryptDestroyHash(hash);
    if(!ok)return 0;
    for(U i=0;i<32;i++)if(sum[i]!=expected[i])return 0;
    return 1;
}
static int verify(const View *v,U a,const Evidence *e){
    Byte norm[1792];
    if(!inside(v->part[1],a,e->length)||e->length>sizeof norm||e->count>96)return 0;
    const Byte *code=bytes(v,a);
    for(U j=0;j<e->length;j++)norm[j]=code[j];
    for(U j=0;j<e->count;j++){
        Operand op=e->operands[j];U i=op.offset;
        if(i+4>e->length||op.kind<1||op.kind>4)return 0;
        U target=word(code+i);
        if(op.kind==4){
            if(!inside(v->part[1],a+i+4+target,1))return 0;
        }else if(!inside(v->part[op.kind],target,1))return 0;
        for(U k=0;k<4;k++)norm[i+k]=0;
    }
    return sameHash(v,norm,e->length,e->sha);
}
static int noLegacy(const View *v,const Byte *pe){
    U rva=word(pe+128),n=word(pe+132);
    if(rva>=v->limit||n<20||n>65536||!inside(v->part[2],v->at+rva,n))return 0;
    for(U j=0;j+20<=n;j+=20){
        U name=word(v->image+rva+j+12);
        if(!name)return j>0;
        if(name>=v->limit)return 0;
        U a=v->at+name,k=0;
        const char old[]="civ5hostguard.dll";
        for(;k<512;k++){
            if(!inside(v->part[2],a+k,1))return 0;
            Byte c=v->image[name+k];
            if(!c)break;
            if(c!='c'&&c!='C')continue;
            U i=0;
            while(old[i]&&inside(v->part[2],a+k+i,1)){
                Byte b=v->image[name+k+i];
                if(b>='A'&&b<='Z')b+=32;
                if(b!=old[i])break;
                i++;
            }
            if(!old[i])return 0;
        }
        if(k==512)return 0;
    }
    return 0;
}
static int readable(Byte *image,U begin,U size){
#ifdef HG_READ_TEST
    (void)image;(void)begin;(void)size;
#else
    U start=(U)image+begin,end=start+size;
    while(start<end){
        Page q;
        if(VirtualQuery((void*)start,&q,sizeof q)!=sizeof q||q.allocation!=image||
           q.type!=0x1000000||q.state!=0x1000||(q.protect&0x100)||!(q.protect&0xee))return 0;
        U next=(U)q.base+q.size;
        if(next<=start)return 0;
        start=next;
    }
#endif
    return 1;
}
static int headers(View *v){
    if(v->limit<4096||!readable(v->image,0,4096))return 0;
    const Byte *im=v->image;
    U pos=word(im+60);
    if(im[0]!='M'||im[1]!='Z'||pos<64||pos>2048)return 0;
    const Byte *h=im+pos;
    if(word(h)!=0x4550||(word(h+4)&65535)!=332||(word(h+24)&65535)!=267)return 0;
    U imageSize=word(h+80),count=word(h+4)>>16,opts=word(h+20)&65535;
    if(imageSize<4096||imageSize>0x10000000||v->at+imageSize<v->at||count<3||
       count>32||opts<136||opts>512||pos+24+opts+count*40>4096)return 0;
    const char *names[]={"",".text",".rdata",".data"};
    for(U i=1;i<=3;i++){
        const Byte *s=h+24+opts+(i-1)*40;
        for(U j=0;j<8;j++){
            if(s[j]!=(Byte)names[i][j])return 0;
            if(!s[j])break;
        }
        U size=word(s+8),rva=word(s+12),flags=word(s+36);
        if(size<4096||rva<4096||rva>=imageSize||size>imageSize-rva||
           (flags&0xe0000000u)!=(i==1?0x60000000u:i==2?0x40000000u:0xc0000000u))return 0;
        if(i>1&&v->part[i-1].start+v->part[i-1].size>v->at+rva)return 0;
        if(i<3&&(rva+size>v->limit||!readable(v->image,rva,size)))return 0;
        v->part[i]=(Span){v->at+rva,size};
    }
    return noLegacy(v,h);
}
// Resolve the same global independently at four Civ V diagnostics.
static U managerFor(const View *v){
    U strings[NEL(labels)]={0}, seen=0, global=0;
    Span ro=v->part[2],code=v->part[1];
    const Byte *data=bytes(v,ro.start);
    for(U offset=0;offset+8<=ro.size;offset++){
        U key=lead(data+offset);
        for(U j=0;j<NEL(labels);j++){
            const Label *l=&labels[j];
            if(key==l->lead&&offset+l->length<=ro.size&&
               sameHash(v,bytes(v,ro.start+offset),l->length,l->sha)){
                if(strings[j])return 0;
                strings[j]=ro.start+offset;
            }
        }
    }
    for(U j=0;j<NEL(labels);j++)if(!strings[j])return 0;
    const Byte *c=bytes(v,code.start);
    for(U i=0;i+5<=code.size;i++){
        if(c[i]!=0x68)continue;
        U ref=word(c+i+1);
        for(U j=0;j<NEL(labels);j++)if(strings[j]==ref){
            U a=code.start+i+1+labels[j].displacement;
            if((seen&(1u<<j))||!inside(code,a-2,6)||(value(v,a-2)&65535)!=0x0d8b)return 0;
            U d=value(v,a);
            if((d&3)||!inside(v->part[3],d,4)||(global&&global!=d))return 0;
            global=d;seen|=1u<<j;
        }
    }
    return seen==((1u<<NEL(labels))-1)?global:0;
}
static U internet(const View *v,const Family *f){
    Span text=v->part[1],ro=v->part[2];
    const Byte *c=bytes(v,text.start);
    U slot=0,layout=0;
    for(U i=0;i+8<=text.size;i++){
        U key=lead(c+i),a=text.start+i;
        if(key==f->layout&&verify(v,a,&f->proof[7])){
            if(layout)return 0;
            layout=a;
        }
        if(key!=f->factory||!verify(v,a,&f->proof[6]))continue;
        U ctor=a+15+value(v,a+11);
        if(!inside(text,ctor,37)||lead(bytes(v,ctor))!=f->constructor||!verify(v,ctor,&f->proof[5]))continue;
        U table=value(v,ctor+27);
        if((table&3)||!inside(ro,table,32))return 0;
        for(U j=0;j<8;j++)if(!inside(text,method(v,table+4*j),1))return 0;
        if(slot)return 0;
        slot=table+20;
    }
    if(!slot||!layout||!verify(v,method(v,slot),&f->proof[0]))return 0;
    // The verified internet class shares the admission method with its base.
    U shared=0,handler=method(v,slot);
    for(U a=ro.start+20;a+8<=ro.start+ro.size;a+=4){
        if(a==slot||value(v,a)!=handler)continue;
        U i=0;
        for(;i<6;i++)if(value(v,a-16+4*i)!=method(v,slot-16+4*i))break;
        if(i==6)shared++;
    }
    return shared==1?slot:0;
}
static int resolve(const View *v,Match *m){
    Span ro=v->part[2],text=v->part[1];
    U global=managerFor(v),chosen=0;
    if(!global||!readable(v->image,global-v->at,4))return 0;
    for(U i=0;i<NEL(families);i++){
        const Family *f=&families[i];
        U slot=internet(v,f);
        if(!slot)continue;
        for(U s=ro.start;s+72*4<=ro.start+ro.size;s+=4){
            U role=value(v,s+49*4);
            if(!inside(text,role,46)||lead(bytes(v,role))!=f->role||!verify(v,role,&f->proof[1]))continue;
            U id=value(v,s+71*4);
            if(!verify(v,id,&f->proof[2])||
               !verify(v,role+41+value(v,role+37),&f->proof[3])||
               !verify(v,id+21+value(v,id+17),&f->proof[4]))continue;
            if(chosen)return 0;
            chosen=i+1;
            *m=(Match){slot,method(v,slot),role,id,s,global};
        }
    }
    return (int)chosen;
}
static int recognizeShared(Byte *image,U at,U limit,Match *m,OriginalSlot lookup){
    static const W sha[]={'S','H','A','2','5','6',0};
    View v;v.image=image;v.at=at;v.limit=limit;v.original=lookup;
    if(!headers(&v)||BCryptOpenAlgorithmProvider(&v.provider,sha,0,0)<0)return 0;
    int ok=resolve(&v,m);
#ifdef HG_PROFILE_RESULT
    HG_PROFILE_RESULT(ok);
#endif
    BCryptCloseAlgorithmProvider(v.provider,0);
    return ok;
}
#ifdef HG_READ_TEST
static int recognize(Byte *image,U at,U limit,Match *m){
    return recognizeShared(image,at,limit,m,0);
}
#else
static int sharedProfile(Byte *image,OriginalSlot lookup){
    Match m;
    if(!image||!recognizeShared(image,(U)image,0x10000000,&m,lookup))return 0;
    entry=(Admission*)m.slot;original=(Admission)m.handler;
    manager=(void***)m.owner;sessionClass=(void**)m.session;
    host=(Role)m.role;identity=(Identity)m.account;
    return sessionClass[49]==(void*)host&&sessionClass[71]==(void*)identity;
}
static inline int profile(Byte *image){return sharedProfile(image,0);}
#endif
