// World Builder 917 stores two vectors of {name, resource} in its toolbar GUI.
typedef struct {Str name,path;} Material;
static const char*charsOf(const Str*s){return s->cap>15?(const char*)Q(s,0):s->data;}
static int samePath(const Str*a,const Str*b){
 if(a->size!=b->size||a->size>240)return 0;
 for(U i=0;i<a->size;i++)if(charsOf(a)[i]!=charsOf(b)[i])return 0;
 return 1;
}
static void voxelPath(void*data,Str*out){
 ((void*(*)(void*,Str*))(image+0x8ed790))(data,out);
}
static void releasePath(Str*s){((void(*)(Str*))(image+0x1b9f60))(s);}
// Toolbar construction precedes loading the two native catalogs. Resolve
// names on click, after the editor has populated its 917 resource vectors.
static const char*materialNames[]={"Standard","Flat","Cave1","Cave2","Cave3",
 "Creative","Outdoor","Onboarding","Mininghub","Scrapyard","Drill1","Drill2","Controlstation"};
static void materialMenu(void*root){
 for(int group=0;group<2;group++){
  Str title=str(group?"VT":"Ground");
  void*menu=((void*(*)(void*,Str*))(image+0x8a80c0))(root,&title);
  if(!menu)continue;
  for(int i=group?5:0;i<(group?13:5);i++){
   Str name=str(materialNames[i]);
   Callback cb={methods,4+i};B fn[64]={0};copy(fn,&cb,sizeof(cb));Q(fn,56)=(U)fn;
   ((void*(*)(void*,Str*,void*,B))(image+0x8a7ed0))(menu,&name,fn,1);
   if(Q(fn,56)){void*f=(void*)Q(fn,56);((void(*)(void*,B))Q((void*)Q(f,0),0x20))(f,f!=fn);}
  }
 }
}
static void chooseMaterial(U id){
 void*gui=currentGui;if(!gui||id>=13)return;
 void*builder=(void*)Q(gui,0x18);if(!builder)return;
 void*ground=(void*)Q(builder,0x468),*data=(void*)Q(builder,0x4d8);
 if(!ground||!Q(ground,0x20)||!data||!Q(data,0))return;
 int offset=id>=5?0x170:0x158;
 U first=Q(gui,offset),last=Q(gui,offset+8);
 if(!first||last<first||last-first>128*sizeof(Material))return;
 Str target=str(materialNames[id]);Str*resource=0;
 for(U i=0;i<(last-first)/sizeof(Material);i++){
  Material*m=(Material*)first+i;
  if(samePath(&target,&m->name)){resource=&m->path;break;}
 }
 if(!resource||!resource->size||resource->size>240){message(L"Material set is missing from this game build.");return;}
 if(id<5){
  if(samePath(ground,resource))return;
  assign(ground,charsOf(resource));
  ((void(*)(void*))(image+0x8f5660))(ground);
 }else{
  ((void(*)(void*,Str*))(image+0x8ed820))(data,resource);
 }
 ((void(*)(void*))(image+0x8d63b0))(gui);
}
static W*materialArgument(W*p,const W*flag,Str*s){
 if(!s||!s->size||s->size>240)return p;
 const char*v=charsOf(s);
 for(U i=0;i<s->size;i++){
  char c=v[i];if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='/'||c=='_'||c=='.'||c=='-'||c=='$'))return p;
 }
 p=wide(p,flag);for(U i=0;i<s->size;i++)*p++=v[i];*p++='"';*p=0;return p;
}
