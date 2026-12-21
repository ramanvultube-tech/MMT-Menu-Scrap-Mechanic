// Tile Maker Level brush: reuse native Flatten's falloff, undo and terrain updates.
typedef unsigned long long U;
typedef unsigned char B;
#define EXPORT __declspec(dllexport)
#define Q(p,o) (*(U*)((B*)(p)+(o)))
typedef struct { void**vt; U action; } Callback;
static U image;
static float level;
static void* methods[6];
static void copy(void*d,const void*s,U n){for(U i=0;i<n;i++)((B*)d)[i]=((const B*)s)[i];}
static void*clone(Callback*c,void*out){copy(out,c,sizeof(*c));return out;}
static void*kind(Callback*c){return(void*)(image+0x10e7870);}
static void destroy(Callback*c,B release){if(release)((void(*)(void*))(image+0xbee866))(c);}
static void*target(Callback*c,const void*t){return 0;}
static void invoke(Callback*c){
 if(c->action==1){
  void*ctx=(void*)Q((void*)image,0x11a78f8);if(!ctx)return;
  void*brush=(void*)Q(ctx,0x98);if(!brush)return;
  *((B*)brush+4)=3;*((B*)ctx+0x15c)=1;
 }else if(!(level>=-16384.f&&level<=16384.f))level=0;
}
EXPORT void LevelRows(void*builder,U base,void*gui){
 image=base;
 methods[0]=clone;methods[1]=clone;methods[2]=invoke;methods[3]=kind;methods[4]=destroy;methods[5]=target;
 void*ctx=(void*)Q((void*)base,0x11a78f8);void*brush=ctx?(void*)Q(ctx,0x98):0;
 Callback cb={methods,1};B fn[64]={0};copy(fn,&cb,sizeof(cb));Q(fn,56)=(U)fn;
 ((void*(*)(void*,const char*,void*,void*,U,int,int))(base+0x92ec60))
  (builder,"Level",0,fn,Q((void*)base,0xdd00e8),brush&&*((B*)brush+4)==3,0);
 cb.action=2;copy(fn,&cb,sizeof(cb));Q(fn,56)=(U)fn;
 ((void*(*)(void*,const char*,float*,float,float,U,U,U,B,void*))(base+0x8fa930))
  (builder,"Level height",&level,-16384.f,16384.f,0,0,Q((void*)base,0xdd00d8),0,fn);
 // The stock window has room for only the three original rows and Water.
 // Grow once, retaining its current width and any larger user layout.
 void*window=gui?(void*)Q(gui,0x98):0;
 if(window&&*(int*)((B*)window+0x2c)<212){
  int size[2]={*(int*)((B*)window+0x28),212};void*coord=(B*)window+8;
  ((void(*)(void*,void*))Q((void*)Q(coord,0),0x10))(coord,size);
 }
 ((void(*)(void*))(base+0x92ffb0))(builder);
}
EXPORT float LevelTarget(void*surface,int x,int y,float radius,U base){
 void*ctx=(void*)Q((void*)base,0x11a78f8);void*brush=ctx?(void*)Q(ctx,0x98):0;
 if(brush&&*((B*)brush+4)==3&&level>=-16384.f&&level<=16384.f)return level;
 return ((float(*)(void*,int,int,float))(base+0xa27e60))(surface,x,y,radius);
}
EXPORT float* LevelValue(void){return &level;}
int DllMainCRTStartup(void*a,unsigned long b,void*c){return 1;}
void*memset(void*p,int v,U n){volatile B*d=p;for(U i=0;i<n;i++)d[i]=(B)v;return p;}
void*memcpy(void*d,const void*s,U n){copy(d,s,n);return d;}
int _fltused;
