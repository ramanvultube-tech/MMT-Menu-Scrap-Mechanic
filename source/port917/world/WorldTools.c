typedef unsigned long long U;typedef unsigned int I;typedef unsigned char B;typedef unsigned short W;
#define EXPORT __declspec(dllexport)
#define Q(p,o) (*(U*)((B*)(p)+(o)))
typedef struct{char data[16];U size,cap;} Str;
typedef struct{const char*data;U size;} Ref;
typedef struct{void**vt;U action;} Callback;
#include "ConsoleSafeLaunch.h"
static U image;static I featureFlags,heightActive;static void*currentGui;static void*methods[6];
static void copy(void*d,const void*s,U n){for(U i=0;i<n;i++)((B*)d)[i]=((const B*)s)[i];}
static U length(const char*s){U n=0;while(s[n])n++;return n;}
static Str str(const char*s){Str r={{0},0,15};r.size=length(s);if(r.size<16)copy(r.data,s,r.size+1);else{Q(r.data,0)=(U)s;r.cap=r.size;}return r;}
static void assign(void*p,const char*s){((void(*)(void*,const char*,U))(image+0x1b94a0))(p,s,length(s));}
static void message(const W*s){((int(*)(void*,const W*,const W*,I))Q((void*)(image+0xb50e30),0))(0,s,L"MMT Menu",0x30);}
static void *clone(Callback*c,void*out){copy(out,c,sizeof(*c));return out;}
static void *kind(){return 0;}
static void destroy(Callback*c,B release){if(release)((void(*)(void*))(image+0xa63806))(c);}
static void*target(Callback*c){return(B*)c+8;}
static W *wide(W*out,const W*s){while(*s)*out++=*s++;return out;}
static const W*systemShell(){
 static W path[1024];void*kernel=((void*(*)(const W*))Q((void*)image,0xb50498))(L"kernel32.dll");
 void*fn=kernel?((void*(*)(void*,const char*))Q((void*)image,0xb506c8))(kernel,"GetSystemDirectoryW"):0;
 I n=fn?((I(*)(W*,I))fn)(path,960):0;if(!n||n>=960)return 0;
 const W*s=L"\\WindowsPowerShell\\v1.0\\powershell.exe";while(*s)path[n++]=*s++;path[n]=0;return path;
}
#include "Materials.h"
static void runWorldTest(){
 if(!currentGui)return;void*builder=(void*)Q(currentGui,0x18);void*data=builder?(void*)Q(builder,0x4d8):0;void*file=data?(void*)Q(data,0):0;
 if(!file || !Q(file,0x30)){message(L"Save the world before starting Test World.");return;}
 ((void(*)(void*))(image+0x8e41d0))(builder);
 Str*path=(Str*)((B*)file+0x20);if(!path->size||path->size>1024){message(L"Save the world as a .world file before testing.");return;}
 const char*text=path->cap>15?(const char*)Q(path->data,0):path->data;
 for(U i=0;i<path->size;i++)if((B)text[i]<32||text[i]=='"'){message(L"The world path cannot be passed to the test launcher.");return;}
 static W exe[1024];I size=((I(*)(void*,W*,I))Q((void*)(image+0xb50480),0))(0,exe,1024);if(!size||size>=1024)return;
 while(size && exe[size-1]!='\\' && exe[size-1]!='/')size--;exe[size]=0;
 static W parameters[3000];W*p=wide(parameters,L"-NoProfile -STA -ExecutionPolicy Bypass -File \"");
 for(I i=0;i<(int)size;i++)*p++=exe[i];p=wide(p,L"MMTWorldTest.ps1\" -WorldPath \"");
 I n=((I(*)(I,I,const char*,I,W*,I))Q((void*)(image+0xb50700),0))(65001,8,text,(I)path->size,p,1024);if(!n)return;p+=n;*p++='"';*p=0;
 Str vt;voxelPath(data,&vt);
 p=materialArgument(p,L" -GroundSet \"",(Str*)Q(builder,0x468));
 p=materialArgument(p,L" -VoxelSet \"",&vt);releasePath(&vt);
 const W*shell=systemShell();if(!shell){message(L"Cannot locate Windows PowerShell.");return;}
 if(!MMTLaunchNoConsole(image,0xb50498,0xb506c8,shell,parameters))message(L"The Test World launcher could not start.");
}
static void runCustomWorld();
static void invoke(Callback*c){
 if(c->action==1){heightActive=!heightActive;if(heightActive && currentGui)*(B*)((B*)currentGui+0x10)=6;if(currentGui)((void(*)(void*))(image+0x8d63b0))(currentGui);}
 else if(c->action==2)runWorldTest();
 else if(c->action==3)runCustomWorld();
 else if(c->action>=4)chooseMaterial(c->action-4);
}
static void addButton(void*root,const char*id,const char*title,const char*icon,const char*tip,U action){
 B item[0x168];Str label=str(title);Callback cb={methods,action};B fn[64]={0};copy(fn,&cb,sizeof(cb));Q(fn,56)=(U)fn;
 ((void*(*)(void*,void*,void*,B))(image+0x855ac0))(item,&label,fn,1);
 assign(item+0x20,id);assign(item+0x40,icon);assign(item+0x60,tip);
 void*end=(void*)Q(root,0x148);
 if(end!=(void*)Q(root,0x150)){((void*(*)(void*,void*))(image+0x85ae10))(end,item);Q(root,0x148)+=0x168;}
 else ((void*(*)(void*,void*,void*))(image+0x862cf0))((B*)root+0x140,end,item);
 ((void(*)(void*))(image+0x855dc0))(item);
}
EXPORT B WorldToolbar(void*menu,void*root,void*gui,U context){
 image=context&~7ULL;featureFlags=(I)(context&7);currentGui=gui;
 methods[0]=clone;methods[1]=clone;methods[2]=invoke;methods[3]=kind;methods[4]=destroy;methods[5]=target;
 if(featureFlags&1)addButton(root,"MMTHeight","","$GAME_DATA/Gui/Editor/ed_icon_height_tool.png","Height brush: hold left mouse to raise; Ctrl lowers; Shift smooths. Size controls radius (8 to 128).",1);

 materialMenu(root);
 return ((B(*)(void*,void*,B))(image+0x856740))(menu,root,1);
}
EXPORT B WorldFileToolbar(void*menu,void*root,void*gui,U context){
 image=context&~7ULL;featureFlags=(I)(context&7);currentGui=gui;
 if(featureFlags&2)addButton(root,"MMTTestWorld","Test","$GAME_DATA/Gui/Editor/ed_icon_play.png","Save and test this world with the tile-test creative inventory.",2);
 return ((B(*)(void*,void*,B))(image+0x856740))(menu,root,1);
}
EXPORT void WorldSync(void*gui,U base,void*original){
 ((void(*)(void*))original)(gui);
 if(!(featureFlags&1)||gui!=currentGui)return;
 if(*(B*)((B*)gui+0x10)!=6)heightActive=0;
 void*menu=(void*)Q(gui,0x140);if(menu){Str id=str("MMTHeight");float color[4]={1,1,1,0.5f};if(heightActive){color[0]=1;color[1]=0.8f;color[2]=0.1f;color[3]=1;}((void(*)(void*,void*,void*))(base+0x856c60))(menu,&id,color);if(heightActive){Str corner=str("Corner Tool");float dim[4]={1,1,1,0.5f};((void(*)(void*,void*,void*))(base+0x856c60))(menu,&corner,dim);}}
}
EXPORT int HeightStampQ(int x,int y,int size,int direction){
 if(size<=0||size>256)return 0;if(size==1)return direction*4;
 float center=(size-1)*0.5f,dx=x-center,dy=y-center,r=size*0.5f;
 float weight=1-(dx*dx+dy*dy)/(r*r);if(weight<=0)return 0;return direction*(int)(4*weight+0.5f);
}
static I lastPaintTick;
static int floorInt(float v){int i=(int)v;return v<(float)i?i-1:i;}
static char*integer(char*p,int v){if(v<0){*p++='-';v=-v;}char b[12];int n=0;do{b[n++]=(char)('0'+v%10);v/=10;}while(v);while(n)*p++=b[--n];return p;}
#include "BrushCircle.h"
typedef struct{void*generator;float minX,minY,maxX,maxY;} Surface;
static float clamp(float x,float low,float high){return x<low?low:(x>high?high:x);}
static float absolute(float x){return x<0?-x:x;}
static int beginSurface(void*builder,Surface*s){
 void*data=(void*)Q(builder,0x4d8);void*g=(void*)Q(builder,0x470);
 if(!data||!g||!Q(g,0x28)||!Q(g,0x98))return 0;
 int*lo=(int*)((B*)data+0x28),*hi=(int*)((B*)data+0x30);
 s->minX=lo[0]*64.0f;s->minY=lo[1]*64.0f;s->maxX=hi[0]*64.0f;s->maxY=hi[1]*64.0f;
 if(s->maxX<=s->minX||s->maxY<=s->minY)return 0;
 s->generator=g;((void(*)(void*))Q((void*)Q(g,0),0x20))(g);return 1;
}
static void endSurface(Surface*s){((void(*)(void*))Q((void*)Q(s->generator,0),0x28))(s->generator);}
static float sampleInteger(Surface*s,int x,int y){return ((float(*)(void*,int,int,int))Q((void*)Q(s->generator,0),0x60))(s->generator,x,y,0);}
static float surfaceHeight(Surface*s,float x,float y){
 x=clamp(x,s->minX,s->maxX);y=clamp(y,s->minY,s->maxY);
 int ix=floorInt(x),iy=floorInt(y);float fx=x-ix,fy=y-iy;
 float a=sampleInteger(s,ix,iy),b=fx?sampleInteger(s,ix+1,iy):a;
 float c=fy?sampleInteger(s,ix,iy+1):a,d=fx&&fy?sampleInteger(s,ix+1,iy+1):c;
 return (a+(b-a)*fx)*(1-fy)+(c+(d-c)*fx)*fy;
}
static int rayPoint(Surface*s,float*point){
 void*input=(void*)Q((void*)(image+0xf408b0),0);void*root=(void*)Q((void*)(image+0xfad608),0);if(!input||!root)return 0;
 B*camera=(B*)root+0x28;float plane[4]={0};
 ((void*(*)(void*,float*,int,int))(image+0x8fe110))(camera,plane,*(int*)((B*)input+0x20),*(int*)((B*)input+0x24));
 float*origin=(float*)(camera+0x2c),dir[3]={plane[0]-origin[0],plane[1]-origin[1],plane[2]-origin[2]};
 float largest=absolute(dir[0]);if(absolute(dir[1])>largest)largest=absolute(dir[1]);if(absolute(dir[2])>largest)largest=absolute(dir[2]);
 if(!(largest>0.0001f&&largest<1048576))return 0;for(int i=0;i<3;i++)dir[i]/=largest;
 float near=0,far=65536;
 for(int i=0;i<2;i++){
  float lo=i?s->minY:s->minX,hi=i?s->maxY:s->maxX;
  if(absolute(dir[i])<0.000001f){if(origin[i]<lo||origin[i]>hi)return 0;continue;}
  float a=(lo-origin[i])/dir[i],b=(hi-origin[i])/dir[i];if(a>b){float t=a;a=b;b=t;}if(a>near)near=a;if(b<far)far=b;
 }
 if(far<near)return 0;
 float horizontal=absolute(dir[0]);if(absolute(dir[1])>horizontal)horizontal=absolute(dir[1]);
 float step=horizontal>0.0001f?2.0f/horizontal:8.0f;if(step>8)step=8;
 float previous=near,previousGap=origin[2]+dir[2]*near-surfaceHeight(s,origin[0]+dir[0]*near,origin[1]+dir[1]*near);
 for(int n=0;n<32768;n++){
  float t=near+n*step;if(t>far)t=far;
  float gap=origin[2]+dir[2]*t-surfaceHeight(s,origin[0]+dir[0]*t,origin[1]+dir[1]*t);
  if(absolute(gap)<0.001f||((gap<0)!=(previousGap<0))){
   float low=previous,high=t;for(int k=0;k<12;k++){float mid=(low+high)*0.5f;float g=origin[2]+dir[2]*mid-surfaceHeight(s,origin[0]+dir[0]*mid,origin[1]+dir[1]*mid);if((g<0)==(previousGap<0))low=mid;else high=mid;}
   float hit=(low+high)*0.5f;point[0]=origin[0]+dir[0]*hit;point[1]=origin[1]+dir[1]*hit;point[2]=surfaceHeight(s,point[0],point[1]);return 1;
  }
  if(t==far)break;previous=t;previousGap=gap;
 }return 0;
}
// Freeze the source surface for a stroke: smoothing must not feed its writes into later neighbours.
#define MAX_RADIUS 128
#define EDIT_GRID (MAX_RADIUS+4)
#define KERNEL_MAX (MAX_RADIUS/4+1)
#define GRID (EDIT_GRID+2*KERNEL_MAX)
static float snapshot[GRID][GRID],rows[GRID][GRID+1],columns[GRID+1][GRID],staged[EDIT_GRID][EDIT_GRID];
static float brushRadius(){
 static const float radii[8]={8,16,24,32,48,64,96,MAX_RADIUS};
 int size=*(int*)(image+0xeef45c);if(size<1)size=1;if(size>8)size=8;return radii[size-1];
}
static float gaussianWeight(int d,float sigma){
 // exp(-d*d/(2*sigma*sigma)); repeated squaring avoids a dependency on a second CRT.
 float a=1+(d*d/(2*sigma*sigma))/4096.0f;for(int i=0;i<12;i++)a*=a;return 1/a;
}
static float number(B*v){if(!v)return 0;if(v[0]==5)return *(float*)(v+8);if(v[0]==6)return(float)*(double*)(v+8);if(v[0]==8||v[0]==7)return(float)*(int*)(v+8);return 0;}
EXPORT void WorldPaint(void*builder,U corner,I palette,void*original){
 if(!(featureFlags&1)||!heightActive||!currentGui||*(B*)((B*)currentGui+0x10)!=6){((void(*)(void*,U,I))original)(builder,corner,palette);return;}
 void*data=(void*)Q(builder,0x4d8);if(!data)return;float point[4]={0};Surface surface;if(!beginSurface(builder,&surface))return;if(!rayPoint(&surface,point)){endSurface(&surface);return;}
 I now=((I(*)(void))Q((void*)(image+0xb502d8),0))();I elapsed=now-lastPaintTick;
 if(lastPaintTick && elapsed<50){endSurface(&surface);return;}if(elapsed>200)elapsed=50;lastPaintTick=now;
 float radius=brushRadius();
 float strength=8.0f*(elapsed*0.001f);int smooth=((short(*)(int))Q((void*)(image+0xb50da8),0))(0x10)<0;
 if(((short(*)(int))Q((void*)(image+0xb50da8),0))(0x11)<0)strength=-strength;
 int minX=floorInt((point[0]-radius)/2),maxX=floorInt((point[0]+radius)/2)+1;
 int minY=floorInt((point[1]-radius)/2),maxY=floorInt((point[1]+radius)/2)+1;int changed=0;
 int kernel=(int)(radius*0.25f+1),count=kernel*2,sideX=maxX-minX+1,sideY=maxY-minY+1;
 if(smooth){
  int width=sideX+2*kernel,height=sideY+2*kernel;float weights[KERNEL_MAX*2],sum=0;float sigma=radius*0.25f/3.0f;
  for(int d=-kernel;d<kernel;d++){weights[d+kernel]=gaussianWeight(d,sigma);sum+=weights[d+kernel];}
  for(int y=0;y<height;y++)for(int x=0;x<width;x++)snapshot[y][x]=surfaceHeight(&surface,(minX-kernel+x)*2.0f,(minY-kernel+y)*2.0f);
  for(int y=0;y<height;y++){rows[y][0]=0;for(int x=0;x<width;x++)rows[y][x+1]=rows[y][x]+snapshot[y][x];}
  for(int x=0;x<width;x++){columns[0][x]=0;for(int y=0;y<height;y++)columns[y+1][x]=columns[y][x]+snapshot[y][x];}
  for(int y=0;y<sideY;y++)for(int x=0;x<sideX;x++){
   float target=0;for(int d=0;d<count;d++)target+=weights[d]*(columns[y+count][x+d]-columns[y][x+d]+rows[y+d][x+count]-rows[y+d][x]);
   staged[y][x]=target/(2*count*sum)-snapshot[y+kernel][x+kernel];
  }
 }
 endSurface(&surface);

 for(int y=minY;y<=maxY;y++)for(int x=minX;x<=maxX;x++){
  if(x*2.0f<surface.minX||x*2.0f>surface.maxX||y*2.0f<surface.minY||y*2.0f>surface.maxY)continue;
  float dx=x*2.0f-point[0],dy=y*2.0f-point[1],weight=1-(dx*dx+dy*dy)/(radius*radius);if(weight<=0)continue;weight=weight*weight*(3-2*weight);
  // Nearest corner owns the sample, so the native four-corner dependency hash refreshes every affected cell.
  int cx=floorInt((x+16)/32.0f),cy=floorInt((y+16)/32.0f),lx=x-cx*32,ly=y-cy*32;
  U pos=(U)(I)cx|((U)(I)cy<<32);B*entry=((void*(*)(void*,U))(image+0x8f1a40))(data,pos);if(!entry||entry[0]!=1)continue;
  char keyText[32];copy(keyText,"mmtH_",5);char*p=integer(keyText+5,lx);*p++='_';p=integer(p,ly);*p=0;Ref key={keyText,(U)(p-keyText)};
  U hash=((U(*)(const char*,U))(image+0x2f64c0))(key.data,key.size);B*old=((void*(*)(void*,U))(image+0x62b440))(entry,hash);
  float alpha=absolute(strength)*weight;if(alpha>1)alpha=1;float value=number(old)+(smooth?alpha*staged[y-minY][x-minX]:strength*weight);if(!(value>-16384&&value<16384))continue;
  B v[24]={0};v[0]=5;*(float*)(v+8)=value;((void(*)(void*,void*,void*))(image+0x562940))((void*)Q(entry,8),&key,v);changed=1;
 }
 if(changed){B*root=(B*)Q(data,0);root[0xd0c]=1;root[0xd14]=1;*(I*)(root+0xd08)=now;((void(*)(void*))(image+0x8e8550))(builder);}
}
EXPORT void WorldFrame(void*original){
 ((void(*)(void))original)();
 if(!(featureFlags&1)||!heightActive||!currentGui||*(B*)((B*)currentGui+0x10)!=6)return;
 void*builder=(void*)Q(currentGui,0x18);if(!builder)return;
 *(I*)((B*)builder+0x230)=0; // Hide the native Corner Tool square, including when the ray misses.
 Surface surface;float point[4]={0};if(!beginSurface(builder,&surface))return;
 if(!rayPoint(&surface,point)){endSurface(&surface);return;}
 float radius=brushRadius();
 float vertices[128][3];for(int i=0;i<128;i++){
  vertices[i][0]=clamp(point[0]+circle[i][0]*radius,surface.minX,surface.maxX);
  vertices[i][1]=clamp(point[1]+circle[i][1]*radius,surface.minY,surface.maxY);
  vertices[i][2]=surfaceHeight(&surface,vertices[i][0],vertices[i][1])+0.1f;
 }
 endSurface(&surface);
 void*render=(void*)Q((void*)(image+0xf40860),0);void*lines=render?(void*)Q(render,0x2c0):0;if(!lines)return;
 float color[4]={1,1,1,1};for(int i=0;i<128;i++)((void(*)(void*,float*,float*,float*))(image+0x447ad0))(lines,vertices[i],vertices[(i+1)&127],color);
}
#include "CustomWorld.h"
// Called inside the native generator update while its replacement mutex is held.
// Worker Create callbacks use these cached inclusive cell bounds.
EXPORT void WorldTerrainBounds(void*generator,U low,U high){
 int*values=(int*)((B*)generator+0x10);
 values[0]=(int)(I)low;values[1]=(int)(I)high-1;
 values[2]=(int)(I)(low>>32);values[3]=(int)(I)(high>>32)-1;
}
// The editor's stock surface path requests only a fixed 6x6 set of 736-unit regions.
// Keep per-surface storage so large worlds do not overflow its 100-entry stack array.
typedef struct SurfaceRegions{struct SurfaceRegions*next;U owner;int count;U origins[256];} SurfaceRegions;
static SurfaceRegions*surfaceRegions;static I regionsLock;
static SurfaceRegions*regionPlan(void*surface,int allocate){
 while(__atomic_exchange_n(&regionsLock,1,__ATOMIC_ACQUIRE)){}
 SurfaceRegions*p=surfaceRegions;while(p&&p->owner!=(U)surface)p=p->next;
 if(!p&&allocate){p=((void*(*)(U))(image+0xa60394))(sizeof(*p));p->owner=(U)surface;p->count=0;p->next=surfaceRegions;surfaceRegions=p;}
 __atomic_store_n(&regionsLock,0,__ATOMIC_RELEASE);return p;
}
EXPORT int WorldSurfacePlan(void*surface,int*limits,U base){
 image=base;SurfaceRegions*p=regionPlan(surface,1);
 int xStart=-3,xEnd=3,yStart=-3,yEnd=3;
 void*builder=currentGui?(void*)Q(currentGui,0x18):0;void*data=builder?(void*)Q(builder,0x4d8):0;
 if(data){
  int*lo=(int*)((B*)data+0x28),*hi=(int*)((B*)data+0x30);
  if(hi[0]>lo[0]&&hi[1]>lo[1]){
   xStart=floorInt((lo[0]*64.0f-384)/736.0f);yStart=floorInt((lo[1]*64.0f-384)/736.0f);
   xEnd=-floorInt(-(hi[0]*64.0f+384)/736.0f);yEnd=-floorInt(-(hi[1]*64.0f+384)/736.0f);
   // The authorized 1..128-cell worlds fit completely (at most14x14 regions).
   // Larger imported layouts use a bounded camera-centered window.
   void*scene=(void*)Q((void*)(image+0xfad608),0);float*camera=scene?(float*)((B*)scene+0x54):0;
   if(xEnd-xStart>16){int center=camera?floorInt(camera[0]/736):((xStart+xEnd)/2);xStart=center-8;xEnd=center+8;}
   if(yEnd-yStart>16){int center=camera?floorInt(camera[1]/736):((yStart+yEnd)/2);yStart=center-8;yEnd=center+8;}
  }
 }
 int count=0;for(int y=yStart;y<yEnd;y++)for(int x=xStart;x<xEnd;x++){
  int px=x*736,py=y*736;p->origins[count++]=(U)(I)px|((U)(I)py<<32);
  if(px>limits[0])limits[0]=px;if(px<limits[1])limits[1]=px;
  if(py>limits[2])limits[2]=py;if(py<limits[3])limits[3]=py;
 }
 p->count=count;return count;
}
EXPORT U*WorldSurfaceList(void*surface,U*original){
 if(*(I*)((B*)surface+0xc4180)!=1)return original;
 SurfaceRegions*p=regionPlan(surface,0);return p?p->origins:original;
}
EXPORT void*WorldDiagnostics(){return currentGui;}
B DllMainCRTStartup(void*a,I reason,void*c){return 1;}
void*memcpy(void*d,const void*s,U n){volatile B*a=d;const volatile B*b=s;for(U i=0;i<n;i++)a[i]=b[i];return d;}
void*memset(void*p,int v,U n){volatile B*a=p;for(U i=0;i<n;i++)a[i]=(B)v;return p;}
int _fltused=0;
