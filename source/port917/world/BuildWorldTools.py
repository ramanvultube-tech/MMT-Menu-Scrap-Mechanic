from pathlib import Path
import hashlib,json,struct,sys
S=Path(__file__).resolve().parent
import pefile
from keystone import Ks,KS_ARCH_X86,KS_MODE_64
backup=S/'WorldBuilder.original.exe'
original=backup.read_bytes()
assert hashlib.sha256(original).hexdigest()=='101bbfe0932eed500ed08549fb07143eb8530c14c9775232fb859707cf89bf17'
runtime=json.loads((S/'runtime-paths.json').read_text())
priorManifest=json.loads((S.parent/'world-base.json').read_text()) if (S.parent/'world-base.json').exists() else {}
p=pefile.PE(data=original);d=pefile.PE(str(S/'WorldTools.dll'));assert not getattr(d,'DIRECTORY_ENTRY_IMPORT',[])
base=p.OPTIONAL_HEADER.ImageBase;rva=p.OPTIONAL_HEADER.SizeOfImage;sec=p.sections[-1];raw=sec.PointerToRawData+rva-sec.VirtualAddress
payload=bytearray(d.get_memory_mapped_image());exports={e.name.decode():rva+e.address for e in d.DIRECTORY_ENTRY_EXPORT.symbols}
newrel=[]
for block in getattr(d,'DIRECTORY_ENTRY_BASERELOC',[]):
 for e in block.entries:
  if e.type==0:continue
  assert e.type==10
  old=struct.unpack_from('<Q',payload,e.rva)[0];struct.pack_into('<Q',payload,e.rva,old-d.OPTIONAL_HEADER.ImageBase+base+rva);newrel.append((rva+e.rva,10))
ks=Ks(KS_ARCH_X86,KS_MODE_64)
def emit(fn):
 payload.extend(b'\x90'*(-len(payload)%16));at=rva+len(payload);payload.extend(bytes(ks.asm(fn(at),addr=base+at)[0]));return at
paint=0x8e40d0;sync=0x8d63b0;toolbar=0x8d3f08
assert p.get_data(paint,5)==bytes.fromhex('4889542410') and p.get_data(sync,7)==bytes.fromhex('488bc448895810')
paintOriginal=emit(lambda a:f'mov qword ptr [rsp+0x10],rdx;jmp {base+paint+5}')
syncOriginal=emit(lambda a:f'mov rax,rsp;mov qword ptr [rax+0x10],rbx;jmp {base+sync+7}')
# RIP-relative addresses avoid extra ASLR fixups in thunks.
def baselea(reg,at):return f'lea {reg},[rip+0];sub {reg},{at+7}'
paintEntry=emit(lambda a:f'lea r9,[rip+{paintOriginal-(a+7)}];jmp {base+exports["WorldPaint"]}')
syncEntry=emit(lambda a:baselea('rdx',a)+f';lea r8,[rip+{syncOriginal-(a+21)}];jmp {base+exports["WorldSync"]}')
frameOriginal=emit(lambda a:f'mov qword ptr [rsp+0x18],rbx;jmp {base+0x8f6b05}')
frameEntry=emit(lambda a:f'lea rcx,[rip+{frameOriginal-(a+7)}];jmp {base+exports["WorldFrame"]}')
assert p.get_data(0x8d9960,5)==bytes.fromhex('48895c2410')
createOriginal=emit(lambda a:f'mov qword ptr [rsp+0x10],rbx;jmp {base+0x8d9965}')
createEntry=emit(lambda a:f'lea r8,[rip+{createOriginal-(a+7)}];jmp {base+exports["WorldCreate"]}')
customCtor=emit(lambda a:baselea('r9',a)+f';jmp {base+exports["WorldCustomCtor"]}')
assert p.get_data(0x90e093,7)==bytes.fromhex('8b8c2404010000')
boundsEntry=emit(lambda a:f'sub rsp,0x20;mov rcx,r13;mov rdx,r14;mov r8,rbp;call {base+exports["WorldTerrainBounds"]};add rsp,0x20;mov ecx,dword ptr [rsp+0x104];jmp {base+0x90e09a}')
# Replace only the fixed World Builder surface-region path; retain native sorting/meshing.
assert p.get_data(0x839934,5)==bytes.fromhex('b960f7ffff')
def surfacePlanThunk(a):
 prefix='sub rsp,0x40;mov dword ptr [rsp+0x20],r13d;mov dword ptr [rsp+0x24],r14d;mov dword ptr [rsp+0x28],r15d;mov dword ptr [rsp+0x2c],r12d;mov rcx,rdi;lea rdx,[rsp+0x20];'
 prefixSize=len(ks.asm(prefix,addr=base+a)[0])
 return prefix+baselea('r8',a+prefixSize)+f';call {base+exports["WorldSurfacePlan"]};mov esi,eax;mov r13d,dword ptr [rsp+0x20];mov r14d,dword ptr [rsp+0x24];mov r15d,dword ptr [rsp+0x28];mov r12d,dword ptr [rsp+0x2c];add rsp,0x40;jmp {base+0x839b88}'
planEntry=emit(surfacePlanThunk)
# Base LEA address is verified below rather than relying on an assumed encoding length.
assert p.get_data(0x839d6c,3)==bytes.fromhex('448bc6')
listSortEntry=emit(lambda a:f'sub rsp,0x20;mov rcx,rdi;lea rdx,[rbp-0x40];call {base+exports["WorldSurfaceList"]};add rsp,0x20;mov rcx,rax;mov r8d,esi;lea rdx,[rax+r8*8];lea r9,[rbp-0x50];call {base+0x83d160};jmp {base+0x839d84}')
assert p.get_data(0x839d96,8)==bytes.fromhex('4c8d7dc04c8b6d90')
listLoopEntry=emit(lambda a:f'sub rsp,0x20;mov rcx,rdi;lea rdx,[rbp-0x40];call {base+exports["WorldSurfaceList"]};add rsp,0x20;mov r15,rax;mov r13,qword ptr [rbp-0x70];jmp {base+0x839d9e}')
exec(compile((S/'Rectangles.py').read_text(),str(S/'Rectangles.py'),'exec'))
# Keep both stock voxel catalogs intact before the native allow-list pass.
assert p.get_data(0x8cfc48,9).hex()=='483bdf0f84e3000000'
rectInline(0x8cfc48,9,f'jmp {base+0x8cfd34}')
menus={};files={}
for flags in range(1,8):
 def make(a,flags=flags):
  # R8 is GUI pointer kept by caller in R14. R9 carries aligned base | flags.
  return f'mov r8,r15;lea r9,[rip+0];sub r9,{a+10};or r9,{flags};jmp {base+exports["WorldToolbar"]}'
 menus[flags]=emit(make)
 files[flags]=emit(lambda a,flags=flags:make(a,flags).replace(str(base+exports["WorldToolbar"]),str(base+exports["WorldFileToolbar"])))
exc=p.OPTIONAL_HEADER.DATA_DIRECTORY[3];rows=list(struct.iter_unpack('<3I',p.get_data(exc.VirtualAddress,exc.Size)))
for e in d.DIRECTORY_ENTRY_EXCEPTION:
 u=e.struct;assert d.get_data(u.UnwindData,1)[0]>>3==0;rows.append((rva+u.BeginAddress,rva+u.EndAddress,rva+u.UnwindData))
payload.extend(bytes(-len(payload)%4));table=rva+len(payload);payload.extend(b''.join(struct.pack('<3I',*v) for v in sorted(rows)))
rel=p.OPTIONAL_HEADER.DATA_DIRECTORY[5];relbytes=p.get_data(rel.VirtualAddress,rel.Size)
pages={}
for addr,typ in newrel:pages.setdefault(addr&~4095,[]).append((typ<<12)|(addr&4095))
for page,entries in sorted(pages.items()):
 if len(entries)%2:entries.append(0)
 relbytes+=struct.pack('<II',page,8+len(entries)*2)+struct.pack('<'+'H'*len(entries),*entries)
payload.extend(bytes(-len(payload)%4));relrva=rva+len(payload);payload.extend(relbytes);payload.extend(bytes(-len(payload)%512))
expanded=original+bytes(raw-len(original))+payload
size=rva+len(payload)-sec.VirtualAddress
headers=[(sec.get_file_offset()+8,struct.pack('<I',size)),(sec.get_file_offset()+16,struct.pack('<I',size)),(sec.get_file_offset()+36,struct.pack('<I',0xe0000060)),(p.OPTIONAL_HEADER.get_field_absolute_offset('SizeOfImage'),struct.pack('<I',(rva+len(payload)+4095)&~4095)),(exc.get_file_offset(),struct.pack('<II',table,len(rows)*12)),(rel.get_file_offset(),struct.pack('<II',relrva,len(relbytes)))]
variants={'0':dict(sha256=hashlib.sha256(original).hexdigest(),length=len(original),patches=[])}
for flags in range(1,8):
 b=bytearray(expanded);oldPath=b'$GAME_DATA/Scripts/terrain/terrain_custom.lua';newPath=runtime['terrainResource'].encode();assert len(newPath)<=len(oldPath);pathOffset=original.index(oldPath+b'\0');edits=[(pathOffset,newPath+bytes(len(oldPath)+1-len(newPath)))]+headers+[(p.get_offset_from_rva(toolbar),bytes(ks.asm(f'call {base+menus[flags]}',addr=base+toolbar)[0]))]
 edits += [(p.get_offset_from_rva(0x839934),bytes(ks.asm(f'jmp {base+planEntry}',addr=base+0x839934)[0])),(p.get_offset_from_rva(0x839d6c),bytes(ks.asm(f'jmp {base+listSortEntry}',addr=base+0x839d6c)[0])+b'\x90'*(0x18-5)),(p.get_offset_from_rva(0x839d96),bytes(ks.asm(f'jmp {base+listLoopEntry}',addr=base+0x839d96)[0])+b'\x90'*3)]
 edits += [(p.get_offset_from_rva(0x90e093),bytes(ks.asm(f'jmp {base+boundsEntry};nop;nop',addr=base+0x90e093)[0]))]
 edits+=rectEdits
 if flags&4:edits += [(p.get_offset_from_rva(0x8db40b),bytes(ks.asm(f'call {base+customCtor}',addr=base+0x8db40b)[0])),(p.get_offset_from_rva(0x8d9960),bytes(ks.asm(f'jmp {base+createEntry}',addr=base+0x8d9960)[0]))]
 if flags&2:edits += [(p.get_offset_from_rva(0x8d45c2),bytes(ks.asm(f'call {base+files[flags]}',addr=base+0x8d45c2)[0]))]
 if flags&1:edits += [(p.get_offset_from_rva(0x8f6b00),bytes(ks.asm(f'jmp {base+frameEntry}',addr=base+0x8f6b00)[0]))]+ [(p.get_offset_from_rva(paint),bytes(ks.asm(f'jmp {base+paintEntry}',addr=base+paint)[0])),(p.get_offset_from_rva(sync),bytes(ks.asm(f'jmp {base+syncEntry};nop;nop',addr=base+sync)[0]))]
 patches=[]
 for offset,value in edits:
  patches.append(dict(offset=offset,original=expanded[offset:offset+len(value)].hex(),patched=value.hex()));b[offset:offset+len(value)]=value
 (S/f'world-{flags}.exe').write_bytes(b);variants[str(flags)]=dict(length=len(b),sha256=hashlib.sha256(b).hexdigest(),patches=patches)
out=S/'app';out.mkdir(exist_ok=True);suffix=expanded[len(original):];(out/'World-section.bin').write_bytes(suffix)
m=dict(**runtime,featureRevision=12,executable='Release/WorldBuilder.exe',originalSha256=variants['0']['sha256'],originalLength=len(original),sectionSha256=hashlib.sha256(suffix).hexdigest(),variants=variants,exports=exports,planEntry=planEntry,listSortEntry=listSortEntry,listLoopEntry=listLoopEntry,boundsEntry=boundsEntry,createOriginal=createOriginal,createEntry=createEntry,customCtor=customCtor,paintEntry=paintEntry,syncEntry=syncEntry,paintOriginal=paintOriginal,syncOriginal=syncOriginal,toolbarEntries=menus,fileToolbarEntries=files,frameOriginal=frameOriginal,frameEntry=frameEntry,compatiblePreviousHashes=list(set(priorManifest.get("compatiblePreviousHashes",[])+[v["sha256"] for v in priorManifest.get("variants",{}).values()])))
for key in ['terrainOriginalSha256','terrainPatchedSha256','heightHelperSha256','compatibleTerrainHashes']:
 if key in priorManifest:m[key]=priorManifest[key]
m['terrainPatchedSha256']=hashlib.sha256((S.parents[2]/'app/terrain_custom.mmt.lua').read_bytes()).hexdigest()
m['heightHelperSha256']=hashlib.sha256((S.parents[2]/'playtest/MMTHeight.lua').read_bytes()).hexdigest()
m['compatibleTerrainHashes']=list(set(priorManifest.get('compatibleTerrainHashes',[])+[priorManifest['terrainPatchedSha256']]))
assert m['terrainAlias'].endswith('mmt_'+m['terrainPatchedSha256'][:8]+'.lua')
(out/'world-patch.json').write_text(json.dumps(m,indent=2)+'\n');print('Built WorldBuilder variants',[(f,v['sha256']) for f,v in variants.items()])
