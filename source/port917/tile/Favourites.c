typedef unsigned long long U;
typedef unsigned char B;
__declspec(dllexport) void FavouritesChanged(void*library,B rebuild,U base){
 ((void(*)(void*,B))(base+0x9e92c0))(library,rebuild);
 void*ctx=*(void**)(base+0x11a78f8);
 void*settings=ctx?*(void**)((B*)ctx+0x98):0;
 void*doc=settings?*(void**)((B*)settings+0x118):0;
 if(doc){
  // Missing/invalid preferences create an unbound document; the native writer
  // deliberately skips it until its filename (+20, std::string) is assigned.
  if(!*(U*)((B*)doc+0x30)&&*(U*)(base+0x10d4158))
   ((void*(*)(void*,void*))(base+0x1b8360))((B*)doc+0x20,(void*)(base+0x10d4148));
  ((void(*)(void*))(base+0x9aa770))(settings);
 }
}
int DllMainCRTStartup(void*a,unsigned long b,void*c){return 1;}

void*memcpy(void*d,const void*s,U n){volatile B*a=d;const volatile B*b=s;for(U i=0;i<n;i++)a[i]=b[i];return d;}

void*memset(void*p,int v,U n){volatile B*a=p;for(U i=0;i<n;i++)a[i]=(B)v;return p;}

int _fltused=0;
