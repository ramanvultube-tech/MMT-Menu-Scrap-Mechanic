function Read-CatalogJson([string]$Path) {
    $text = [IO.File]::ReadAllText($Path)
    $text = [regex]::Replace($text, '("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*[\s\S]*?\*/', '$1')
    $text = [regex]::Replace($text, '("(?:\\.|[^"\\])*")|,(\s*[\]}])', '$1$2')
    $text | ConvertFrom-Json
}


function Get-StockItemIds([string[]]$Names) {
    $source = [IO.File]::ReadAllText((Join-Path $GameRoot 'Survival\Scripts\game\survival_items.lua'))
    $wanted = @{}
    foreach ($name in $Names) {
        $match = [regex]::Match($source, '(?m)^\s*' + $name + '\s*=\s*sm\.uuid\.new\(\s*"([0-9a-f-]{36})"')
        if (!$match.Success) { throw "The game is missing the playtest item $name." }
        $wanted[$match.Groups[1].Value] = $name
    }
    return $wanted
}

function Get-CreativeKit {
    $wanted = Get-StockItemIds @(
        'tool_connect', 'tool_spudgun', 'jnt_bearing',
        'obj_interactive_gasengine_05', 'obj_interactive_electricengine_05',
        'obj_interactive_driversaddle_05', 'obj_interactive_driverseat_05',
        'obj_interactive_controller_05', 'obj_interactive_thruster_05',
        'obj_consumable_gas', 'obj_consumable_battery',
        'obj_interactive_switch', 'obj_interactive_sensor_05', 'obj_interactive_button',
        'obj_interactive_propanetank_small', 'obj_interactive_propanetank_large',
        'obj_interactive_plasmadrill_lvl3',
        'blk_wood1', 'blk_wood2', 'blk_wood3', 'blk_concrete1', 'blk_concrete2', 'blk_concrete3',
        'blk_metal1', 'blk_metal2', 'blk_metal3'
    )
    $wanted['bb641a4f-e391-441c-bc6d-0ae21a069476'] = 'tool_sledgehammer'
    $wanted['5cc12f03-275e-4c8e-b013-79fc0f913e1b'] = 'tool_creative_lift'
    $wanted['4dbb89fa-af8c-420e-b394-35c56ba2e6f2'] = 'Control Station Bomb 1'
    $wanted['eecc076e-c9a0-4f40-a966-ebc3a34e487a'] = 'Control Station Bomb 2'
    return $wanted
}

function Get-CreativeTools($Kit) {
    $game = Join-Path $GameRoot 'Data\Tools\ToolSets'
    $survival = Join-Path $GameRoot 'Survival\Tools\ToolSets'
    $sources = @(
        (Join-Path $game 'core.json'), (Join-Path $game 'tools.json'),
        (Join-Path $survival 'tools_shared.json'), (Join-Path $survival 'spudguns.json'),
        (Join-Path $survival 'carry.json'), (Join-Path $survival 'tools.json')
    )
    $carry = '262aa73a-ca62-4d27-8c96-c3566352bd8a'
    $tools = @{}
    foreach ($file in $sources) {
        $set = Read-CatalogJson $file
        foreach ($tool in $set.toolList) {
            $uuid = [string]$tool.uuid
            if (!$uuid -or (!$Kit.ContainsKey($uuid) -and $uuid -ne $carry)) { continue }
            $tool | Add-Member -NotePropertyName showInInventory -NotePropertyValue ($uuid -ne $carry) -Force
            $tools[$uuid] = $tool
        }
    }
    foreach ($id in $Kit.Keys) {
        if ($Kit[$id].StartsWith('tool_') -and !$tools.ContainsKey($id)) {
            throw "Could not load the tool $($Kit[$id]) for the playtest."
        }
    }
    return @($tools.Values)
}

function Export-CreativeIcons($Ids, [string]$SourceMod, [string]$Destination, [switch]$StockOnly) {
    Add-Type -AssemblyName System.Drawing
    $paths = @(
        (Join-Path $GameRoot 'Data\Gui\IconMap.xml'),
        (Join-Path $GameRoot 'Data\Gui\ToolIconMap.xml'),
        (Join-Path $GameRoot 'Survival\Gui\IconMapSurvival.xml')
    )
    $challenge = Join-Path $GameRoot 'ChallengeData\Gui\IconMapChallenge.xml'
    if (Test-Path -LiteralPath $challenge) { $paths += $challenge }
    $rendered = Join-Path $PSScriptRoot 'RenderedIcons\IconMap.xml'
    if (!$StockOnly -and (Test-Path -LiteralPath $rendered)) { $paths += $rendered }
    if ($SourceMod) {
        $local = Join-Path $SourceMod 'Gui\IconMap.xml'
        if (Test-Path -LiteralPath $local) { $paths += $local }
    }

    $icons = @{}
    foreach ($path in $paths) {
        [xml]$xml = Get-Content -LiteralPath $path -Raw
        foreach ($group in $xml.SelectNodes('/MyGUI/Resource/Group')) {
            $size = $group.GetAttribute('size') -split '\s+'
            $texture = $group.GetAttribute('texture')
            if ($size.Count -ne 2 -or !$texture) { continue }
            $file = if ($texture.StartsWith('$')) { Resolve-Resource $texture $SourceMod }
                    else { Join-Path (Split-Path -Parent $path) $texture }
            if (!$file -or !(Test-Path -LiteralPath $file -PathType Leaf)) { continue }
            foreach ($index in $group.SelectNodes('Index')) {
                $uuid = $index.GetAttribute('name')
                if ($uuid -notin $Ids) { continue }
                $frame = $index.SelectSingleNode('Frame')
                if (!$frame) { continue }
                $offset = $frame.GetAttribute('point') -split '\s+'
                if ($offset.Count -ne 2) { continue }
                $icons[$uuid] = @{
                    File = $file
                    Rect = [Drawing.Rectangle]::new([int]$offset[0], [int]$offset[1], [int]$size[0], [int]$size[1])
                }
            }
        }
    }

    $gui = Join-Path $Destination 'Gui'
    [void][IO.Directory]::CreateDirectory($gui)
    $imageName = 'IconMap.png'
    $size = 96
    $columns = 12
    # Keep the first frame blank for the stock UI's Empty index.
    $rows = [int][Math]::Ceiling(($icons.Count + 1) / $columns)
    $atlas = [Drawing.Bitmap]::new($size * $columns, $size * $rows, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [Drawing.Graphics]::FromImage($atlas)
    $graphics.CompositingMode = [Drawing.Drawing2D.CompositingMode]::SourceCopy
    $images = @{}
    $builder = [Text.StringBuilder]::new()
    [void]$builder.AppendLine('<?xml version="1.0" encoding="UTF-8"?>')
    [void]$builder.AppendLine('<MyGUI type="Resource" version="1.1"><Resource type="ResourceImageSet" name="ItemIconsSet0">')
    [void]$builder.AppendLine('<Group name="ItemIcons" texture="' + $imageName + '" size="96 96">')
    [void]$builder.AppendLine('<Index name="Empty"><Frame point="0 0"/></Index>')
    try {
        $slot = 1
        foreach ($uuid in ($icons.Keys | Sort-Object)) {
            $info = $icons[$uuid]
            if (!$images.ContainsKey($info.File)) {
                $images[$info.File] = [Drawing.Bitmap]::FromFile($info.File)
            }
            $image = $images[$info.File]
            $source = $info.Rect
            if ($source.Right -gt $image.Width -or $source.Bottom -gt $image.Height) { continue }
            $x = ($slot % $columns) * $size
            $y = [int][Math]::Floor($slot / $columns) * $size
            $width = [Math]::Min($size, $source.Width)
            $height = [Math]::Min($size, $source.Height)
            $area = [Drawing.Rectangle]::new($x + [int](($size-$width)/2), $y + [int](($size-$height)/2), $width, $height)
            $graphics.DrawImage($image, $area, $source, [Drawing.GraphicsUnit]::Pixel)
            [void]$builder.AppendLine(('<Index name="{0}"><Frame point="{1} {2}"/></Index>' -f $uuid, $x, $y))
            $slot++
        }
        $atlas.Save((Join-Path $gui $imageName), [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        foreach ($image in $images.Values) { $image.Dispose() }
        $graphics.Dispose()
        $atlas.Dispose()
    }
    [void]$builder.AppendLine('</Group></Resource></MyGUI>')
    [IO.File]::WriteAllText((Join-Path $gui 'IconMap.xml'), $builder.ToString())
    return $slot - 1
}


function Get-LiftShapeIds([string]$BlueprintRoot) {
    $result = [PlaytestTileReferences]::new()
    if ($BlueprintRoot -and (Test-Path -LiteralPath $BlueprintRoot -PathType Container)) {
        foreach ($file in Get-ChildItem -LiteralPath $BlueprintRoot -Directory | ForEach-Object {
            $blueprint = Join-Path $_.FullName 'blueprint.json'
            if (Test-Path -LiteralPath $blueprint -PathType Leaf) { $blueprint }
        }) {
            $result.ReadResource([IO.File]::ReadAllBytes($file))
        }
    }
    return ,$result.ShapeIds
}


function Get-TileEntityCatalogs {
    @(
        @{ Folder = 'Terrain'; Kind = 'Asset'; List = 'assetListRenderable'; Entry = 'assetSet' },
        @{ Folder = 'Harvestables'; Kind = 'Harvestable'; List = 'harvestableList'; Entry = 'name' },
        @{ Folder = 'Kinematics'; Kind = 'Kinematic'; List = 'kinematicList'; Entry = 'name' }
    )
}

function Get-PlaytestClutter([string]$SourceMod) {
    # baseGameContent=None omits the native clutter registry as well as assets.
    # Preserve registration order and source UUIDs so saved paint resolves to
    # the same types. Custom Game definitions override the installed defaults.
    $items=[Collections.Generic.List[object]]::new();$positions=@{}
    foreach($base in @((Join-Path $GameRoot 'Data'),(Join-Path $GameRoot 'Survival'),$SourceMod)){
        if(!$base){continue}
        $file=Join-Path $base 'Terrain\Database\clutter.json'
        if(!(Test-Path -LiteralPath $file -PathType Leaf)){continue}
        foreach($entry in (Read-CatalogJson $file).clutterList){
            $id=[string]$entry.uuid
            if(!$id){throw "A clutter definition has no UUID: $file"}
            if($positions.ContainsKey($id)){$items[$positions[$id]]=$entry}
            else{$positions[$id]=$items.Count;$items.Add($entry)}
        }
    }
    return @($items.ToArray())
}

function Select-CreativeCatalog($References, [string]$SourceMod, [string]$BlueprintRoot) {
    $kit = Get-CreativeKit
    $runtimeParts = Get-StockItemIds @(
        'obj_voxelmaterial_rich', 'obj_voxelmaterial_t1', 'obj_voxelmaterial_t3', 'obj_voxelmaterial_t4',
        'obj_resource_drillcasingt1', 'obj_resource_drillcasingt3',
        'obj_resource_drillcasingt4', 'obj_resource_drillcasingrich',
        'obj_resource_drillcasingmixedt1', 'obj_resource_drillcasingmixedt3',
        'obj_resource_drillcasingmixedt4', 'obj_resource_drillcasingmixedrich',
        'obj_consumable_component', 'obj_consumable_inkammo', 'obj_consumable_glue',
        'obj_robotparts_tapebotshooter', 'obj_robotparts_minerbot_thruster'
    )
    $gigaGem = '1db5d0d5-44c2-424e-b74c-234da226341f'
    if ($References.ShapeIds.Contains($gigaGem)) { $kit[$gigaGem] = 'Giga Gem' }
    $liftShapes = Get-LiftShapeIds $BlueprintRoot
    $blockDefinitions = @{}
    $allBlocks = @{}
    $wedges = @{}
    $partDefinitions = @{}
    $entityCatalogs = @(Get-TileEntityCatalogs)
    $entityDefinitions = @{}
    # Compiled node records and recursively scanned prefab resources supply the tag union.
    # The world script checks each streamed cell again before starting an instance.
    $neededServices=@{}
    $nodeServices=@{
        CablebotManager='CABLEBOT CABLEBOTPOCKET'
        NodeSpawnManager='SPAWNABLE_UNIT CABLEBOTPOCKET HARVESTABLE_LOGBOOK_PICKUP HARVESTABLE_QUEST_PICKUP_EVENT BLUEPRINT_SPAWN SPAWN_ENEMY_TRIGGER SPAWN_ENEMY_VOLUME_TRIGGER'
        NodeScriptableManager='SCRIPTABLE_NODE'
        QuestEntityManager='AREATRIGGER EVENT_NODE CELL_QUEST_NODE WAYPOINT WAYPOINTTRACK ACTORTRACK QUESTMARKER QUEST_POI_PING'
        QuestActorManager='ACTORTRACK'
        QuestManager='HARVESTABLE_QUEST_PICKUP_EVENT COMBAT_ENCOUNTER_TRIGGER'
        ExplosionTriggerManager='EXPLOSION_TRIGGER'
        AreaReactionManager='AREA_REACTION_TRIGGER'
        EffectManager='EFFECT CINEMATIC_TELEPORT TAGGED_EFFECT_TRIGGER RELOAD_TILE_TAG'
        RenderSettingsManager='RENDERSETTINGS_VOLUME'
        AmbienceManager='AMBIENCE_OVERRIDE GLOBAL_AUDIO_PARAMETER'
        CombatEncounterManager='COMBAT_ENCOUNTER_TRIGGER'
        DrillSpawnerEncounter='DRILL_SPAWNER_ENCOUNTER'
        PatrolManager='PATROL PATROL_TRIGGER'
        MinerbotWaypointManager='MINERBOTWAYPOINT'
        AttachedFireManager='BLUEPRINT_SPAWN'
    }
    foreach($service in $nodeServices.Keys){
        foreach($tag in $nodeServices[$service].Split(' ')){
            if($References.NodeTags.Contains($tag)){$neededServices[$service]=$true;break}
        }
    }
    $hasDrillSpawn = [bool]($References.NodeTags -match 'DRILL_SPAWNER_SPAWN$')
    $needDrill = $hasDrillSpawn -or $neededServices.DrillSpawnerEncounter
    if($hasDrillSpawn){$neededServices.NodeSpawnManager=$true}
    if($neededServices.CablebotManager){$neededServices.AmbienceManager=$true}
    if($neededServices.QuestEntityManager){$neededServices.QuestManager=$true}
    $nodeScriptables = @{}
    # Some node handlers create harvestables which have no placed instance.
    $runtimeIds = @{'97fe0cf2-0591-4e98-9beb-9186f4fd83c8'=$true}
    $tagIds = @{
        LOOTCRATE='b8eb68ca-25a0-47aa-8745-12f2dd13d873'
        EPICLOOTCRATE='a6b9fa26-df80-4f5b-9679-418f4567e5ca'
        LEGENDARYLOOTCRATE='3bb80384-1f4c-4c1f-803d-6d1838882029'
        HARVESTABLE_LOGBOOK_PICKUP='f8f1b878-24ec-4241-acfd-9f0d91395765'
        CABLEBOTPOCKET='55253f85-08d3-4940-8468-7b414cc89c21'
    }
    foreach($tag in $tagIds.Keys){if($References.NodeTags.Contains($tag)){$runtimeIds[$tagIds[$tag]]=$true}}
    if($References.NodeTags.Contains('LOOTCRATE')){$runtimeIds[$tagIds.EPICLOOTCRATE]=$true}
    $characterSets=@()
    if($References.NodeTags -match '^(BUILDERGUIDE_)?(WOC|GLOWGORP)$'){$characterSets+='animals'}
    if($References.NodeTags -match '^BUILDERGUIDE_FARMER'){$characterSets+='npc_farmers'}
    if($References.NodeTags.Contains('BUILDERGUIDE_SCRAPPER')){$characterSets+='npc_mechanics'}
    foreach ($catalog in $entityCatalogs) { $entityDefinitions[$catalog.Kind] = @{} }
    $tileBlocks = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($root in @((Join-Path $GameRoot 'Data'), (Join-Path $GameRoot 'Survival'), $SourceMod)) {
        if (!$root) { continue }
        $scriptableRoot = Join-Path $root 'ScriptableObjects\scriptableObjectSets'
        if (Test-Path -LiteralPath $scriptableRoot -PathType Container) {
            foreach ($file in Get-ChildItem -LiteralPath $scriptableRoot -File -Recurse -Filter '*.sobset') {
                try { $set = Read-CatalogJson $file.FullName }
                catch { continue }
                foreach ($entry in $set.scriptableObjectList) {
                    if ($entry.uuid -and ($neededServices.ContainsKey([string]$entry.classname) -or $References.ScriptableIds.Contains([string]$entry.uuid))) {
                        $nodeScriptables[[string]$entry.uuid] = $entry
                    }
                }
            }
        }
        $shapeRoot = Join-Path $root 'Objects\Database\ShapeSets'
        if (Test-Path -LiteralPath $shapeRoot -PathType Container) {
            foreach ($file in Get-ChildItem -LiteralPath $shapeRoot -File -Recurse -Filter '*.shapeset') {
                try { $set = Read-CatalogJson $file.FullName }
                catch { continue }
                foreach ($item in $set.wedgeList) {
                    $id = [string]$item.uuid
                    if ($id -and ($liftShapes.Contains($id) -or $References.ShapeIds.Contains($id))) {
                        $item | Add-Member hidden $true -Force
                        $item | Add-Member showInInventory $false -Force
                        $wedges[$id] = $item
                    }
                }
                foreach ($item in $set.blockList) {
                    $uuid = [string]$item.uuid
                    if (!$uuid) { continue }
                    $allBlocks[$uuid] = $item
                    $placed = $References.ShapeIds.Contains($uuid)
                    if ($placed) { [void]$tileBlocks.Add($uuid) }
                    if ($placed -or $kit.ContainsKey($uuid) -or $liftShapes.Contains($uuid)) { $blockDefinitions[$uuid] = $item }
                }
                foreach ($item in $set.partList) {
                    $uuid = [string]$item.uuid
                    if ($uuid -and ($kit.ContainsKey($uuid) -or $runtimeParts.ContainsKey($uuid) -or
                        $References.ShapeIds.Contains($uuid) -or $liftShapes.Contains($uuid))) {
                        $partDefinitions[$uuid] = $item
                    }
                }
            }
        }

        foreach ($catalog in $entityCatalogs) {
            $entityRoot = Join-Path $root ('{0}\Database\{1}Sets' -f $catalog.Folder, $catalog.Kind)
            if (!(Test-Path -LiteralPath $entityRoot -PathType Container)) { continue }
            $filter = '*.' + $catalog.Kind.ToLowerInvariant() + 'set'
            $definitions = $entityDefinitions[$catalog.Kind]
            $list = $catalog.List
            foreach ($file in Get-ChildItem -LiteralPath $entityRoot -File -Recurse -Filter $filter) {
                try { $set = Read-CatalogJson $file.FullName }
                catch { continue }
                foreach ($entity in $set.$list) {
                    $runtimeLoot = $catalog.Kind -eq 'Harvestable' -and $runtimeIds.ContainsKey([string]$entity.uuid)
                    # Survival creates the drill via the harvestable API, but defines it in a kinematic set.
                    $runtimeDrill = $needDrill -and $catalog.Kind -eq 'Kinematic' -and $entity.uuid -eq 'b503c372-bc0d-4e11-8b2a-a7dfbbe50183'
                    if ($entity.uuid -and ($runtimeLoot -or $runtimeDrill -or $References.UsesEntity([string]$entity.uuid))) {
                        $definitions[[string]$entity.uuid] = $entity
                    }
                }
            }
        }
    }

    if($needDrill -and !$entityDefinitions.Kinematic.ContainsKey('b503c372-bc0d-4e11-8b2a-a7dfbbe50183')){
        throw 'Missing Survival drill spawner kinematic definition. Verify Scrap Mechanic game files.'
    }
    # Sticky-wheel effects reference hidden proxy shapes at runtime; they are
    # absent from the creation's own shape list and must be registered too.
    if(@($partDefinitions.Values|Where-Object {$_.scripted.classname -eq 'StickyWheel'}).Count){
        $proxies=Read-CatalogJson (Join-Path $GameRoot 'Survival\Objects\Database\ShapeSets\effect_proxies.shapeset')
        foreach($proxy in $proxies.partList|Where-Object {$_.renderable -match '/p_stickywheel_(line|blob)\.rend$'}){
            $partDefinitions[[string]$proxy.uuid]=$proxy
        }
    }
    $tools = @(Get-CreativeTools $kit)
    foreach ($id in $kit.Keys) {
        if (!$kit[$id].StartsWith('tool_') -and !$blockDefinitions.ContainsKey($id) -and !$partDefinitions.ContainsKey($id)) {
            throw "The game is missing the playtest definition for $($kit[$id])."
        }
    }
    # A wedge can precede its backing block in the stock or custom catalogs.
    foreach ($wedge in $wedges.Values) {
        $baseId = [string]$wedge.blockUuid
        if ($allBlocks.ContainsKey($baseId)) { $blockDefinitions[$baseId] = $allBlocks[$baseId] }
    }
    foreach ($entry in $blockDefinitions.Values) {
        $visible = $kit.ContainsKey([string]$entry.uuid) -or $tileBlocks.Contains([string]$entry.uuid)
        $entry | Add-Member -NotePropertyName hidden -NotePropertyValue (!$visible) -Force
        $entry | Add-Member -NotePropertyName showInInventory -NotePropertyValue $visible -Force
    }
    foreach ($entry in $partDefinitions.Values) {
        $uuid = [string]$entry.uuid
        $visible = $kit.ContainsKey($uuid)
        if ($kit[$uuid] -in 'Control Station Bomb 1', 'Control Station Bomb 2') {
            $entry.name = $kit[$uuid]
            $entry.restrictions.buildable = $true
            $entry.restrictions.erasable = $true
        }
        if ($entry.scripted.classname -eq 'UndergroundElevatorCallButton') {
            $entry.scripted.classname = 'PlaytestElevatorCallButton'
            $entry.scripted.filename = '$CONTENT_DATA/Scripts/PlaytestElevator.lua'
        }
        $entry | Add-Member -NotePropertyName hidden -NotePropertyValue (!$visible) -Force
        $entry | Add-Member -NotePropertyName showInInventory -NotePropertyValue $visible -Force
    }
    foreach ($entry in $entityDefinitions.Kinematic.Values) {
        if ($entry.script.class -eq 'UndergroundSimpleElevator') {
            $entry.script.class = 'PlaytestElevatorPanel'
            $entry.script.file = '$CONTENT_DATA/Scripts/PlaytestElevator.lua'
        } elseif ($entry.script.class -eq 'UndergroundMainElevator') {
            $entry.script.class = 'PlaytestMainElevatorPanel'
            $entry.script.file = '$CONTENT_DATA/Scripts/PlaytestElevator.lua'
        } elseif ($entry.script.class -eq 'DepthBot') {
            $entry.script.class = 'PlaytestDepthBot'
            $entry.script.file = '$CONTENT_DATA/Scripts/PlaytestElevator.lua'
        }
    }

    $ids = @($kit.Keys) + @($tileBlocks | Where-Object { !$kit.ContainsKey($_) })
    @{
        Blocks = @($tileBlocks | Sort-Object)
        WedgeDefinitions = @($wedges.Values)
        BlockDefinitions = @($blockDefinitions.Values)
        PartDefinitions = @($partDefinitions.Values)
        Assets = @($entityDefinitions.Asset.Values)
        Harvestables = @($entityDefinitions.Harvestable.Values)
        Kinematics = @($entityDefinitions.Kinematic.Values)
        Clutter = @(Get-PlaytestClutter $SourceMod)
        ExtraCharacters = $characterSets
        Scriptables = @($nodeScriptables.Values)
        Tools = $tools
        InventoryIds = $ids
    }
}

