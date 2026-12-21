function Resolve-ElevatorPrefab([string]$Resource,[string]$Source) {
 $root=$null;$relative=$null
 if($Resource.StartsWith('$CONTENT_DATA/')){$root=$Source;$relative=$Resource.Substring(14)}
 elseif($Resource.StartsWith('$SURVIVAL_DATA/')){$root=Join-Path $GameRoot 'Survival';$relative=$Resource.Substring(15)}
 elseif($Resource.StartsWith('$GAME_DATA/')){$root=Join-Path $GameRoot 'Data';$relative=$Resource.Substring(11)}
 if(!$root -or !$relative){return $null}
 $p=[IO.Path]::GetFullPath((Join-Path $root $relative))
 if($p.StartsWith($root.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $p -PathType Leaf)){return $p}
 return $null
}
function Test-ElevatorDependencies($Dependencies) {
 foreach($dep in @($Dependencies)){
  if(!(Test-Path -LiteralPath $dep.file -PathType Leaf)){return $false}
  $f=Get-Item -LiteralPath $dep.file
  if(($f.Length.ToString()+':'+$f.LastWriteTimeUtc.Ticks.ToString()) -ne $dep.stamp){return $false}
 }
 return $true
}
function Get-PlaytestElevatorHints([string]$Path) {
 if(!$script:MMTElevatorHints){$script:MMTElevatorHints=@{}}
 if(!$script:MMTElevatorDependencies){$script:MMTElevatorDependencies=@{}}
 $file=Get-Item -LiteralPath $Path
 $stamp=$file.FullName+':'+$file.Length+':'+$file.LastWriteTimeUtc.Ticks
 if($script:MMTElevatorHints.ContainsKey($stamp) -and (Test-ElevatorDependencies $script:MMTElevatorDependencies[$file.FullName])){return @($script:MMTElevatorHints[$stamp])}
 if(!('PlaytestTileReferences' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'PlaytestTileReferences.cs')}
 $bytes=[IO.File]::ReadAllBytes($Path)
 if($bytes.Length -lt 60 -or [Text.Encoding]::ASCII.GetString($bytes,0,4) -ne 'TILE'){return @()}
 $w=[BitConverter]::ToInt32($bytes,32);$h=[BitConverter]::ToInt32($bytes,36)
 if($w -lt 1 -or $h -lt 1 -or $w -gt 128 -or $h -gt 128){return @()}
 $refs=New-Object PlaytestTileReferences;$refs.ReadTile($bytes,$w,$h)
 $hints=[Collections.Generic.List[object]]::new()
 foreach($hint in $refs.ElevatorHints){$hints.Add([pscustomobject]@{tag=$hint.Tag;x=$hint.X;y=$hint.Y})}
 $source=Split-Path $file.FullName -Parent
 while($source -and !(Test-Path -LiteralPath (Join-Path $source 'description.json'))){$next=Split-Path $source -Parent;if($next -eq $source){$source=$null;break};$source=$next}
 $dependencies=@{};$prefabCache=@{};$processed=@{};$queue=[Collections.Generic.Queue[object]]::new()
 foreach($hint in $refs.PrefabHints){$queue.Enqueue(@{resource=$hint.Path;source=$source;x=$hint.X;y=$hint.Y;visited=@{}})}
 while($queue.Count){
  $hint=$queue.Dequeue();$p=Resolve-ElevatorPrefab $hint.resource $hint.source
  if(!$p -or $hint.visited.ContainsKey($p)){continue}
  $id=$p+':'+$hint.x+':'+$hint.y;if($processed.ContainsKey($id)){continue};$processed[$id]=$true
  $visited=@{}+ $hint.visited;$visited[$p]=$true
  if(!$prefabCache.ContainsKey($p)){
   $f=Get-Item -LiteralPath $p;$data=[IO.File]::ReadAllBytes($p)
   $dependencies[$p]=[pscustomobject]@{file=$p;stamp=($f.Length.ToString()+':'+$f.LastWriteTimeUtc.Ticks.ToString())}
   $prefab=New-Object PlaytestTileReferences;$prefab.ReadResource($data)
   $prefabCache[$p]=@{tags=@([PlaytestTileReferences]::GetElevatorTags($data));paths=@($prefab.Paths|Where-Object {$_.EndsWith('.prefab')})}
  }
  foreach($tag in $prefabCache[$p].tags){$hints.Add([pscustomobject]@{tag=$tag;x=$hint.x;y=$hint.y})}
  foreach($resource in $prefabCache[$p].paths){$queue.Enqueue(@{resource=$resource;source=$hint.source;x=$hint.x;y=$hint.y;visited=$visited})}
 }
 $hints=@($hints.ToArray()|Sort-Object tag,x,y -Unique)
 $script:MMTElevatorDependencies[$file.FullName]=@($dependencies.Values)
 $script:MMTElevatorHints[$stamp]=$hints
 return $hints
}
function Find-PlaytestElevatorDestinations([object[]]$Hints,[string[]]$Sources,[string[]]$Exclude) {
 $tags=@{};foreach($h in $Hints){$tags[[string]$h.tag]=$true};if(!$tags.Count){return @()}
 $excluded=@{};foreach($p in $Exclude){$excluded[[IO.Path]::GetFullPath($p)]=$true}
 $roots=@($Sources|Where-Object {$_}|Sort-Object -Unique)
 $roots+=Join-Path $GameRoot 'Survival'
 $cacheFile=Join-Path $env:LOCALAPPDATA 'SMTileMakerMod\ElevatorIndex-v4.json'
 $cache=@{};if(Test-Path -LiteralPath $cacheFile){try{$obj=Get-Content $cacheFile -Raw -Encoding UTF8|ConvertFrom-Json;foreach($p in $obj.PSObject.Properties){$cache[$p.Name]=$p.Value}}catch{}}
 $result=[Collections.Generic.List[object]]::new()
 foreach($root in $roots){
  $dir=Join-Path $root 'Terrain\Tiles';if(!(Test-Path -LiteralPath $dir)){continue}
  foreach($file in Get-ChildItem -LiteralPath $dir -Recurse -File -Filter '*.tile'){
   if($excluded.ContainsKey($file.FullName)){continue}
   $stamp=$file.Length.ToString()+':'+$file.LastWriteTimeUtc.Ticks.ToString()
   $item=$cache[$file.FullName]
   if(!$item -or $item.stamp -ne $stamp -or !(Test-ElevatorDependencies $item.dependencies)){
    try{$hints=@(Get-PlaytestElevatorHints $file.FullName)}catch{continue}
    $item=[pscustomobject]@{stamp=$stamp;hints=$hints;dependencies=@($script:MMTElevatorDependencies[$file.FullName])};$cache[$file.FullName]=$item
   }
   if(@($item.hints).Count){$result.Add([pscustomobject]@{File=$file.FullName;Source=$(if($Sources -contains $root){$root}else{$null});Hints=@($item.hints);Label=$file.BaseName})}
  }
 }
 [void][IO.Directory]::CreateDirectory((Split-Path $cacheFile -Parent))
 $temp=$cacheFile+'.'+[Guid]::NewGuid().ToString('N')+'.tmp';[IO.File]::WriteAllText($temp,($cache|ConvertTo-Json -Depth 8))
 if(Test-Path -LiteralPath $cacheFile){[IO.File]::Replace($temp,$cacheFile,[System.Management.Automation.Language.NullString]::Value)}else{[IO.File]::Move($temp,$cacheFile)}
 function Select-ConnectedFloors($Pool){
  $reachable=@{}+$tags;$selected=@{};$changed=$true
  while($changed){$changed=$false;foreach($candidate in $Pool){
   if($selected.ContainsKey($candidate.File)){continue}
   if(@($candidate.Hints|Where-Object {$reachable.ContainsKey([string]$_.tag)}).Count){
    $selected[$candidate.File]=$candidate;$changed=$true
    foreach($hint in $candidate.Hints){$reachable[[string]$hint.tag]=$true}
   }
  }}
  return @($selected.Values|Sort-Object File)
 }
 # Include connected onward stops as well as direct matches. A tagged branch
 # on an intermediate floor must remain usable without launching a new test.
 $custom=@(Select-ConnectedFloors @($result|Where-Object Source))
 if($custom.Count){return $custom};return @(Select-ConnectedFloors @($result|Where-Object {!$_.Source}))
}
function Publish-PlaytestElevatorDestinations([string]$Destination,$Request,[object[]]$Candidates){
 $records=[Collections.Generic.List[object]]::new();$index=0
 foreach($candidate in $Candidates){
  $index++;$key='floor'+$index;$relative="Terrain/Tiles/MMTDestinations/$key.tile"
  if(!$candidate.RuntimePath){
   $path=Join-Path $Destination $relative;[void][IO.Directory]::CreateDirectory((Split-Path $path -Parent))
   [IO.File]::Copy($candidate.File,$path,$true)
  }
  $bytes=[IO.File]::ReadAllBytes($candidate.File);$width=[BitConverter]::ToInt32($bytes,32);$height=[BitConverter]::ToInt32($bytes,36)
  $voxel=Get-TileVoxelMaterial $bytes[58]
  $data=[ordered]@{name=$candidate.Label;key=$key;width=$width;height=$height;ground=($bytes[59] -eq 0);skyMode=$(if($bytes[59] -eq 1){1}else{0});borderCells=1;partitionedDungeon=($bytes[59] -eq 1 -and ($bytes[57] -band 240) -eq 208);groundMaterial=$Request.groundMaterial;voxelMaterial=$voxel.Path;miningProfile=$voxel.Profile;spawn=@(32,32,32);spawnCellX=0;spawnCellY=0;hasSpawnNode=$false;lootShapes=$Request.lootShapes;tilePath=('$CONTENT_DATA/'+$relative);elevatorHints=@($candidate.Hints)}
  if($candidate.RuntimePath){$data.tilePath=$candidate.RuntimePath}
  $resource='$CONTENT_DATA/Destinations/'+$key+'.json'
  Install-PlaytestScripts $Destination $data -RequestResource $resource
  $target=Join-Path $Destination "Destinations/$key.json";[void][IO.Directory]::CreateDirectory((Split-Path $target -Parent));[IO.File]::WriteAllText($target,($data|ConvertTo-Json -Depth 10))
  $records.Add([ordered]@{key=$key;label=$candidate.Label;request=$resource;hints=@($candidate.Hints);worldScript=$data.worldScript})
 }
 $Request['elevatorDestinations']=@($records.ToArray())
}
