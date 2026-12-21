typedef unsigned long long U; typedef unsigned int I; typedef unsigned char B;
#define EXPORT __declspec(dllexport)
#define Q(p,o) (*(U*)((B*)(p)+(o)))
typedef struct {char data[16];U size,cap;} Str;
typedef struct {unsigned short data[8];U size,cap;} Text;
typedef struct {int x,y,w,h;} Rect;
typedef struct {void**vt;U action;} Callback;
static U base;static void*popup;static void*widthBox;static void*heightBox;static void*groundBox;static void*skyBox;static void*message;static void*skyOutdoor;static void*skyIndoor;static int ground=1,sky=0,expanded=0;static void*methods[6];static int pending,requested[3],requestedSky;
static void copy(void*d,const void*s,U n){for(U i=0;i<n;i++)((B*)d)[i]=((B*)s)[i];}
static Str string(const char*s){Str v={{0},0,15};while(s[v.size])v.size++;if(v.size<16)copy(v.data,s,v.size+1);else{Q(v.data,0)=(U)s;v.cap=v.size;}return v;}
static void caption(void*w,const char*s){if(!w)return;unsigned short buf[160];Text t={{0},0,7};while(s[t.size]&&t.size<159){buf[t.size]=(B)s[t.size];t.size++;}buf[t.size]=0;if(t.size<=7)copy(t.data,buf,(t.size+1)*2);else{Q(t.data,0)=(U)buf;t.cap=t.size;}((void(*)(void*,void*))Q((void*)Q(w,0),0x88))(w,&t);}
static void visible(void*w,B yes){if(w)((void(*)(void*,B))Q((void*)Q(w,0),0x18))(w,yes);}
static void*create(void*parent,const char*type,const char*skin,Rect r){Str t=string(type),s=string(skin),name=string("");return((void*(*)(void*,void*,void*,void*,I,void*))(base+0xb30af0))(parent,&t,&s,&r,10,&name);}
static void*text(void*parent,const char*s,Rect r){void*w=create(parent,"TextBox","TextBox",r);caption(w,s);return w;}
static int number(void*w){if(!w)return 0;void*t=((void*(*)(void*))Q((void*)Q(w,0),0x90))(w);if(!t)return 0;U n=Q(t,16);if(!n||n>3)return 0;unsigned short*p=Q(t,24)>7?(void*)Q(t,0):t;int v=0;for(U i=0;i<n;i++){if(p[i]<'0'||p[i]>'9')return 0;v=v*10+p[i]-'0';}return v>=1&&v<=128?v:0;}
static void refresh(){caption((void*)Q(groundBox,0x3b0),ground?"X":"");caption((void*)Q(skyBox,0x3b0),sky?"Indoor   v":"Outdoor   v");visible(skyOutdoor,expanded);visible(skyIndoor,expanded);}
EXPORT void CustomCreate(void*context,int*dims,void*path,B flag){((void(*)(void*,void*,void*,B))(base+0x944610))(context,dims,path,flag);if(pending&&dims[0]==requested[0]&&dims[1]==requested[1]&&dims[2]==requested[2]){void*r=(void*)Q((void*)(base+0x113b0a0),0);if(r)((void(*)(void*,int))(base+0x2d9bf0))(r,requestedSky);}pending=0;}
EXPORT void CustomPreset(void*c){pending=0;((void(*)(void*))(base+0xab2a80))(c);}
static void invoke(Callback*c){if(c->action==1){ground=!ground;refresh();return;}if(c->action==2){expanded=!expanded;refresh();return;}if(c->action==3||c->action==4){sky=c->action==4;expanded=0;refresh();return;}
 int x=number(widthBox),y=number(heightBox);if(!x||!y){caption(message,"Enter whole cell counts from 1 to 128.");return;}int dims[3]={x,y,ground?0:1};void*context=(void*)Q((void*)(base+0x11a78f8),0);if(!context)return;copy(requested,dims,sizeof(dims));requestedSky=sky;pending=1;((void(*)(void*,void*))(base+0x941390))(context,dims);((void(*)(void*))(base+0xab2690))(popup);
}
static void*clone(Callback*c,void*out){copy(out,c,sizeof(*c));return out;}static void*kind(){return 0;}static void destroy(Callback*c,B freeIt){if(freeIt)((void(*)(void*))(base+0xbee866))(c);}static void*target(Callback*c){return(B*)c+8;}
static void bind(void*w,U action){Callback cb={methods,action};B fn[64]={0};copy(fn,&cb,sizeof(cb));Q(fn,56)=(U)fn;((void(*)(void*,void*))(base+0x2c22a0))(fn,(B*)w+0x410);}
static void*button(void*parent,const char*s,Rect r,U action){void*w=create(parent,"EditorButton","EditorButton",r);caption((void*)Q(w,0x3b0),s);bind(w,action);return w;}
EXPORT void* CustomCtor(void*self,void*window,U b){base=b;((void*(*)(void*,void*))(base+0xab20e0))(self,window);popup=self;methods[0]=clone;methods[1]=clone;methods[2]=invoke;methods[3]=kind;methods[4]=destroy;methods[5]=target;
 int size[2]={560,400};void*coord=(B*)window+8;((void(*)(void*,void*))Q((void*)Q(coord,0),0x10))(coord,size);void*parent=((void*(*)(void*))(base+0xb31450))(window);
 button(parent,"Custom",(Rect){20,270,160,40},0);
 text(parent,"Width",(Rect){220,165,110,24});text(parent,"Height",(Rect){380,165,110,24});
 widthBox=create(parent,"EditBox","EditorEditBox",(Rect){220,195,95,38});heightBox=create(parent,"EditBox","EditorEditBox",(Rect){380,195,95,38});caption(widthBox,"1");caption(heightBox,"1");text(parent,"by",(Rect){336,202,30,24});
 groundBox=button(parent,"",(Rect){220,242,24,24},1);text(parent,"terrain",(Rect){252,242,130,24});skyBox=button(parent,"Outdoor   v",(Rect){220,278,180,26},2);text(parent,"skybox",(Rect){412,278,115,24});
 skyOutdoor=button(parent,"Outdoor",(Rect){220,305,180,26},3);skyIndoor=button(parent,"Indoor",(Rect){220,331,180,26},4);message=text(parent,"1 cell = 64 world units. Sky: editor preview.",(Rect){220,115,315,44});expanded=0;refresh();return self;}
EXPORT int CustomValidate(void*w){return number(w);}
B DllMainCRTStartup(void*a,I reason,void*c){return 1;}

void*memcpy(void*d,const void*s,U n){volatile B*a=d;const volatile B*b=s;for(U i=0;i<n;i++)a[i]=b[i];return d;}

void*memset(void*p,int v,U n){volatile B*a=p;for(U i=0;i<n;i++)a[i]=(B)v;return p;}

int _fltused=0;
