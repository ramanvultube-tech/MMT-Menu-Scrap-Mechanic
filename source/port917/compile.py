from MapNative import *
import subprocess,os
stage=S/"tile"
modules=[p.stem for p in stage.glob("*.c")]
zig=os.environ.get("ZIG","zig")
env=dict(os.environ);env.update(ZIG_LOCAL_CACHE_DIR=str(S/'.zig-cache'),ZIG_GLOBAL_CACHE_DIR=str(S/'.zig-global-cache'))
for name in modules+['WorldTools']:
 if name=='WorldTools':stage=S/'world'
 args=[str(zig),'cc','-target','x86_64-windows-gnu','-O2','-shared','-ffreestanding','-fno-stack-protector','-fno-builtin','-fno-math-errno','-mno-stack-arg-probe','-nostdlib','-Wl,--entry,DllMainCRTStartup','-Wl,--image-base,0x180000000',name+'.c','-o',name+'.dll']
 subprocess.run(args,cwd=stage,env=env,check=True)
 dll=pefile.PE(str(stage/(name+'.dll')));assert not getattr(dll,'DIRECTORY_ENTRY_IMPORT',[]),name
 print('Compiled isolated',name,'module; no external DLL imports',flush=True)
