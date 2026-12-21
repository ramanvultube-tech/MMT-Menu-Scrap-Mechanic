/* Optional native file-digest cache. Never caches failure; verifies metadata
 * before/after hashing, and preserves the engine's exact digest algorithm. */
#include <stddef.h>
#include <stdint.h>
static long _InterlockedCompareExchange(volatile long*p,long value,long compare){long expected=compare;__atomic_compare_exchange_n(p,&expected,value,0,__ATOMIC_SEQ_CST,__ATOMIC_SEQ_CST);return expected;}
static long _InterlockedExchange(volatile long*p,long value){return __atomic_exchange_n(p,value,__ATOMIC_SEQ_CST);}


typedef uint64_t U; typedef uint32_t I; typedef unsigned char B;
typedef unsigned short W;
#define EXPORT __declspec(dllexport)
#define N 65536u
#define POOL (16u*1024u*1024u)
#define MAX_PATH_CHARS 1023u
#define Q(p,o) (*(U*)((B*)(p)+(o)))
void*memcpy(void*d,const void*s,size_t n){volatile B*p=d;const volatile B*q=s;for(size_t i=0;i<n;i++)p[i]=q[i];return d;}
typedef struct {char data[16]; U size,cap;} Str;
typedef struct {W data[8]; U size,cap;} Text;
typedef struct {U size,write,change,created;} Meta;
typedef struct {U key; Meta meta; I digest,offset,chars,valid;} Entry;
typedef struct {I magic,version,pathBytes,digest; Meta meta; U checksum;} Record;
typedef struct {U created,access,write,change; I attributes,pad;} BasicInfo;
typedef struct {U allocation,size; I links; B deleted,directory,pad[2];} StandardInfo;
typedef int (*HashFn)(void*,I*);
typedef int (*MetaFn)(const W*,Meta*);
typedef struct {Entry *table; W *pool; I used; void *lock;} Cache;

static void copy(void*d,const void*s,U n){for(U i=0;i<n;i++)((B*)d)[i]=((const B*)s)[i];}
static int equal(const void*a,const void*b,U n){for(U i=0;i<n;i++)if(((const B*)a)[i]!=((const B*)b)[i])return 0;return 1;}
static U hashBytes(U h,const void*p,U n){for(U i=0;i<n;i++){h^=((const B*)p)[i];h*=1099511628211ULL;}return h;}
static U pathKey(const W*p,I n){return hashBytes(14695981039346656037ULL,p,n*2);}
static Entry*find(Cache*c,const W*p,I n,U key,int create){
 if(!c->table||!c->pool||!n||n>MAX_PATH_CHARS)return 0;
 I at=(I)key&(N-1);
 for(I i=0;i<N;i++,at=(at+1)&(N-1)){
  Entry*e=c->table+at;
  if(!e->valid){
   if(!create||c->used+(n+1)*2>POOL)return 0;
   e->key=key;e->offset=c->used;e->chars=n;
   copy((B*)c->pool+c->used,p,n*2);c->used+=(n+1)*2;
   e->valid=1;return e;
  }
  if(e->key==key&&e->chars==n&&equal((B*)c->pool+e->offset,p,n*2))return e;
 }
 return 0;
}
static U checksum(const Record*r,const W*path){return hashBytes(hashBytes(14695981039346656037ULL,r,offsetof(Record,checksum)),path,r->pathBytes);}
/* Bounds checked journal reader; a partial or corrupt tail never becomes a hit. */
static U load(Cache*c,const B*bytes,U size){
 U pos=0;
 while(size-pos>=sizeof(Record)){
  Record r;copy(&r,bytes+pos,sizeof(r));
  if(r.magic!=0x31484653||r.version!=1||!r.pathBytes||(r.pathBytes&1)||r.pathBytes>MAX_PATH_CHARS*2||r.pathBytes>size-pos-sizeof(r))break;
  const W*p=(const W*)(bytes+pos+sizeof(r));
  if(checksum(&r,p)!=r.checksum)break;
  Entry*e=find(c,p,r.pathBytes/2,pathKey(p,r.pathBytes/2),1);
  if(e){e->meta=r.meta;e->digest=r.digest;}
  pos+=sizeof(r)+r.pathBytes;
 }
 return pos;
}

static void*(*CreateFile)(const W*,I,I,void*,I,I,void*);
static int(*CloseHandle)(void*);
static int(*GetInfo)(void*,int,void*,I);
static int(*ReadFile)(void*,void*,I,I*,void*);
static int(*WriteFile)(void*,const void*,I,I*,void*);
static int(*GetSize)(void*,U*);
static int(*SetPointer)(void*,U,U*,I);
static int(*SetEnd)(void*);
static I(*GetEnv)(const W*,W*,I);
static int(*CreateDirectory)(const W*,void*);
static void*(*Alloc)(void*,U,I,I);
static int(*Free)(void*,U,I);
static void(*Acquire)(void*);
static void(*Release)(void*);
static Cache cache;
static volatile long state;
static void*journal;
static U bytesOnDisk,hits,misses,changed,failures;

static int metadata(const W*path,Meta*out){
 void*h=CreateFile(path,0x80,7,0,3,0x80,0);
 if(h==(void*)(U)-1)return 0;
 BasicInfo b;StandardInfo s;
 int ok=GetInfo(h,0,&b,sizeof(b))&&GetInfo(h,1,&s,sizeof(s));
 CloseHandle(h);
 if(!ok||s.directory||s.deleted||!b.write||!b.change)return 0;
 *out=(Meta){s.size,b.write,b.change,b.created};return 1;
}
static int validHandle(void*h){return h&&h!=(void*)(U)-1;}
static void append(const W*p,I chars,const Meta*m,I digest){
 if(!validHandle(journal)||bytesOnDisk>64u*1024u*1024u)return;
 B buffer[sizeof(Record)+MAX_PATH_CHARS*2];
 Record r={0x31484653,1,chars*2,digest,*m,0};r.checksum=checksum(&r,p);
 copy(buffer,&r,sizeof(r));copy(buffer+sizeof(r),p,r.pathBytes);
 I wanted=(I)sizeof(r)+r.pathBytes,written=0;
 if(!WriteFile(journal,buffer,wanted,&written,0)||written!=wanted){CloseHandle(journal);journal=0;return;}
 bytesOnDisk+=written;
}
static int initialize(U base){
 void*(*GetModule)(const W*)=(void*)Q((void*)base,0xcf04a0);
 void*(*GetProc)(void*,const char*)=(void*)Q((void*)base,0xcf06c8);
 void*k=GetModule((const W*)L"kernel32.dll");if(!k)return 0;
#define RESOLVE(dst,name) dst=(void*)GetProc(k,name);if(!dst)return 0
 RESOLVE(CreateFile,"CreateFileW");RESOLVE(CloseHandle,"CloseHandle");
 RESOLVE(GetInfo,"GetFileInformationByHandleEx");RESOLVE(ReadFile,"ReadFile");
 RESOLVE(WriteFile,"WriteFile");RESOLVE(GetSize,"GetFileSizeEx");
 RESOLVE(SetPointer,"SetFilePointerEx");RESOLVE(SetEnd,"SetEndOfFile");
 RESOLVE(GetEnv,"GetEnvironmentVariableW");RESOLVE(CreateDirectory,"CreateDirectoryW");
 RESOLVE(Alloc,"VirtualAlloc");RESOLVE(Free,"VirtualFree");
 RESOLVE(Acquire,"AcquireSRWLockExclusive");RESOLVE(Release,"ReleaseSRWLockExclusive");
#undef RESOLVE
 cache.table=Alloc(0,sizeof(Entry)*N+POOL,0x3000,4);
 if(!cache.table)return 0;
 cache.pool=(W*)(cache.table+N);
 W path[1024];I n=GetEnv((const W*)L"LOCALAPPDATA",path,850);
 if(!n||n>=850)return 1;
 const W*folder=(const W*)L"\\SMTileMakerMod";
 for(I i=0;folder[i];i++)path[n++]=folder[i];path[n]=0;
 CreateDirectory(path,0);
 const W*file=(const W*)L"\\fast-load-v1.bin";
 for(I i=0;file[i];i++)path[n++]=file[i];path[n]=0;
 journal=CreateFile(path,0xc0000000,1,0,4,0x80,0);
 if(!validHandle(journal)){journal=0;return 1;}
 U size=0,valid=0;
 if(!GetSize(journal,&size)||size>64u*1024u*1024u){CloseHandle(journal);journal=0;return 1;}
 if(size){
  B*buf=Alloc(0,size,0x3000,4);I got=0;
  if(!buf){CloseHandle(journal);journal=0;return 1;}
  int ok=ReadFile(journal,buf,(I)size,&got,0)&&got==size;
  if(ok)valid=load(&cache,buf,size);
  Free(buf,0,0x8000);
  if(!ok){CloseHandle(journal);journal=0;return 1;}
 }
 if(!SetPointer(journal,valid,0,0)||(valid<size&&!SetEnd(journal))){CloseHandle(journal);journal=0;return 1;}
 bytesOnDisk=valid;return 1;
}

EXPORT int FastHash(void*path,I*out,U base,HashFn original){
 if(_InterlockedCompareExchange(&state,0,0)!=2){
  if(_InterlockedCompareExchange(&state,1,0)==0){_InterlockedExchange(&state,initialize(base)?2:3);}
  if(_InterlockedCompareExchange(&state,0,0)!=2)return original(path,out);
 }
 Text resolved={0};
 void*directories=(void*)Q((void*)base,0x113d3d8);
 if(!directories)return original(path,out);
 ((void*(*)(void*,Text*,void*))(base+0x56fde0))(directories,&resolved,path);
 const W*p=resolved.cap>7?(void*)Q(&resolved,0):resolved.data;
 I n=resolved.size<=MAX_PATH_CHARS?(I)resolved.size:0;
 Meta before,after;int eligible=n&&metadata(p,&before),found=0;
 U key=n?pathKey(p,n):0;
 if(eligible){
  Acquire(&cache.lock);
  Entry*e=find(&cache,p,n,key,0);
  if(e&&equal(&e->meta,&before,sizeof(before))){*out=e->digest;hits++;found=1;}
  Release(&cache.lock);
 }
 if(found){((void(*)(Text*))(base+0x1b6590))(&resolved);return 1;}
 int ok=original(path,out);
 if(eligible&&ok&&metadata(p,&after)&&equal(&before,&after,sizeof(before))){
  Acquire(&cache.lock);
  Entry*e=find(&cache,p,n,key,1);
  if(e){e->meta=after;e->digest=*out;append(p,n,&after,*out);}
  misses++;Release(&cache.lock);
 }else if(eligible){Acquire(&cache.lock);if(ok)changed++;else failures++;Release(&cache.lock);}
 ((void(*)(Text*))(base+0x1b6590))(&resolved);return ok;
}

/* Test seams exercise the same cache/journal code without editor or game writes. */
EXPORT U CacheMemorySize(void){return sizeof(Entry)*N+POOL;}
EXPORT void CacheTestInit(Cache*c,void*memory){c->table=memory;c->pool=(W*)(c->table+N);c->used=0;c->lock=0;}
EXPORT int CacheTestLookup(Cache*c,const W*p,I chars,const Meta*m,I*out){Entry*e=find(c,p,chars,pathKey(p,chars),0);if(!e||!equal(&e->meta,m,sizeof(*m)))return 0;*out=e->digest;return 1;}
EXPORT I CacheTestStore(Cache*c,const W*p,I chars,const Meta*m,I value,B*out,I cap){
 Entry*e=find(c,p,chars,pathKey(p,chars),1);if(!e)return 0;e->meta=*m;e->digest=value;
 Record r={0x31484653,1,chars*2,value,*m,0};r.checksum=checksum(&r,p);
 I size=(I)sizeof(r)+chars*2;if(cap<size)return 0;copy(out,&r,sizeof(r));copy(out+sizeof(r),p,chars*2);return size;
}
EXPORT U CacheTestLoad(Cache*c,const B*bytes,U size){return load(c,bytes,size);}
EXPORT void CacheCounters(U*out){out[0]=hits;out[1]=misses;out[2]=changed;out[3]=failures;}
int DllMainCRTStartup(void*a,I reason,void*c){return 1;}

void*memset(void*p,int v,U n){volatile B*a=p;for(U i=0;i<n;i++)a[i]=(B)v;return p;}

int _fltused=0;
