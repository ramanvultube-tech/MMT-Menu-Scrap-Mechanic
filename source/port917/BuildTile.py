"""Build all remaining MMT Tile features from fresh 1.1 originals, in isolation.
No installed game/menu files are written. No retired VT feature payload is linked.
"""
from MapNative import *
from MapData import reference
from keystone import Ks,KS_ARCH_X86,KS_MODE_64
stage=S/'tile';original=(S/'originals/TileEditor.exe').read_bytes();p=pefile.PE(data=original)
assert hashlib.sha256(original).hexdigest()=='869822b6d73fc3010dceca2cfc9f757c713e55e95eb821d820058f751ccefab2'
base=p.OPTIONAL_HEADER.ImageBase;rva=p.OPTIONAL_HEADER.SizeOfImage;sec=p.sections[-1];raw=sec.PointerToRawData+rva-sec.VirtualAddress
ks=Ks(KS_ARCH_X86,KS_MODE_64);payload=bytearray();newrel=[];ranges=[];newrows=[];symbols={};modules={};exports={}
hooks={3945776: 3956864, 9674429: 9702275, 9679915: 9707979, 9828736: 9860800, 10212257: 10245265, 10217886: 10250798, 10222597: 10255717, 10334386: 10368338, 10334922: 10368874, 10539229: 10644621, 10539342: 10644734, 10539587: 10644979, 10541114: 10646506, 10541209: 10646601, 10541457: 10646849, 10542507: 10647899, 10542617: 10648009, 10542714: 10648106, 10542878: 10648270, 16025040: 16106048}
mapping={0xcdde90:0xcf0ea0,0xa9b3d0:0xab20e0,0xa9bd70:0xab2a80}
new=Image(S/"originals/TileEditor.exe")
for name in ['Preview','CustomTile','PivotWarning','TileLauncher','FastLoad','LevelBrush','Favourites']:
 payload.extend(bytes(-len(payload)%4096));at=rva+len(payload);d=pefile.PE(str(stage/(name+'.dll')))
 assert not getattr(d,'DIRECTORY_ENTRY_IMPORT',[])
 data=bytearray(d.get_memory_mapped_image());modules[name]=at;exports[name]={e.name.decode():at+e.address for e in d.DIRECTORY_ENTRY_EXPORT.symbols}
 for block in getattr(d,'DIRECTORY_ENTRY_BASERELOC',[]):
  for e in block.entries:
   if not e.type:continue
   assert e.type==10
   value=struct.unpack_from('<Q',data,e.rva)[0];struct.pack_into('<Q',data,e.rva,value-d.OPTIONAL_HEADER.ImageBase+base+at);newrel.append((at+e.rva,10))
 for entry in getattr(d,'DIRECTORY_ENTRY_EXCEPTION',[]):
  u=entry.struct;assert d.get_data(u.UnwindData,1)[0]>>3==0
  newrows.append((at+u.BeginAddress,at+u.EndAddress,at+u.UnwindData))
 payload.extend(data)

def emit(name,source,parent=None,pushes=0):
 payload.extend(bytes(-len(payload)%16));at=rva+len(payload)
 code=bytearray(ks.asm(source(at)if callable(source)else source,addr=base+at)[0])
 for sentinel,target in constants.items():
  needle=struct.pack('<I',sentinel);start=0
  while True:
   i=code.find(needle,start)
   if i<0:break
   struct.pack_into('<i',code,i,target-(at+i+4));start=i+4
 symbols[name]=at;payload.extend(code)
 if parent:ranges.append((at,at+len(code),parent,pushes))
 return at

def size(name):
 at=symbols[name];nexts=sorted([v for v in symbols.values()if v>at]+[rva+len(payload)])
 return nexts[0]-at

def asm(source,at):return bytes(ks.asm(source,addr=base+at)[0])
def baselea(reg,at):return f'lea {reg},[rip+0];sub {reg},{at+7}'
def unwind(name,codes):
 payload.extend(bytes(-len(payload)%4));at=rva+len(payload);payload.extend(bytes(codes));fn=symbols[name];newrows.append((fn,fn+lengths[name],at))
constants={}
# Original sentinel box data must be byte-identical across the update.
for a,b,sentinel in [(0x9f3215,0xa0d0f5,0x71111111),(0x9f3220,0xa0d100,0x72222222),(0x9f322d,0xa0d10d,0x73333333)]:
 na=reference(new,next(i for i in new.code(new.containing(b))if i[0]-base==b))
 constants[sentinel]=na

ui=emit('PreviewUI',lambda a:f'push rcx;push rdx;push r8;push r9;sub rsp,0x28;'+baselea('r9',a+10)+f';call {base+exports["Preview"]["PreviewUI"]};add rsp,0x28;pop r9;pop r8;pop rdx;pop rcx;jmp {base+0x99c160}')
ui_len=rva+len(payload)-ui
tick=emit('PreviewTick',lambda a:f'push rcx;push rdx;push r8;push r9;sub rsp,0x38;movups xmmword ptr[rsp+0x20],xmm1;call {base+0xa19d00};mov rcx,qword ptr[rsp+0x50];movups xmm1,xmmword ptr[rsp+0x20];'+baselea('r8',a+36)+f';call {base+exports["Preview"]["PreviewTick"]};add rsp,0x38;pop r9;pop r8;pop rdx;pop rcx;ret')
# Calculate LEA displacements from actual assembled instructions, avoiding offsets.
for name,reg in [('PreviewUI','r9'),('PreviewTick','r8')]:
 at=symbols[name]
 for ins in cs.disasm_lite(payload[at-rva:],base+at):
  if ins[2]=='lea'and ins[3]==f'{reg}, [rip]':
   offset=ins[0]-base-rva;struct.pack_into('<i',payload,offset+3,-(ins[0]-base+7));
   # baselea's subtraction is redundant after fixing the LEA; NOP it.
   after=offset+7;nxt=next(cs.disasm_lite(payload[after:after+10],base+rva+after));assert nxt[2]=='sub'and nxt[3].startswith(reg+',');payload[after:after+nxt[1]]=b'\x90'*nxt[1];break
  if ins[2]=='ret':break
tick_len=rva+len(payload)-tick
lengths={'PreviewUI':ui_len,'PreviewTick':tick_len}
unwind('PreviewUI',[1,10,5,0,10,0x42,6,2,4,2,2,2,1,2,0,0]);unwind('PreviewTick',[1,10,5,0,10,0x62,6,2,4,2,2,2,1,2,0,0])

for nm,reg,orig in [('ShotUI','r9',0x9a32c0),('ShotFrame','rdx',0xaa7c40)]:
 at=emit(nm,lambda a:f'push rcx;push rdx;push r8;push r9;sub rsp,0x28;'+baselea(reg,a+10)+f';call {base+exports["Preview"][nm]};add rsp,0x28;pop r9;pop r8;pop rdx;pop rcx;jmp {base+orig}')
 lengths[nm]=rva+len(payload)-at
 unwind(nm,[1,10,5,0,10,0x42,6,2,4,2,2,2,1,2,0,0])
ctor=emit('CustomCtor',lambda a:baselea('r8',a)+f';jmp {base+exports["CustomTile"]["CustomCtor"]}')
launcher=emit('TileLauncher',lambda a:baselea('rdx',a)+f';jmp {base+exports["TileLauncher"]["CreateTestToolbar"]}')
favourites=emit('Favourites',lambda a:baselea('r8',a)+f';jmp {base+exports["Favourites"]["FavouritesChanged"]}')
for name,module,entry,site in [('PivotTrampoline','PivotWarning','PivotWarning',hooks[0x95f980]),('FastTrampoline','FastLoad','FastHash',hooks[0x3c3530])]:
 assert p.get_data(site,5)==bytes.fromhex('48895c2408'if name.startswith('Pivot')else'48895c2418')
 tramp=emit(name,lambda a:('mov qword ptr[rsp+8],rbx;'if name.startswith('Pivot')else'mov qword ptr[rsp+0x18],rbx;')+f'jmp {base+site+5}')
 emit(module+'Entry',lambda a:baselea('r8',a)+f';lea r9,[rip+0];jmp {base+exports[module][entry]}')
 at=symbols[module+'Entry'];code=payload[at-rva:];ins=list(cs.disasm_lite(code,base+at));lea=next(i for i in ins if i[2]=='lea'and i[3].startswith('r9,'));off=lea[0]-base-rva;struct.pack_into('<i',payload,off+3,tramp-(lea[0]-base+7))
levelui=emit('LevelRows',lambda a:'sub rsp,0x28;mov r8,rsi;'+baselea('rdx',a+7)+f';call {base+exports["LevelBrush"]["LevelRows"]};add rsp,0x28;ret')
lengths['LevelRows']=rva+len(payload)-levelui
leveltarget=emit('LevelTarget',lambda a:'sub rsp,0x28;'+baselea('rax',a+4)+f';mov qword ptr[rsp+0x20],rax;call {base+exports["LevelBrush"]["LevelTarget"]};add rsp,0x28;ret')
lengths['LevelTarget']=rva+len(payload)-leveltarget
for name in ['LevelRows','LevelTarget']:unwind(name,[1,4,1,0,4,0x42,0,0])
dispatchsite=hooks[0x939ebd];native=list(cs.disasm_lite(p.get_data(dispatchsite,8),base+dispatchsite));assert native[0][2:] == ('cmp','al, 1')and native[1][2]=='jne'
dispatch=emit('LevelDispatch',f'cmp al,3;je {base+dispatchsite+8};cmp al,1;jne {native[1][3]};jmp {base+dispatchsite+8}')
# Alt boundary helper preserves volatile registers and the comparison flags.
helper_src=';'.join('push '+reg for reg in ['rax','rcx','rdx','r8','r9','r10','r11'])+';sub rsp,0x80;'
helper_src+=';'.join(f'movups xmmword ptr[rsp+{0x20+i*16}],xmm{i}'for i in range(6))+';mov ecx,0x12;'
helper=emit('AltHelper',lambda a:helper_src+f'call qword ptr[rip+{mapping[0xcdde90]-(a+len(asm(helper_src,a))+6)}];test ax,0x8000;'+ ';'.join(f'movups xmm{i},xmmword ptr[rsp+{0x20+i*16}]'for i in range(6))+';lea rsp,[rsp+0x80];'+';'.join('pop '+reg for reg in ['r11','r10','r9','r8','rdx','rcx','rax'])+';ret')
lengths['AltHelper']=rva+len(payload)-helper
ins=list(cs.disasm_lite(payload[helper-rva:],base+helper));codes=[]
for i,reg in zip(ins[:7],[0,1,2,8,9,10,11]):codes.append(bytes([i[0]-base-helper+i[1],reg<<4]))
i=ins[7];codes.append(bytes([i[0]-base-helper+i[1],0xf2]));unwind('AltHelper',bytes([1,i[0]-base-helper+i[1],8,0])+b''.join(reversed(codes)))
alt=[]
for oldsite,reg in [(0xa0d243,'rdi'),(0xa0d991,'rbx'),(0xa0df1e,'rbx')]:
 site=hooks[oldsite];native=list(cs.disasm_lite(p.get_data(site,5),base+site));assert native[0][2:]==('cmp',f'byte ptr [{reg}], 0')and native[1][2]=='je'
 editable=native[1][3];dest=emit('Alt'+hex(site),f'cmp byte ptr[{reg}],0;je {editable};call {base+helper};jnz {editable};jmp {base+site+5}',new.containing(site)[0]);alt.append((site,dest))
# The native weighted average uses sample width for both limits. Preserve
# the clipped X bound in r14d and clip Y independently to the sample height.
rectY=emit('RectBrushY',f'mov r12d,dword ptr[rbp+0x9c];cmp edx,r12d;cmovl r12d,edx;jmp {base+0xa27eea}',0xa27ee3)
# Reviewed writer and changed reader frame. See PartitionCode.py / audit notes.
exec(compile((S/'PartitionCode.py').read_text(),str(S/'PartitionCode.py'),'exec'))
for begin,end,parent,pushes in ranges:
 payload.extend(bytes(-len(payload)%4));info=rva+len(payload)
 payload.extend(bytes([0x21,2,2,0,2,2,1,2])if pushes==2 else bytes([0x21,0,0,0]));payload.extend(struct.pack('<III',*new.containing(parent)));newrows.append((begin,end,info))
exc=p.OPTIONAL_HEADER.DATA_DIRECTORY[3];rows=list(struct.iter_unpack('<3I',p.get_data(exc.VirtualAddress,exc.Size)))+newrows
assert len({v[0]for v in rows})==len(rows)
payload.extend(bytes(-len(payload)%4));table=rva+len(payload);payload.extend(b''.join(struct.pack('<3I',*v)for v in sorted(rows)))
rel=p.OPTIONAL_HEADER.DATA_DIRECTORY[5];relbytes=p.get_data(rel.VirtualAddress,rel.Size);pages={}
for address,typ in newrel:pages.setdefault(address&~4095,[]).append((typ<<12)|(address&4095))
for page,entries in sorted(pages.items()):
 if len(entries)%2:entries.append(0)
 relbytes+=struct.pack('<II',page,8+len(entries)*2)+struct.pack('<'+'H'*len(entries),*entries)
payload.extend(bytes(-len(payload)%4));rel_rva=rva+len(payload);payload.extend(relbytes);payload.extend(bytes(-len(payload)%512))
seed=original+bytes(raw-len(original))+payload;section_size=rva+len(payload)-sec.VirtualAddress
common=[(sec.get_file_offset()+8,struct.pack('<I',section_size)),(sec.get_file_offset()+16,struct.pack('<I',section_size)),(sec.get_file_offset()+36,struct.pack('<I',0xe0000060)),(p.OPTIONAL_HEADER.get_field_absolute_offset('SizeOfImage'),struct.pack('<I',(rva+len(payload)+4095)&~4095)),(exc.get_file_offset(),struct.pack('<II',table,len(rows)*12)),(rel.get_file_offset(),struct.pack('<II',rel_rva,len(relbytes)))]
feature={f:[]for f in [4,8,16,32,64,128,256]}
def edit(flag,at,value,expected=None):
 if expected is not None:assert p.get_data(at,len(expected))==expected,(hex(at),p.get_data(at,len(expected)).hex(),expected.hex())
 feature[flag].append((p.get_offset_from_rva(at),value))
def branch(flag,at,op,dest,n=5,expected=None):edit(flag,at,asm(f'{op} {base+dest}',at).ljust(n,b'\x90'),expected)
for a in [0xa0d0dd,0xa0d14e,0xa0d83a,0xa0d899,0xa0ddab,0xa0de19]:
 site=hooks[a];value=p.get_data(site,1)[0];assert value in [0x90,0x94];edit(4,site,bytes([value+8]))
for site,dest in alt:branch(4,site,'jmp',dest)
for slot,target,expected in [(0xf51d88,ui,0x99c160),(0xf58038,tick,0xa19d00)]:edit(8,slot,struct.pack('<Q',base+target),struct.pack('<Q',base+expected))
branch(16,hooks[0x9bfc05],'call',ctor,expected=asm(f'call {base+mapping[0xa9b3d0]}',hooks[0x9bfc05]))
branch(16,hooks[0x93b42b],'call',exports['CustomTile']['CustomCreate'],expected=asm(f'call {base+0x944610}',hooks[0x93b42b]))
edit(16,hooks[0xf485d0],struct.pack('<Q',base+exports['CustomTile']['CustomPreset']),struct.pack('<Q',base+mapping[0xa9bd70]))
branch(16,hooks[0x95f980],'jmp',symbols['PivotWarningEntry'])
for at,n,name,expected in [(0xa0d0f5,7,'owned_bounds','0f1005fc317300'),(0xa0df0b,9,'voxel_bounds','48c744246800000000'),(0xa0cd54,8,'mark_header_0','c744244804000000'),(0xa0b2a4,6,'read_cells','8b442468ffc0'),(0xa0a32a,6,'strip_grid_marker','8b95b4010000'),(0xa0b158,8,'read_voxels_once','4183be6401000000')]:branch(16,at,'jmp',symbols[name],n,bytes.fromhex(expected))
branch(16,0xa27ee3,'jmp',rectY,7,bytes.fromhex('413bd4440f4ce2'))
# Correct Y*width indexing for rectangular tile data (native uses Y*height).
edit(16,0xa0a4d4,asm('imul ecx,dword ptr[rbp-0x74];mov dword ptr[rbp-0x50],ecx',0xa0a4d4).ljust(12,b'\x90'),p.get_data(0xa0a4d4,12))
branch(32,hooks[0x9bd3a1],'call',launcher)
branch(64,hooks[0x3c3530],'jmp',symbols['FastLoadEntry'])
branch(128,hooks[0x9be99e],'call',levelui);branch(128,hooks[0xa0de7a],'call',leveltarget);branch(128,dispatchsite,'jmp',dispatch,8)
for a in [0x9db0b2,0x9db2ca]:branch(256,hooks[a],'call',favourites)
edit(8,0xf51b38,struct.pack('<Q',base+symbols['ShotUI']),struct.pack('<Q',base+0x9a32c0))
branch(8,0x9c3ab9,'call',symbols['ShotFrame'],5,asm(f'call {base+0xaa7c40}',0x9c3ab9))
feature[512]=[]
edit(512,0x9f3b3e,asm(f'jmp {base+0x9f3be3}',0x9f3b3e)+bytes([144]),bytes.fromhex('41b81fc30bcc'))
variants={};out=stage/'app';out.mkdir(exist_ok=True)
for flags in range(0,1024,4):
 if flags==0:variants['0']={'length':len(original),'sha256':hashlib.sha256(original).hexdigest(),'patches':[]};continue
 edits=common+[e for bit,entries in feature.items()if flags&bit for e in entries];image=bytearray(seed);patches=[];covered=set()
 for off,value in edits:
  assert not covered.intersection(range(off,off+len(value))),('overlapping patches',flags,off)
  covered.update(range(off,off+len(value)));patches.append({'offset':off,'original':seed[off:off+len(value)].hex(),'patched':value.hex()});image[off:off+len(value)]=value
 variants[str(flags)]={'length':len(image),'sha256':hashlib.sha256(image).hexdigest(),'patches':patches}
 if flags in [4,8,16,32,64,128,256,508,1020]:(stage/f'tile-{flags}.exe').write_bytes(image)
baseline=json.loads((S/'tile-base.json').read_text());m={k:baseline[k]for k in ['schemaVersion','executable','icon','originalIconSha256','patchedIconSha256','previousIconSha256','parentedTemplate']}
m.update(targetVersion='1.1.0.917',prototypeOnly=True,featureRevision=38,originalSha256=hashlib.sha256(original).hexdigest(),originalLength=len(original),patchedLength=len(seed),variants=variants,supportedFeatureMask=508,retiredFeatureFlags=3,sectionSha256=hashlib.sha256(seed[len(original):]).hexdigest(),patchedSha256=variants['508']['sha256'],patches=variants['508']['patches'],compatiblePreviousHashes=[],animationCodeRva=modules['Preview'],animationFixedKeysExports=exports['Preview'],animationFixedKeysUI=ui,animationFixedKeysTick=tick,animationUIRva=ui,animationTickRva=tick,animationFixedKeyRestores=[],customCodeRva=modules['CustomTile'],customCtorRva=ctor,customExports=exports['CustomTile'],pivotWarningRva=modules['PivotWarning'],pivotWarningFunction=exports['PivotWarning']['PivotWarning'],pivotWarningEntry=symbols['PivotWarningEntry'],pivotWarningTrampoline=symbols['PivotTrampoline'],portableLaunchRva=modules['TileLauncher'],portableLaunchExports=exports['TileLauncher'],portableLaunchEntry=launcher,fastLoadCodeRva=modules['FastLoad'],fastLoadExports=exports['FastLoad'],fastLoadEntryRva=symbols['FastLoadEntry'],fastLoadTrampolineRva=symbols['FastTrampoline'],levelBrushRva=modules['LevelBrush'],levelBrushExports=exports['LevelBrush'],levelBrushUIRva=levelui,levelBrushTargetRva=target,levelBrushDispatchRva=dispatch,favouritesFixRva=modules['Favourites'],favouritesFixExports=exports['Favourites'],favouritesFixEntry=favourites,dungeonPartitionCodeRva=symbols['owned_bounds'],dungeonPartitionMarker=0xd000,dungeonPartitionSymbols={k:v for k,v in symbols.items()if k in ['owned_bounds','voxel_bounds','mark_header_0','read_cells','strip_grid_marker','read_voxels_once']},hookSymbols=symbols)
m['levelBrushTargetRva']=leveltarget

m.update(cameraKeyTemplate=baseline["cameraKeyTemplate"],featureRevision=50,supportedFeatureMask=1020,extraVTMaterialsFlag=512,extraVTMaterialsSite=0x9f3b3e,patchedSha256=variants['1020']['sha256'],patches=variants['1020']['patches'],compatiblePreviousHashes=[])
(out/'vt-patch.json').write_text(json.dumps(m,indent=2)+'\n');(out/'VT-section.bin').write_bytes(seed[len(original):])
(stage/'preview-test.exe').write_bytes((stage/'tile-1020.exe').read_bytes())

