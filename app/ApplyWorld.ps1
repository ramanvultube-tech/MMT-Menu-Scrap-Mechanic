param([switch]$HeightBrush,[switch]$WorldTest,[switch]$CustomWorldSize,[string]$GameRoot,[switch]$ValidateOnly,[switch]$Quiet)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'LauncherPaths.ps1')
if(!$GameRoot){. (Join-Path (Split-Path $PSScriptRoot -Parent) 'asset-converter\SteamPaths.ps1');$GameRoot=Find-ScrapMechanic}
function HashFile([string]$Path){(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function HexBytes([string]$Hex){$b=New-Object byte[] ($Hex.Length/2);for($i=0;$i -lt $b.Length;$i++){$b[$i]=[Convert]::ToByte($Hex.Substring($i*2,2),16)};return ,$b}
try{
 $manifest=Get-Content (Join-Path $PSScriptRoot 'world-patch.json') -Raw|ConvertFrom-Json
 $root=Split-Path $PSScriptRoot -Parent;$exe=Join-Path $GameRoot $manifest.executable
 $flags=0;if($HeightBrush){$flags+=1};if($WorldTest){$flags+=2};if($CustomWorldSize){$flags+=4};$variant=$manifest.variants.([string]$flags)
 $hash=HashFile $exe;$known=@($manifest.variants.PSObject.Properties.Value|ForEach-Object sha256)+@($manifest.compatiblePreviousHashes)
 if($hash -notin $known){throw 'Unsupported or modified WorldBuilder.exe. No files were changed.'}
 $terrain=Join-Path $GameRoot 'Data\Scripts\terrain\terrain_custom.lua'
 $terrainHash=HashFile $terrain
 if($terrainHash -notin (@($manifest.terrainOriginalSha256,$manifest.terrainPatchedSha256)+@($manifest.compatibleTerrainHashes))){throw 'terrain_custom.lua was changed by another mod. No files were changed.'}
 if((HashFile (Join-Path $PSScriptRoot 'World-section.bin')) -ne $manifest.sectionSha256){throw 'World Builder payload verification failed.'}
 if((HashFile (Join-Path $PSScriptRoot 'terrain_custom.mmt.lua')) -ne $manifest.terrainPatchedSha256 -or (HashFile (Join-Path $root 'playtest\MMTHeight.lua')) -ne $manifest.heightHelperSha256){throw 'World Builder runtime helper verification failed.'}
 if($ValidateOnly){Write-Output 'World Builder and terrain script are compatible.';exit 0}
 if(Get-Process WorldBuilder -ErrorAction SilentlyContinue){throw 'Close World Builder before applying these features.'}
 $wantedTerrain=if($flags){$manifest.terrainPatchedSha256}else{$manifest.terrainOriginalSha256}
 $runtimeChange=$terrainHash -ne $wantedTerrain
 $installedHelper=Join-Path $GameRoot 'Data\Scripts\terrain\mmt_height.lua'
 if($flags){if(!(Test-Path -LiteralPath $installedHelper)){$runtimeChange=$true}elseif((HashFile $installedHelper) -ne $manifest.heightHelperSha256){$runtimeChange=$true}}
 if($runtimeChange -and (!$flags -or !$manifest.terrainAlias) -and (Get-Process ModTool -ErrorAction SilentlyContinue)){throw 'Close the Mod Tool as well as World Builder before changing world scripts. The Mod Tool caches Lua files for editors it launches.'}

 $backup=Join-Path $root ('backups\world-'+$manifest.originalSha256.Substring(0,16));[void][IO.Directory]::CreateDirectory($backup)
 $originalExe=Join-Path $backup 'WorldBuilder.exe.original';$originalTerrain=Join-Path $backup 'terrain_custom.lua.original'
 if(!(Test-Path -LiteralPath $originalExe) -and $hash -eq $manifest.originalSha256){[IO.File]::Copy($exe,$originalExe)}
 if(!(Test-Path -LiteralPath $originalTerrain) -and $terrainHash -eq $manifest.terrainOriginalSha256){[IO.File]::Copy($terrain,$originalTerrain)}
 if((HashFile $originalExe) -ne $manifest.originalSha256 -or (HashFile $originalTerrain) -ne $manifest.terrainOriginalSha256){throw 'Original World Builder backups failed verification.'}
 $bytes=[IO.File]::ReadAllBytes($originalExe)
 if($flags){$payload=[IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'World-section.bin'));$prepared=New-Object byte[] ([int]$variant.length);[Array]::Copy($bytes,$prepared,$bytes.Length);[Array]::Copy($payload,0,$prepared,$bytes.Length,$payload.Length);$bytes=$prepared
  foreach($patch in $variant.patches){$old=HexBytes $patch.original;$new=HexBytes $patch.patched;for($i=0;$i -lt $old.Length;$i++){if($bytes[$patch.offset+$i] -ne $old[$i]){throw 'World Builder patch bytes do not match.'}};[Array]::Copy($new,0,$bytes,[int]$patch.offset,$new.Length)}
 }
 $hashAlgorithm=[Security.Cryptography.SHA256]::Create();$preparedHash=([BitConverter]::ToString($hashAlgorithm.ComputeHash($bytes))).Replace('-','').ToLowerInvariant();$hashAlgorithm.Dispose()
 if($preparedHash -ne $variant.sha256){throw 'Prepared World Builder failed hash verification.'}
 $helper=Join-Path $GameRoot 'Data\Scripts\terrain\mmt_height.lua';$shim=Join-Path $GameRoot 'Release\MMTWorldTest.ps1'
 $shimBytes=Get-MMTTestShimBytes $GameRoot $PSScriptRoot World
 if((Test-Path -LiteralPath $shim) -and !([IO.File]::ReadAllText($shim).StartsWith('# MMT Menu managed'))){throw 'An unrelated MMTWorldTest.ps1 exists in the game folder.'}
 if((Test-Path -LiteralPath $helper) -and !([IO.File]::ReadAllText($helper).StartsWith('-- World elevation shared'))){throw 'An unrelated mmt_height.lua exists in the game folder.'}
 $changes=@(@{Path=$exe;Bytes=$bytes},@{Path=$terrain;Bytes=[IO.File]::ReadAllBytes($(if($flags){Join-Path $PSScriptRoot 'terrain_custom.mmt.lua'}else{$originalTerrain}))})
 if($flags){$changes+=@(@{Path=$helper;Bytes=[IO.File]::ReadAllBytes((Join-Path $root 'playtest\MMTHeight.lua'))},@{Path=$shim;Bytes=$shimBytes})}
 if($flags -and $manifest.terrainAlias){
  foreach($entry in @(@($manifest.terrainAlias,'terrain'),@($manifest.helperAlias,'helper'))){
   $relative=$entry[0]
   if($relative -notmatch '^Data/Scripts/terrain/(mmt|mh)_[0-9a-f]{8}\.lua$'){throw 'Invalid versioned terrain resource path.'}
   $target=Join-Path $GameRoot $relative
   $source=if($entry[1] -eq 'terrain'){Join-Path $PSScriptRoot 'terrain_custom.mmt.lua'}else{Join-Path $root 'playtest\MMTHeight.lua'}
   if((Test-Path -LiteralPath $target) -and (HashFile $target) -ne (HashFile $source)){throw 'An unrelated file occupies the versioned terrain resource path.'}
   $changes+=@{Path=$target;Bytes=[IO.File]::ReadAllBytes($source)}
  }
 }

 $completed=[Collections.Generic.List[object]]::new()
 try{
  foreach($change in $changes){
   $path=$change.Path;$previous=$null;if(Test-Path -LiteralPath $path){$previous=[IO.File]::ReadAllBytes($path)}
   $temp=$path+'.mmt.tmp';[IO.File]::WriteAllBytes($temp,$change.Bytes)
   if($previous){[IO.File]::Replace($temp,$path,($path+'.mmt.rollback'))}else{[IO.File]::Move($temp,$path)}
   $completed.Add(@{Path=$path;Bytes=$previous})
  }
  if((HashFile $exe) -ne $variant.sha256){throw 'Installed World Builder failed verification.'}
  foreach($change in $changes){
   $rollback=$change.Path+'.mmt.rollback'
   if(Test-Path -LiteralPath $rollback){
    $archive=Join-Path $backup ((Split-Path $change.Path -Leaf)+'.previous')
    [IO.File]::Copy($rollback,$archive,$true)
    if((HashFile $archive) -eq (HashFile $rollback)){Remove-Item -LiteralPath $rollback}
   }
  }
 }catch{
  foreach($change in $completed){if($null -ne $change.Bytes){[IO.File]::WriteAllBytes($change.Path,$change.Bytes)}elseif(Test-Path -LiteralPath $change.Path){Remove-Item -LiteralPath $change.Path}}
  throw
 }
 Write-Output ('World Builder features applied: '+$flags);exit 0
}catch{Write-Error $_ -ErrorAction Continue;if(!$ValidateOnly -and !$Quiet){Add-Type -AssemblyName System.Windows.Forms;[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'MMT Menu')};exit 1}
