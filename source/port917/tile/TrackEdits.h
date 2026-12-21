static U hashBytes(U h,const void*p,U n){for(U i=0;i<n;i++){h^=((const B*)p)[i];h*=1099511628211ull;}return h;}
static U hashJson(U h,void*v,I depth,U*budget){
 if(!v||depth>32||!*budget)return h;(*budget)--;
 I t=N(v,8)&255;h=hashBytes(h,&t,sizeof(t));
 if(t==1||t==2||t==3)return hashBytes(h,v,8);
 if(t==5)return hashBytes(h,v,1);
 if(t==4){
  char*p=(char*)Q(v,0);if(!p)return h;
  if(N(v,8)&256){I n=N(p,0);return hashBytes(h,p+4,n<65536?n:65536);}
  U n=0;while(n<65536&&p[n])n++;return hashBytes(h,p,n);
 }
 if(t!=6&&t!=7)return h;
 void*m=(void*)Q(v,0);if(!m)return h;U n=Q(m,8);h=hashBytes(h,&n,8);
 if(n>1048576)return h;
 void*head=(void*)Q(m,0);void*node=(void*)Q(head,8);while(node!=head&&(void*)Q(node,0)!=head)node=(void*)Q(node,0);
 for(U i=0;node!=head&&i<n&&*budget;i++){
  if(t==6)h=hashBytes(h,(B*)node+40,4);
  else{const char*k=(const char*)Q(node,32);if(k){U z=0;while(z<4096&&k[z])z++;h=hashBytes(h,k,z);}}
  h=hashJson(h,(B*)node+48,depth+1,budget);
  void*right=(void*)Q(node,16);
  if(right!=head){node=right;while((void*)Q(node,0)!=head)node=(void*)Q(node,0);}
  else{void*up=(void*)Q(node,8);while(up!=head&&node==(void*)Q(up,16)){node=up;up=(void*)Q(up,8);}node=up;}
 }
 return h;
}
static U trackFingerprint(void*param){U budget=4u*1024u*1024u;return hashJson(14695981039346656037ull,(B*)param+0x78,0,&budget);}
