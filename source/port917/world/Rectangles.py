# World Builder reads both header dimensions, then discards Y. Use the four
# padding bytes between size and the next field for a tagged sample height.
rectEdits=[]
def rectPatch(at,size,body):
 target=emit(lambda a:body+f';jmp {base+at+size}')
 jump=bytes(ks.asm(f'jmp {base+target}',addr=base+at)[0])
 assert len(jump)<=size
 rectEdits.append((p.get_offset_from_rva(at),jump.ljust(size,b'\x90')))
def rectInline(at,size,body):
 data=bytes(ks.asm(body,addr=base+at)[0]);assert len(data)<=size
 rectEdits.append((p.get_offset_from_rva(at),data.ljust(size,b'\x90')))
assert p.get_data(0x8ce778,8).hex()=='3bd9750403c17519'
rectPatch(0x8ce778,8,f'lea eax,[rbx-1];cmp eax,127;ja {base+0x8ce780};lea eax,[rcx-1];cmp eax,127;ja {base+0x8ce780};or ecx,0x4d540000;mov [rbp-0x1c],ecx;jmp {base+0x8ce799}')
for at,reg,src,dst,size in [(0x8e01e7,'rax','rdx+0x70','rcx+0x70',6),(0x8dfc85,'rax','rbx+0x70','rdi+0x70',6),(0x8d70f2,'rax','rbp-0x20','rbx+0x88',9)]:
 rectPatch(at,size,f'mov {reg},[{src}];mov [{dst}],{reg}')
# Unmarked stock entries (including default cells) remain square.
def dims(reg):
 return f'mov r10d,[{reg}+0x70];mov r11d,[{reg}+0x74];sub r11d,0x4d540001;cmp r11d,127;lea r11d,[r11+1];cmova r11d,r10d'
oriented=dims('rsi')+';test byte ptr[rsp+0xf0],1;jz straight;xchg r10d,r11d;straight:'
# Bounds and occupancy use rotated extents. Only this call packs the Y count.
rectPatch(0x8ee293,9,oriented+'add r9d,r11d;lea eax,[rbx-1];add eax,r10d;shl r11d,16;or r11d,r10d;mov r8d,r11d')
rectPatch(0x8ee3db,9,'mov r9d,r8d;shr r9d,16;cmovz r9d,r8d;movzx r8d,r8w;shr rdx,32;dec edx;add edx,r9d')
rectInline(0x8ee425,5,'mov [rsp+0x30],r9')
# Save rotated width and height in the writer's two adjacent local dwords.
rectPatch(0x8ee2f9,9,oriented+'mov r9d,r10d;lea rax,[rsp+0x30]')
rectPatch(0x8f2938,5,'mov [rsp+0x20],r9d;mov [rsp+0x24],r11d')
rectPatch(0x8f2b78,6,'inc r14d;cmp r14d,[rsp+0x24]')
rectPatch(0x8f2adb,6,dims('rbp')+';mov ecx,r11d;sub ecx,r14d')
rectPatch(0x8f2b0a,5,dims('rbp')+';mov ecx,r11d;sub ecx,esi')
# Inverse mapping from a rotated cell to the origin for picking and erasing.
rectPatch(0x8ee67e,10,dims('rax')+';mov [rsp+0x68],r11d;mov r15d,r10d;mov rdx,rbx;mov rcx,r12')
rectPatch(0x8ee796,6,'sub ebx,[rsp+0x68];lea eax,[rbx+1]')
rectPatch(0x8ee7bb,7,'mov eax,[rsp+0x64];sub eax,[rsp+0x68]')
