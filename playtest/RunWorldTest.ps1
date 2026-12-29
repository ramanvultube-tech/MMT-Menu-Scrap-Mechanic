param([Parameter(Mandatory)][string]$WorldPath,[string]$GroundSet,[string]$VoxelSet,[string]$GameRoot,[switch]$PrepareOnly,[switch]$StageOnly,[string]$Destination)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'CreativeContent.ps1')
. (Join-Path $PSScriptRoot 'ElevatorDiscovery.ps1')
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'asset-converter\SteamPaths.ps1')
if(!$GameRoot){$GameRoot=Find-ScrapMechanic}
# Import shared tile-test functions without executing its launch/UI entry point.
$script:PlaytestRoot=$PSScriptRoot
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'RunTileTest.ps1'),[ref]$tokens,[ref]$errors)
if($errors.Count){throw 'The shared tile-test script could not be parsed.'}
foreach($node in $ast.EndBlock.Statements){if($node -is [Management.Automation.Language.FunctionDefinitionAst]){. ([scriptblock]::Create($node.Extent.Text.Replace('$PSScriptRoot','$script:PlaytestRoot')))}}
# Old World Builder saves a width by width box even for rectangular tiles.
# Reconstruct complete legacy footprints only in the temporary playtest layout.
function Repair-WorldRectangles($Cells,$Files,$Paths) {
 $grid=@{}
 foreach($c in $Cells){$grid["$($c.x),$($c.y)"]=$c}
 $plans=@{}
 foreach($anchor in $Cells){
  if(!$anchor.path -or $anchor.offsetX -or $anchor.offsetY){continue}
  $tile=$Files[$Paths[$anchor.path]]
  $w=$tile.Width;$h=$tile.Height
  if(!$w -or $w -eq $h){continue}
  $r=[int]$anchor.rotation
  $dx=@(1,0,-1,0)[$r];$dy=@(0,1,0,-1)[$r]
  $legacy=$true;$changes=@{}
  for($j=0;$j -lt [Math]::Max($w,$h);$j++){
   for($i=0;$i -lt $w;$i++){
    $x=$anchor.x+$dx*$i-$dy*$j;$y=$anchor.y+$dy*$i+$dx*$j
    $key="$x,$y";$c=$grid[$key]
    if(!$c){$legacy=$false;break}
    if($j -lt $w){
     if($c.path -ne $anchor.path -or $c.rotation -ne $r -or $c.offsetX -ne $i -or $c.offsetY -ne $j){$legacy=$false;break}
     if($j -ge $h){$changes[$key]=@('',0,0,0)}
    }elseif($c.path){$legacy=$false;break}
    else{$changes[$key]=@($anchor.path,$r,$i,$j)}
   }
   if(!$legacy){break}
  }
  if($legacy){
   foreach($key in $changes.Keys){
    if($plans.ContainsKey($key)){throw "Overlapping rectangular tiles at $key. Adjust placement before testing."}
    $plans[$key]=$changes[$key]
   }
  }
 }
 foreach($key in $plans.Keys){
  $c=$grid[$key];$c.path,$c.rotation,$c.offsetX,$c.offsetY=$plans[$key]
 }
}
function Get-ModMounts {
 $roots=@(Get-ChildItem (Join-Path $env:APPDATA 'Axolot Games\Scrap Mechanic\User') -Directory -Filter 'User_*' | ForEach-Object {Join-Path $_.FullName 'Mods'})
 $roots+=Join-Path (Split-Path (Split-Path $GameRoot -Parent) -Parent) 'workshop\content\387990'
 $mounts=@{}
 foreach($root in $roots){if(!(Test-Path -LiteralPath $root)){continue};foreach($dir in Get-ChildItem -LiteralPath $root -Directory){
  $desc=Join-Path $dir.FullName 'description.json';if(!(Test-Path -LiteralPath $desc)){continue}
  try{$id=[string](Read-CatalogJson $desc).localId}catch{continue}
  if($id -match '^[0-9a-f-]{36}$'){
   if(!$mounts.ContainsKey($id)){$mounts[$id]=$dir.FullName}
  }
 }}
 return $mounts
}
function Resolve-WorldResource([string]$Path,[string]$Source) {
 $p=$Path.Replace('/','\');$root=$null;$relative=$null
 if($p -match '^\$CONTENT_([0-9a-f-]{36})\\(.+)$'){$root=$mounts[$Matches[1]];$relative=$Matches[2]}
 elseif($p.StartsWith('$CONTENT_DATA\')){
  $relative=$p.Substring(14)
  if(!$Source){
   $candidates=@(@(foreach($mod in $mounts.Values){$candidate=[IO.Path]::GetFullPath((Join-Path $mod $relative));if($candidate.StartsWith($mod+'\') -and (Test-Path -LiteralPath $candidate -PathType Leaf)){$candidate}}) | Sort-Object -Unique)
   if($candidates.Count -ne 1){throw 'The editor path does not identify a unique saved world. Save it with a unique name and try Test again.'};return $candidates[0]
  }
  $root=$Source
 }
 elseif($p.StartsWith('$GAME_DATA\')){$root=Join-Path $GameRoot 'Data';$relative=$p.Substring(11)}
 elseif($p.StartsWith('$SURVIVAL_DATA\')){$root=Join-Path $GameRoot 'Survival';$relative=$p.Substring(15)}
 elseif($p -match '^\$(USER_DATA|WORLD_DATA)\\(.+)$'){
  $kind=$Matches[1];$rel=$Matches[2];$users=@(Get-ChildItem (Join-Path $env:APPDATA 'Axolot Games\Scrap Mechanic\User') -Directory -Filter 'User_*')
  $candidates=@(foreach($user in $users){$base=$user.FullName;if($kind -eq 'WORLD_DATA'){$base=Join-Path $base 'Worlds'};$candidate=[IO.Path]::GetFullPath((Join-Path $base $rel));if($candidate.StartsWith($base+'\') -and (Test-Path -LiteralPath $candidate -PathType Leaf)){$candidate}})
  if($candidates.Count -ne 1){throw 'The world path does not identify a unique saved world.'};return $candidates[0]
 }
 elseif([IO.Path]::IsPathRooted($p)){return (Get-Item -LiteralPath $p).FullName}
 else{throw "Unrecognized world resource path: $Path"}
 if(!$root -or !$relative){throw "The content mount for $Path is unavailable."}
 $full=[IO.Path]::GetFullPath((Join-Path $root $relative))
 if(!$full.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Resource path leaves its content folder.'}
 return (Get-Item -LiteralPath $full).FullName
}
function Rewrite-WorldPaths([string]$Text,[string]$Namespace){
 if($Namespace){$Text=$Text.Replace('$CONTENT_DATA/','$CONTENT_DATA/MMTSource/'+$Namespace+'/').Replace('$CONTENT_DATA\\','$CONTENT_DATA/MMTSource/'+$Namespace+'/').Replace('$CONTENT_DATA\','$CONTENT_DATA/MMTSource/'+$Namespace+'/')}
 foreach($id in $mounts.Keys){$Text=$Text.Replace('$CONTENT_'+$id+'/','$CONTENT_DATA/MMTSource/'+$id+'/').Replace('$CONTENT_'+$id+'\\','$CONTENT_DATA/MMTSource/'+$id+'/')}
 # These are mode-owned adapters inserted by the shared catalog selector.
 $Text=$Text -replace '\$CONTENT_DATA/MMTSource/[^/]+/Scripts/PlaytestElevator\.lua','$CONTENT_DATA/Scripts/PlaytestElevator.lua'
 return $Text
}
$publication=$null
try{
 if(!$PrepareOnly -and (Get-Process ScrapMechanic -ErrorAction SilentlyContinue)){throw 'Close the running game before starting Test World.'}
 $mounts=Get-ModMounts
 $resolved=Resolve-WorldResource $WorldPath $null
 if([IO.Path]::GetExtension($resolved) -ne '.world'){throw 'Save a .world file before testing.'}
 $world=Read-CatalogJson $resolved
 $cells=@($world.cellData)
 if(!$cells.Count){throw 'Place at least one tile in the world before testing.'}
 $sourceWorld=$null
 $probe=Split-Path $resolved -Parent
 while($probe){
  $desc=Join-Path $probe 'description.json'
  if(Test-Path -LiteralPath $desc){
   $definition=Read-CatalogJson $desc
   if($definition.localId -match '^[0-9a-f-]{36}$'){$sourceWorld=$probe;$mounts[[string]$definition.localId]=$probe;break}
  }
  $next=Split-Path $probe -Parent;if($next -eq $probe){break};$probe=$next
 }
 $tileFiles=@{};$groups=@{};$cellPaths=@{};$namespaceByFile=@{}
 foreach($cell in $cells){
  if([Math]::Abs([long]$cell.x) -gt 16384 -or [Math]::Abs([long]$cell.y) -gt 16384){throw 'World coordinates exceed the supported playtest range.'}
  if(!$cell.path){continue}
  $file=Resolve-WorldResource $cell.path $sourceWorld
  $ns='';$source=$null
  foreach($id in $mounts.Keys){if($file.StartsWith($mounts[$id]+'\',[StringComparison]::OrdinalIgnoreCase)){$ns=$id;$source=$mounts[$id];break}}
  $runtimePath=$cell.path
  if($ns){$runtimePath='$CONTENT_DATA/MMTSource/'+$ns+'/'+$file.Substring($source.Length+1).Replace('\','/')}
  elseif($file.StartsWith($GameRoot+'\Data\',[StringComparison]::OrdinalIgnoreCase)){$runtimePath='$GAME_DATA/'+$file.Substring($GameRoot.Length+6).Replace('\','/')}
  elseif($file.StartsWith($GameRoot+'\Survival\',[StringComparison]::OrdinalIgnoreCase)){$runtimePath='$SURVIVAL_DATA/'+$file.Substring($GameRoot.Length+10).Replace('\','/')}
  else{throw "Tile is outside a mounted content folder: $file"}
  $cell.path=$runtimePath;$cellPaths[$runtimePath]=$file;$namespaceByFile[$file]=$ns
  if($tileFiles.ContainsKey($file)){continue}
  $bytes=[IO.File]::ReadAllBytes($file)
  if($bytes.Length -lt 60 -or [Text.Encoding]::ASCII.GetString($bytes,0,4) -ne 'TILE'){throw "Invalid binary tile: $file"}
  $w=[BitConverter]::ToInt32($bytes,32);$h=[BitConverter]::ToInt32($bytes,36)
  if($w -lt 1 -or $h -lt 1 -or $w -gt 128 -or $h -gt 128){throw "Unsupported tile dimensions: $file"}
  $entry=@{Bytes=$bytes;Width=$w;Height=$h;File=$file;Source=$source;Namespace=$ns;RuntimePath=$runtimePath}
  $tileFiles[$file]=$entry;$key=if($source){$source}else{'stock'}
  if(!$groups.ContainsKey($key)){$groups[$key]=[Collections.Generic.List[object]]::new()};$groups[$key].Add($entry)
 }
 Repair-WorldRectangles $cells $tileFiles $cellPaths
 # Painted biome cells pick a stock tile at runtime. Include only candidates for biomes used here.
 $biomes=@{1='meadow';2='forest';3='desert';4='field';5='burntForest';6='autumnForest';8='lake'}
 $used=@($world.cornerData | Select-Object -ExpandProperty type -Unique)
 if(@($cells | Where-Object {!$_.path}).Count){foreach($type in $used){
  $biome=$biomes[[int]$type];if(!$biome){continue}
  $scriptFile=Join-Path $GameRoot ('Survival\Scripts\terrain\overworld\type_'+$biome+'.lua')
  foreach($match in [regex]::Matches([IO.File]::ReadAllText($scriptFile),'"(\$[A-Z_]+/[^"\r\n]+\.tile)"')){
   $file=Resolve-WorldResource $match.Groups[1].Value $null;if($tileFiles.ContainsKey($file)){continue}
   $bytes=[IO.File]::ReadAllBytes($file);$entry=@{Bytes=$bytes;Width=[BitConverter]::ToInt32($bytes,32);Height=[BitConverter]::ToInt32($bytes,36);File=$file;Source=$null;Namespace='';RuntimePath=$match.Groups[1].Value}
   $tileFiles[$file]=$entry;if(!$groups.ContainsKey('stock')){$groups.stock=[Collections.Generic.List[object]]::new()};$groups.stock.Add($entry)
  }
 }}
 if(!$tileFiles.Count){throw 'Place a tile or paint ground before starting Test World.'}
 $profiles=@(Get-ChildItem (Join-Path $env:APPDATA 'Axolot Games\Scrap Mechanic\User') -Directory -Filter 'User_*')
 $profile=@($profiles|Where-Object {$resolved.StartsWith($_.FullName+'\',[StringComparison]::OrdinalIgnoreCase)})
 if(!$profile.Count -and $profiles.Count -eq 1){$profile=$profiles}
 if($profile.Count -ne 1){throw 'Could not identify the active Scrap Mechanic profile for this world.'}
 $elevatorHints=@(foreach($cell in $cells){if(!$cell.path){continue};$file=$cellPaths[$cell.path];foreach($hint in @(Get-PlaytestElevatorHints $file)){if($hint.x -eq $cell.offsetX -and $hint.y -eq $cell.offsetY){[pscustomobject]@{tag=$hint.tag;x=$cell.x;y=$cell.y}}}})
 $sources=@($groups.Values|ForEach-Object {$_[0].Source}|Where-Object {$_}|Sort-Object -Unique)
 $destinations=@(Find-PlaytestElevatorDestinations $elevatorHints $sources @($tileFiles.Keys))
 foreach($dest in $destinations){
  $file=$dest.File;$ns='';$source=$dest.Source
  if($source){foreach($id in $mounts.Keys){if($mounts[$id] -eq $source){$ns=$id;break}}}
  $runtimePath=if($ns){'$CONTENT_DATA/MMTSource/'+$ns+'/'+$file.Substring($source.Length+1).Replace('\','/')}else{'$SURVIVAL_DATA/'+$file.Substring($GameRoot.Length+10).Replace('\','/')}
  $b=[IO.File]::ReadAllBytes($file);$entry=@{File=$file;Bytes=$b;Width=[BitConverter]::ToInt32($b,32);Height=[BitConverter]::ToInt32($b,36);Source=$source;Namespace=$ns;RuntimePath=$runtimePath}
  $dest|Add-Member RuntimePath $runtimePath -Force
  $tileFiles[$file]=$entry;$key=if($source){$source}else{'stock'}
  if(!$groups.ContainsKey($key)){$groups[$key]=[Collections.Generic.List[object]]::new()};$groups[$key].Add($entry)
 }
 $merged=@{Files=@();Blocks=@();WedgeDefinitions=@();BlockDefinitions=@();PartDefinitions=@();Assets=@();Harvestables=@();Kinematics=@();Clutter=@();Scriptables=@();Tools=@();InventoryIds=@()}
 $definitions=@{};foreach($kind in 'WedgeDefinitions','BlockDefinitions','PartDefinitions','Assets','Harvestables','Kinematics','Clutter','Scriptables','Tools'){$definitions[$kind]=@{}}
 $copies=@{};$ids=[Collections.Generic.HashSet[string]]::new();$blocks=[Collections.Generic.HashSet[string]]::new()
 foreach($group in $groups.Values){
  $first=$group[0];$rest=@($group|Select-Object -Skip 1)
  $content=Get-TileContent $first.Bytes $first.Width $first.Height $first.Source (Join-Path $profile[0].FullName 'Blueprints') $rest
  $merged.ExtraCharacters=@($merged.ExtraCharacters)+@($content.ExtraCharacters)
  foreach($id in $content.InventoryIds){[void]$ids.Add($id)};foreach($id in $content.Blocks){[void]$blocks.Add($id)}
  foreach($kind in $definitions.Keys){foreach($entry in $content[$kind]){
   $json=Rewrite-WorldPaths (ConvertTo-Json -InputObject $entry -Depth 100 -Compress) $first.Namespace
   $value=ConvertFrom-Json $json;$id=[string]$value.uuid;if(!$id){throw "A $kind definition has no UUID."}
   if($definitions[$kind].ContainsKey($id)){
    # Stock entries repeated across groups are identical except for their inventory visibility.
    $existing=$definitions[$kind][$id]
    if($value.showInInventory){$existing|Add-Member showInInventory $true -Force;$existing|Add-Member hidden $false -Force}
   }else{$definitions[$kind][$id]=$value}
  }}
  foreach($file in $content.Files){$relative='MMTSource/'+$first.Namespace+'/'+$file.Substring($first.Source.Length+1).Replace('\','/');$copies[$relative]=@{File=$file;Namespace=$first.Namespace}}
 }
 foreach($tile in $tileFiles.Values){if($tile.Namespace){$copies[$tile.RuntimePath.Substring(14)]=@{File=$tile.File;Namespace=$tile.Namespace}}}
 foreach($kind in $definitions.Keys){$merged[$kind]=@($definitions[$kind].Values)}
 $merged.InventoryIds=@($ids);$merged.Blocks=@($blocks)
 $minX=[int]($cells|Measure-Object x -Minimum).Minimum;$maxX=[int]($cells|Measure-Object x -Maximum).Maximum
 $minY=[int]($cells|Measure-Object y -Minimum).Minimum;$maxY=[int]($cells|Measure-Object y -Maximum).Maximum
 # World playtests always start at the geometric center of the saved cell bounds.
 # Runtime ground casting places the character above the center's loaded surface.
 $spawn=@((($minX+$maxX+1)*32.0),(($minY+$maxY+1)*32.0),32.0)
 $hasSpawn=$false
 $voxelIndex=0
 if($VoxelSet){
  $sets=(Read-CatalogJson (Join-Path $GameRoot 'Survival/Terrain/Materials/voxel_materialset_list.json')).voxelMaterialSetList
  for($i=0;$i -lt $sets.Count;$i++){if($sets[$i].materialSet -eq $VoxelSet){$voxelIndex=$i;break}}
 }
 $voxel=Get-TileVoxelMaterial 0 $voxelIndex
 $creativePath='$GAME_DATA/Terrain/Materials/voxel_materialset_creative.voxelmaterialset'
 if($VoxelSet -eq $creativePath){$voxel=@{Path=$creativePath;Profile='Overworld'}}
 $request=[ordered]@{name=[IO.Path]::GetFileName($resolved);isWorld=$true;cutsceneDemo=$true;minX=$minX;minY=$minY;maxX=$maxX;maxY=$maxY;width=($maxX-$minX+1);height=($maxY-$minY+1);ground=$true;borderCells=0;skyMode=0;groundMaterial=Get-TileGroundMaterial $GroundSet;voxelMaterial=$voxel.Path;miningProfile=$voxel.Profile;spawn=$spawn;hasSpawnNode=$hasSpawn;spawnCellX=[int][Math]::Floor($spawn[0]/64);spawnCellY=[int][Math]::Floor($spawn[1]/64);inventoryCount=$merged.InventoryIds.Count;blocks=$merged.Blocks;tileCount=$tileFiles.Count}
 $request['key']='main';$request['elevatorHints']=$elevatorHints
 $request['inventoryIds']=@($merged.InventoryIds)
 $request.tileInfo=@{}
 foreach($tile in $tileFiles.Values){$request.tileInfo[$tile.RuntimePath]=@{width=$tile.Width;height=$tile.Height;legacyDungeon=($tile.Bytes[59] -eq 1 -and ($tile.Bytes[57] -band 240) -ne 208)}}
 if($PrepareOnly){$request|ConvertTo-Json -Depth 6;return}
 $modePath=if($StageOnly){if(!$Destination){throw 'StageOnly requires a destination folder.'};[IO.Path]::GetFullPath($Destination)}else{Join-Path $profile[0].FullName 'Mods\Tile Maker Playtest'}
 $publication=Enter-PlaytestPublication $modePath
 $session=Join-Path $env:LOCALAPPDATA 'SMTileMakerMod\Playtest';[void][IO.Directory]::CreateDirectory($session)
 $stage=Join-Path $session ('WorldContent-'+[Guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($stage)
 foreach($relative in $copies.Keys){
  $entry=$copies[$relative];$dest=Join-Path $stage $relative;[void][IO.Directory]::CreateDirectory((Split-Path $dest -Parent))
  if([IO.Path]::GetExtension($dest) -in '.lua','.json','.rend','.effect','.material','.blueprint'){
   [IO.File]::WriteAllText($dest,(Rewrite-WorldPaths ([IO.File]::ReadAllText($entry.File)) $entry.Namespace))
  }else{[IO.File]::Copy($entry.File,$dest,$true)}
  $merged.Files+=,$dest
 }
 if(Test-Path -LiteralPath $modePath){if((Read-CatalogJson (Join-Path $modePath 'description.json')).localId -ne 'acd36a40-a647-42bc-8de9-4a545cc87851'){throw 'A different mod occupies the playtest folder.'}}
 [void][IO.Directory]::CreateDirectory($modePath);Copy-Item (Join-Path $PSScriptRoot 'Mode\*') $modePath -Recurse -Force
 Export-TileContent $merged $stage $modePath
 $request.iconCount=$merged.IconCount;$request.lootShapes=@{}
 foreach($shape in @($merged.BlockDefinitions)+@($merged.PartDefinitions)){$request.lootShapes[$shape.uuid]=$true}
 [IO.File]::Copy((Join-Path $PSScriptRoot 'WorldTerrain.lua'),(Join-Path $modePath 'Scripts\Terrain.lua'),$true)
 [IO.File]::Copy((Join-Path $PSScriptRoot 'MMTHeight.lua'),(Join-Path $modePath 'Scripts\MMTHeight.lua'),$true)
 Publish-PlaytestElevatorDestinations $modePath $request $destinations
 Install-PlaytestScripts $modePath $request -IsWorld
 [IO.File]::WriteAllText((Join-Path $modePath 'World.json'),($world|ConvertTo-Json -Depth 100))
 [IO.File]::WriteAllText((Join-Path $modePath 'Request.json'),($request|ConvertTo-Json -Depth 6))
 Assert-PlaytestPublication $modePath $request
 $save=Join-Path $session 'World Maker Playtest.db';[IO.File]::Copy((Join-Path $PSScriptRoot 'EmptyPlaytest.db'),$save,$true)
 # Only our freshly-created staging tree is removed, after its files have been copied.
 $stageFull=[IO.Path]::GetFullPath($stage);if($stageFull.StartsWith([IO.Path]::GetFullPath($session)+'\') -and (Split-Path $stageFull -Leaf) -like 'WorldContent-*'){Remove-Item -LiteralPath $stageFull -Recurse -Force}
 if($StageOnly){$request|ConvertTo-Json -Depth 6;return}
 $time=[DateTime]::UtcNow;Start-Process ('steam://run/387990//'+[Uri]::EscapeDataString('-open "'+$save+'"')+'/');Watch-PlaytestExit $save $time
}catch{
 if($PrepareOnly -or $StageOnly){throw}
 $log=Join-Path $env:LOCALAPPDATA 'SMTileMakerMod\Playtest\WorldLaunchError.log';[void][IO.Directory]::CreateDirectory((Split-Path $log -Parent));[IO.File]::WriteAllText($log,($_|Out-String))
 Add-Type -AssemblyName System.Windows.Forms;[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'MMT Test World');exit 1
}finally{
 if($publication){$publication.ReleaseMutex();$publication.Dispose()}
}
