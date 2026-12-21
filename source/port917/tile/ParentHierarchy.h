// Read-only hierarchy discovery; only the renderer receives composed poses.
// Harvestable list and parameter layouts are verified against this editor build.
typedef struct {
 void*inst;void*param;I id;State*s;const char*name;const char*rootName;const char*parentName;
 Pose initial,own,final;int parent,firstChild,nextChild,child,invalid,driven,done,problem;
} ParentActor;
typedef struct {U hash;const char*scope;const char*name;int index;} ParentSlot;
static U lastInvalidGraph,lastLoggedGraph;
static void*parentMemory;
static I parentCapacity,parentSlots;
static ParentActor*parentActors;
static ParentSlot*parentNames;
static I*parentQueue;
static void parentWarning(U b,int memory){
 if(parentWarned)return;parentWarned=1;
 const unsigned short*message=memory?
  L"Animation preview could not allocate its parent hierarchy (16 MiB budget). Parent following is paused.":
  L"Some preview parent links are missing, ambiguous or cyclic. Parent following is skipped for those objects. Check name, rootName and parentName.";
 ((int(*)(void*,const unsigned short*,const unsigned short*,I))Q((void*)b,0xcf0e18))(0,message,L"Animation preview",0x30);
}
static int parentReserve(U b,I n){
 if(n<=parentCapacity)return 1;
 I cap=64;while(cap<n&&cap<1048576)cap*=2;
 U bytes=(U)cap*sizeof(ParentActor)+(U)cap*4*sizeof(ParentSlot)+(U)cap*sizeof(I);
 if(cap<n||bytes>16u*1024u*1024u){parentWarning(b,1);return 0;}
 void*p=((void*(*)(U))(b+0xbeb3f4))(bytes);
 if(!p){parentWarning(b,1);return 0;}
 if(parentMemory)((void(*)(void*))(b+0xbee866))(parentMemory);
 parentMemory=p;parentCapacity=cap;parentSlots=cap*4;
 parentActors=p;parentNames=(ParentSlot*)(parentActors+cap);parentQueue=(I*)(parentNames+parentSlots);
 return 1;
}
static int parentEqual(const char*a,const char*b){
 for(I i=0;i<4096;i++){if(a[i]!=b[i])return 0;if(!a[i])return 1;}return 0;
}
static U parentHash(const char*scope,const char*name){
 U h=14695981039346656037ull;
 for(I i=0;i<4096&&scope[i];i++){h^=(B)scope[i];h*=1099511628211ull;}
 h^=255;h*=1099511628211ull;
 for(I i=0;i<4096&&name[i];i++){h^=(B)name[i];h*=1099511628211ull;}
 return h?h:1;
}
static ParentSlot*parentSlot(const char*scope,const char*name){
 U h=parentHash(scope,name);I at=(I)h&(parentSlots-1);
 for(I i=0;i<parentSlots;i++,at=(at+1)&(parentSlots-1)){
  ParentSlot*s=&parentNames[at];
  if(!s->hash|| (s->hash==h&&parentEqual(scope,s->scope)&&parentEqual(name,s->name)))return s;
 }
 return 0;
}
static void parentInsert(const char*scope,const char*name,int i){
 if(!*name)return;ParentSlot*s=parentSlot(scope,name);if(!s)return;
 if(s->hash){s->index=-2;return;}s->hash=parentHash(scope,name);s->scope=scope;s->name=name;s->index=i;
}
static int parentFind(const char*scope,const char*name){
 if(!*name)return -1;ParentSlot*s=parentSlot(scope,name);return s&&s->hash?s->index:-1;
}
static const char*parentText(void*v){
 if(!v||(N(v,8)&255)!=4)return "";char*p=(char*)Q(v,0);if(!p)return "";
 if(N(v,8)&256){if(N(p,0)>4095)return "";return p+4;}return p;
}
static void parentParams(U b,ParentActor*a){
 a->name=a->rootName=a->parentName="";U p=Q(a->inst,0x180),end=Q(a->inst,0x188);
 if(end<p||end-p>16*256)return;
 for(;p<end;p+=16){void*v=(void*)Q((void*)p,0);if(!v)continue;
  if(Q(v,0)==b+0xf51a90&&eq(str((B*)v+8),"name")){
   void*s=(B*)v+0x70;if(Q(s,16)<=4095&&Q(s,24)>=Q(s,16))a->name=str(s);
  }
  if(Q(v,0)==b+0xf51d80&&eq(str((B*)v+8),"parentedKinematic")){
   a->child=1;void*j=(B*)v+0x78;
   a->rootName=parentText(field(j,"rootName",0));a->parentName=parentText(field(j,"parentName",0));
  }
 }
}
static Pose parentOriginal(U b,void*type,I id){
 B tr[108];float packed[32];((void*(*)(void*,void*,I))(b+0xa18e90))(type,tr,id);
 ((void*(*)(void*,void*))(b+0xac1080))(tr,packed);
 return(Pose){{packed[0],packed[1],packed[2]},{packed[3],packed[4],packed[5],packed[6]},{packed[7],packed[8],packed[9]}};
}
static void parentRender(State*s,void*inst,Pose p){
 V e=toEuler(s->base,p.r);B tr[108];
 ((void*(*)(void*,void*,void*,void*))(s->base+0xac0550))(tr,&p.p,&e,&p.scale);render(s,inst,tr);
}
static void parentRestoreUnused(void){
 for(State*s=members;s;s=s->next)if(s->active&&s->follower&&!s->seen)clear(s);
}

#include "PreviewLog.h"
static void followParentHierarchy(U b){
 int playing=0;
 void*ctx=(void*)Q((void*)b,0x11a78f8);void*m=ctx?(void*)Q(ctx,0xb8):0;void*type=m?(void*)Q(m,0x88):0;
 for(State*s=members;s;s=s->next){s->seen=0;if(s->active&&s->type!=type)s->active=s->playing=0;if(s->active&&!s->follower)playing=1;}
 if(!playing||!type||Q(type,0)!=b+0xf57f10){parentRestoreUnused();if(previewLogPending){previewLog(b,0);previewLogPending=0;}return;}
 void*head=(void*)Q(type,0x70);U nativeCount=Q(type,0x78);
 if(!head||!nativeCount){parentRestoreUnused();return;}
 if(nativeCount>1048576||!parentReserve(b,(I)nativeCount)){parentRestoreUnused();return;}
 for(I i=0;i<parentSlots;i++)parentNames[i].hash=0;
 I n=0;void*node=(void*)Q(head,0);
 while(node&&node!=head&&n<nativeCount){
  ParentActor*a=&parentActors[n];*a=(ParentActor){0};a->inst=(B*)node+24;a->id=N(node,16);
  a->parent=a->firstChild=a->nextChild=-1;a->initial=parentOriginal(b,type,a->id);a->own=a->initial;
  a->param=trackParam(&state,a->inst);parentParams(b,a);
  for(State*s=members;s;s=s->next)if(s->active&&s->type==type&&s->id==a->id&&s->identity==a->inst){
   if(!s->follower){a->s=s;a->own=s->own;break;}a->s=s;
  }
  if(!a->child||*a->rootName)parentInsert(a->child?a->rootName:"",a->name,(int)n);
  n++;node=(void*)Q(node,0);
 }
 if(node!=head){parentWarning(b,0);parentRestoreUnused();return;}
 for(I i=0;i<n;i++){
  ParentActor*a=&parentActors[i];if(!a->child)continue;
  int root=parentFind("",a->rootName);
  if(root<0){a->invalid=1;a->problem=1;continue;}
  int p=!*a->parentName||parentEqual(a->parentName,a->rootName)?root:parentFind(a->rootName,a->parentName);
  if(p<0||p==(int)i){a->invalid=1;a->problem=p<0?2:3;continue;}
  a->parent=p;a->nextChild=parentActors[p].firstChild;parentActors[p].firstChild=(int)i;
 }
 I begin=0,end=0;
 for(I i=0;i<n;i++)if(parentActors[i].parent<0)parentQueue[end++]=i;
 while(begin<end){
  I i=parentQueue[begin++];ParentActor*a=&parentActors[i];a->done=1;a->final=a->own;
  int manual=a->s&&a->s->active&&!a->s->follower;
  a->driven=manual;
  if(a->parent>=0){
   ParentActor*p=&parentActors[a->parent];a->invalid|=p->invalid;if(p->invalid)a->problem=4;
   if(!a->invalid){
    a->driven|=p->driven;
    // Exactly the game's SetChildTransform rule: the authored parent pivot
    // rotates the initial offset, while the child's own track delta is added.
    R inverse={-p->initial.r.x,-p->initial.r.y,-p->initial.r.z,p->initial.r.w};
    R delta=norm(qm(p->final.r,inverse));
    V offset=rotate(delta,add(a->initial.p,mul(p->initial.p,-1)));
    a->final.p=add(add(p->final.p,offset),add(a->own.p,mul(a->initial.p,-1)));
    a->final.r=norm(qm(delta,a->own.r));
   }
  }
  if(a->driven&&!a->invalid&&!manual){
   State*s=a->s;
   if(!s||!s->follower)s=member(&state,type,a->id,a->param);
   if(s){s->base=b;s->type=type;s->id=a->id;s->param=a->param;s->identity=a->inst;
    s->active=1;s->playing=0;s->follower=1;s->seen=1;a->s=s;}
   else{a->driven=0;parentWarning(b,1);}
  }
  for(int child=a->firstChild;child>=0;child=parentActors[child].nextChild)parentQueue[end++]=(I)child;
 }
 // Restore detached/deleted/renamed followers before writing the new graph,
 // so an old state cannot overwrite the same object's current preview pose.
 parentRestoreUnused();
 U graph=14695981039346656037ull;int invalid=0;
 for(I i=0;i<n;i++){
  ParentActor*a=&parentActors[i];
  graph^=parentHash(a->rootName,a->name)^parentHash(a->parentName,"")^a->id;graph*=1099511628211ull;
  if(!a->done||a->invalid){if(!a->done)a->problem=5;if(*a->rootName)invalid=1;continue;}
  if(a->driven&&a->s)parentRender(a->s,a->inst,a->final);
 }
 if(previewLogPending||graph!=lastLoggedGraph){previewLog(b,n);previewLogPending=0;lastLoggedGraph=graph;}
 if(invalid){if(graph!=lastInvalidGraph){lastInvalidGraph=graph;parentWarning(b,0);}}else lastInvalidGraph=0;
}
