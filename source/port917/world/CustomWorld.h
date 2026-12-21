// Native New World extension. Dimensions are cell counts, with no terrain checkbox.
typedef struct{W data[8];U size,cap;} WorldText;
typedef struct{int x,y,w,h;} WorldRect;
static void*worldPopup,*worldWidth,*worldHeight,*worldMessage;static int worldPending,worldRequested[2];
#define WORLD_CUSTOM_SENTINEL 0x4d5134
static void worldCaption(void*w,const char*s){
 W buffer[160];WorldText t={{0},0,7};while(s[t.size]&&t.size<159){buffer[t.size]=(B)s[t.size];t.size++;}buffer[t.size]=0;
 if(t.size<=7)copy(t.data,buffer,(t.size+1)*2);else{Q(t.data,0)=(U)buffer;t.cap=t.size;}
 ((void(*)(void*,void*))Q((void*)Q(w,0),0x88))(w,&t);
}
static void*worldWidget(void*parent,const char*type,const char*skin,WorldRect rect){
 Str t=str(type),s=str(skin),name=str("");return ((void*(*)(void*,void*,void*,void*,I,void*))(image+0x9a5ef0))(parent,&t,&s,&rect,10,&name);
}
static void*worldLabel(void*parent,const char*label,WorldRect rect){void*w=worldWidget(parent,"TextBox","TextBox",rect);worldCaption(w,label);return w;}
static int worldNumber(void*w){
 void*t=((void*(*)(void*))Q((void*)Q(w,0),0x90))(w);if(!t)return 0;U n=Q(t,16);if(!n||n>3)return 0;
 W*p=Q(t,24)>7?(void*)Q(t,0):t;int v=0;for(U i=0;i<n;i++){if(p[i]<'0'||p[i]>'9')return 0;v=v*10+p[i]-'0';}return v>=1&&v<=128?v:0;
}
static void runCustomWorld(){
 int width=worldNumber(worldWidth),height=worldNumber(worldHeight);
 if(!width||!height){worldCaption(worldMessage,"Enter whole cell counts from 1 to 128.");return;}
 worldRequested[0]=width;worldRequested[1]=height;worldPending=1;
 struct{void*popup;int size;} request={worldPopup,WORLD_CUSTOM_SENTINEL};
 // Keep the stock unsaved-work confirmation and deferred creation flow.
 ((void(*)(void*))(image+0x8febb0))(&request);
}
EXPORT void*WorldCustomCtor(void*self,void*window,void*mask,U base){
 image=base;((void*(*)(void*,void*,void*))(base+0x8fe4b0))(self,window,mask);worldPopup=self;worldPending=0;
 methods[0]=clone;methods[1]=clone;methods[2]=invoke;methods[3]=kind;methods[4]=destroy;methods[5]=target;
 int size[2]={560,510};void*coord=(B*)window+8;((void(*)(void*,void*))Q((void*)Q(coord,0),0x10))(coord,size);
 void*parent=((void*(*)(void*))(base+0x9a6850))(window);
 void*button=worldWidget(parent,"EditorButton","EditorButton",(WorldRect){20,420,160,40});worldCaption((void*)Q(button,0x3b0),"Custom");
 Callback cb={methods,3};B fn[64]={0};copy(fn,&cb,sizeof(cb));Q(fn,56)=(U)fn;((void(*)(void*,void*))(base+0x360250))(fn,(B*)button+0x410);
 worldLabel(parent,"Width",(WorldRect){220,165,110,24});worldLabel(parent,"Height",(WorldRect){380,165,110,24});
 worldWidth=worldWidget(parent,"EditBox","EditorEditBox",(WorldRect){220,195,95,38});worldHeight=worldWidget(parent,"EditBox","EditorEditBox",(WorldRect){380,195,95,38});
 worldCaption(worldWidth,"32");worldCaption(worldHeight,"32");worldLabel(parent,"by",(WorldRect){336,202,30,24});
 worldLabel(parent,"1 cell = 64 world units.",(WorldRect){220,115,315,44});worldMessage=worldLabel(parent,"1 to 128 cells on each side.",(WorldRect){220,255,315,65});return self;
}
EXPORT void WorldCreate(void*gui,int preset,void*original){
 if(preset!=WORLD_CUSTOM_SENTINEL){worldPending=0;((void(*)(void*,int))original)(gui,preset);return;}
 if(!worldPending)return;
 int width=worldRequested[0],height=worldRequested[1];worldPending=0;
 int minX=-(width/2),minY=-(height/2),maxX=minX+width,maxY=minY+height;
 U low=(U)(I)minX|((U)(I)minY<<32),high=(U)(I)maxX|((U)(I)maxY<<32);
 ((void(*)(void*,U,U))(image+0x8e1730))((void*)Q(gui,0x18),low,high);
 *(int*)((B*)gui+0x64)=minX;*(int*)((B*)gui+0x68)=maxX;*(int*)((B*)gui+0x6c)=minY;*(int*)((B*)gui+0x70)=maxY;
}
