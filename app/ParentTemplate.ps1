# Native parent selectors, installed/restored with Animation Preview.
function Get-MMTParentTemplateState {
 param([string]$GameRoot,[string]$AppRoot,$Manifest,[bool]$Enabled)
 $spec=$Manifest.parentedTemplate
 if(!$spec){return $null}
 $path=Join-Path $GameRoot $spec.path
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){throw 'The native parent template is missing. No files were changed.'}
 $current=(Get-FileHash -LiteralPath $path).Hash.ToLowerInvariant()
 if($current -notin @($spec.originalSha256,$spec.patchedSha256)){throw 'The native parent template was changed by another mod. No files were changed.'}
 $payload=Join-Path $AppRoot $spec.source
 if($Enabled -and (!(Test-Path -LiteralPath $payload -PathType Leaf) -or (Get-FileHash -LiteralPath $payload).Hash -ne $spec.patchedSha256)){
  $recipe=Join-Path $AppRoot 'parentedkinematicparam.mmt.template.json'
  if(!(Test-Path -LiteralPath $recipe -PathType Leaf)){
   $recipe=Join-Path (Split-Path $AppRoot -Parent) 'source/port917/parentedkinematicparam.mmt.template.json'
  }
  $temp=$payload+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
  try{
   if($current -eq $spec.patchedSha256){[IO.File]::Copy($path,$temp)}
   else{
    if(!(Test-Path -LiteralPath $recipe -PathType Leaf)){throw 'Missing parent template repair data. Run MMT-Menu-Setup.exe from the release.'}
    $plan=Get-Content -LiteralPath $recipe -Raw -Encoding UTF8|ConvertFrom-Json
    if($plan.sha -ne $current -or $plan.result -ne $spec.patchedSha256){throw 'Parent template repair data does not match this build.'}
    $lines=[IO.File]::ReadAllLines($path)
    $merged=[Collections.Generic.List[string]]::new()
    foreach($op in $plan.ops){
     if(!$op.Count){continue}
     if($op[0] -is [string]){foreach($line in $op){$merged.Add($line)}}
     else{for($i=$op[0];$i -lt $op[1];$i++){$merged.Add($lines[$i])}}
    }
    $text=$merged -join $plan.newline
    if($plan.end){$text+=$plan.newline}
    [IO.File]::WriteAllText($temp,$text)
   }
   if((Get-FileHash -LiteralPath $temp).Hash -ne $spec.patchedSha256){throw 'Rebuilt parent template failed verification. Run MMT-Menu-Setup.exe again.'}
   if([IO.File]::Exists($payload)){[IO.File]::Replace($temp,$payload,($payload+'.previous.'+[guid]::NewGuid().ToString('N')))}
   else{[IO.File]::Move($temp,$payload)}
  }finally{if([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
 }
 $backup=Join-Path (Split-Path $AppRoot -Parent) ('backups/'+$Manifest.originalSha256.Substring(0,16)+'/parentedkinematicparam.template.original')
 $desired=if($Enabled){$spec.patchedSha256}else{$spec.originalSha256}
 $source=if($Enabled){$payload}else{$backup}
 if($current -ne $desired -and !$Enabled -and
    (!(Test-Path -LiteralPath $backup -PathType Leaf) -or (Get-FileHash -LiteralPath $backup).Hash.ToLowerInvariant() -ne $spec.originalSha256)){throw 'The original parent template backup is missing or changed.'}
 [pscustomobject]@{Path=$path;Current=$current;Desired=$desired;Original=$spec.originalSha256;Source=$source;Backup=$backup;Changes=$null}
}
function Set-MMTParentTemplate {
 param($State)
 if(!$State -or $State.Current -eq $State.Desired){return}
 if((Get-FileHash -LiteralPath $State.Path).Hash.ToLowerInvariant() -ne $State.Current){throw 'The parent template changed during installation. Please retry.'}
 [void][IO.Directory]::CreateDirectory((Split-Path -Parent $State.Backup))
 if($State.Current -eq $State.Original){
  if(!(Test-Path -LiteralPath $State.Backup)){[IO.File]::Copy($State.Path,$State.Backup)}
  if((Get-FileHash -LiteralPath $State.Backup).Hash.ToLowerInvariant() -ne $State.Original){throw 'Original parent template backup verification failed.'}
 }
 $temporary=$State.Path+'.mmt.tmp';$rollback=$State.Path+'.mmt.previous'
 if($State.Changes){
  $text=[Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($State.Path))
  foreach($change in $State.Changes){$text=$text.Replace([string]$change.old,[string]$change.new)}
  [IO.File]::WriteAllBytes($temporary,[Text.Encoding]::UTF8.GetBytes($text))
 }else{[IO.File]::Copy($State.Source,$temporary,$true)}
 if((Get-FileHash -LiteralPath $temporary).Hash.ToLowerInvariant() -ne $State.Desired){throw 'Prepared parent template verification failed.'}
 [IO.File]::Replace($temporary,$State.Path,$rollback)
 if((Get-FileHash -LiteralPath $State.Path).Hash.ToLowerInvariant() -ne $State.Desired){
  [IO.File]::Copy($rollback,$State.Path,$true)
  throw 'Installed parent template verification failed.'
 }
 $history=[IO.Path]::ChangeExtension($State.Backup,'previous')
 try{
  [IO.File]::Copy($rollback,$history,$true)
  if((Get-FileHash -LiteralPath $history).Hash -ne (Get-FileHash -LiteralPath $rollback).Hash){throw 'Parent template archive verification failed.'}
  Remove-Item -LiteralPath $rollback -Force -ErrorAction Stop
 }catch{Write-Warning ('Previous parent template retained beside the game: '+$rollback)}
}

function Get-MMTKeyTemplateState {
 param($GameRoot,$AppRoot,$Manifest,[bool]$Enabled)
 $spec=$Manifest.cameraKeyTemplate
 if(!$spec){return $null}
 $path=Join-Path $GameRoot $spec.path
 $current=(Get-FileHash -LiteralPath $path).Hash.ToLowerInvariant()
 if($current -notin @($spec.originalSha256,$spec.patchedSha256)){throw 'Track template changed. No files were changed.'}
 $backup=Join-Path (Split-Path $AppRoot -Parent) ('backups/'+$Manifest.originalSha256.Substring(0,16)+'/tracknode.template.original')
 $desired=if($Enabled){$spec.patchedSha256}else{$spec.originalSha256}
 if(!$Enabled -and $current -ne $desired -and (Get-FileHash -LiteralPath $backup).Hash -ne $desired){throw 'Track template backup mismatch.'}
 [pscustomobject]@{Path=$path;Current=$current;Desired=$desired;Original=$spec.originalSha256;Source=$backup;Backup=$backup;Changes=$(if($Enabled){$spec.changes})}
}
