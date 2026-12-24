Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
. (Join-Path $PSScriptRoot 'Connection.ps1')
# A public ZIP contains reconstruction recipes. Only Setup prepares the resources.
$packageRoot=Split-Path $PSScriptRoot -Parent
if((Test-Path -LiteralPath (Join-Path $packageRoot 'manifest-sha256.json')) -and
   (Test-Path -LiteralPath (Join-Path $packageRoot 'source/port917/parentedkinematicparam.mmt.template.json')) -and
   !(Test-Path -LiteralPath (Join-Path $packageRoot 'installed-files.json'))){
 $installer=Join-Path $packageRoot 'StartInstaller.ps1'
 if(!(Test-Path -LiteralPath $installer -PathType Leaf)){
  [void][Windows.Forms.MessageBox]::Show('Extract the complete Windows ZIP or download MMT-Menu-Setup.exe from GitHub.','MMT Menu')
  return
 }
 $answer=[Windows.Forms.MessageBox]::Show("This is the installation package. Setup creates the missing editor files from your copy of Scrap Mechanic. Close the game, both editors and Mod Tool first.`r`n`r`nRun Setup now? If already installed, choose No and open MMT Menu.exe in Program Files\SM Tile maker mod.",'MMT Menu','YesNo','Question')
 if($answer -eq [Windows.Forms.DialogResult]::Yes){& $installer}
 return
}
$folder = Join-Path $env:LOCALAPPDATA 'SMTileMakerMod'
$file = Join-Path $folder 'settings.json'
$script:enabled = $false
$script:terrainEdgeEnabled = $false
$script:animationPreviewEnabled = $false
$script:customTileSizeEnabled = $false
$script:playtestEnabled = $true
$script:fastLoadEnabled = $false
$script:levelBrushEnabled = $true
$script:favouritesFixEnabled = $true
$script:extraVTMaterialsEnabled = $false
$script:worldHeightEnabled = $true
$script:worldTestEnabled = $true
$script:customWorldSizeEnabled = $true
try { if (Test-Path $file) { $data = Get-Content $file -Raw | ConvertFrom-Json; if ($data.enabled -is [bool]) { $script:enabled = $data.enabled }; if ($data.features.terrainEdge -is [bool]) { $script:terrainEdgeEnabled = $data.features.terrainEdge }; if ($data.features.animationPreview -is [bool]) { $script:animationPreviewEnabled = $data.features.animationPreview }; if ($data.features.customTileSize -is [bool]) { $script:customTileSizeEnabled = $data.features.customTileSize }; if ($data.features.playtest -is [bool]) { $script:playtestEnabled = $data.features.playtest }; if ($data.features.fastLoad -is [bool]) { $script:fastLoadEnabled = $data.features.fastLoad }; if ($data.features.levelBrush -is [bool]) { $script:levelBrushEnabled = $data.features.levelBrush }; if ($data.features.favouritesFix -is [bool]) { $script:favouritesFixEnabled = $data.features.favouritesFix }; if ($data.features.extraVTMaterials -is [bool]) { $script:extraVTMaterialsEnabled = $data.features.extraVTMaterials }; if ($data.features.customWorldSize -is [bool]) { $script:customWorldSizeEnabled = $data.features.customWorldSize }; if ($data.features.worldHeight -is [bool]) { $script:worldHeightEnabled = $data.features.worldHeight }; if ($data.features.worldTest -is [bool]) { $script:worldTestEnabled = $data.features.worldTest } } } catch {}
$f = New-Object Windows.Forms.Form
$f.Text = 'MMT Menu'
$f.ClientSize = New-Object Drawing.Size(700,505)
$f.FormBorderStyle = 'FixedSingle'
$f.MaximizeBox = $false
$f.StartPosition = 'CenterScreen'
$f.BackColor = [Drawing.Color]::FromArgb(59,29,59)
$f.Font = New-Object Drawing.Font('Segoe UI',12)
function Label($text,$x,$y,$w,$h,$parent) {
 $c = New-Object Windows.Forms.Label
 $c.Text=$text; $c.SetBounds($x,$y,$w,$h); $c.ForeColor=[Drawing.Color]::White; $c.TextAlign='MiddleCenter'; $parent.Controls.Add($c); return $c
}
function Button($text,$x,$y,$w,$h,$parent) {
 $c = New-Object Windows.Forms.Button
 $c.Text=$text; $c.SetBounds($x,$y,$w,$h); $c.FlatStyle='Flat'; $c.BackColor=[Drawing.Color]::Gray; $parent.Controls.Add($c); return $c
}
$side = New-Object Windows.Forms.Panel
$side.SetBounds(0,0,210,449); $side.BackColor=[Drawing.Color]::Gray; $side.Visible=$false; $side.AutoScroll=$true; $f.Controls.Add($side)
$heading=Label 'Parameters' 10 20 190 40 $side
$edge=New-Object Windows.Forms.CheckBox
$edge.Text='Terrain edge mover'
$edge.SetBounds(8,70,176,40)
$edge.Checked=$script:terrainEdgeEnabled
$edge.ForeColor=[Drawing.Color]::White
$side.Controls.Add($edge)
$animation=New-Object Windows.Forms.CheckBox
$animation.Text='Animation preview'
$animation.SetBounds(8,115,176,40)
$animation.Checked=$script:animationPreviewEnabled
$animation.ForeColor=[Drawing.Color]::White
$side.Controls.Add($animation)
$custom=New-Object Windows.Forms.CheckBox
$custom.Text='Custom tile size'
$custom.SetBounds(8,160,176,40)
$custom.Checked=$script:customTileSizeEnabled
$custom.ForeColor=[Drawing.Color]::White
$side.Controls.Add($custom)
$custom.Add_CheckedChanged({$script:customTileSizeEnabled=$custom.Checked; $status.Text='Unsaved changes - click Apply settings.'})
$playtest=New-Object Windows.Forms.CheckBox
$playtest.Text='Tile playtest'
$playtest.SetBounds(8,205,176,40)
$playtest.Checked=$script:playtestEnabled
$playtest.ForeColor=[Drawing.Color]::White
$side.Controls.Add($playtest)
$playtest.Add_CheckedChanged({$status.Text='Unsaved changes - click Apply settings.'})
$fastload=New-Object Windows.Forms.CheckBox
$fastload.Text='Fast load'
$fastload.SetBounds(8,250,176,40)
$fastload.Checked=$script:fastLoadEnabled
$fastload.ForeColor=[Drawing.Color]::White
$side.Controls.Add($fastload)
$fastload.Add_CheckedChanged({$status.Text='Fast load caches unchanged-file validation. Click Apply settings; the first launch builds its cache.'})
$levelBrush=New-Object Windows.Forms.CheckBox
$levelBrush.Text='Level brush'
$levelBrush.SetBounds(8,295,176,40)
$levelBrush.Checked=$script:levelBrushEnabled
$levelBrush.ForeColor=[Drawing.Color]::White
$side.Controls.Add($levelBrush)
$levelBrush.Add_CheckedChanged({$status.Text='Unsaved changes - click Apply settings.'})
$favourites=New-Object Windows.Forms.CheckBox
$favourites.Text='Favourites fix'
$favourites.SetBounds(8,340,176,40)
$favourites.Checked=$script:favouritesFixEnabled
$favourites.ForeColor=[Drawing.Color]::White
$side.Controls.Add($favourites)
$favourites.Add_CheckedChanged({$status.Text='Unsaved changes - click Apply settings.'})
$extraVT=New-Object Windows.Forms.CheckBox
$extraVT.Text='All VT material sets'
$extraVT.SetBounds(8,385,176,40)
$extraVT.Checked=$script:extraVTMaterialsEnabled
$extraVT.ForeColor=[Drawing.Color]::White
$side.Controls.Add($extraVT)
$extraVT.Add_CheckedChanged({$status.Text='Unsaved changes - click Apply settings.'})
$worldHeight=New-Object Windows.Forms.CheckBox
$worldHeight.Text='World height brush'
$worldHeight.SetBounds(8,430,176,40)
$worldHeight.Checked=$script:worldHeightEnabled
$worldHeight.ForeColor=[Drawing.Color]::White
$side.Controls.Add($worldHeight)
$worldHeight.Add_CheckedChanged({$status.Text='Unsaved changes - click Apply settings.'})
$worldTest=New-Object Windows.Forms.CheckBox
$worldTest.Text='World playtest'
$worldTest.SetBounds(8,475,176,40)
$worldTest.Checked=$script:worldTestEnabled
$worldTest.ForeColor=[Drawing.Color]::White
$side.Controls.Add($worldTest)
$worldTest.Add_CheckedChanged({$status.Text='Unsaved changes - click Apply settings.'})
$customWorld=New-Object Windows.Forms.CheckBox
$customWorld.Text='Custom world size'
$customWorld.SetBounds(8,520,176,40)
$customWorld.Checked=$script:customWorldSizeEnabled
$customWorld.ForeColor=[Drawing.Color]::White
$side.Controls.Add($customWorld)
$customWorld.Add_CheckedChanged({$status.Text='Unsaved changes - click Apply settings.'})
$convertLabel=Label 'Asset to kinematics' 8 571 124 48 $side
$convertLabel.TextAlign='MiddleLeft'
$scan=Button 'Scan' 137 583 46 24 $side
$scan.Font=New-Object Drawing.Font('Segoe UI',9)
$scan.AccessibleName='Scan a Custom Game for asset conversion'
$scan.Add_Click({
 try {
  $scanner=Join-Path (Split-Path -Parent $PSScriptRoot) 'asset-converter\ConvertAssets.ps1'
  $shell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  Start-Process -FilePath $shell -WindowStyle Hidden -ArgumentList ('-NoProfile -STA -ExecutionPolicy Bypass -File "'+$scanner+'"')
 } catch { [Windows.Forms.MessageBox]::Show($_.Exception.Message,'Unable to open asset scanner') | Out-Null }
})
$cinematicLabel=Label 'Cinematic editor' 8 620 120 40 $side
$cinematicLabel.TextAlign='MiddleLeft'
$cinematicLabel.Font=New-Object Drawing.Font('Segoe UI',10)
$installCamera=Button 'Install' 129 628 54 24 $side
$installCamera.Font=New-Object Drawing.Font('Segoe UI',9)
$installCamera.AccessibleName='Install cinematic nodes into a Custom Game'
$installCamera.Add_Click({
 try { & (Join-Path $PSScriptRoot 'InstallCinematic.ps1') }
 catch { [Windows.Forms.MessageBox]::Show($_.Exception.Message,'Cinematic editor') | Out-Null }
})
$animation.Add_CheckedChanged({$script:animationPreviewEnabled=$animation.Checked; $status.Text='Unsaved changes - click Apply settings.'})
$edge.Add_CheckedChanged({$script:terrainEdgeEnabled=$edge.Checked; $status.Text='Unsaved changes - click Apply settings.'})
$title=Label 'MMT Menu' 220 25 460 45 $f
$title.Font=New-Object Drawing.Font('Segoe UI',22)
$toggle=Button '' 330 90 240 90 $f
$toggle.Font=New-Object Drawing.Font('Segoe UI',24,[Drawing.FontStyle]::Bold)
$toggle.FlatAppearance.BorderSize=4
$toggle.AccessibleName='Enable or disable mod'
$note=Label "Apply settings before opening either editor.`r`nClose the Mod Tool when restoring world features OFF." 220 200 460 65 $f
$status=Label 'World Builder: drag to raise, Ctrl to lower, Shift to smooth. Close the affected editor before applying.' 220 275 460 65 $f
$status.Font=New-Object Drawing.Font('Segoe UI',10)
$params=Button 'Parameters' 0 450 210 55 $f
$save=Button 'Apply settings' 210 450 350 55 $f
$reconnect=Button 'Reconnect' 560 450 140 55 $f
$reconnect.Anchor='Bottom,Right'
$reconnect.AccessibleName='Recheck and reconnect the selected mod features'
$tips=New-Object Windows.Forms.ToolTip
# Only mark saved content that needs MMT runtime support during normal gameplay.
$worldHeight.ForeColor=[Drawing.Color]::FromArgb(255,66,66)
$worldHeight.BackColor=[Drawing.Color]::FromArgb(49,39,49)
$tips.SetToolTip($worldHeight,'MMT Dependent!')
$tips.SetToolTip($customWorld,'The size uses native bounds. The desert border may look different without MMT.')

$saveTemplate=Join-Path (Split-Path $PSScriptRoot -Parent) 'playtest\EmptyPlaytest.db'
if(!(Test-Path -LiteralPath $saveTemplate -PathType Leaf)){
 foreach($box in @($playtest,$worldTest)){
  $box.Checked=$false
  $box.Enabled=$false
  $box.Text+=' (no save)'
 }
 $status.Text='Playtests require playtest\EmptyPlaytest.db. Add the file and reopen MMT.'
}
$tips.SetToolTip($reconnect,'Check the game files and reapply your selected features after Steam verification.')
function RefreshToggle {
 $toggle.Text=if($script:enabled){'ON'}else{'OFF'}
 $toggle.BackColor=if($script:enabled){[Drawing.Color]::FromArgb(32,177,75)}else{[Drawing.Color]::FromArgb(190,30,45)}
 $toggle.ForeColor=[Drawing.Color]::White
}
$toggle.Add_Click({$script:enabled=-not $script:enabled; RefreshToggle; $status.Text='Unsaved changes - click Apply settings.'})
$params.Add_Click({
 $side.Visible=-not $side.Visible
 $params.Text=if($side.Visible){'Hide parameters'}else{'Parameters'}
 $offset=if($side.Visible){0}else{-105}
 $title.Left=220+$offset; $toggle.Left=330+$offset; $note.Left=220+$offset; $status.Left=220+$offset
})
function Save-MenuSettings([switch]$ReconnectCheck) {
 $save.Enabled=$false;$reconnect.Enabled=$false;$toggle.Enabled=$false;$side.Enabled=$false
 $f.UseWaitCursor=$true
 $status.Text='Checking game connection...'
 $status.Refresh()
 try {
  [IO.Directory]::CreateDirectory($folder) | Out-Null
  $desiredEdge=$script:enabled -and $edge.Checked
  $desiredAnimation=$script:enabled -and $animation.Checked
  $desiredCustom=$script:enabled -and $custom.Checked
  $desiredTest=$script:enabled -and $playtest.Checked
  $desiredFast=$script:enabled -and $fastload.Checked
  $desiredLevel=$script:enabled -and $levelBrush.Checked
  $flags=0; if($desiredEdge){$flags+=4}; if($desiredAnimation){$flags+=8}; if($desiredCustom){$flags+=16}; if($desiredTest){$flags+=32}; if($desiredFast){$flags+=64}; if($desiredLevel){$flags+=128}; if($script:enabled -and $favourites.Checked){$flags+=256}; if($script:enabled -and $extraVT.Checked){$flags+=512}
  $worldFlags=0; if($script:enabled -and $worldHeight.Checked){$worldFlags+=1}; if($script:enabled -and $worldTest.Checked){$worldFlags+=2}; if($script:enabled -and $customWorld.Checked){$worldFlags+=4}
  $connection=Invoke-MMTReconnect -TileFlags $flags -WorldFlags $worldFlags
  $json=@{schemaVersion=2; enabled=$script:enabled; features=@{terrainEdge=[bool]$edge.Checked;animationPreview=[bool]$animation.Checked;customTileSize=[bool]$custom.Checked;playtest=[bool]$playtest.Checked;fastLoad=[bool]$fastload.Checked;levelBrush=[bool]$levelBrush.Checked;favouritesFix=[bool]$favourites.Checked;extraVTMaterials=[bool]$extraVT.Checked;worldHeight=[bool]$worldHeight.Checked;worldTest=[bool]$worldTest.Checked;customWorldSize=[bool]$customWorld.Checked}} | ConvertTo-Json
  $temp=Join-Path $folder 'settings.tmp'
  [IO.File]::WriteAllText($temp,$json)
  if([IO.File]::Exists($file)){[IO.File]::Replace($temp,$file,(Join-Path $folder 'settings.backup.json'))}else{[IO.File]::Move($temp,$file)}
  $status.Text=if($connection.Repaired){'Reconnected. Reopen the editor to load your selected features.'}elseif(!$script:enabled){'Mod is OFF. Game files match the disabled settings.'}elseif($ReconnectCheck){'Connected. Your selected features are already installed.'}else{'Applied. Your selected features are connected.'}
 } catch {
  $status.Text='Connection not ready. '+$_.Exception.Message
  [Windows.Forms.MessageBox]::Show($_.Exception.Message,'MMT Menu') | Out-Null
 } finally {
  $save.Enabled=$true;$reconnect.Enabled=$true;$toggle.Enabled=$true;$side.Enabled=$true;$f.UseWaitCursor=$false
 }
}
$save.Add_Click({Save-MenuSettings})
$reconnect.Add_Click({Save-MenuSettings -ReconnectCheck})
$title.Left=115; $toggle.Left=225; $note.Left=115; $status.Left=115
RefreshToggle
[Windows.Forms.Application]::Run($f)
