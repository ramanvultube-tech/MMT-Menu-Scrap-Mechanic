"""Reconstruct all new variants; enforce original hashes and native byte boundaries."""
from MapNative import *
results={}
for name,folder,exe,manifest,suffix,count in [('Tile','tile','TileEditor.exe','vt-patch.json','VT-section.bin',256),('World','world','WorldBuilder.exe','world-patch.json','World-section.bin',8)]:
 stage=S/folder;original=(S/'originals'/exe).read_bytes();m=json.loads((stage/'app'/manifest).read_text());section=(stage/'app'/suffix).read_bytes();seed=original+section
 assert hashlib.sha256(original).hexdigest()==m['originalSha256']and hashlib.sha256(section).hexdigest()==m['sectionSha256']
 assert len(m['variants'])==count
 native=pefile.PE(data=original);d=native.OPTIONAL_HEADER.DATA_DIRECTORY[3];originalrows=set(struct.iter_unpack('<III',native.get_data(d.VirtualAddress,d.Size)))
 for flag,variant in m['variants'].items():
  flag=int(flag)
  if name=='Tile':assert flag&3==0
  image=bytearray(original if not flag else seed);covered=set()
  for patch in variant['patches']:
   off=patch['offset'];before=bytes.fromhex(patch['original']);after=bytes.fromhex(patch['patched'])
   assert len(before)==len(after)and image[off:off+len(before)]==before
   assert not covered.intersection(range(off,off+len(after)));covered.update(range(off,off+len(after)));image[off:off+len(after)]=after
  assert len(image)==variant['length']and hashlib.sha256(image).hexdigest()==variant['sha256']
  if not flag:assert image==original;continue
  # Every added byte is shared, so feature changes cannot inject private payloads.
  assert image[len(original):]==section
  # Native fields/calls outside the declared patch ranges are preserved verbatim.
  lo=0
  for patch in sorted(variant['patches'],key=lambda p:p['offset']):
   off=patch['offset'];assert image[lo:off]==original[lo:off];lo=off+len(bytes.fromhex(patch['patched']))
  assert image[lo:len(original)]==original[lo:]
 # Parse one complete variant: others differ only at reviewed feature hooks.
 full=m['variants'][str(1020 if name=='Tile'else 7)];image=bytearray(seed)
 for patch in full['patches']:off=patch['offset'];image[off:off+len(bytes.fromhex(patch['patched']))]=bytes.fromhex(patch['patched'])
 p=pefile.PE(data=bytes(image));d=p.OPTIONAL_HEADER.DATA_DIRECTORY[3];rows=list(struct.iter_unpack('<III',p.get_data(d.VirtualAddress,d.Size)))
 assert rows==sorted(rows)and len({r[0]for r in rows})==len(rows)and originalrows<=set(rows)
 for a,b,u in rows:assert a<b<=p.OPTIONAL_HEADER.SizeOfImage and u<p.OPTIONAL_HEADER.SizeOfImage
 if name=='Tile':
  assert m['supportedFeatureMask']==1020 and m['retiredFeatureFlags']==3
  # All transient keyframe helpers remain native (only the tick/UI slots change).
  assert m['animationFixedKeyRestores']==[]and not any('Visual' in n for n in m['animationFixedKeysExports'])
 results[name]={'variants':count,'status':'passed','original':m['originalSha256'],'combined':full['sha256'],'size':len(image)}
(S/'image-test-result.json').write_text(json.dumps(results,indent=2)+'\n');print(json.dumps(results,indent=2))
