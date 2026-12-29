param([Parameter(Mandatory)][string]$GameRoot)
$ErrorActionPreference='Stop'
$lua=Join-Path $GameRoot 'Release\lua51.dll'
if(!(Test-Path -LiteralPath $lua -PathType Leaf)){throw 'Expected Scrap Mechanic root with Release\lua51.dll'}
Push-Location $PSScriptRoot
try {
 foreach($dir in '.','app','asset-converter','playtest'){
  foreach($p in Get-ChildItem -LiteralPath $dir -File -Filter '*.ps1'){
   $errors=$null
   [void][Management.Automation.Language.Parser]::ParseFile($p.FullName,[ref]$null,[ref]$errors)
   if($errors.Count){throw ($p.FullName+($errors|Out-String))}
  }
 }
 Add-Type -Path (Join-Path $PSScriptRoot 'playtest/PlaytestTileReferences.cs')
 Add-Type -Path (Join-Path $PSScriptRoot 'asset-converter/AssetTileReferences.cs')
 $refs=[PlaytestTileReferences]::new()
 $refs.ReadResource([byte[]](@(255,0,15)+[Text.Encoding]::ASCII.GetBytes('SCRIPTABLE_NODE0')))
 if(!$refs.NodeTags.Contains('SCRIPTABLE_NODE')){throw 'Truncated or extended binary node tag'}
 foreach($suite in 'test.py','test_triggers.py'){
  python "source/cutscene-demo/$suite" "$lua" playtest/CutsceneDemo.lua
  if($LASTEXITCODE){throw "Failed $suite"}
 }
 python "source/test_playtest_nodes.py" "$GameRoot"
 if($LASTEXITCODE){throw 'Failed playtest node checks'}
 foreach($pair in @(@('vt','VT'),@('world','World'))){
  $spec=Get-Content -Raw -LiteralPath "app/$($pair[0])-patch.json"|ConvertFrom-Json
  if((Get-FileHash -LiteralPath "app/$($pair[1])-section.bin").Hash -ne $spec.sectionSha256){throw 'Build manifest mismatch'}
 }
 $result=Start-Process -FilePath (Join-Path $PSScriptRoot 'MMT Menu.exe') -ArgumentList '--check' -WindowStyle Hidden -Wait -PassThru
 if($result.ExitCode){throw 'Menu self-check failed'}
 'PASS PowerShell, scanners, camera, triggers, manifests and launcher'
}finally{Pop-Location}
