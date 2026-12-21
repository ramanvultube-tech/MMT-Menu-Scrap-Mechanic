# Shared by Apply settings and Reconnect. A healthy check never rewrites files.
. (Join-Path $PSScriptRoot 'LauncherPaths.ps1')
function Get-MMTConnection {
 param([Parameter(Mandatory)][string]$GameRoot,[int]$TileFlags,[int]$WorldFlags,[string]$AppRoot=$PSScriptRoot)
 $tile=Get-Content -LiteralPath (Join-Path $AppRoot 'vt-patch.json') -Raw|ConvertFrom-Json
 $world=Get-Content -LiteralPath (Join-Path $AppRoot 'world-patch.json') -Raw|ConvertFrom-Json
 if(!$tile.variants.([string]$TileFlags) -or !$world.variants.([string]$WorldFlags)){throw 'Invalid MMT feature selection.'}
 $entries=@(
  @('Tile Maker',$tile.executable,$tile.variants.([string]$TileFlags).sha256),
  @('Editor category icon',$tile.icon,$tile.originalIconSha256),
  @('World Builder',$world.executable,$world.variants.([string]$WorldFlags).sha256),
  @('World terrain','Data/Scripts/terrain/terrain_custom.lua',$(if($WorldFlags){$world.terrainPatchedSha256}else{$world.terrainOriginalSha256}))
 )
 if($tile.cameraKeyTemplate){
  $spec=$tile.cameraKeyTemplate
  $entries+=,@('Camera key FOV',$spec.path,$(if($TileFlags -band 8){$spec.patchedSha256}else{$spec.originalSha256}))
 }
 if($tile.parentedTemplate){
  $spec=$tile.parentedTemplate
  $entries+=,@('Parent selectors',$spec.path,$(if($TileFlags -band 8){$spec.patchedSha256}else{$spec.originalSha256}))
 }
 if($WorldFlags){
  $entries+=,@('World height helper','Data/Scripts/terrain/mmt_height.lua',$world.heightHelperSha256)
  if($world.terrainAlias){$entries+=,@('Terrain alias',$world.terrainAlias,$world.terrainPatchedSha256)}
  if($world.helperAlias){$entries+=,@('Height alias',$world.helperAlias,$world.heightHelperSha256)}
  $root=Split-Path $AppRoot -Parent
  $bytes=Get-MMTTestShimBytes $GameRoot $AppRoot World
  $algorithm=[Security.Cryptography.SHA256]::Create()
  try{$hash=([BitConverter]::ToString($algorithm.ComputeHash($bytes))).Replace('-','').ToLowerInvariant()}finally{$algorithm.Dispose()}
  $entries+=,@('World test launcher','Release/MMTWorldTest.ps1',$hash)
 }
 $checks=@(foreach($entry in $entries){
  $path=Join-Path $GameRoot $entry[1]
  $actual=if(Test-Path -LiteralPath $path -PathType Leaf){(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()}else{'missing'}
  [pscustomobject]@{Component=$entry[0];Path=$path;Matches=($actual -eq $entry[2]);Expected=$entry[2];Actual=$actual}
 })
 if($TileFlags -band 32){
  $bytes=Get-MMTTestShimBytes $GameRoot $AppRoot Tile
  $path=Join-Path $GameRoot 'Release\MMTTileTest.ps1'
  $matches=(Test-Path -LiteralPath $path -PathType Leaf) -and [Convert]::ToBase64String([IO.File]::ReadAllBytes($path)) -eq [Convert]::ToBase64String($bytes)
  $checks+= [pscustomobject]@{Component='Tile test launcher';Path=$path;Matches=$matches;Expected='Current installed launcher';Actual=$(if($matches){'Current installed launcher'}else{'Missing or stale launcher'})}
 }
 [pscustomobject]@{GameRoot=$GameRoot;TileFlags=$TileFlags;WorldFlags=$WorldFlags;Connected=(@($checks|Where-Object {!$_.Matches}).Count -eq 0);Repaired=$false;Checks=$checks}
}

function Invoke-MMTReconnect {
 param([int]$TileFlags,[int]$WorldFlags,[string]$GameRoot,[string]$AppRoot=$PSScriptRoot)
 if(!$GameRoot){. (Join-Path (Split-Path $AppRoot -Parent) 'asset-converter\SteamPaths.ps1');$GameRoot=Find-ScrapMechanic}
 $state=Get-MMTConnection -GameRoot $GameRoot -TileFlags $TileFlags -WorldFlags $WorldFlags -AppRoot $AppRoot
 if($state.Connected){return $state}
 # Give a short compatibility error before launching any patch workers.
 foreach($entry in @(@('Tile Maker','TileEditor.exe','vt-patch.json'),@('World Builder','WorldBuilder.exe','world-patch.json'))){
  $spec=Get-Content -LiteralPath (Join-Path $AppRoot $entry[2]) -Raw|ConvertFrom-Json
  $current=($state.Checks|Where-Object Component -eq $entry[0]).Actual
  $known=@($spec.variants.PSObject.Properties.Value|ForEach-Object sha256)+@($spec.compatiblePreviousHashes)
  if($current -notin $known){
   $version=if($spec.targetVersion){'Scrap Mechanic '+$spec.targetVersion}else{'the supported editor version'}
   throw ('Unsupported or modified '+$entry[1]+'. This MMT build supports '+$version+'. Keep MMT off after a game update until a compatible MMT build is installed. No files were changed.')
  }
 }
 if(Get-Process TileEditor,WorldBuilder -ErrorAction SilentlyContinue){throw 'Save your work and close Tile Maker and World Builder, then click Reconnect again.'}
 $shell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
 $apply=Join-Path $AppRoot 'ApplySettings.ps1'
 $arguments='-NoProfile -ExecutionPolicy Bypass -File "'+$apply+'" -GameRoot "'+$GameRoot+'" -TileFlags '+$TileFlags+' -WorldFlags '+$WorldFlags+' -Quiet'
 $info=New-Object Diagnostics.ProcessStartInfo
 $info.FileName=$shell;$info.Arguments=$arguments;$info.UseShellExecute=$false;$info.CreateNoWindow=$true
 $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
 # Avoid inheriting PowerShell 7's module path in the Windows PowerShell worker.
 $info.EnvironmentVariables.Remove('PSModulePath')
 $process=New-Object Diagnostics.Process
 try{
  $process.StartInfo=$info;[void]$process.Start()
  $stdout=$process.StandardOutput.ReadToEndAsync();$stderr=$process.StandardError.ReadToEndAsync()
  $process.WaitForExit();$output=$stdout.GetAwaiter().GetResult();$errorText=$stderr.GetAwaiter().GetResult();$code=$process.ExitCode
 }finally{$process.Dispose()}
 if($code -ne 0){
  if($errorText -match 'UnauthorizedAccess|PermissionDenied|Access[^\r\n]*denied'){
   # Request Windows elevation only if normal installation lacks write access.
   $worker=Start-Process -FilePath $shell -Verb RunAs -WindowStyle Hidden -ArgumentList $arguments -Wait -PassThru
   if($worker.ExitCode -ne 0){throw 'Reconnect could not apply the features. The game files may be in use or unsupported.'}
  }else{throw ('Reconnect could not apply the features. '+$errorText.Trim())}
 }
 $state=Get-MMTConnection -GameRoot $GameRoot -TileFlags $TileFlags -WorldFlags $WorldFlags -AppRoot $AppRoot
 if(!$state.Connected){throw ('Reconnect verification failed: '+(($state.Checks|Where-Object {!$_.Matches}|ForEach-Object Component) -join ', '))}
 $state.Repaired=$true
 return $state
}
