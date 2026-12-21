function Get-MMTTestShimText([string]$GameRoot,[string]$AppRoot,[ValidateSet('Tile','World')][string]$Kind){
 $root=Split-Path $AppRoot -Parent
 $label=if($Kind -eq 'World'){'World Builder'}else{$Kind}
 $parameters=if($Kind -eq 'Tile'){'param([string]$TilePath,[string]$TerrainMaterialSet,[int]$VoxelMaterialIndex=-1,[int]$SkyMode=-1)'}else{'param([string]$WorldPath)'}
 # Preserve the live editor selections, including explicit zero values. Only
 # supplied parameters are forwarded so the test script retains its defaults.
 $forward=if($Kind -eq 'Tile'){'@PSBoundParameters'}else{'-WorldPath $WorldPath'}
 return "# MMT Menu managed $label launcher`r`n"+$parameters+"`r`n& '"+(Join-Path $root "playtest\Run${Kind}Test.ps1").Replace("'","''")+"' "+$forward+" -GameRoot '"+$GameRoot.Replace("'","''")+"'`r`n"
}
function Get-MMTTestShimBytes([string]$GameRoot,[string]$AppRoot,[ValidateSet('Tile','World')][string]$Kind){
 # Windows PowerShell 5.1 needs a BOM to decode non-English installation paths.
 return ,([byte[]]([Text.Encoding]::UTF8.GetPreamble()+[Text.Encoding]::UTF8.GetBytes((Get-MMTTestShimText $GameRoot $AppRoot $Kind))))
}
function Set-MMTTileLauncher([string]$GameRoot,[string]$AppRoot){
 $path=Join-Path $GameRoot 'Release\MMTTileTest.ps1'
 if((Test-Path -LiteralPath $path) -and !([IO.File]::ReadAllText($path).StartsWith('# MMT Menu managed'))){throw 'An unrelated MMTTileTest.ps1 occupies the launcher path.'}
 $bytes=Get-MMTTestShimBytes $GameRoot $AppRoot Tile
 if((Test-Path -LiteralPath $path) -and [Convert]::ToBase64String([IO.File]::ReadAllBytes($path)) -eq [Convert]::ToBase64String($bytes)){return}
 $temp=$path+'.mmt.tmp';[IO.File]::WriteAllBytes($temp,$bytes)
 if(Test-Path -LiteralPath $path){[IO.File]::Replace($temp,$path,[System.Management.Automation.Language.NullString]::Value)}else{[IO.File]::Move($temp,$path)}
}
