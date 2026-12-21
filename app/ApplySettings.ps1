param([int]$TileFlags,[int]$WorldFlags,[Parameter(Mandatory)][string]$GameRoot,[switch]$Quiet)
$ErrorActionPreference='Stop'
if(($TileFlags -band (-bnot 1020)) -ne 0){throw 'Unsupported or retired Tile Maker feature flags.'}
$shell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$tile=Join-Path $PSScriptRoot 'ApplyVT.ps1';$world=Join-Path $PSScriptRoot 'ApplyWorld.ps1'
$tileArgs=@();$worldArgs=@()
if($Quiet){$tileArgs+='-Quiet';$worldArgs+='-Quiet'}
foreach($entry in @(@(4,'TerrainEdge'),@(8,'AnimationPreview'),@(16,'CustomTileSize'),@(32,'Playtest'),@(64,'FastLoad'),@(128,'LevelBrush'),@(256,'FavouritesFix'),@(512,'ExtraVTMaterials'))){if($TileFlags -band $entry[0]){$tileArgs+='-'+$entry[1]}}
if($WorldFlags -band 1){$worldArgs+='-HeightBrush'};if($WorldFlags -band 2){$worldArgs+='-WorldTest'};if($WorldFlags -band 4){$worldArgs+='-CustomWorldSize'}
# Both integrations must pass compatibility checks before either is changed.
& $shell -NoProfile -ExecutionPolicy Bypass -File $tile -GameRoot $GameRoot -ValidateOnly
if($LASTEXITCODE){exit $LASTEXITCODE}
& $shell -NoProfile -ExecutionPolicy Bypass -File $world -GameRoot $GameRoot -ValidateOnly
if($LASTEXITCODE){exit $LASTEXITCODE}
& $shell -NoProfile -ExecutionPolicy Bypass -File $world -GameRoot $GameRoot @worldArgs
if($LASTEXITCODE){exit $LASTEXITCODE}
& $shell -NoProfile -ExecutionPolicy Bypass -File $tile -GameRoot $GameRoot @tileArgs
exit $LASTEXITCODE
