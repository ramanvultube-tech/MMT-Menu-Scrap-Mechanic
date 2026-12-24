param([switch]$SetupMode)
$ErrorActionPreference='Stop'
$destination=Join-Path $env:ProgramFiles 'SM Tile maker mod'
$settingsPath=Join-Path $env:LOCALAPPDATA 'SMTileMakerMod\settings.json'
try{
 if(Get-Process TileEditor,WorldBuilder,ModTool -ErrorAction SilentlyContinue){throw 'Save your work and close both editors and the Mod Tool before installing MMT Menu.'}
 . (Join-Path $PSScriptRoot 'asset-converter\SteamPaths.ps1')
 $game=Find-ScrapMechanic
 # Public builds reconstruct derived files from the user's own game.
 foreach($specName in 'terrain_custom.mmt.lua.json','parentedkinematicparam.mmt.template.json'){
  $recipe=Join-Path $PSScriptRoot ('source/port917/'+$specName)
  if(!(Test-Path -LiteralPath $recipe)){continue}
  if($specName -eq 'parentedkinematicparam.mmt.template.json'){
   [IO.File]::Copy($recipe,(Join-Path $PSScriptRoot ('app/'+$specName)),$true)
  }
  $spec=Get-Content -LiteralPath $recipe -Raw | ConvertFrom-Json
  $output=Join-Path $PSScriptRoot $spec.output
  $original=Join-Path $game $spec.source
  $hash=(Get-FileHash -LiteralPath $original).Hash
  if($hash -eq $spec.result){[IO.File]::Copy($original,$output,$true);continue}
  if($hash -ne $spec.sha){throw 'Game template has changed. Turn MMT off and check the game version.'}
  $lines=[IO.File]::ReadAllLines($original)
  $merged=[Collections.Generic.List[string]]::new()
  foreach($op in $spec.ops){
   if($op.Count -eq 0){continue}
   if($op[0] -is [string]){foreach($line in $op){$merged.Add($line)}}
   else{for($i=$op[0];$i -lt $op[1];$i++){$merged.Add($lines[$i])}}
  }
  $text=$merged -join $spec.newline
  if($spec.end){$text+=$spec.newline}
  [IO.File]::WriteAllText($output,$text)
  if((Get-FileHash -LiteralPath $output).Hash -ne $spec.result){throw 'Could not reconstruct MMT resources.'}
 }
 $shell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
 foreach($apply in 'ApplyVT.ps1','ApplyWorld.ps1'){
  & $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot ('app\'+$apply)) -GameRoot $game -ValidateOnly
  if($LASTEXITCODE){throw 'The installed editor build could not be verified.'}
 }
 . (Join-Path $PSScriptRoot 'LocalResources.ps1')
 New-MMTLocalResources $game
 $upgradeFromMissingSave=(Test-Path -LiteralPath "$destination\installed-files.json") -and !(Test-Path -LiteralPath "$destination\playtest\EmptyPlaytest.db")
 $settings=[pscustomobject]@{schemaVersion=2;enabled=$true;features=[pscustomobject]@{playtest=$true;worldHeight=$true;worldTest=$true;customWorldSize=$true}}
 if(Test-Path -LiteralPath $settingsPath){$settings=Get-Content -LiteralPath $settingsPath -Raw|ConvertFrom-Json}
 if($upgradeFromMissingSave){
  foreach($feature in 'playtest','worldTest'){$settings.features|Add-Member -NotePropertyName $feature -NotePropertyValue $true -Force}
 }
 $settings.features.PSObject.Properties.Remove('vt');$settings.features.PSObject.Properties.Remove('vtLoadFix')
 $settings|Add-Member -NotePropertyName schemaVersion -NotePropertyValue 2 -Force
 foreach($feature in 'playtest','worldHeight','worldTest','customWorldSize','levelBrush','favouritesFix'){if($settings.features.$feature -isnot [bool]){$settings.features|Add-Member -NotePropertyName $feature -NotePropertyValue $true -Force}}
 if($settings.features.extraVTMaterials -isnot [bool]){$settings.features|Add-Member -NotePropertyName extraVTMaterials -NotePropertyValue $false -Force}
 [void][IO.Directory]::CreateDirectory($destination)
 if([IO.Path]::GetFullPath($PSScriptRoot) -ne [IO.Path]::GetFullPath($destination)){
  foreach($directory in 'app','playtest','asset-converter'){
   $source=Join-Path $PSScriptRoot $directory;if(!(Test-Path -LiteralPath $source)){continue}
   $target=Join-Path $destination $directory;[void][IO.Directory]::CreateDirectory($target)
   Get-ChildItem -LiteralPath $source|Copy-Item -Destination $target -Recurse -Force
  }
  foreach($file in 'MMT Menu.exe','README.txt','LICENSE','UninstallMMT.ps1','Uninstall MMT Menu.cmd') {Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $destination -Force}
 }
 $inventory=@()
 foreach($name in 'app','playtest','asset-converter','MMT Menu.exe','README.txt','LICENSE','UninstallMMT.ps1','Uninstall MMT Menu.cmd'){
  $srcPath=Join-Path $PSScriptRoot $name
  $files=if(Test-Path -LiteralPath $srcPath -PathType Leaf){Get-Item -LiteralPath $srcPath}else{Get-ChildItem -LiteralPath $srcPath -Recurse -File}
  foreach($item in $files){
   $relative=$item.FullName.Substring($PSScriptRoot.Length+1).Replace('\','/')
   $inventory+=[pscustomobject]@{file=$relative;sha256=(Get-FileHash -LiteralPath $item.FullName).Hash}
  }
 }
 [IO.File]::WriteAllText((Join-Path $destination 'installed-files.json'),($inventory|ConvertTo-Json))
 $key='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\MMTMenu'
 [void](New-Item -Path $key -Force)
 $props=@{DisplayName='MMT Menu';DisplayVersion='1.0.0';InstallLocation=$destination;DisplayIcon=(Join-Path $destination 'MMT Menu.exe');UninstallString=('"'+$shell+'" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "'+(Join-Path $destination 'UninstallMMT.ps1')+'"')}
 foreach($prop in $props.Keys){Set-ItemProperty -LiteralPath $key -Name $prop -Value $props[$prop]}
 $tileFlags=0;$worldFlags=0
 if($settings.enabled){
  foreach($entry in @(@(4,'terrainEdge'),@(8,'animationPreview'),@(16,'customTileSize'),@(32,'playtest'),@(64,'fastLoad'),@(128,'levelBrush'),@(256,'favouritesFix'),@(512,'extraVTMaterials'))){if($settings.features.($entry[1])){$tileFlags+=$entry[0]}}
  if($settings.features.worldHeight){$worldFlags+=1};if($settings.features.worldTest){$worldFlags+=2};if($settings.features.customWorldSize){$worldFlags+=4}
 }
 & $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $destination 'app\ApplySettings.ps1') -GameRoot $game -TileFlags $tileFlags -WorldFlags $worldFlags
 if($LASTEXITCODE){throw 'The editor update could not be applied.'}
 [void][IO.Directory]::CreateDirectory((Split-Path $settingsPath -Parent))
 $temporary=$settingsPath+'.mmt.tmp';[IO.File]::WriteAllText($temporary,($settings|ConvertTo-Json -Depth 6))
 if([IO.File]::Exists($settingsPath)){[IO.File]::Replace($temporary,$settingsPath,($settingsPath+'.previous'))}else{[IO.File]::Move($temporary,$settingsPath)}
 if($SetupMode){exit 0}
 Add-Type -AssemblyName System.Windows.Forms
 [void][Windows.Forms.MessageBox]::Show('MMT Menu is installed. Open MMT Menu.exe to choose features.','MMT Menu')
}catch{if($SetupMode){[Console]::Error.WriteLine($_.Exception.Message);exit 1};Add-Type -AssemblyName System.Windows.Forms;[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'MMT Menu installation');exit 1}
