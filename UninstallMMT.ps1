$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
try {
 $admin=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
 $shell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
 if(!$admin.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){
  Start-Process -FilePath $shell -WindowStyle Hidden -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'"')
  exit
 }
 $root=$PSScriptRoot
 $menu=Join-Path $root 'MMT Menu.exe'
 $protected=(Test-Path -LiteralPath "$root\source") -or (Test-Path -LiteralPath "$root\.git") -or (Test-Path -LiteralPath "$root\github")
 $prompt='Restore the original editors and remove installed MMT files? Backups, settings, modified files and Custom Game projects will be kept.'
 if($protected){$prompt='This is a development folder. Restore the original editors and unregister MMT? All development files will be kept.'}
 if([Windows.Forms.MessageBox]::Show($prompt,'Uninstall MMT Menu','YesNo','Question','Button2') -ne 'Yes'){exit}
 if(Get-Process TileEditor,WorldBuilder,ModTool,ScrapMechanic -ErrorAction SilentlyContinue){throw 'Close Scrap Mechanic and its editors before uninstalling.'}
 . "$root\asset-converter\SteamPaths.ps1"
 . "$root\app\Connection.ps1"
 $game=Find-ScrapMechanic
 $world=Get-Content "$root\app\world-patch.json" -Raw|ConvertFrom-Json
 $inventory=Get-Content "$root\installed-files.json" -Raw|ConvertFrom-Json
 & $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$root\app\ApplySettings.ps1" -GameRoot $game -TileFlags 0 -WorldFlags 0 -Quiet
 if($LASTEXITCODE -or !(Get-MMTConnection -AppRoot "$root\app" -GameRoot $game -TileFlags 0 -WorldFlags 0).Connected){
  throw 'Could not verify restoration. MMT files and backups have been retained. Check your game version before retrying.'
 }
 function Remove-OwnedFile([string]$Base,[string]$Name,[string]$Expected){
  if($Name -match '(^[\\/]|:|\.\.)'){throw 'Invalid installation record.'}
  $file=Join-Path $Base $Name
  if(!(Test-Path -LiteralPath $file -PathType Leaf)){return}
  $cursor=$Base
  foreach($part in ($Name -split '[\\/]')){
   $cursor=Join-Path $cursor $part
   if((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){return}
  }
  if((Get-FileHash -LiteralPath $file).Hash -eq $Expected){Remove-Item -LiteralPath $file -Force}
 }
 foreach($kind in 'Tile','World'){
  $bytes=Get-MMTTestShimBytes $game "$root\app" $kind
  $sha=[Security.Cryptography.SHA256]::Create()
  try{$hash=[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')}finally{$sha.Dispose()}
  Remove-OwnedFile $game ('Release/MMT'+$kind+'Test.ps1') $hash
 }
 Remove-OwnedFile $game 'Data/Scripts/terrain/mmt_height.lua' $world.heightHelperSha256
 if($world.terrainAlias -match '^Data/Scripts/terrain/mmt_[0-9a-f]{8}\.lua$'){Remove-OwnedFile $game $world.terrainAlias $world.terrainPatchedSha256}
 if($world.helperAlias -match '^Data/Scripts/terrain/mh_[0-9a-f]{8}\.lua$'){Remove-OwnedFile $game $world.helperAlias $world.heightHelperSha256}
 $shortcut=Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'MMT Menu.lnk'
 if(Test-Path -LiteralPath $shortcut){
  $link=(New-Object -ComObject WScript.Shell).CreateShortcut($shortcut)
  if($link.TargetPath -eq $menu){Remove-Item -LiteralPath $shortcut}
 }
 $key='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\MMTMenu'
 if(!$protected){
  foreach($entry in $inventory){
   if($entry.file -match '^(app/|asset-converter/|playtest/|MMT Menu\.exe$|README\.txt$|LICENSE$|Uninstall MMT Menu\.cmd$|UninstallMMT\.ps1$)'){
    Remove-OwnedFile $root $entry.file $entry.sha256
   }
  }
  Remove-Item -LiteralPath "$root\installed-files.json"
 }
 if((Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).InstallLocation -eq $root){Remove-Item -LiteralPath $key}
 [void][Windows.Forms.MessageBox]::Show('Original editors restored. Backups and personal files were kept.','MMT Menu')
}catch{[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Uninstall failed');exit 1}
