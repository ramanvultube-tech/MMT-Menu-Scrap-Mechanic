param([string]$Project,[switch]$Playback)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$ui=!$Project
if($ui){
    Add-Type -AssemblyName System.Windows.Forms
    $converter=Join-Path $root 'asset-converter'
    . (Join-Path $converter 'ConvertAssets.ps1')
    if(!('ExplorerFolderPicker' -as [type])){ Add-Type -Path (Join-Path $converter 'ExplorerFolderPicker.cs') }
    $picker=New-Object ExplorerFolderPicker (Get-ModToolModsFolder)
    try { $Project=$picker.ShowDialog() } finally { $picker.Dispose() }
    if(!$Project){return}
}
$Project=(Get-Item -LiteralPath $Project).FullName
function Read-ProjectJson($file) { [IO.File]::ReadAllText($file) | ConvertFrom-Json }
if((Read-ProjectJson (Join-Path $Project 'description.json')).type -ne 'Custom Game'){throw 'Choose a Custom Game project.'}
$config=Read-ProjectJson (Join-Path $Project 'config.json')
if($ui){
    $choice=[Windows.Forms.MessageBox]::Show("Include in-game playback in $Project ?`r`n`r`nYes - Install nodes and add playback to the game script.`r`nNo - Install nodes only for editing.`r`nCancel - Leave the project unchanged.",'Cinematic editor','YesNoCancel','Question')
    if($choice -eq 'Cancel'){return}
    $Playback=($choice -eq 'Yes')
}
$utf=New-Object Text.UTF8Encoding($false,$true)
$changes=@{}
$nodes=Join-Path $Project 'Nodes\nodes.nodeset'
$source=Join-Path $PSScriptRoot 'Cinematic.nodeset'
if(Test-Path -LiteralPath $nodes){
    $raw=[IO.File]::ReadAllText($nodes,$utf)
    $list=($raw|ConvertFrom-Json).nodeList
    $start=[regex]::Match($raw,'"nodeList"\s*:\s*\[')
    if(!$start.Success -or $list -isnot [array]){throw 'Unexpected nodes.nodeset format. No files changed.'}
    $add=@()
    foreach($n in (Read-ProjectJson $source).nodeList){
        $found=@($list | Where-Object { $_.name -eq $n.name -or $_.tags -contains $n.tags[0] })
        $json=ConvertTo-Json $n -Depth 40 -Compress
        if(!$found.Count){$add+=$json}
        elseif($found.Count -ne 1 -or (ConvertTo-Json $found[0] -Depth 40 -Compress) -cne $json){throw "Existing $($n.name) differs. Kept your files unchanged."}
    }
    if($add.Count){
        $insert=$add -join ",`r`n"
        if($list.Count){$insert+=','}
        $new=$raw.Insert($start.Index+$start.Length,$insert)
        if(($new|ConvertFrom-Json).nodeList.Count -ne ($list.Count+$add.Count)){throw 'Node merge failed.'}
        $changes[$nodes]=$new
    }
}else{$changes[$nodes]=[IO.File]::ReadAllText($source)}
if($Playback){
    $class=$config.gameScript.class
    $rel=$config.gameScript.file
    if($class -cnotmatch '^[A-Za-z_][A-Za-z0-9_]*$' -or $rel -notmatch '^\$CONTENT_DATA[\\/](.+\.lua)$'){throw 'Playback requires a Lua game class in this project. You can install nodes only.'}
    $entry=[IO.Path]::GetFullPath((Join-Path $Project $Matches[1]))
    if(!$entry.StartsWith($Project+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Game script must be inside the project.'}
    $body=[IO.File]::ReadAllText($entry,$utf)
    $lua=Join-Path $Project 'Scripts\CutsceneDemo.lua'
    $module=[IO.File]::ReadAllText((Join-Path $root 'playtest\CutsceneDemo.lua')).TrimEnd().Replace("`r","")
    $code=$module+"`ninstallShots($class, true)`n"
    if(Test-Path -LiteralPath $lua){
        $prior=[IO.File]::ReadAllText($lua,$utf).Replace("`r","").Trim()
        $prior=$prior -creplace '\s+installShots\((?=[A-Za-z_]\w*, (true|false)\)$)',([char]10+"installShots(")
        if($prior -cne $code.Trim() -and $prior -cne ($module+"`ninstallShots($class, false)")){throw 'An existing CutsceneDemo.lua differs. No files changed.'}
    }else{$changes[$lua]=$code}
    $hook='dofile( "$CONTENT_DATA/Scripts/CutsceneDemo.lua" )'
    if($body -notmatch '(?m)^\s*dofile\s*\(?\s*["'']\$CONTENT_DATA/Scripts/CutsceneDemo\.lua["'']'){
        if($body -match '(?m)^return\b|CutsceneDemo\.lua|function\s+\w+[.:]cl_runShot\b'){throw 'This game script requires manual integration. You can install nodes only.'}
        $changes[$entry]=$body+"`r`n"+$hook+"`r`n"
    }
}
$msg='Already installed.'
if($changes.Count){
    $backup=Join-Path $root ('backups\cinematic\'+[guid]::NewGuid().ToString('N'))
    $written=@()
    foreach($path in $changes.Keys){
        if(Test-Path -LiteralPath $path){
            $dest=Join-Path $backup $path.Substring($Project.Length+1)
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
            [IO.File]::Copy($path,$dest)
        }
    }
    try{
        foreach($path in $changes.Keys){
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
            $written+=$path
            [IO.File]::WriteAllText($path,$changes[$path],$utf)
        }
    }catch{
        foreach($path in $written){
            $saved=Join-Path $backup $path.Substring($Project.Length+1)
            if(Test-Path -LiteralPath $saved){[IO.File]::Copy($saved,$path,$true)}
            elseif(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path}
        }
        throw
    }
    $msg='Installed. Reload the project in Mod Tool and look under Nodes for Cutscene Key.'
    if(Test-Path -LiteralPath $backup){$msg+="`r`nBackup: $backup"}
}
if($ui){[Windows.Forms.MessageBox]::Show($msg,'Cinematic editor')|Out-Null}else{$msg}

