param(
    [Parameter(Mandatory)][string]$TilePath,
    [string]$TerrainMaterialSet,
    [int]$VoxelMaterialIndex = -1,
    [ValidateRange(-1,1)][int]$SkyMode = -1,
    [string]$GameRoot,
    [switch]$PrepareOnly,
    [switch]$StageOnly,
    [string]$Destination
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'CreativeContent.ps1')
. (Join-Path $PSScriptRoot 'ElevatorDiscovery.ps1')
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'asset-converter\SteamPaths.ps1')
if(!$GameRoot){$GameRoot=Find-ScrapMechanic}

function Resolve-Tile([string]$Path) {
    $Path = [IO.Path]::ChangeExtension($Path.Replace('/', '\'), '.tile')
    if ($Path.StartsWith('$GAME_DATA\', [StringComparison]::OrdinalIgnoreCase)) {
        $Path = Join-Path (Join-Path $GameRoot 'Data') $Path.Substring(11)
    } elseif ($Path.StartsWith('$SURVIVAL_DATA\', [StringComparison]::OrdinalIgnoreCase)) {
        $Path = Join-Path (Join-Path $GameRoot 'Survival') $Path.Substring(15)
    } elseif ($Path -match '^\$CONTENT_(DATA|[0-9a-f-]{36})\\(.+)$') {
        $mount = $Matches[1]
        $relative = $Matches[2]
        $userRoot = Join-Path $env:APPDATA 'Axolot Games\Scrap Mechanic\User'
        $locations = @(Get-ChildItem -LiteralPath $userRoot -Directory -Filter 'User_*' | ForEach-Object {
            Join-Path $_.FullName 'Mods'
        })
        $library = Split-Path -Parent (Split-Path -Parent $GameRoot)
        $locations += Join-Path $library 'workshop\content\387990'
        $tiles = @(foreach ($location in $locations) {
            if (!(Test-Path -LiteralPath $location -PathType Container)) { continue }
            foreach ($mod in Get-ChildItem -LiteralPath $location -Directory) {
                $candidate = [IO.Path]::GetFullPath((Join-Path $mod.FullName $relative))
                if (!$candidate.StartsWith($mod.FullName + '\', [StringComparison]::OrdinalIgnoreCase) -or
                    !(Test-Path -LiteralPath $candidate -PathType Leaf)) { continue }
                if ($mount -ne 'DATA') {
                    try {
                        $definition = Get-Content -LiteralPath (Join-Path $mod.FullName 'description.json') -Raw | ConvertFrom-Json
                    } catch { continue }
                    if ($definition.localId -ne $mount) { continue }
                }
                $candidate
            }
        })
        if ($tiles.Count -ne 1) {
            throw 'The editor path does not identify a unique saved tile. Save the tile and try Test again.'
        }
        $Path = $tiles[0]
    }
    if (![IO.Path]::IsPathRooted($Path)) { throw 'Save the tile before starting a playtest.' }
    return (Get-Item -LiteralPath $Path).FullName
}


function Resolve-Resource([string]$Path, [string]$SourceMod) {
    $Path = $Path.Replace('/', '\')
    $root = $null
    $relative = $null
    if ($Path.StartsWith('$GAME_DATA\', [StringComparison]::OrdinalIgnoreCase)) {
        $root = Join-Path $GameRoot 'Data'
        $relative = $Path.Substring(11)
    } elseif ($Path.StartsWith('$SURVIVAL_DATA\', [StringComparison]::OrdinalIgnoreCase)) {
        $root = Join-Path $GameRoot 'Survival'
        $relative = $Path.Substring(15)
    } elseif ($SourceMod -and $Path.StartsWith('$CONTENT_DATA\', [StringComparison]::OrdinalIgnoreCase)) {
        $root = $SourceMod
        $relative = $Path.Substring(14)
    }
    if (!$root -or !$relative -or [IO.Path]::IsPathRooted($relative)) { return }
    try { $full = [IO.Path]::GetFullPath((Join-Path $root $relative)) }
    catch { return }
    if ($full.StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase) -and
        (Test-Path -LiteralPath $full -PathType Leaf)) { $full }
}

function Get-TileContent([byte[]]$Bytes, [int]$Width, [int]$Height, [string]$SourceMod, [string]$BlueprintRoot, [object[]]$AdditionalTiles = @()) {
    if (!('PlaytestTileReferences' -as [type])) {
        Add-Type -Path (Join-Path $PSScriptRoot 'PlaytestTileReferences.cs')
    }
    $refs = [PlaytestTileReferences]::new()
    $refs.ReadTile($Bytes, $Width, $Height)
    foreach ($extra in $AdditionalTiles) { $refs.ReadTile($extra.Bytes, $extra.Width, $extra.Height) }
    $copied = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $read = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $queue = [Collections.Generic.Queue[string]]::new()
    $queued = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($resource in $refs.Paths) { [void]$queued.Add($resource); $queue.Enqueue($resource) }
    while ($queue.Count) {
        $resource = $queue.Dequeue()
        $file = Resolve-Resource $resource $SourceMod
        if (!$file -or !$read.Add($file)) { continue }
        if ($SourceMod -and $file.StartsWith($SourceMod + '\', [StringComparison]::OrdinalIgnoreCase)) {
            [void]$copied.Add($file)
        }
        $refs.ReadResource([IO.File]::ReadAllBytes($file))
        foreach ($nested in $refs.Paths) {
            if ($queued.Add($nested)) { $queue.Enqueue($nested) }
        }
    }

    $catalog = Select-CreativeCatalog $refs $SourceMod $BlueprintRoot
    if ($SourceMod) {
        $payload = @($catalog.WedgeDefinitions) + @($catalog.BlockDefinitions) + @($catalog.PartDefinitions) + @($catalog.Assets) +
            @($catalog.Harvestables) + @($catalog.Kinematics) + @($catalog.Clutter) + @($catalog.Scriptables)
        $pending = [Collections.Generic.Queue[string]]::new()
        function Queue-Definitions([string]$Text) {
            foreach ($match in [regex]::Matches($Text, '\$CONTENT_DATA[/\\][^"\r\n]+')) {
                $file = Resolve-Resource ($match.Value.Replace('\\', '\')) $SourceMod
                if ($file -and $copied.Add($file)) { $pending.Enqueue($file) }
            }
        }
        if ($payload.Count) { Queue-Definitions (ConvertTo-Json -InputObject $payload -Depth 100 -Compress) }
        while ($pending.Count) {
            $file = $pending.Dequeue()
            if ([IO.Path]::GetExtension($file) -in '.rend','.json','.lua','.effect','.material') {
                Queue-Definitions ([IO.File]::ReadAllText($file))
            }
        }
    }
    $catalog.Files = @($copied | Sort-Object)
    return $catalog
}

function Get-TileGroundMaterial([string]$Selection) {
    $default = '$GAME_DATA/Terrain/Materials/gnd_standard_materialset.json'
    if (!$Selection) { return $default }
    $sets = foreach ($folder in 'Data', 'Survival') {
        $file = Join-Path $GameRoot "$folder\Terrain\Materials\gnd_materialset_list.json"
        (Read-CatalogJson $file).materialSetList | ForEach-Object materialSet
    }
    $matched = $sets | Where-Object { $_ -eq $Selection } | Select-Object -First 1
    if ($matched) { return $matched }
    return $default
}

function Get-TileVoxelMaterial([byte]$MaterialFlags, [int]$ActiveIndex = -1) {
    $materialFile = Join-Path $GameRoot 'Survival\Terrain\Materials\voxel_materialset_list.json'
    $materials = (Read-CatalogJson $materialFile).voxelMaterialSetList
    # The mod uses the high bit of this header byte to mark a saved material index.
    $index = if ($ActiveIndex -ge 0) { $ActiveIndex }
             elseif ($MaterialFlags -band 0x80) { $MaterialFlags -band 0x7f }
             else { 0 }
    $material = if ($index -lt $materials.Count) { $materials[$index] } else { $materials[0] }
    $profiles = @{
        Outdoor = 'Overworld'
        Onboarding = 'UndergroundOnboarding'
        Mininghub = 'UndergroundMininghub'
        Scrapyard = 'UndergroundScrapyard'
        Drill1 = 'UndergroundDrill1'
        Drill2 = 'UndergroundDrill2'
        Controlstation = 'Controlstation'
    }
    return @{ Path = $material.materialSet; Profile = $profiles[$material.name] }
}

function Export-TileContent($Content, [string]$SourceMod, [string]$Destination) {
    $root = [IO.Path]::GetFullPath($Destination) + '\'
    $manifestPath = Join-Path $root 'PlaytestContent.json'
    if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
        $previousFiles = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
        foreach ($relative in $previousFiles) {
            $file = [IO.Path]::GetFullPath((Join-Path $root $relative))
            if ($file.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -and
                (Test-Path -LiteralPath $file -PathType Leaf)) {
                Remove-Item -LiteralPath $file
            }
        }
    }
    $files = [Collections.Generic.List[string]]::new()
    $reserved = @('config.json', 'description.json', 'Request.json', 'PlaytestContent.json',
        'Terrain\Tiles\Playtest.tile', 'Scripts\Game.lua', 'Scripts\World.lua', 'Scripts\Player.lua', 'Scripts\Terrain.lua',
        'Scripts\PlaytestElevator.lua')
    foreach ($source in $Content.Files) {
        $relative = $source.Substring($SourceMod.Length + 1)
        if ($relative -in $reserved) { continue }
        $file = Join-Path $root $relative
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $file))
        [IO.File]::Copy($source, $file, $true)
        $files.Add($relative)
    }
    function Write-Catalog([string]$Relative, $Value) {
        $file = Join-Path $root $Relative
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $file))
        [IO.File]::WriteAllText($file, (ConvertTo-Json -InputObject $Value -Depth 100))
        $files.Add($Relative)
    }
    foreach ($catalog in Get-TileEntityCatalogs) {
        $kind = $catalog.Kind.ToLowerInvariant()
        $path = '{0}\Database\{1}Sets\Playtest.{2}set' -f $catalog.Folder, $catalog.Kind, $kind
        $entries = $catalog.Kind + 's'
        $data = @{}
        $data[$catalog.List] = $Content[$entries]
        Write-Catalog $path $data
        $entry = @{ categories = @() }
        $entry[$catalog.Entry] = '$CONTENT_DATA/' + $path.Replace('\', '/')
        $database = @{}
        $database[$kind + 'SetList'] = @($entry)
        Write-Catalog ('{0}\Database\{1}sets.{1}db' -f $catalog.Folder, $kind) $database
    }
    Write-Catalog 'Terrain\Database\clutter.json' @{clutterList=@($Content.Clutter)}
    Write-Catalog 'Objects\Database\ShapeSets\Playtest.shapeset' @{
        wedgeList = @($Content.WedgeDefinitions)
        blockList = $Content.BlockDefinitions
        partList = $Content.PartDefinitions
    }
    Write-Catalog 'Objects\Database\shapesets.shapedb' @{
        shapeSetList = @('$CONTENT_DATA/Objects/Database/ShapeSets/Playtest.shapeset')
    }
    Write-Catalog 'Tools\Database\ToolSets\Playtest.toolset' @{ toolList = $Content.Tools }
    Write-Catalog 'Tools\Database\toolsets.tooldb' @{
        toolSetList = @('$CONTENT_DATA/Tools/Database/ToolSets/Playtest.toolset')
    }
    Write-Catalog 'Characters\Database\charactersets.characterdb' @{
        characterSetList = @('$SURVIVAL_DATA/Character/CharacterSets/robots.json') + @(foreach($name in $Content.ExtraCharacters | Sort-Object -Unique){
            if($name){'$SURVIVAL_DATA/Character/CharacterSets/'+$name+'.json'}
        })
    }
    $scriptables = @('RayProjectileManager', 'TotebotSmash', 'DelayedPushback', 'TrashShockwave',
        'TrashPatternSpawner', 'TrashSprinkler')
    $scriptableRoot = Join-Path $GameRoot 'Survival\ScriptableObjects\scriptableObjectSets'
    $playtestScriptables = foreach ($name in 'sob_gameobjects.sobset', 'sob_managers.sobset', 'sob_trashbot_attacks.sobset') {
        (Read-CatalogJson (Join-Path $scriptableRoot $name)).scriptableObjectList |
            Where-Object { $_.classname -in $scriptables }
    }
    $baseManagers = Join-Path $GameRoot 'Data\ScriptableObjects\scriptableObjectSets\sob_managers.sobset'
    $playtestScriptables += (Read-CatalogJson $baseManagers).scriptableObjectList |
        Where-Object { $_.classname -eq 'TileStorageManager' }
    $scriptablesById = @{}
    foreach ($entry in @($playtestScriptables) + @($Content.Scriptables)) {
        if ($entry.uuid) { $scriptablesById[[string]$entry.uuid] = $entry }
    }
    Write-Catalog 'ScriptableObjects\ScriptableObjectSets\Playtest.sobset' @{
        scriptableObjectList = @($scriptablesById.Values)
    }
    Write-Catalog 'ScriptableObjects\scriptableObjectSets.sobdb' @{
        scriptableObjectSetList = @(@{scriptableObjectSet = '$CONTENT_DATA/ScriptableObjects/ScriptableObjectSets/Playtest.sobset'})
    }
    $Content.IconCount = Export-CreativeIcons $Content.InventoryIds $SourceMod $Destination
    $files.Add('Gui\IconMap.xml')
    $files.Add('Gui\IconMap.png')
    [IO.File]::WriteAllText($manifestPath, (ConvertTo-Json -InputObject @($files.ToArray())))
}

function Install-PlaytestScripts([string]$Destination, $Request, [switch]$IsWorld, [string]$RequestResource='$CONTENT_DATA/Request.json') {
    # Mod Tool can cache a Lua path across game launches. Tile and World tests
    # must never publish different terrain programs under the same runtime path.
    function Write-VersionedScript([string]$Kind, [string]$Text) {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
        $algorithm = [Security.Cryptography.SHA256]::Create()
        try { $hash = ([BitConverter]::ToString($algorithm.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant() }
        finally { $algorithm.Dispose() }
        $relative = 'Scripts/MMT_' + $Kind + '_' + $hash.Substring(0, 12) + '.lua'
        [IO.File]::WriteAllBytes((Join-Path $Destination $relative), $bytes)
        return '$CONTENT_DATA/' + $relative
    }
    $terrain = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Mode\Scripts\Terrain.lua'))
    if ($IsWorld) {
        $helper = Write-VersionedScript 'Height' ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'MMTHeight.lua')))
        $base = [IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot -Parent) 'app\terrain_custom.mmt.lua'))
        $base = $base.Split(@('-- MMT Menu world elevation support'), [StringSplitOptions]::None)[0]
        $basePath = Write-VersionedScript 'WorldBase' $base
        $terrain = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'WorldTerrain.lua'))
        $terrain = $terrain.Replace('$GAME_DATA/Scripts/terrain/terrain_custom.lua', $basePath).Replace('$CONTENT_DATA/Scripts/MMTHeight.lua', $helper)
    }
    $Request['terrainScript'] = Write-VersionedScript $(if($IsWorld){'WorldTerrain'}else{'TileTerrain'}) $terrain
    $Request['worldScript'] = Write-VersionedScript 'World' ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Mode\Scripts\World.lua')).Replace('$CONTENT_DATA/Request.json',$RequestResource))
    $travel = Write-VersionedScript 'ElevatorTravel' ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Mode\Scripts\ElevatorTravel.lua')))
    $panel = Write-VersionedScript 'ElevatorPanel' ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Mode\Scripts\PlaytestElevator.lua')))
    foreach($catalog in Get-ChildItem -LiteralPath $Destination -Recurse -File -Filter 'Playtest.*set'){
        $text=[IO.File]::ReadAllText($catalog.FullName)
        $updated=[regex]::Replace($text,'\$CONTENT_DATA/Scripts/(?:PlaytestElevator|MMT_ElevatorPanel_[0-9a-f]{12})\.lua',$panel.Replace('$','$$'))
        if($text -ne $updated){[IO.File]::WriteAllText($catalog.FullName,$updated)}
    }
    $gameText = ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Mode\Scripts\Game.lua')).Replace('$CONTENT_DATA/Scripts/ElevatorTravel.lua',$travel))
    if ($Request['cutsceneDemo']) {
        $gameText += "`n" + [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'CutsceneDemo.lua')) + "`ninstallShots(PlaytestGame, true)`n"
    }
    $game = Write-VersionedScript 'Game' $gameText
    $config = Get-Content -LiteralPath (Join-Path $Destination 'config.json') -Raw | ConvertFrom-Json
    $config.gameScript.file = $game
    [IO.File]::WriteAllText((Join-Path $Destination 'config.json'), ($config | ConvertTo-Json -Depth 10))
}

function Enter-PlaytestPublication([string]$Destination) {
    # Tile and World tests reuse one generated Custom Game. Two clicks can both
    # pass the early process check while collecting dependencies. Serialize the
    # complete publication AND launch/session, including StageOnly refreshes.
    $path = [IO.Path]::GetFullPath($Destination).TrimEnd('\').ToLowerInvariant()
    $hash = [Security.Cryptography.SHA256]::Create()
    try { $key = ([BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($path)))).Replace('-', '') }
    finally { $hash.Dispose() }
    $mutex = [Threading.Mutex]::new($false, ('Local\MMT.Playtest.' + $key))
    try {
        try { $entered = $mutex.WaitOne(0) }
        catch [Threading.AbandonedMutexException] { $entered = $true }
        if (!$entered) { throw 'A playtest is already being prepared or running. Wait for it to finish before starting another.' }
        if (Get-Process ScrapMechanic -ErrorAction SilentlyContinue) {
            $mutex.ReleaseMutex()
            throw 'Close the running Scrap Mechanic game before rebuilding its playtest content.'
        }
        return $mutex
    } catch { $mutex.Dispose(); throw }
}

function Assert-PlaytestPublication([string]$Destination, $Request) {
    $root = [IO.Path]::GetFullPath($Destination).TrimEnd('\') + '\'
    foreach ($relative in (Get-Content -LiteralPath (Join-Path $root 'PlaytestContent.json') -Raw | ConvertFrom-Json)) {
        $file = [IO.Path]::GetFullPath((Join-Path $root $relative))
        if (!$file.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -or !(Test-Path -LiteralPath $file -PathType Leaf)) {
            throw "Playtest publication is incomplete: $relative. The game was not launched."
        }
    }
    $registry = Read-CatalogJson (Join-Path $root 'Objects\Database\shapesets.shapedb')
    if (@($registry.shapeSetList).Count -ne 1) { throw 'The playtest shape registry is incomplete.' }
    $resource = [string]$registry.shapeSetList[0]
    if (!$resource.StartsWith('$CONTENT_DATA/')) { throw 'The playtest shape registry has an invalid resource path.' }
    $set = Read-CatalogJson (Join-Path $root $resource.Substring(14))
    $tools = Read-CatalogJson (Join-Path $root 'Tools\Database\ToolSets\Playtest.toolset')
    $visible = @(@($set.blockList) + @($set.partList) + @($tools.toolList) | Where-Object showInInventory)
    if ($visible.Count -ne $Request.inventoryCount) { throw 'The published backpack does not contain the complete requested kit.' }
    foreach ($id in @($Request.inventoryIds)) {
        if ($id -notin @($visible | ForEach-Object uuid)) { throw "The published backpack is missing $id." }
    }
}


function Read-PlaytestExitState($Reader, [string]$SavePath, [int]$State = 0) {
    while ($null -ne ($line = $Reader.ReadLine())) {
        switch ($State) {
            0 {
                if ($line.Contains('Contraption::start -open "' + $SavePath + '"')) { $State = 1 }
            }
            1 {
                if ($line.Contains('[Lua] TILE MAKER TEST STARTED ')) { $State = 2 }
            }
            2 {
                if ($line.EndsWith('[Default] Start state: Game')) { $State = 3 }
            }
            3 {
                if ($line.EndsWith('[Default] Load state: Menu')) { $State = 4 }
            }
            4 {
                if ($line.EndsWith('[Default] Start state: Menu')) { return 5 }
            }
        }
        if ($line.EndsWith('[Window] WM_CLOSE')) { return -1 }
    }
    return $State
}

function Watch-PlaytestExit([string]$SavePath, [datetime]$LaunchTime) {
    $deadline = [DateTime]::UtcNow.AddMinutes(3)
    $commandPattern = '(?:^|\s)-open\s+"' + [regex]::Escape($SavePath) + '"(?:\s|$)'
    $logRoot = Join-Path $GameRoot 'Logs'
    $game = $null
    while (!$game -and [DateTime]::UtcNow -lt $deadline) {
        $process = Get-Process ScrapMechanic -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($process) {
            $launchRecord = Get-CimInstance Win32_Process -Filter "ProcessId=$($process.Id)"
            if (!$launchRecord -or $launchRecord.CommandLine -notmatch $commandPattern) { return }
            $game = $process
            break
        }
        Start-Sleep -Milliseconds 500
    }
    if (!$game) { return }

    $newestLog = $null
    $launchTimestamp = $LaunchTime.AddSeconds(-1)
    while (!$game.HasExited -and !$newestLog -and [DateTime]::UtcNow -lt $deadline) {
        $newestLog = Get-ChildItem -LiteralPath $logRoot -Filter 'game-*.log' -File |
            Where-Object { $_.CreationTimeUtc -ge $launchTimestamp } |
            Sort-Object CreationTimeUtc -Descending | Select-Object -First 1
        if (!$newestLog) { Start-Sleep -Milliseconds 500 }
    }
    if (!$newestLog -or $game.HasExited) { return }

    $stream = [IO.File]::Open($newestLog.FullName, 'Open', 'Read', 'ReadWrite')
    $reader = [IO.StreamReader]::new($stream)
    try {
        $state = 0
        while (!$game.HasExited) {
            $state = Read-PlaytestExitState $reader $SavePath $state
            if ($state -lt 0) { return }
            if ($state -ge 5) {
                # The game finished leaving the disposable world. Send a normal close request.
                for ($attempt = 0; $attempt -lt 8 -and !$game.HasExited; $attempt++) {
                    $game.Refresh()
                    if ($game.CloseMainWindow()) { return }
                    Start-Sleep -Milliseconds 250
                }
                return
            }
            if ($state -lt 3 -and [DateTime]::UtcNow -ge $deadline) { return }
            Start-Sleep -Milliseconds 300
        }
    } finally {
        $reader.Dispose()
    }
}


$publication = $null
try {
    if (!$PrepareOnly -and (Get-Process ScrapMechanic -ErrorAction SilentlyContinue)) {
        throw 'Close the running Scrap Mechanic game before starting another tile test.'
    }
    $resolved = Resolve-Tile $TilePath
    $bytes = [IO.File]::ReadAllBytes($resolved)
    if ($bytes.Length -lt 60 -or [Text.Encoding]::ASCII.GetString($bytes, 0, 4) -ne 'TILE') {
        throw 'The selected file is not a valid binary .tile.'
    }
    $width = [BitConverter]::ToInt32($bytes, 32)
    $height = [BitConverter]::ToInt32($bytes, 36)
    if ($width -lt 1 -or $height -lt 1 -or $width -gt 128 -or $height -gt 128) {
        throw 'The selected tile size is outside the supported range.'
    }
    $type = $bytes[59]
    if ($type -notin 0,1) { throw 'Choose a Terrain or Dungeon tile to test.' }
    $sourceMod = $null
    if ($resolved -match '^(.*\\(?:Mods|workshop\\content\\387990)\\[^\\]+)\\Terrain\\') { $sourceMod = $Matches[1] }
    $sidecar = [IO.Path]::ChangeExtension($resolved, '.tileson')
    $tile = $null
    if (Test-Path -LiteralPath $sidecar -PathType Leaf) {
        try { $tile = Get-Content -LiteralPath $sidecar -Raw | ConvertFrom-Json } catch {}
    }
    $spawn = @((32.0 * $width), (32.0 * $height), 32.0)
    $hasSpawnNode = $false
    foreach ($node in $tile.entities.nodes) {
        if (!$node.exclude -and ($node.tags -contains 'PLAYER_SPAWN' -or $node.tags -contains 'SPAWN_POINT')) {
            $position = $node.transform.position
            if ($position.Count -eq 3 -and
                @($position | Where-Object { [double]::IsNaN([double]$_) -or [double]::IsInfinity([double]$_) }).Count -eq 0) {
                $spawn = @([double]$position[0], [double]$position[1], ([double]$position[2] + 2.0))
                $hasSpawnNode = $true
                break
            }
        }
    }
    $userRoot = Join-Path $env:APPDATA 'Axolot Games\Scrap Mechanic\User'
    $profiles = @(Get-ChildItem -LiteralPath $userRoot -Directory -Filter 'User_*')
    $profile = @($profiles | Where-Object { $resolved.StartsWith($_.FullName + '\', [StringComparison]::OrdinalIgnoreCase) })
    if (!$profile.Count -and $profiles.Count -gt 1) {
        $steamUser = Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam\ActiveProcess' -ErrorAction SilentlyContinue
        if ($steamUser.ActiveUser) {
            $activeProfile = 'User_' + (76561197960265728L + [uint32]$steamUser.ActiveUser)
            $profile = @($profiles | Where-Object Name -eq $activeProfile)
        }
    }
    if (!$profile.Count -and $profiles.Count -eq 1) { $profile = $profiles }
    if ($profile.Count -ne 1) { throw 'Could not identify the Scrap Mechanic profile for this tile.' }
    $blueprintRoot = Join-Path $profile[0].FullName 'Blueprints'
    $elevatorHints=@(Get-PlaytestElevatorHints $resolved)
    $destinations=@(Find-PlaytestElevatorDestinations $elevatorHints @($sourceMod) @($resolved))
    $extraTiles=@(foreach($dest in $destinations){$b=[IO.File]::ReadAllBytes($dest.File);@{Bytes=$b;Width=[BitConverter]::ToInt32($b,32);Height=[BitConverter]::ToInt32($b,36)}})
    $content = Get-TileContent $bytes $width $height $sourceMod $blueprintRoot $extraTiles
    $voxelMaterial = Get-TileVoxelMaterial $bytes[58] $VoxelMaterialIndex
    $request = [ordered]@{
        name = [IO.Path]::GetFileName($resolved)
        cutsceneDemo = [bool]($sourceMod -and (Test-Path -LiteralPath (Join-Path $sourceMod 'Scripts\CutsceneDemo.lua')))
        width = $width
        height = $height
        ground = ($type -eq 0)
        borderCells = 1
        skyMode = $(if ($SkyMode -ge 0) { $SkyMode } elseif ($type -eq 1) { 1 } else { 0 })
        partitionedDungeon = ($type -eq 1 -and ($bytes[57] -band 240) -eq 208)
        groundMaterial = Get-TileGroundMaterial $TerrainMaterialSet
        voxelMaterial = $voxelMaterial.Path
        miningProfile = $voxelMaterial.Profile
        spawn = $spawn
        hasSpawnNode = $hasSpawnNode
        spawnCellX = [int][Math]::Floor($spawn[0] / 64)
        spawnCellY = [int][Math]::Floor($spawn[1] / 64)
        blocks = $content.Blocks
        inventoryCount = $content.InventoryIds.Count
        inventoryIds = @($content.InventoryIds)
        harvestableCount = $content.Harvestables.Count
        kinematicCount = $content.Kinematics.Count
    }
    $request['key']='main';$request['elevatorHints']=$elevatorHints
    if ($PrepareOnly) {
        $request | ConvertTo-Json -Depth 6
        return
    }
    $template = Join-Path $PSScriptRoot 'EmptyPlaytest.db'
    if (!(Test-Path -LiteralPath $template -PathType Leaf)) { throw 'The playtest save template is missing.' }
    $modePath = if($StageOnly){if(!$Destination){throw 'StageOnly requires a destination folder.'};[IO.Path]::GetFullPath($Destination)}else{Join-Path $profile[0].FullName 'Mods\Tile Maker Playtest'}
    $publication = Enter-PlaytestPublication $modePath
    if (Test-Path -LiteralPath $modePath) {
        $modeId = (Get-Content -LiteralPath (Join-Path $modePath 'description.json') -Raw | ConvertFrom-Json).localId
        if ($modeId -ne 'acd36a40-a647-42bc-8de9-4a545cc87851') { throw 'A different mod is already using the test folder.' }
    }
    [void][IO.Directory]::CreateDirectory($modePath)
    Copy-Item -Path (Join-Path $PSScriptRoot 'Mode\*') -Destination $modePath -Recurse -Force
    Export-TileContent $content $sourceMod $modePath
    $request['iconCount'] = $content.IconCount
    $lootShapes = @{}
    foreach ($shape in @($content.BlockDefinitions) + @($content.PartDefinitions)) { $lootShapes[$shape.uuid] = $true }
    $request['lootShapes'] = $lootShapes
    Publish-PlaytestElevatorDestinations $modePath $request $destinations
    Install-PlaytestScripts $modePath $request
    $tileDirectory = Join-Path $modePath 'Terrain\Tiles'
    [void][IO.Directory]::CreateDirectory($tileDirectory)
    [IO.File]::WriteAllBytes((Join-Path $tileDirectory 'Playtest.tile'), $bytes)
    [IO.File]::WriteAllText((Join-Path $modePath 'Request.json'), ($request | ConvertTo-Json -Depth 6))
    Assert-PlaytestPublication $modePath $request
    if($StageOnly){$request|ConvertTo-Json -Depth 6;return}
    $sessionPath = Join-Path $env:LOCALAPPDATA 'SMTileMakerMod\Playtest'
    [void][IO.Directory]::CreateDirectory($sessionPath)
    $savePath = Join-Path $sessionPath 'Tile Maker Playtest.db'
    [IO.File]::Copy($template, $savePath, $true)
    $launch = [Uri]::EscapeDataString('-open "' + $savePath + '"')
    $launchTime = [DateTime]::UtcNow
    Start-Process ('steam://run/387990//' + $launch + '/')
    Watch-PlaytestExit $savePath $launchTime
} catch {
    if($PrepareOnly -or $StageOnly){throw}
    if ($PrepareOnly) { throw }
    $logPath = Join-Path $env:LOCALAPPDATA 'SMTileMakerMod\Playtest\LaunchError.log'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $logPath))
    [IO.File]::WriteAllText($logPath, ($_ | Out-String))
    Add-Type -AssemblyName System.Windows.Forms
    [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Tile Maker Test')
    exit 1
} finally {
    if ($publication) { $publication.ReleaseMutex(); $publication.Dispose() }
}
