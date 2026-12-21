"""1.1-only reviewed stubs, executed by the isolated builder."""
bbox=emit('owned_bounds',f'''
 cmp dword ptr [rax+0x70],0
 jne legacy
 cmp dword ptr [rax+0x60],1
 jg owned
 cmp dword ptr [rax+0x64],1
 jle legacy
owned:
 mov dword ptr [rbp-0x48],0xff7fffff
 mov dword ptr [rbp-0x3c],0x7f7fffff
 cmp dword ptr [rbp+0x78],0
 jne max_x
 mov dword ptr [rbp-0x50],0xff7fffff
max_x:
 mov ecx,dword ptr [rax+0x60]
 dec ecx
 cmp dword ptr [rbp+0x78],ecx
 jne min_y
 mov dword ptr [rbp-0x44],0x7f7fffff
min_y:
 cmp dword ptr [rbp+0x70],0
 jne max_y
 mov dword ptr [rbp-0x4c],0xff7fffff
max_y:
 mov ecx,dword ptr [rax+0x64]
 dec ecx
 cmp dword ptr [rbp+0x70],ecx
 jne finish
 mov dword ptr [rbp-0x40],0x7f7fffff
finish:
 mov ecx,1
 jmp {base+0xa0d353}
legacy:
 movups xmm0,xmmword ptr [rip+0x71111111]
 movups xmmword ptr [rbp-0x50],xmm0
 movsd xmm1,qword ptr [rip+0x72222222]
 movsd qword ptr [rbp-0x40],xmm1
 mov eax,dword ptr [rip+0x73333333]
 mov dword ptr [rbp-0x38],eax
 jmp {base+0xa0d353}
''',0xa0cfe0)
reset=emit('voxel_bounds',f'''
 push rax
 push rcx
 mov rax,qword ptr [rbp+0x60]
 mov rax,qword ptr [rax]
 cmp dword ptr [rax+0x68],1
 jne done
 mov rax,qword ptr [rip+0x71111111]
 mov qword ptr [rbp-0x50],rax
 mov rax,qword ptr [rip+0x72222222]
 mov qword ptr [rbp-0x40],rax
 lea rcx,[rip+0x71111111]
 mov rax,qword ptr [rcx+8]
 mov qword ptr [rbp-0x48],rax
 mov eax,dword ptr [rip+0x73333333]
 mov dword ptr [rbp-0x38],eax
done:
 pop rcx
 pop rax
 mov qword ptr [rsp+0x68],0
 jmp {base+0xa0df14}
''',0xa0cfe0,2)
for material in [False]:
 tail=f'mov dword ptr [rsp+0x48],4; jmp {base+0xa0cd5c}'
 emit('mark_header_'+str(int(material)),f'''
 cmp dword ptr [rsi+0x68],1
 jne done
 cmp dword ptr [rsi+0x70],0
 jne done
 cmp dword ptr [rsi+0x60],1
 jg mark
 cmp dword ptr [rsi+0x64],1
 jle done
mark:
 or word ptr [rbp-0x4c],0xd000
done:
 {tail}
''',0xa0c5f0)
read=emit('read_cells',f'''
 cmp dword ptr [rbp-0x40],1
 jne next
 mov eax,dword ptr [rbp+0x1b4]
 and eax,0xf000
 cmp eax,0xd000
 je next
 xor esi,esi
 jmp {base+0xa0b2f2}
next:
 mov eax,dword ptr [rsp+0x68]
 inc eax
 jmp {base+0xa0b2aa}
''',0xa09ed0)
strip=emit('strip_grid_marker',f'''
 mov edx,dword ptr [rbp+0x1b4]
 cmp dword ptr [rbp-0x40],1
 jne done
 mov ecx,edx
 and ecx,0xf000
 cmp ecx,0xd000
 jne done
 and edx,0xffff0fff
done:
 jmp {base+0xa0a330}
''',0xa09ed0)
vt=emit('read_voxels_once',f'''
 cmp dword ptr [rbp-0x40],1
 jne ordinary
 mov eax,dword ptr [rbp+0x1b4]
 and eax,0xf000
 cmp eax,0xd000
 jne ordinary
 cmp dword ptr [rsp+0x68],0
 jne skip
 cmp dword ptr [rsp+0x60],0
 jne skip
ordinary:
 cmp dword ptr [r14+0x164],0
 jmp {base+0xa0b160}
skip:
 jmp {base+0xa0b2a4}
''',0xa09ed0)
