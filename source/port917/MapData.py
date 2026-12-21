"""Infer native global addresses from corresponding RIP references; audit only."""
from MapNative import *
import difflib
rip_re=re.compile(r'\[rip(?: ([+-]) (0x[0-9a-f]+))?\]')
def reference(image,ins):
 m=rip_re.search(ins[3])
 if not m:return None
 disp=int(m[2],16)*(1 if m[1]=='+'else-1)if m[2]else 0
 return ins[0]-image.base+ins[1]+disp
