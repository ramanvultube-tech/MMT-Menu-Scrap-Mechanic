"""Read-only native compatibility mapping. Candidates are NOT installation approval."""
from pathlib import Path
import bisect,collections,hashlib,json,re,struct,sys,time
S=Path(__file__).resolve().parent;ROOT=S.parents[1]

import capstone,pefile
cs=capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_64)
number=re.compile(r'(?<![a-zA-Z_])(?:0x[0-9a-f]+|\d+)(?![a-zA-Z_])')
class Image:
 def __init__(self,path):
  self.bytes=Path(path).read_bytes();self.pe=pefile.PE(data=self.bytes,fast_load=True)
  self.pe.parse_data_directories(directories=[1]);self.base=self.pe.OPTIONAL_HEADER.ImageBase
  d=self.pe.OPTIONAL_HEADER.DATA_DIRECTORY[3]
  self.rows=list(struct.iter_unpack('<III',self.pe.get_data(d.VirtualAddress,d.Size)))
  self.starts=[r[0]for r in self.rows];self.fullcache={};self.imports={}
  for module in self.pe.DIRECTORY_ENTRY_IMPORT:
   for item in module.imports:
    self.imports[item.address-self.base]=(module.dll.decode().lower(),item.name.decode()if item.name else str(item.ordinal))
 def section(self,rva):
  for s in self.pe.sections:
   if s.VirtualAddress<=rva<s.VirtualAddress+max(s.Misc_VirtualSize,s.SizeOfRawData):return s.Name.rstrip(b'\0').decode()
 def containing(self,rva):
  i=bisect.bisect_right(self.starts,rva)-1
  return self.rows[i]if i>=0 and rva<self.rows[i][1] else None
 def code(self,row):return list(cs.disasm_lite(self.pe.get_data(row[0],row[1]-row[0]),self.base+row[0]))
 def normalized(self,ins,broad=False):
  addr,size,mn,ops=ins
  if broad:return mn+' '+number.sub('#',ops)
  if mn.startswith('j')or mn in ('call','loop','loope','loopne'):
   if re.fullmatch('0x[0-9a-f]+',ops):ops='TARGET'
  rip=re.search(r'\[rip(?: ([+-]) (0x[0-9a-f]+))?\]',ops)
  if rip:
   offset=int(rip[2],16)*(1 if rip[1]=='+'else -1)if rip[2]else 0
   target=addr-self.base+size+offset
   identity='RIP'
   if target in self.imports:identity='IMPORT:'+str(self.imports[target])
   ops=ops[:rip.start()]+'['+identity+']'+ops[rip.end():]
  ops=re.sub(r'0x14[0-9a-f]{7}', 'IMAGEPTR',ops)
  return mn+' '+ops
 def prefix(self,row):
  instructions=list(cs.disasm_lite(self.pe.get_data(row[0],min(128,row[1]-row[0])),self.base+row[0]))[:16]
  return tuple(self.normalized(i,True)for i in instructions)
 def full(self,row):
  if row[0]not in self.fullcache:
   code=self.code(row);key=tuple(self.normalized(i)for i in code)
   self.fullcache[row[0]]=(key,code)
  return self.fullcache[row[0]]

