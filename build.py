"""Build the native MMT modules from a local clean 1.1.0.917 installation."""
from pathlib import Path
import hashlib,json,os,shutil,subprocess,sys
if not __debug__: raise RuntimeError("Run Python without -O so validation is enabled")
root=Path(__file__).resolve().parent
os.chdir(root)
game=Path(sys.argv[1]).resolve()
s=Path('source/port917')
(s/'originals').mkdir(exist_ok=True)
for f in ('TileEditor.exe','WorldBuilder.exe'):
 shutil.copyfile(game/'Release'/f,s/'originals'/f)
shutil.copyfile(s/'originals/WorldBuilder.exe',s/'world/WorldBuilder.original.exe')
for p in s.glob('*.mmt.*.json'):
 d=json.loads(p.read_text())
 data=(game/d['source']).read_bytes()
 assert hashlib.sha256(data).hexdigest()==d['sha'],d['source']
 lines=data.decode().splitlines()
 merged=[]
 for op in d['ops']:
  merged.extend(lines[op[0]:op[1]] if op and isinstance(op[0],int) else op)
 out=(d['newline'].join(merged)+(d['newline'] if d['end'] else '')).encode()
 assert hashlib.sha256(out).hexdigest()==d['result'],d['output']
 Path(d['output']).write_bytes(out)
for cmd in ['compile.py','BuildTile.py','world/BuildWorldTools.py','TestImages.py']:
 subprocess.run([sys.executable,str(s/cmd)],check=True)
for k,name,section,rev in [('tile','vt','VT',47),('world','world','World',13)]:
 src=s/k/'app'
 manifest=name+'-patch.json'
 m=json.loads((src/manifest).read_text())
 m.update(targetVersion='1.1.0.917',featureRevision=rev,prototypeOnly=False,compatiblePreviousHashes=[])
 (Path('app')/manifest).write_text(json.dumps(m,indent=2)+'\n')
 shutil.copy2(src/(section+'-section.bin'),'app')
csc=Path(os.environ['SystemRoot'])/'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
subprocess.run([str(csc),'/nologo','/target:winexe','/out:MMT Menu.exe','/win32manifest:'+str(root/'source/installer.manifest'),str(root/'source/Launcher.cs')],check=True)
print('Built MMT. See README.md for optional local playtest resources.')

