typedef unsigned long long U; typedef unsigned int I; typedef unsigned char B;
#define EXPORT __declspec(dllexport)
static void cp(void*d,const void*s,U n){for(U i=0;i<n;i++)((B*)d)[i]=((const B*)s)[i];}
static U Q(const void*p,U o){return *(U*)((B*)p+o);} static I N(const void*p,U o){return *(I*)((B*)p+o);} static float F(const void*p,U o){return *(float*)((B*)p+o);}
static int eq(const char*a,const char*b){if(!a||!b)return 0;for(int i=0;i<128;i++){if(a[i]!=b[i])return 0;if(!a[i])return 1;}return 0;}
static const char* str(void*p){return (const char*)(Q(p,24)>15?Q(p,0):(U)p);}
static float root(float f){return __builtin_sqrtf(f<0?0:f);} static float absf(float f){return f<0?-f:f;}
static float clamp(float f,float a,float b){return f<a?a:(f>b?b:f);}
typedef struct{float x,y,z;} V; typedef struct{float x,y,z,w;} R;
typedef struct{V p;R r;V scale;} Pose;
static V add(V a,V b){return (V){a.x+b.x,a.y+b.y,a.z+b.z};}static V mul(V a,float s){return (V){a.x*s,a.y*s,a.z*s};}static V mix(V a,V b,float t){return add(mul(a,1-t),mul(b,t));}
static R qm(R a,R b){return (R){a.w*b.x+a.x*b.w+a.y*b.z-a.z*b.y,a.w*b.y-a.x*b.z+a.y*b.w+a.z*b.x,a.w*b.z+a.x*b.y-a.y*b.x+a.z*b.w,a.w*b.w-a.x*b.x-a.y*b.y-a.z*b.z};}
static V rotate(R q,V v){R r=qm(qm(q,(R){v.x,v.y,v.z,0}),(R){-q.x,-q.y,-q.z,q.w});return(V){r.x,r.y,r.z};}
static float sn(float x){while(x>3.14159265f)x-=6.2831853f;while(x< -3.14159265f)x+=6.2831853f;float z=x*x;return x*(1+z*(-.1666666664f+z*(.0083333315f+z*(-.000198409f+z*(.0000027526f+z*(-.0000000239f))))));}
static R norm(R a){float l=root(a.x*a.x+a.y*a.y+a.z*a.z+a.w*a.w);if(l<1e-8f)return(R){0,0,0,1};return(R){a.x/l,a.y/l,a.z/l,a.w/l};}
static R euler(U base,V e){R out;((void*(*)(void*,void*))(base+0x575d20))(&e,&out);return norm(out);}
static float atan2n(U base,float a,float b){return ((float(*)(float,float))(*(U*)(base+0xcf10d0)))(a,b);}
static R slerp(U base,R a,R b,float t){float d=a.x*b.x+a.y*b.y+a.z*b.z+a.w*b.w;if(d<0){b=(R){-b.x,-b.y,-b.z,-b.w};d=-d;}float x=1-t,y=t;if(d<.9995f){float angle=atan2n(base,root(1-d*d),d),den=sn(angle);x=sn((1-t)*angle)/den;y=sn(t*angle)/den;}return norm((R){a.x*x+b.x*y,a.y*x+b.y*y,a.z*x+b.z*y,a.w*x+b.w*y});}
static V toEuler(U base,R q){float y=clamp(2*(q.w*q.y+q.x*q.z),-1,1);if(absf(y)>.999998f)return(V){2*atan2n(base,q.x,q.w)*57.2957795f,y>0?90:-90,0};return(V){atan2n(base,2*(q.w*q.x-q.y*q.z),q.w*q.w-q.x*q.x-q.y*q.y+q.z*q.z)*57.2957795f,((float(*)(float))(*(U*)(base+0xcf10f8)))(y)*57.2957795f,atan2n(base,2*(q.w*q.z-q.x*q.y),q.w*q.w+q.x*q.x-q.y*q.y-q.z*q.z)*57.2957795f};}
// JsonCpp Value: 16 bytes, type low byte at +8. Object/array payload is std::map.
static void* field(void*v,const char*key,I index){if(!v)return 0;int type=N(v,8)&255;if(type!=6&&type!=7)return 0;void*m=(void*)Q(v,0);if(!m||Q(m,8)>1048576)return 0;void*head=(void*)Q(m,0),*node=(void*)Q(head,8);for(int tries=0;node!=head&&tries<64;tries++){const char*k=(const char*)Q(node,32);int compare=0;if(type==6){I idx=N(node,40);compare=index<idx?-1:index>idx;}else{if(!k)return 0;for(int i=0;i<128;i++){B a=key[i],b=k[i];if(a!=b){compare=a<b?-1:1;break;}if(!a)break;}}if(!compare)return(B*)node+48;node=(void*)Q(node,compare<0?0:16);}return 0;}
static double num(void*v,double fallback){if(!v)return fallback;int t=N(v,8)&255;if(t==3)return *(double*)v;if(t==1)return(double)*(long long*)v;if(t==2)return(double)Q(v,0);if(t==5)return *(B*)v!=0;return fallback;}
static V vec(void*v){return(V){(float)num(field(v,0,0),0),(float)num(field(v,0,1),0),(float)num(field(v,0,2),0)};}
static int count(void*v){if(!v||((N(v,8)&255)!=6))return 0;void*m=(void*)Q(v,0);return m&&Q(m,8)<=1048576?(int)Q(m,8):0;}
static const char* jstr(void*v){if(!v||(N(v,8)&255)!=4)return "linear";char*p=(char*)Q(v,0);return p?(N(p,0)<256?p+4:p):"linear";}
static int easingCode(const char*n){int mode=0;const char*p=n;if(n[0]=='e'&&n[1]=='a'&&n[2]=='s'&&n[3]=='e'&&n[4]=='I'&&n[5]=='n'){mode=1;p=n+6;if(p[0]=='O'&&p[1]=='u'&&p[2]=='t'){mode=3;p+=3;}}else if(n[0]=='e'&&n[1]=='a'&&n[2]=='s'&&n[3]=='e'&&n[4]=='O'&&n[5]=='u'&&n[6]=='t'){mode=2;p=n+7;}if(mode&&eq(p,"Quad"))return 4+mode;if(mode&&eq(p,"Cubic"))return 8+mode;if(mode&&eq(p,"Quart"))return 12+mode;if(mode&&eq(p,"Quint"))return 16+mode;if(mode&&eq(p,"Sine"))return 20+mode;if(mode&&eq(p,"Expo"))return 24+mode;if(mode&&eq(p,"Circ"))return 28+mode;if(mode&&eq(p,"Back"))return 32+mode;if(mode&&eq(p,"Bounce"))return 36+mode;if(mode&&eq(p,"Elastic"))return 40+mode;return 0;}
static float math1(U b,U off,float x){return((float(*)(float))(*(U*)(b+off)))(x);}static float pw(U b,float x,float y){return((float(*)(float,float))(*(U*)(b+0xcf10e8)))(x,y);}
static float bounce(float t){if(t<1/2.75f)return 7.5625f*t*t;if(t<2/2.75f){t-=1.5f/2.75f;return 7.5625f*t*t+.75f;}if(t<2.5f/2.75f){t-=2.25f/2.75f;return 7.5625f*t*t+.9375f;}t-=2.625f/2.75f;return 7.5625f*t*t+.984375f;}
static float easeIn(U b,int family,float t){if(t<=0)return 0;if(t>=1)return 1;switch(family){case 1:return t*t;case 2:return t*t*t;case 3:return t*t*t*t;case 4:return t*t*t*t*t;case 5:return 1-math1(b,0xcf10d8,t*1.5707963268f);case 6:return pw(b,2,10*t-10);case 7:return 1-root(1-t*t);case 8:return 2.70158f*t*t*t-1.70158f*t*t;case 9:return 1-bounce(1-t);case 10:return -pw(b,2,10*t-10)*math1(b,0xcf10e0,(t*10-10.75f)*2.0943951024f);}return t;}
static float easing(U b,int code,float t){int family=code/4,mode=code%4;if(!code)return t;if(mode==1)return easeIn(b,family,t);if(mode==2)return 1-easeIn(b,family,1-t);return t<.5f?easeIn(b,family,2*t)*.5f:1-easeIn(b,family,2-2*t)*.5f;}
typedef struct{V p;R r;V tp[16];R tr[16];int tangents;float length,duration,delay,rate;int fromSpeed,ease,stop;} Key;
typedef struct State State;typedef struct{void**vt;State*s;void*type;void*param;I id;I action;} CB;
struct State{U base;void*type;void*param;I id;I active,playing;float distance,speed,total;int loop,keys;Key*key;I keyCapacity;B origin[108];void*identity;void*uiType;I uiId;void*uiParam;void*vt[6];State*next;Pose own;I follower,seen;U trackHash;I withCamera;};
static State state;
static State*members;
static int previewError;
static int parentWarned;
static int previewLogPending,previewLogAction;
static void followParents(U base);
#define TRACK_MEMORY_BUDGET (16u*1024u*1024u)
static int reserveKeys(State*s,int n){
 if(n<2){previewError=1;return 0;}
 if((U)n>TRACK_MEMORY_BUDGET/sizeof(Key)){previewError=2;return 0;}
 if(s->keyCapacity<(I)n){
  Key*keys=((void*(*)(U))(s->base+0xbeb3f4))((U)n*sizeof(Key));
  if(!keys){previewError=3;return 0;}
  if(s->key)((void(*)(void*))(s->base+0xbee866))(s->key);
  s->key=keys;s->keyCapacity=(I)n;
 }
 return 1;
}
static void previewWarning(U base){
 const unsigned short*message=0;
 if(previewError==1)message=L"Animation preview needs at least two valid track keys.";
 if(previewError==2)message=L"Animation preview could not start: the track exceeds the 16 MiB per-track preview memory budget.";
 if(previewError==3)message=L"Animation preview could not allocate memory for this track.";
 if(previewError==4)message=L"Animation preview could not start: a key has more than 16 curve tangents. Other selected valid tracks can still play.";
 if(message)((int(*)(void*,const unsigned short*,const unsigned short*,I))Q((void*)base,0xcf0e18))(0,message,L"Animation preview",0x30);
 previewError=0;
}

static void* instance(State*s,void*type,I id){return ((void*(*)(void*,I))(s->base+0xa1e7e0))(type,id);}
static void* trackParam(State*s,void*inst){U a=Q(inst,0x180),end=Q(inst,0x188);if(end<a||end-a>16*256)return 0;for(;a<end;a+=16){void*p=*(void**)a;if(Q(p,0)==s->base+0xf51d80&&eq(str((B*)p+8),"track"))return p;}return 0;}
static V curveP(Key*a,Key*b,float t){V p[18];p[0]=a->p;for(int i=0;i<a->tangents;i++)p[i+1]=a->tp[i];int n=a->tangents+2;p[n-1]=b->p;for(int k=n-1;k>0;k--)for(int j=0;j<k;j++)p[j]=mix(p[j],p[j+1],t);return p[0];}
static R curveR(State*s,Key*a,Key*b,float t){R p[18];p[0]=a->r;for(int i=0;i<a->tangents;i++)p[i+1]=a->tr[i];int n=a->tangents+2;p[n-1]=b->r;for(int k=n-1;k>0;k--)for(int j=0;j<k;j++)p[j]=slerp(s->base,p[j],p[j+1],t);return p[0];}
static void original(State*s,void*type,I id,B*out){((void*(*)(void*,void*,I))(s->base+0xa18e90))(type,out,id);}
static void render(State*s,void*inst,const B*transform){B saved[108];cp(saved,(B*)inst+0xd8,108);((void(*)(void*,I,const void*))(s->base+0xa18f70))(s->type,s->id,transform);cp((B*)inst+0xd8,saved,108);}
static void clear(State*s){if(s->active){void*inst=instance(s,s->type,s->id);if(inst&&inst==s->identity){B tr[108];original(s,s->type,s->id,tr);render(s,inst,tr);}}s->active=s->playing=0;}
#include "TrackEdits.h"
static int start(State*s,void*type,I id,void*param){clear(s);s->follower=0;s->withCamera=0;void*inst=instance(s,type,id);if(!inst||trackParam(s,inst)!=param)return 0;void*track=field((B*)param+0x78,"track",0);void*arr=field(track,"track",0);int n=count(arr);if(!reserveKeys(s,n))return 0;s->type=type;s->id=id;s->param=param;s->identity=inst;s->keys=n;s->loop=(int)num(field(track,"loop",0),0);s->distance=0;s->total=0;original(s,type,id,s->origin);float packed[32];((void*(*)(void*,void*))(s->base+0xac1080))(s->origin,packed);V baseP={packed[0],packed[1],packed[2]},scale={packed[7],packed[8],packed[9]};R baseQ={packed[3],packed[4],packed[5],packed[6]};
 for(int i=0;i<n;i++){void*v=field(arr,0,i);Key*k=&s->key[i];k->duration=(float)num(field(v,"duration",0),1);k->delay=(float)num(field(v,"delay",0),0);k->rate=(float)num(field(v,"speed",0),1);k->fromSpeed=(int)num(field(v,"durationFromSpeed",0),0);k->ease=easingCode(jstr(field(v,"easing",0)));k->stop=(int)num(field(v,"stop",0),0);if(i&&num(field(v,"inheritDuration",0),0)){k->duration=s->key[i-1].duration;k->rate=s->key[i-1].rate;k->fromSpeed=s->key[i-1].fromSpeed;}V p=vec(field(v,"position",0));p=(V){p.x*scale.x,p.y*scale.y,p.z*scale.z};k->p=add(baseP,rotate(baseQ,p));k->r=qm(baseQ,euler(s->base,vec(field(v,"rotation",0))));void*t=field(v,"tangents",0);k->tangents=count(t);if(k->tangents>16){previewError=4;return 0;}for(int j=0;j<k->tangents;j++){void*tv=field(t,0,j);p=vec(field(tv,"position",0));p=(V){p.x*scale.x,p.y*scale.y,p.z*scale.z};k->tp[j]=add(baseP,rotate(baseQ,p));k->tr[j]=qm(baseQ,euler(s->base,vec(field(tv,"rotation",0))));}}
 for(int i=0;i<n-1;i++){Key*a=&s->key[i],*b=&s->key[i+1];V prev=a->p;float len=0;for(int j=1;j<=32;j++){V p=curveP(a,b,j/32.f),d=add(p,mul(prev,-1));len+=root(d.x*d.x+d.y*d.y+d.z*d.z);prev=p;}if(len<1e-6f){float dot=absf(a->r.x*b->r.x+a->r.y*b->r.y+a->r.z*b->r.z+a->r.w*b->r.w);if(dot<.99999f||a->tangents)len=1;}a->length=len;if(a->fromSpeed)a->duration=len/(a->rate>1e-7f?a->rate:1e-7f);if(a->duration<0)a->duration=0;if(a->delay<0)a->delay=0;s->total+=a->duration+a->delay;}
 s->total+=s->key[n-1].delay>0?s->key[n-1].delay:0;s->trackHash=trackFingerprint(param);s->active=1;return 1;}
static void pose(State*s,void*inst){float d=s->distance;int i=0;while(i<s->keys-2&&d>s->key[i].duration+s->key[i].delay){d-=s->key[i].duration+s->key[i].delay;i++;}Key*a=&s->key[i],*b=&s->key[i+1];float t=a->duration>1e-7f?clamp((d-a->delay)/a->duration,0,1):(d>=a->delay?1:0);t=easing(s->base,a->ease,t);V p=curveP(a,b,t);R q=curveR(s,a,b,t);V e=toEuler(s->base,q);float packed[32];((void*(*)(void*,void*))(s->base+0xac1080))(s->origin,packed);V scale={packed[7],packed[8],packed[9]};s->own=(Pose){p,q,scale};B tr[108];((void*(*)(void*,void*,void*,void*))(s->base+0xac0550))(tr,&p,&e,&scale);render(s,inst,tr);}
static State* member(State*controller,void*type,I id,void*param){State*freeSlot=0;for(State*t=members;t;t=t->next){if(t->type==type&&t->id==id&&t->param==param)return t;if(!t->active&&!freeSlot)freeSlot=t;}if(!freeSlot){freeSlot=((void*(*)(U))(controller->base+0xbeb3f4))(sizeof(State));if(!freeSlot)return 0;volatile B*p=(volatile B*)freeSlot;for(U i=0;i<sizeof(State);i++)p[i]=0;freeSlot->next=members;members=freeSlot;}freeSlot->base=controller->base;freeSlot->speed=controller->speed;return freeSlot;}
#include "ParentHierarchy.h"
static void followParents(U b){followParentHierarchy(b);}
static void cbInvoke(CB*c){previewError=0;parentWarned=0;State*controller=c->s;if(c->action==2){controller->speed=clamp(controller->speed,.01f,100);return;}void*ctx=*(void**)(controller->base+0x11a78f8);if(!ctx)return;void*m=(void*)Q(ctx,0xb8);if(!m)return;U begin=Q(m,0x170),end=Q(m,0x178);if(end<begin||end-begin>16*16384)return;int anyPlaying=0;for(State*t=members;t;t=t->next)if(t->active&&t->playing){for(U a=begin;a<end;a+=16)if(N((void*)a,0)==t->id&&(void*)Q((void*)a,8)==t->type){void*inst=instance(t,t->type,t->id);if(inst&&inst==t->identity){B current[108];original(t,t->type,t->id,current);int moved=0;for(int j=0;j<36;j++)if(current[j]!=t->origin[j])moved=1;if(moved||trackFingerprint(t->param)!=t->trackHash)clear(t);else anyPlaying=1;}}}
previewLogPending=1;previewLogAction=c->action==1?3:(anyPlaying?2:1);for(U a=begin;a<end;a+=16){void*type=(void*)Q((void*)a,8);I id=N((void*)a,0);if(!type||Q(type,0)!=controller->base+0xf57f10)continue;void*inst=instance(controller,type,id);if(!inst)continue;void*param=trackParam(controller,inst);if(!param)continue;if(count(field(field((B*)param+0x78,"track",0),"track",0))<2){ParentActor a={0};a.inst=inst;parentParams(controller->base,&a);if(a.child||*a.name)continue;}State*t=member(controller,type,id,param);if(!t)continue;int changed=0;if(t->active){B tr[108];original(t,type,id,tr);for(int i=0;i<36;i++)if(tr[i]!=t->origin[i])changed=1;}if(t->active&&trackFingerprint(param)!=t->trackHash)changed=1;if(c->action==0&&!anyPlaying&&t->active&&!t->playing&&!t->loop&&t->total>0&&t->distance>=t->total-.00001f)changed=1;if(c->action==1||!t->active||t->type!=type||t->id!=id||t->param!=param||changed){if(!start(t,type,id,param))continue;}t->speed=controller->speed;if(c->action==1){t->playing=0;t->distance=0;}else t->playing=!anyPlaying;pose(t,inst);}followParents(controller->base);previewWarning(controller->base);}

static void* cbCopy(CB*c,void*out){cp(out,c,sizeof(CB));return out;}static void* cbType(CB*c){return(void*)(c->s->base+0x10e7870);}static void cbDestroy(CB*c,B deallocate){if(deallocate)((void(*)(void*))(c->s->base+0xbee866))(c);}static void* cbTarget(CB*c,const void*t){return 0;}
static void init(U base){state.base=base;if(!state.speed)state.speed=1;state.vt[0]=cbCopy;state.vt[1]=cbCopy;state.vt[2]=cbInvoke;state.vt[3]=cbType;state.vt[4]=cbDestroy;state.vt[5]=cbTarget;}
EXPORT void PreviewUI(void*param,void*ui,void*ref,U base){
 init(base);State*s=&state;
 int trackAnchor=eq(str((B*)param+8),"track");
 int childAnchor=eq(str((B*)param+8),"parentedKinematic");
 if(!trackAnchor&&!childAnchor)return;
 void*ctx=*(void**)(base+0x11a78f8);if(!ctx)return;void*m=(void*)Q(ctx,0xb8);if(!m)return;
 U begin=Q(m,0x170),end=Q(m,0x178);if(end<begin||end-begin>16*16384)return;
 int found=0,ownerFound=0,ownerChild=0,onlyChildren=1;
 for(U a=begin;a<end;a+=16){
  void*type=(void*)Q((void*)a,8);if(!type||Q(type,0)!=base+0xf57f10)continue;
  void*inst=instance(s,type,N((void*)a,0));if(!inst)continue;
  void*p=trackParam(s,inst);ParentActor info={0};info.inst=inst;parentParams(base,&info);
  if(p&&count(field(field((B*)p+0x78,"track",0),"track",0))>=2){found=1;if(!info.child)onlyChildren=0;}
  U x=Q(inst,0x180),z=Q(inst,0x188);
  if(z>=x&&z-x<=16*256)for(;x<z;x+=16)if((void*)Q((void*)x,0)==param){ownerFound=1;ownerChild=info.child;}
 }
 if(!found)return;
 // A native child can hide its Track subtree while retaining all saved keys.
 // Anchor its controls to the visible parent selector, without adding a second
 // set if the Track subtree is drawn as well. Root controls stay on Track.
 if(trackAnchor&&(ownerFound?ownerChild:onlyChildren))return;

const char*labels[2]={"Animation: Play / Stop selected","Animation: Reset selected"};for(I i=0;i<2;i++){CB cb={s->vt,s,0,0,0,i};B fn[64]={0};*(void**)(fn+56)=&cb;((void*(*)(void*,const char*,void*,void*,U,I,I))(base+0x92ec60))(ui,labels[i],0,fn,*(U*)(base+0xdd00d8),0,0);}
CB cb={s->vt,s,0,0,0,2};B fn[64]={0};*(void**)(fn+56)=&cb;((void*(*)(void*,const char*,float*,float,float,U,U,U,B,void*))(base+0x8fa930))(ui,"Preview speed",&s->speed,.01f,100.f,0,0,*(U*)(base+0xdd00d8),0,fn);}
static void tickMember(State*s,void*type,float dt,U base){if(!s->active||s->follower||s->type!=type)return;void*context=*(void**)(base+0x11a78f8);if(!context)return;void*manager=(void*)Q(context,0xb8);if(!manager||(void*)Q(manager,0x88)!=type){s->active=s->playing=0;return;}void*inst=instance(s,type,s->id);if(!inst||inst!=s->identity||trackParam(s,inst)!=s->param){s->active=s->playing=0;return;}
 B originalNow[108];original(s,type,s->id,originalNow);for(int i=0;i<36;i++)if(originalNow[i]!=s->origin[i]){clear(s);return;}
 if(trackFingerprint(s->param)!=s->trackHash){int resume=s->playing;if(!start(s,type,s->id,s->param))return;s->playing=resume;previewLogPending=1;previewLogAction=5;}
 int wasPlaying=s->playing;
 if(s->playing){float previous=s->distance;s->distance+=clamp(dt,0,.25f)*s->speed;float boundary=0;for(int k=0;k<s->keys-1;k++){boundary+=s->key[k].duration+s->key[k].delay;if(s->key[k+1].stop&&previous<boundary&&s->distance>=boundary){s->distance=boundary;s->playing=0;break;}}if(s->distance>=s->total){if(s->loop&&s->playing&&s->total>1e-6f)while(s->distance>=s->total)s->distance-=s->total;else{s->distance=s->total;s->playing=0;}}}if(wasPlaying&&!s->playing){previewLogPending=1;previewLogAction=4;}pose(s,inst);}
static float cameraElapsed;
static int cameraLinked;
EXPORT void PreviewTick(void*type,float dt,U base){init(base);
 if(cameraLinked)cameraElapsed+=clamp(dt,0,.25f)*state.speed;
 for(State*s=members;s;s=s->next){s->speed=state.speed;tickMember(s,type,dt,base);}followParents(base);}
EXPORT void* PreviewDiagnostics(void){return members;}
int DllMainCRTStartup(void*a,unsigned int b,void*c){return 1;}

void* memset(void*p,int v,U n){volatile B*d=(volatile B*)p;for(U i=0;i<n;i++)d[i]=(B)v;return p;}
void* memcpy(void*p,const void*s,U n){volatile B*d=(volatile B*)p;const volatile B*a=(const volatile B*)s;for(U i=0;i<n;i++)d[i]=a[i];return p;}
int _fltused = 0;

// Linked into the existing Preview module. CameraWindow consumes a one-frame
// pose request. Nothing below writes to the authored transforms or parameters.
typedef struct {V p; R r; float fov,time; int ease;} ShotKey;
typedef struct {U type,head,stamp;I selected,count,index,playing,hold,open;float t;ShotKey keys[67];} Shot;
static Shot shot;
static void *shotVt[6];
static void* selectedNode(U b,I *id){
 void*ctx=*(void**)(b+0x11a78f8);if(!ctx)return 0;
 void*m=(void*)Q(ctx,0xb8);if(!m)return 0;
 U a=Q(m,0x170),end=Q(m,0x178);if(!a||end-a!=16)return 0;
 void*type=(void*)Q((void*)a,8);if(!type||Q(type,0)!=b+0xf59d80)return 0;
 *id=N((void*)a,0);return type;
}
static int readShotKey(U b,void*n,ShotKey*k){
 if(!n||!Q(n,0))return 0;
 U x=Q(n,0x138),z=Q(n,0x140);if(!x||z<x||z-x>16*128||(z-x)%16)return 0;
 int fields=0;k->fov=60;k->ease=-1;
 for(;x<z;x+=16){
  void*p=*(void**)x;if(!p||Q(p,0)!=b+0xf51b30)continue;
  const char*name=str((B*)p+8);float f=F(p,0x70);
  if(!(f>=-1e8f&&f<=1e8f))return 0;

  if(eq(name,"seconds")){k->time=clamp(f,.1f,60);fields|=2;}
  if(eq(name,"fov"))k->fov=clamp(f,10,170);
 }
 if(!(fields&2))return 0;
 struct {char name[16];U size,cap;} tag={"CUTSCENE_KEY",12,15};
 if(!((B(*)(void*,void*))(b+0xa723a0))(n,&tag))return 0;
 B pose[160]={0};
 ((void*(*)(void*,void*))(b+0xac1080))((B*)n+16,pose);
 cp(&k->p,pose,12);cp(&k->r,pose+12,16);return 1;
}
static int shotLoad(U b,void*type,I id,int play){
  shot.count=0;
  void*n=((void*(*)(void*,I))(b+0xa6f540))(type,id);
  ShotKey k={0};if(!readShotKey(b,n,&k))return 0;
  void*arr=0;
  I start=0,end=0;int mode=easingCode("easeInOutSine");
  for(U x=Q(n,0x138);x<Q(n,0x140);x+=16){
   void*p=*(void**)x;
   if(p&&Q(p,0)==b+0xf51d80&&eq(str((B*)p+8),"track")){
    arr=field(field((B*)p+0x78,"track",0),"track",0);
   }else if(p&&Q(p,0)==b+0xf51ae0){
    if(eq(str((B*)p+8),"startAtNode"))start=*((B*)p+0x70)!=0;
    if(eq(str((B*)p+8),"endAtNode"))end=*((B*)p+0x70)!=0;
   }else if(p&&Q(p,0)==b+0xf51a90&&eq(str((B*)p+8),"nodeEasing")){
    const char*name=str((B*)p+0x70);
    if(name&&name[0])mode=easingCode(name);
   }
  }
  I len=count(arr);
  if(len>64)return 0;
  ShotKey from=k;from.ease=mode;
  if((start||end)&&play){
   // The main viewport stores a render camera. Undo CameraWindow's +90 X correction.
   void*ctx=*(void**)(b+0x11a78f8);

   cp(&from.p,(B*)ctx+0x58,12);cp(&from.r,(B*)ctx+0x48,16);
   from.r=norm(qm(from.r,(R){-.70710678f,0,0,.70710678f}));
   float angle=F(ctx,0x30);
   if(angle>=10&&angle<=170)from.fov=angle;
   if(start)shot.keys[shot.count++]=from;
  }
  if(!len||start){k.ease=mode;shot.keys[shot.count++]=k;}
  for(I t=0;t<len;t++){
   void*v=field(arr,0,t);ShotKey f=k;
   V delta=vec(field(v,"position",0));
   delta=(V){delta.x*F(n,0x28),delta.y*F(n,0x2c),delta.z*F(n,0x30)};
   f.p=add(k.p,rotate(k.r,delta));
   f.r=qm(k.r,euler(b,vec(field(v,"rotation",0))));
   f.ease=easingCode(jstr(field(v,"easing",0)));
   f.time=clamp((float)num(field(v,"duration",0),k.time),.1f,60);
   if(num(field(v,"overrideFOV",0),0))f.fov=clamp((float)num(field(v,"FOV",0),k.fov),10,170);
   // An identical first key owns the next segment's timing, without a second hold.
   if(start&&!t&&absf(delta.x)+absf(delta.y)+absf(delta.z)<.0001f&&absf(f.fov-k.fov)<.001f&&
      absf(f.r.x*k.r.x+f.r.y*k.r.y+f.r.z*k.r.z+f.r.w*k.r.w)>.999999f){
    shot.keys[shot.count-1]=f;
   }else shot.keys[shot.count++]=f;
  }
  if(play&&end){
   ShotKey*last=&shot.keys[shot.count-1];last->time=k.time;last->ease=mode;
   shot.keys[shot.count++]=from;
  }
  return shot.count>0;
}
static void*shotManager(U b){
 void*ctx=(void*)Q((void*)b,0x11a78f8);return ctx?(void*)Q(ctx,0xb8):0;
}
static void*shotOwner;
static int shotGroup;
static void groupTracks(U b,int play,int reset){
 void*m=shotManager(b);void*type=m?(void*)Q(m,0x88):0;
 if(!type||Q(type,0)!=b+0xf57f10)return;
 if(!play){
  for(State*t=members;t;t=t->next){
   if(!t->withCamera)continue;
   t->playing=0;
   if(reset){
    t->withCamera=0;
    if(t->active&&t->type==type&&instance(t,type,t->id)==t->identity)clear(t);
   }
  }
  if(reset)followParents(b);
  return;
 }
 void*head=(void*)Q(type,0x70);U left=Q(type,0x78);
 if(!head||left>1048576)return;
 for(void*node=(void*)Q(head,0);node&&node!=head&&left;node=(void*)Q(node,0),--left){
  I id=N(node,16);void*inst=(B*)node+24;
  void*param=trackParam(&state,inst);if(!param)continue;
  if(count(field(field((B*)param+0x78,"track",0),"track",0))<2)continue;
  State*t=member(&state,type,id,param);
  if(!t||!start(t,type,id,param))continue;
  t->speed=state.speed;t->playing=1;t->withCamera=1;pose(t,inst);
 }
 followParents(b);
}
static void shotClick(CB*c){
 U b=c->s->base;I id=0;void*type=selectedNode(b,&id);
 if(!type)return;
 int reset=c->action==1,group=c->action==2;
 cameraLinked=0;cameraElapsed=0;cameraFrames=0;
 if(!reset&&((shot.playing&&group==shotGroup)||(group&&shotGroup))){
  if(shotGroup)groupTracks(b,0,0);
  shot.playing=0;shot.hold=1;shotGroup=0;return;
 }
 groupTracks(b,0,1);shotGroup=0;
 shot.playing=shot.hold=0;
 if(!shotLoad(b,type,id,!reset))return;
 shotOwner=shotManager(b);
 shot.type=(U)type;shot.head=Q(type,24);shot.selected=id;
 shot.index=0;shot.t=0;shot.stamp=0;shot.open=1;
 shot.playing=!reset&&shot.count>1;shot.hold=!shot.playing;
 if(group){shotGroup=1;groupTracks(b,1,0);cameraLinked=shot.playing;}
}
EXPORT void ShotUI(void*param,void*ui,void*ref,U b){
 if(!param||!eq(str((B*)param+8),"seconds"))return;
 I id=0;void*type=selectedNode(b,&id);if(!type)return;
 void*n=((void*(*)(void*,I))(b+0xa6f540))(type,id);
 ShotKey key={0};if(!readShotKey(b,n,&key))return;
 init(b);cp(shotVt,state.vt,sizeof(shotVt));shotVt[2]=shotClick;
 const char*labels[3]={"Camera: Play / Stop","Camera: Reset","Camera + all kinematics: Play / Stop"};
 for(I i=0;i<3;i++){
  CB cb={shotVt,&state,0,0,0,i};B fn[64]={0};*(void**)(fn+56)=&cb;
  ((void*(*)(void*,const char*,void*,void*,U,I,I))(b+0x92ec60))(ui,labels[i],0,fn,*(U*)(b+0xdd00d8),0,0);
 }
}
static ShotKey shotSample(U b,float dt){
 ShotKey a=shot.keys[shot.index];
 if(shot.playing){
  shot.t+=dt;
  while(shot.t>=a.time){
   shot.t-=a.time;a=shot.keys[++shot.index];
   if(shot.index+1>=shot.count){shot.playing=0;shot.hold=1;break;}
  }
 }
 if(shot.index+1<shot.count){
  ShotKey z=shot.keys[shot.index+1];float u=shot.t/a.time;u=a.ease<0?u*u*(3-2*u):easing(b,a.ease,u);
  a.p=mix(a.p,z.p,u);a.r=slerp(b,a.r,z.r,u);a.fov=clamp(a.fov+(z.fov-a.fov)*u,10,170);
 }
 return a;
}
EXPORT void ShotFrame(void*w,U b){
 I id=0;void*type=selectedNode(b,&id);
 ShotKey k={0};
 // Playback uses copied keys and never dereferences a deselected node.
 if(shotOwner!=shotManager(b)){
  cameraLinked=0;shot.playing=shot.hold=shotGroup=0;shotOwner=shotManager(b);shot.open=1;
 }
 if(type&&!shotGroup&&(shot.type!=(U)type||shot.selected!=id||shot.head!=Q(type,24))){
  if(shotGroup)groupTracks(b,0,1);
  shot.playing=shot.hold=shotGroup=0;shot.type=(U)type;shot.selected=id;shot.head=Q(type,24);shot.open=1;
 }
 if(shot.playing||shot.hold){
  if(!type&&!shot.playing&&!shotGroup)return;
  U now=0;((void*(*)(U*))(b+0x1bdd10))(&now);
  float dt=shot.stamp&&now>=shot.stamp?(float)(now-shot.stamp)*1e-9f:0;
  shot.stamp=now;
  // Consume the same simulation steps as the kinematics, once per camera draw.
  if(cameraLinked){dt=cameraElapsed;cameraElapsed=0;}
  k=shotSample(b,dt);
  if(shotGroup){
   ++cameraFrames;
   if(cameraFrames==1||cameraFrames==30||cameraFrames==120||(cameraLinked&&!shot.playing)){
    cameraKeys=shot.count;cameraIndex=shot.index;cameraMs=(I)(shot.t*1000);cameraFov=(I)(k.fov*100);
    previewLog(b,0);cameraKeys=0;
   }
   if(!shot.playing)cameraLinked=0;
  }
 }else{
  if(!type)return;
  void*n=((void*(*)(void*,I))(b+0xa6f540))(type,id);
  if(!readShotKey(b,n,&k))return;
 }
 B*win=(B*)w;
 if(shot.open){win[0x20]=0;shot.open=0;}
 cp(win+0x24,&k.p,12);cp(win+0x30,&k.r,16);cp(win+0x40,&k.fov,4);
 // 0x44 selects orthographic mode. Perspective takes the vertical FOV in degrees.
 win[0x44]=0;win[0x22]=1;
}
