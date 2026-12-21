typedef unsigned long long U;typedef unsigned int I;typedef unsigned char B;
#define EXPORT __declspec(dllexport)
#define Q(p,o) (*(U*)((B*)(p)+(o)))
// The native predicate intentionally bypasses Dungeon. Preserve its rules for
// other modes and reuse its pivot/category rules with real rectangular sizes.
EXPORT B PivotWarning(void *span,void *reference,U base,void *original){
 void *context=*(void**)(base+0x11a78f8);
 void *tile=context?(void*)Q(context,0x28):0;
 if(!tile || *(I*)((B*)tile+0x68)!=1)
  return ((B(*)(void*,void*))original)(span,reference);
 I width=*(I*)((B*)tile+0x60),height=*(I*)((B*)tile+0x64);
 if(width<1||height<1||width>128||height>128)return 0;
 void *type=(void*)Q(reference,8);if(!type)return 0;
 I id=*(I*)reference;void *table=(void*)Q(type,0);
 B category=((B(*)(void*))Q(table,0x10))(type);
 if(category==3||category==4||category==6||category==9)return 0;
 B transform[108];
 U getter=Q(table,(category==1||category==2)?0x40:0x50);
 ((void*(*)(void*,void*,I))getter)(type,transform,id);
 float x=*(float*)transform,y=*(float*)(transform+4);
 // No-ground tiles have no terrain height range; deep Z stays unrestricted.
 return !(x>=0 && x<(float)width*64 && y>=0 && y<(float)height*64);
}
B DllMainCRTStartup(void*a,I reason,void*c){return 1;}
int _fltused=0;

void*memcpy(void*d,const void*s,U n){volatile B*a=d;const volatile B*b=s;for(U i=0;i<n;i++)a[i]=b[i];return d;}

void*memset(void*p,int v,U n){volatile B*a=p;for(U i=0;i<n;i++)a[i]=(B)v;return p;}
