[CmdletBinding()]
param([switch]$TerrainEdge, [switch]$AnimationPreview, [switch]$CustomTileSize, [switch]$Playtest, [switch]$FastLoad, [switch]$LevelBrush, [switch]$FavouritesFix, [switch]$ExtraVTMaterials, [string]$GameRoot, [switch]$ValidateOnly, [switch]$Quiet)
$ErrorActionPreference='Stop'
if(!$GameRoot){. (Join-Path (Split-Path $PSScriptRoot -Parent) 'asset-converter\SteamPaths.ps1');$GameRoot=Find-ScrapMechanic}
. (Join-Path $PSScriptRoot 'LauncherPaths.ps1')
. (Join-Path $PSScriptRoot 'ParentTemplate.ps1')
function HashFile([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
function HexBytes([string]$Hex) {
 $result=New-Object byte[] ($Hex.Length/2)
 for($i=0;$i -lt $result.Length;$i++){$result[$i]=[Convert]::ToByte($Hex.Substring($i*2,2),16)}
 return ,$result
}
try {
 $manifest=Get-Content (Join-Path $PSScriptRoot 'vt-patch.json') -Raw | ConvertFrom-Json
 $exe=Join-Path $GameRoot $manifest.executable
 $icon=Join-Path $GameRoot $manifest.icon
 $original=$manifest.originalSha256; $flags=0; if($TerrainEdge){$flags+=4}; if($AnimationPreview){$flags+=8}; if($CustomTileSize){$flags+=16}; if($Playtest){$flags+=32}; if($FastLoad){$flags+=64}; if($LevelBrush){$flags+=128}; if($FavouritesFix){$flags+=256}; if($ExtraVTMaterials){$flags+=512}; $variant=$manifest.variants.([string]$flags); $patched=$variant.sha256
 $exeHash=HashFile $exe; $iconHash=HashFile $icon
 $knownHashes=@($manifest.variants.PSObject.Properties.Value | ForEach-Object {$_.sha256}); $knownHashes+=@($manifest.compatiblePreviousHashes)
 if($exeHash -notin $knownHashes){throw 'Unsupported or modified TileEditor.exe. This patch supports only the inspected build; no files were changed.'}
 if($iconHash -notin @($manifest.originalIconSha256,$manifest.patchedIconSha256,$manifest.previousIconSha256)){throw 'The voxel icon was changed by another mod. No files were changed.'}
 $parentTemplate=Get-MMTParentTemplateState -GameRoot $GameRoot -AppRoot $PSScriptRoot -Manifest $manifest -Enabled ([bool]$AnimationPreview)
 $keyTemplate=Get-MMTKeyTemplateState $GameRoot $PSScriptRoot $manifest ([bool]$AnimationPreview)
 if($ValidateOnly){Write-Output ('Compatible build. Current executable: '+$exeHash);exit 0}
 if(Get-Process TileEditor -ErrorAction SilentlyContinue){throw 'Close Tile Maker before applying or restoring mod features.'}
 if($Playtest){Set-MMTTileLauncher $GameRoot $PSScriptRoot}
 $wantExe=$variant.sha256
 $wantIcon=$manifest.originalIconSha256
 if($exeHash -eq $wantExe -and $iconHash -eq $wantIcon){Set-MMTParentTemplate $parentTemplate;Set-MMTParentTemplate $keyTemplate;Write-Output 'Already applied.';exit 0}
 $backup=Join-Path (Split-Path $PSScriptRoot) ('backups\'+$original.Substring(0,16))
 [IO.Directory]::CreateDirectory($backup) | Out-Null
 $backupExe=Join-Path $backup 'TileEditor.exe.original'
 $backupIcon=Join-Path $backup 'ed_icon_voxelmesh.png.original'
 if(-not (Test-Path -LiteralPath $backupIcon) -and $iconHash -ne $manifest.originalIconSha256){
  $legacyIcon=Join-Path (Split-Path $PSScriptRoot) 'backups\VT\ed_icon_voxelmesh.png.original'
  if((Test-Path -LiteralPath $legacyIcon) -and (HashFile $legacyIcon) -eq $manifest.originalIconSha256){[IO.File]::Copy($legacyIcon,$backupIcon)}
 }
 if($exeHash -eq $original -and -not (Test-Path -LiteralPath $backupExe)){[IO.File]::Copy($exe,$backupExe)}
 if($iconHash -eq $manifest.originalIconSha256 -and -not (Test-Path -LiteralPath $backupIcon)){[IO.File]::Copy($icon,$backupIcon)}
 if((HashFile $backupExe) -ne $original -or (HashFile $backupIcon) -ne $manifest.originalIconSha256){throw 'Original backup verification failed.'}
 $bytes=[IO.File]::ReadAllBytes($backupExe)
 if($flags -ne 0){
  $sectionPath=Join-Path $PSScriptRoot 'VT-section.bin'
  if((HashFile $sectionPath) -ne $manifest.sectionSha256){throw 'Native section verification failed.'}
  $section=[IO.File]::ReadAllBytes($sectionPath)
  $expanded=New-Object byte[] ([int]$variant.length)
  [Array]::Copy($bytes,0,$expanded,0,$bytes.Length)
  [Array]::Copy($section,0,$expanded,$bytes.Length,$section.Length)
  $bytes=$expanded
 }
 if($flags -ne 0){
  foreach($patch in $variant.patches){
   $old=HexBytes $patch.original; $new=HexBytes $patch.patched
   for($i=0;$i -lt $old.Length;$i++){if($bytes[$patch.offset+$i] -ne $old[$i]){throw 'Patch byte verification failed.'}}
   [Array]::Copy($new,0,$bytes,[int]$patch.offset,$new.Length)
  }
 }
 $exeTemp=$exe+'.vt.tmp'; $iconTemp=$icon+'.vt.tmp'
 [IO.File]::WriteAllBytes($exeTemp,$bytes)
 $iconSource=$backupIcon
 [IO.File]::Copy($iconSource,$iconTemp,$true)
 if((HashFile $exeTemp) -ne $wantExe -or (HashFile $iconTemp) -ne $wantIcon){throw 'Prepared patch verification failed.'}
 # File.Replace requires rollback paths on the same volume as the game files.
 # Only after the pair is verified do we copy history to the mod's drive.
 $exeRollback=$exe+'.vt.previous'
 $iconRollback=$icon+'.vt.previous'
 [IO.File]::Replace($iconTemp,$icon,$iconRollback)
 try { [IO.File]::Replace($exeTemp,$exe,$exeRollback) } catch {
  [IO.File]::Copy($iconRollback,$icon,$true)
  throw
 }
 if((HashFile $exe) -ne $wantExe -or (HashFile $icon) -ne $wantIcon){throw 'Installed patch verification failed.'}
 foreach($local in @($exeRollback,$iconRollback)){
  $historyName=if($local -eq $exeRollback){'TileEditor.exe.previous'}else{'ed_icon_voxelmesh.png.previous'}
  $history=Join-Path $backup $historyName
  try {
   $rollbackHash=HashFile $local
   [IO.File]::Copy($local,$history,$true)
   if((HashFile $history) -ne $rollbackHash){throw 'Rollback archive verification failed.'}
   Remove-Item -LiteralPath $local -Force -ErrorAction Stop
  } catch {
   Write-Warning ('Patch applied. Previous file retained beside the game because archiving failed: '+$local)
  }
 }
 Set-MMTParentTemplate $parentTemplate;Set-MMTParentTemplate $keyTemplate
 Write-Output ('Applied feature flags: '+$flags)
 exit 0
} catch {
 Write-Error $_ -ErrorAction Continue
 if(-not $ValidateOnly -and -not $Quiet){Add-Type -AssemblyName System.Windows.Forms; [Windows.Forms.MessageBox]::Show($_.Exception.Message,'MMT Menu') | Out-Null}
 exit 1
}
