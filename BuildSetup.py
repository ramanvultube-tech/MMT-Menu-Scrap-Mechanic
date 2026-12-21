"""Build the standalone installer from the local build or a prepared MMT ZIP."""
from pathlib import Path
import sys,zipfile,hashlib,subprocess,os,tempfile,json
root=Path(__file__).resolve().parent
os.chdir(root)
names=['MMT Menu.exe','README.txt','LICENSE']
names+=['app/'+n for n in ['ModMenu.ps1','InstallCinematic.ps1','Cinematic.nodeset','ApplyVT.ps1','ApplyWorld.ps1','ApplySettings.ps1','Connection.ps1','LauncherPaths.ps1','ParentTemplate.ps1','parentedkinematicparam.mmt.template','vt-patch.json','VT-section.bin','world-patch.json','World-section.bin','terrain_custom.mmt.lua']]
names+=['asset-converter/'+n for n in ['ConvertAssets.ps1','AssetTileReferences.cs','ExplorerFolderPicker.cs','NativeMeshColors.cs','SteamPaths.ps1','Blank.tile']]
names+=['playtest/'+n for n in ['CutsceneDemo.lua','RunTileTest.ps1','RunWorldTest.ps1','CreativeContent.ps1','PlaytestTileReferences.cs','ElevatorDiscovery.ps1','MMTHeight.lua','WorldTerrain.lua','EmptyPlaytest.db','RenderedIcons/IconMap.xml','RenderedIcons/IconMap.png','Mode/config.json','Mode/description.json','Mode/Gui/ElevatorDestinations.layout']]
names+=['playtest/Mode/Scripts/'+n+'.lua' for n in ['Game','World','Terrain','Player','PlaytestElevator','ElevatorTravel']]

names += ['LocalResources.cs','LocalResources.ps1','UninstallMMT.ps1','Uninstall MMT Menu.cmd','InstallMMT.ps1','StartInstaller.ps1','Install MMT Menu.cmd']
optional={'asset-converter/Blank.tile','playtest/RenderedIcons/IconMap.xml','playtest/RenderedIcons/IconMap.png','playtest/EmptyPlaytest.db'}
public='--public' in sys.argv
if public:
 sys.argv.remove('--public')
 names=[n for n in names if n not in optional and n not in ('app/terrain_custom.mmt.lua','app/parentedkinematicparam.mmt.template')]
 names+=['source/port917/terrain_custom.mmt.lua.json','source/port917/parentedkinematicparam.mmt.template.json']
out=root/'dist'/('public' if public else 'full')
out.mkdir(parents=True,exist_ok=True)
if len(sys.argv)>1:
 archive=Path(sys.argv[1]).resolve()
else:
 archive=out/'MMT Menu - Windows.zip'
 files={n:Path(n) for n in names if n not in optional or Path(n).is_file()}
 hashes={n:hashlib.sha256(p.read_bytes()).hexdigest() for n,p in files.items()}
 with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED) as z:
  for n,p in files.items():z.write(p,n)
  z.writestr('manifest-sha256.json',json.dumps(hashes,indent=2))
with zipfile.ZipFile(archive) as z:
 hashes=json.loads(z.read('manifest-sha256.json'))
 if len(z.namelist())!=len(hashes)+1 or set(hashes)-set(names) or set(names)-set(hashes)-optional:
  raise ValueError('Unexpected installer payload')
 for n,h in hashes.items():
  if hashlib.sha256(z.read(n)).hexdigest()!=h:raise ValueError(n)
 for n in ('InstallMMT.ps1','app/ModMenu.ps1'):
  if z.read(n)!=Path(n).read_bytes():raise ValueError('Stale '+n)
csc=Path(os.environ['SystemRoot'])/'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
with tempfile.TemporaryDirectory() as tmp:
 code=Path(tmp)/'Payload.cs'
 code.write_text('static class Payload {public const string Hash="'+hashlib.sha256(archive.read_bytes()).hexdigest()+'";}')
 exe=archive.parent/'MMT Menu Setup.exe'
 subprocess.run([str(csc),'/nologo','/target:winexe','/platform:x64','/optimize+','/r:System.IO.Compression.dll','/r:Microsoft.CSharp.dll','/out:'+str(exe),'/win32manifest:'+str(root/'source/installer.manifest'),'/resource:'+str(archive)+',MMT.zip',str(root/'source/Setup.cs'),str(code)],check=True)
 print(exe)
