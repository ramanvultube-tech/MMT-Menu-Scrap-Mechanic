// Bounded local diagnostics: actions/link changes only, never per-frame spam.
static char previewLogBuffer[16000];static I previewLogLength;
static void logText(const char*s){for(I i=0;s&&s[i]&&i<512&&previewLogLength<15990;i++){B c=(B)s[i];previewLogBuffer[previewLogLength++]=c<32?' ':c;}}
static void logNumber(U v){char digits[24];I n=0;do{digits[n++]=(char)('0'+v%10);v/=10;}while(v&&n<24);while(n&&previewLogLength<15990)previewLogBuffer[previewLogLength++]=digits[--n];}
static void logNewline(void){if(previewLogLength<15990){previewLogBuffer[previewLogLength++]='\r';previewLogBuffer[previewLogLength++]='\n';}}
static I cameraFrames,cameraKeys,cameraMs,cameraFov,cameraIndex;
static void previewLog(U b,I n){
 typedef unsigned short W;
 void*kernel=((void*(*)(const W*))Q((void*)b,0xcf04a0))(L"kernel32.dll");if(!kernel)return;
 void*(*lookup)(void*,const char*)=(void*)Q((void*)b,0xcf06c8);
 void*env=lookup(kernel,"GetEnvironmentVariableW");if(!env)return;
 static W path[1024];I len=((I(*)(const W*,W*,I))env)(L"LOCALAPPDATA",path,1024);if(!len||len>900)return;
 const W*folder=L"\\SMTileMakerMod";for(I i=0;folder[i];i++)path[len++]=folder[i];path[len]=0;
 void*mkdir=lookup(kernel,"CreateDirectoryW");if(mkdir)((int(*)(const W*,void*))mkdir)(path,0);
 const W*file=L"\\AnimationPreview.log";for(I i=0;file[i];i++)path[len++]=file[i];path[len]=0;
 void*create=lookup(kernel,"CreateFileW"),*write=lookup(kernel,"WriteFile"),*close=lookup(kernel,"CloseHandle");
 if(!create||!write||!close)return;
 void*handle=((void*(*)(const W*,I,I,void*,I,I,void*))create)(path,132,3,0,4,128,0);
 if(handle==(void*)-1)return;
 void*size=lookup(kernel,"GetFileSizeEx");U bytes=0;
 if(size&&((int(*)(void*,U*))size)(handle,&bytes)&&bytes>1024u*1024u){
  ((int(*)(void*))close)(handle);
  handle=((void*(*)(const W*,I,I,void*,I,I,void*))create)(path,132,3,0,2,128,0);
  if(handle==(void*)-1)return;
 }
 previewLogLength=0;
 void*time=lookup(kernel,"GetLocalTime");
 if(time){W t[8];((void(*)(W*))time)(t);logNumber(t[0]);logText("-");logNumber(t[1]);logText("-");logNumber(t[3]);logText(" ");logNumber(t[4]);logText(":");logNumber(t[5]);logText(":");logNumber(t[6]);logText(" ");}
 if(cameraKeys){
  logText("[Camera] keys=");logNumber(cameraKeys);logText(" frame=");logNumber(cameraFrames);
  logText(" index=");logNumber(cameraIndex);logText(" segment_ms=");logNumber(cameraMs);
  logText(" fov_x100=");logNumber(cameraFov);logNewline();
  goto flushLog;
 }
 logText("[Preview] ");logText(previewLogPending?(previewLogAction==1?"play":previewLogAction==2?"pause":previewLogAction==3?"reset":previewLogAction==5?"track changed":"track stopped"):"links changed");logNewline();
 void*ctx=(void*)Q((void*)b,0x11a78f8);void*m=ctx?(void*)Q(ctx,0xb8):0;
 if(m){U a=Q(m,0x170),end=Q(m,0x178);if(end>=a&&end-a<=16*16384)for(I i=0;a<end&&i<64;a+=16,i++){
  logText(" selected id=");logNumber(N((void*)a,0));void*t=(void*)Q((void*)a,8);U vt=t?Q(t,0):0;logText(" type_rva=");logNumber(vt>=b?vt-b:0);logNewline();
 }}
 I active=0;for(State*s=members;s&&active<64;s=s->next)if(s->active&&!s->follower){
  active++;logText(" active id=");logNumber(s->id);logText(" keys=");logNumber(s->keys);logText(" playing=");logNumber(s->playing);logText(" time_ms=");logNumber((U)(s->distance*1000));logText(" total_ms=");logNumber((U)(s->total*1000));logNewline();
 }
 for(I i=0;i<n&&i<64;i++){
  ParentActor*a=&parentActors[i];logText(" id=");logNumber(a->id);logText(" name=\"");logText(a->name);logText("\" rootName=\"");logText(a->rootName);logText("\" parentName=\"");logText(a->parentName);logText("\" status=");
  const char*status=a->problem==1?"missing/ambiguous root":a->problem==2?"missing/ambiguous parent":a->problem==3?"self parent":a->problem==4?"invalid ancestor":a->problem==5?"cycle":a->child?"linked":"root";
  logText(status);logText(" driven=");logNumber(a->driven);
  if(a->s&&!a->s->follower){logText(" keys=");logNumber(a->s->keys);logText(" playing=");logNumber(a->s->playing);logText(" time_ms=");logNumber((U)(a->s->distance*1000));logText(" total_ms=");logNumber((U)(a->s->total*1000));}
  logNewline();
 }
 flushLog: ; I written=0;((int(*)(void*,const void*,I,I*,void*))write)(handle,previewLogBuffer,previewLogLength,&written,0);((int(*)(void*))close)(handle);
}
