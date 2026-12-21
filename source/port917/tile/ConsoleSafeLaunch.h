// Console helpers must not inherit/hide the editor's existing debug console.
static int MMTLaunchNoConsole(U image,U moduleSlot,U procSlot,const W*exe,const W*args){
 void*kernel=((void*(*)(const W*))Q((void*)image,moduleSlot))(L"kernel32.dll");
 if(!kernel)return 0;
 void*(*lookup)(void*,const char*)=(void*)Q((void*)image,procSlot);
 void*create=lookup(kernel,"CreateProcessW");void*close=lookup(kernel,"CloseHandle");
 if(!create||!close)return 0;
 static W command[4096];I count=0;command[count++]='"';
 const W*p=exe;while(*p){if(count>=4090)return 0;command[count++]=*p++;}
 command[count++]='"';command[count++]=' ';
 p=args;while(*p){if(count>=4095)return 0;command[count++]=*p++;}command[count]=0;
 B startup[104],process[24];
 for(I i=0;i<104;i++)((volatile B*)startup)[i]=0;
 for(I i=0;i<24;i++)((volatile B*)process)[i]=0;
 *(I*)startup=104;
 int ok=((int(*)(const W*,W*,void*,void*,int,I,void*,const W*,void*,void*))create)(exe,command,0,0,0,0x08000000,0,0,startup,process);
 if(ok){((int(*)(void*))close)((void*)Q(process,0));((int(*)(void*))close)((void*)Q(process,8));}
 return ok;
}
