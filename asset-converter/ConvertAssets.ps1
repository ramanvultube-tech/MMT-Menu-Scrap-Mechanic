param([string]$CustomGame, [string]$GameRoot)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'SteamPaths.ps1')

function Get-ModToolModsFolder {
    $users = Join-Path $env:APPDATA 'Axolot Games\Scrap Mechanic\User'
    $steam = Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam\ActiveProcess' -ErrorAction SilentlyContinue
    if ($steam.ActiveUser) {
        $profile = 'User_' + (76561197960265728L + [uint32]$steam.ActiveUser)
        $activeMods = Join-Path (Join-Path $users $profile) 'Mods'
        if (Test-Path -LiteralPath $activeMods -PathType Container) { return $activeMods }
    }
    if (Test-Path -LiteralPath $users -PathType Container) {
        $mods = Get-ChildItem -LiteralPath $users -Directory -Filter 'User_*' |
            ForEach-Object { Get-Item -LiteralPath (Join-Path $_.FullName 'Mods') -ErrorAction SilentlyContinue } |
            Where-Object PSIsContainer | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($mods) { return $mods.FullName }
        return $users
    }
    return $env:APPDATA
}

function Read-ConverterJson([string]$Path) {
    $text = [IO.File]::ReadAllText($Path)
    $text = [regex]::Replace($text, '("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*[\s\S]*?\*/', '$1')
    $text = [regex]::Replace($text, '("(?:\\.|[^"\\])*")|,(\s*[\]}])', '$1$2')
    return $text | ConvertFrom-Json
}

function Write-ConverterJson([string]$Path, $Value) {
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
    $temporary = $Path + '.kinconvert.tmp'
    [IO.File]::WriteAllText($temporary, (ConvertTo-Json -InputObject $Value -Depth 100))
    if ([IO.File]::Exists($Path)) { [IO.File]::Replace($temporary, $Path, $Path + '.kinconvert.previous') }
    else { [IO.File]::Move($temporary, $Path) }
}

function Resolve-ConverterResource([string]$Path, [string]$Root, [string]$Game) {
    foreach ($mount in @(
        @{ Prefix = '$CONTENT_DATA/'; Root = $Root },
        @{ Prefix = '$GAME_DATA/'; Root = (Join-Path $Game 'Data') },
        @{ Prefix = '$SURVIVAL_DATA/'; Root = (Join-Path $Game 'Survival') }
    )) {
        $resource = $Path.Replace('\','/')
        if (!$resource.StartsWith($mount.Prefix, [StringComparison]::OrdinalIgnoreCase)) { continue }
        $base = [IO.Path]::GetFullPath($mount.Root).TrimEnd('\') + '\'
        $relative = $resource.Substring($mount.Prefix.Length)
        $full = [IO.Path]::GetFullPath((Join-Path $base $relative))
        if ($full.StartsWith($base, [StringComparison]::OrdinalIgnoreCase) -and [IO.File]::Exists($full)) {
            return $full
        }
    }
}

function Get-ConvertedUuid([string]$ModId, [string]$AssetId) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $bytes = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes("SMTileMakerAssetKinematic/v1/$ModId/$AssetId")) }
    finally { $sha.Dispose() }
    $bytes[7] = ($bytes[7] -band 15) -bor 80
    $bytes[8] = ($bytes[8] -band 63) -bor 128
    return ([Guid]::new([byte[]]$bytes[0..15])).ToString()
}

function Get-ConverterMaterialLayout($Material, [switch]$WithoutDetailNormal) {
    # Same-named shaders can require different vertex data in each category.
    # Pose/skeleton inputs and texture-channel assignments must agree before a
    # material can be shared by the placed object and the animation-key ghost.
    $layout='^(PS_(ASG_TEX|AGS_TEX|NOR_TEX|NOR_D_TEX|NO_DIF_TEX|DIF_UV1|ASG_UV1|AGS_UV1|NOR_UV1|NOR_D_UV1|AO_UV0|TEXTURE_ARRAYS)|VS_(SKEL_ANIM|POSE_.*))$'
    return (@($Material.defines | Where-Object {$_ -match $layout -and
        (!$WithoutDetailNormal -or $_ -notin 'PS_NOR_D_TEX','PS_NOR_D_UV1')} | Sort-Object) -join '|')
}

function Resolve-ConverterMaterial([string]$Name, $Materials) {
    if (!$Materials.Asset.ContainsKey($Name)) { throw "No native asset material definition was found for $Name." }
    $source=$Materials.Asset[$Name]
    $flags=@($source.defines)
    # A custom part_materials.json is not registered by the game renderer.
    # Select an installed shader, preserving base texture interpretation, UV
    # channels, blend pass and deformation. Detail effects may have no equivalent.
    $required=Get-ConverterMaterialLayout $source
    if ($Materials.Part.ContainsKey($Name)) {
        $sameName=$Materials.Part[$Name]
        if ([string]$sameName.pass -eq [string]$source.pass -and
            (Get-ConverterMaterialLayout $sameName) -eq $required) {return $Name}
    }
    $best=$null
    foreach ($dropDetail in $false,$true) {
        if ($dropDetail -and 'PS_NOR_D_TEX' -notin $flags) { break }
        $required=Get-ConverterMaterialLayout $source -WithoutDetailNormal:$dropDetail
        $bestScore=[int]::MaxValue
        foreach ($candidate in ($Materials.Part.Keys | Sort-Object)) {
            if (!$Materials.Asset.ContainsKey($candidate)) { continue }
            $target=$Materials.Part[$candidate]
            $preview=$Materials.Asset[$candidate]
            if ([string]$source.pass -ne [string]$target.pass -or
                [string]$source.pass -ne [string]$preview.pass) { continue }
            $targetFlags=@($target.defines)
            # Only omit detail when BOTH renderers stop sampling that texture.
            # Reinterpreting UV1 detail as UV0 detail would distort the surface.
            if ($dropDetail -and ('PS_NOR_D_TEX' -in $targetFlags -or
                'PS_NOR_D_TEX' -in @($preview.defines))) { continue }
            if ((Get-ConverterMaterialLayout $target) -ne $required -or
                (Get-ConverterMaterialLayout $preview) -ne $required) { continue }
            $score=0
            foreach ($flag in $flags) { if ($flag -notin $targetFlags) {$score++} }
            foreach ($flag in $targetFlags) { if ($flag -notin $flags) {$score+=2} }
            if ($score -lt $bestScore) {$best=$candidate;$bestScore=$score}
        }
        if ($best) { break }
    }
    if (!$best) {throw "No compatible native kinematic shader exists for $Name. Its texture layout cannot safely be converted."}
    $Materials.Mappings[$Name]=$best
    return $best
}

function New-ConvertedRenderable($Asset, [string]$Root, [string]$Game, [string]$Id, $Materials) {
    # Material categories differ. Never edit a shared original renderable.
    $source = $Asset.renderable
    if ($source -is [string]) {
        $path = Resolve-ConverterResource $source $Root $Game
        if (!$path) { throw "Could not read renderable $source." }
        $source = Read-ConverterJson $path
    }
    $rend = ConvertFrom-Json (ConvertTo-Json -InputObject $source -Depth 100)
    $colors = @{}
    if ($Asset.defaultColors) {
        foreach ($p in $Asset.defaultColors.PSObject.Properties) { $colors[$p.Name] = [string]$p.Value }
    }
    # Kinematics take their paint from the definition's native color field.
    # Submesh color is not a replacement for that field in the kinematic path.
    # Prefer the main authored channel, falling back to a referenced named color.
    $paintColor = 'ffffffff'
    if ($Asset.color) { $paintColor = [string]$Asset.color }
    elseif ($colors.ContainsKey('Color01')) { $paintColor = $colors['Color01'] }
    elseif ($colors.Count) {
        $usedColor=$null
        foreach ($lod in $rend.lodList) {
            $subs=@($lod.subMeshList)
            if ($lod.subMeshMap) { $subs+=@($lod.subMeshMap.PSObject.Properties | ForEach-Object Value) }
            foreach ($sub in $subs) {
                $key=[string]$sub.custom.color
                if (!$usedColor -and $key -and $colors.ContainsKey($key)) { $usedColor=$key }
            }
        }
        if (!$usedColor) { $usedColor=@($colors.Keys | Sort-Object)[0] }
        $paintColor=$colors[$usedColor]
    }
    $lodIndex=0
    foreach ($lod in $rend.lodList) {
        $needsVertexColors=$false
        $submeshes = @($lod.subMeshList)
        if ($lod.subMeshMap) { $submeshes += @($lod.subMeshMap.PSObject.Properties | ForEach-Object Value) }
        foreach ($sub in $submeshes) {
            if (!$sub) { continue }
            $name = [string]$sub.material
            if ($name) {
                $sub.material = Resolve-ConverterMaterial $name $Materials
                if ('VS_OCCLUSION_CHANNEL_R' -in @($Materials.Part[$sub.material].defines) -and
                    'VS_OCCLUSION_CHANNEL_R' -notin @($Materials.Asset[$name].defines)) {
                    $needsVertexColors=$true
                }
            }
            $colorId = [string]$sub.custom.color
            if ($colorId) {
                $baseColor = if ($colors.ContainsKey($colorId)) { $colors[$colorId] } else { 'ffffffff' }
                $sub | Add-Member -NotePropertyName color -NotePropertyValue $baseColor -Force
                $sub | Add-Member -NotePropertyName useAccentColor -NotePropertyValue $true -Force
                $sub.custom.PSObject.Properties.Remove('color')
            } elseif ($null -eq $sub.useAccentColor) {
                $sub | Add-Member -NotePropertyName useAccentColor -NotePropertyValue ([bool]$Asset.color)
            }
        }
        if ($needsVertexColors) {
            if (!('NativeMeshColors' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'NativeMeshColors.cs') }
            foreach ($slot in 'mesh','pose0','pose1','pose2') {
                if (!$lod.$slot) {continue}
                $sourceMesh=Resolve-ConverterResource $lod.$slot $Root $Game
                if (!$sourceMesh) {throw "Could not read converted mesh $($lod.$slot)."}
                $neutral=[NativeMeshColors]::FillMissing([IO.File]::ReadAllBytes($sourceMesh))
                if (!$neutral.AddedGeometryCount) {continue}
                $meshPath="Kinematics/Mesh/SMTileMakerConverted/$Id-lod$lodIndex-$slot.fbx"
                $meshFile=Join-Path $Root $meshPath
                [void][IO.Directory]::CreateDirectory((Split-Path -Parent $meshFile))
                $temp=$meshFile+'.kinconvert.tmp'
                [IO.File]::WriteAllBytes($temp,$neutral.Bytes)
                if ([IO.File]::Exists($meshFile)) {[IO.File]::Replace($temp,$meshFile,$meshFile+'.kinconvert.previous')}
                else {[IO.File]::Move($temp,$meshFile)}
                $lod.$slot='$CONTENT_DATA/'+$meshPath
            }
        }
        $lodIndex++
    }
    $renderPath = "Kinematics/Renderable/SMTileMakerConverted/$Id.rend"
    Write-ConverterJson (Join-Path $Root $renderPath) $rend
    return @{ Path = ('$CONTENT_DATA/' + $renderPath); Color = $paintColor }
}

function Get-ConverterMaterials([string]$Root, [string]$Game, [string]$ModId) {
    $result = @{Asset=@{};Part=@{};Mappings=@{}}
    foreach ($kind in 'Asset','Part') {
        $file = Join-Path $Game ('Data/Render/Materials/' + $kind.ToLowerInvariant() + '_materials.json')
        foreach ($p in (Read-ConverterJson $file).PSObject.Properties) { $result[$kind][$p.Name] = $p.Value }
    }
    return $result
}

function Enable-ConvertedParenting($Entries, [string]$ModId) {
    # Keep the original UUID as the root/standalone variant, so placed models
    # and their authored tracks still resolve. Native child variants have their
    # own stable UUID and use the game's existing parent selector template.
    foreach ($entry in @($Entries.Values)) {
        if ([string]$entry.renderable -notlike '$CONTENT_DATA/Kinematics/Renderable/SMTileMakerConverted/*' -or
            $entry.script.class -notin 'Kinematic','ParentedKinematicRoot') { continue }
        $parent=ConvertFrom-Json (ConvertTo-Json -InputObject $entry -Depth 100)
        if (!@($parent.params | Where-Object name -eq 'name').Count) {
            $parent.params=@(@{name='name';type='string';default=''})+@($parent.params)
        }
        $parent.script.class='ParentedKinematicRoot'
        $parent.script.file='$SURVIVAL_DATA/Scripts/game/kinematics/ParentedKinematicRoot.lua'
        $Entries[[string]$parent.uuid]=$parent
        $child=ConvertFrom-Json (ConvertTo-Json -InputObject $parent -Depth 100)
        $child.uuid=Get-ConvertedUuid $ModId ('parented/'+$parent.uuid)
        $child.name=$parent.name+'_parented'
        $child.params=@($child.params | Where-Object {$_.name -notin 'parentedKinematic','track'})+@(
            @{name='parentedKinematic';type='template';template='3dc456dd-7afd-4ec8-8272-4ed618c48654'}
        )+@($parent.params | Where-Object name -eq 'track')
        $child.script.class='ParentedKinematic'
        $child.script.file='$SURVIVAL_DATA/Scripts/game/kinematics/ParentedKinematic.lua'
        $Entries[[string]$child.uuid]=$child
    }
}

function Update-ConvertedAssetIcons($Entries, $Assets, [string]$Root, [string]$Game, [string]$ModId) {
    $available=0;$missing=0
    foreach ($asset in $Assets.Values) {
        $id=Get-ConvertedUuid $ModId $asset.uuid
        if (!$Entries.ContainsKey($id) -or
            [string]$Entries[$id].renderable -notlike '$CONTENT_DATA/Kinematics/Renderable/SMTileMakerConverted/*') { continue }
        # Kinematics use the harvestable thumbnail category, indexed by their
        # converted UUID. The original AssetIcons UUID cannot resolve there.
        $source=$null
        foreach ($base in @($Root,(Join-Path $Game 'Survival'),(Join-Path $Game 'Data'))) {
            $candidate=Join-Path $base ('Gui/AssetIcons/'+$asset.uuid+'.png')
            if ([IO.File]::Exists($candidate)) { $source=$candidate;break }
        }
        if (!$source) { $missing++;continue }
        $childId=Get-ConvertedUuid $ModId ('parented/'+$id)
        foreach ($targetId in @($id,$childId)) {
            if (!$Entries.ContainsKey($targetId)) { continue }
            $destination=Join-Path $Root ('Gui/HarvestableIcons/'+$targetId+'.png')
            $available++
            if ([IO.File]::Exists($destination) -and
                (Get-FileHash -LiteralPath $source).Hash -eq (Get-FileHash -LiteralPath $destination).Hash) { continue }
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $destination))
            $temporary=$destination+'.kinconvert.tmp'
            [IO.File]::Copy($source,$temporary,$true)
            # Windows PowerShell converts a null string argument to an empty
            # backup path, which File.Replace rejects. Use an explicit sibling.
            if ([IO.File]::Exists($destination)) { [IO.File]::Replace($temporary,$destination,$destination+'.kinconvert.previous') }
            else { [IO.File]::Move($temporary,$destination) }
        }
    }
    return @{Available=$available;Missing=$missing}
}

function Invoke-AssetConversion([string]$Root, [string]$Game) {
    $Root = (Get-Item -LiteralPath $Root).FullName
    $description = Read-ConverterJson (Join-Path $Root 'description.json')
    if ($description.type -ne 'Custom Game' -or !$description.localId -or
        !(Test-Path -LiteralPath (Join-Path $Root 'config.json') -PathType Leaf)) {
        throw 'Choose a Custom Game folder containing description.json and config.json.'
    }
    $tiles = Join-Path $Root 'Terrain\Tiles'
    $existing = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Filter 'KIN_CONVERT_TOOL.tile')
    if ($existing.Count -gt 1) { throw 'Multiple KIN_CONVERT_TOOL.tile files were found. Keep one conversion tile in this Custom Game.' }
    if (!$existing.Count) {
        if(!(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'Blank.tile') -PathType Leaf)){
            return 'Create a tile named KIN_CONVERT_TOOL in this Custom Game with Tile Maker, add the assets, save as .tile and click Scan again. Automatic tile creation requires asset-converter\Blank.tile.'
        }
        [void][IO.Directory]::CreateDirectory($tiles)
        $path = Join-Path $tiles 'KIN_CONVERT_TOOL.tile'
        $bytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'Blank.tile'))
        $uuid = [Guid]::NewGuid().ToByteArray()
        [Array]::Reverse($uuid,0,4)
        [Array]::Reverse($uuid,4,2)
        [Array]::Reverse($uuid,6,2)
        [Array]::Copy($uuid,0,$bytes,8,16)
        $stream = [IO.File]::Open($path,[IO.FileMode]::CreateNew)
        try { $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
        return "Created $path.`r`n`r`nOpen it in Tile Maker, place the assets you want to convert, save as .tile, then click Scan again."
    }
    $tile = $existing[0].FullName
    $bytes = [IO.File]::ReadAllBytes($tile)
    if ($bytes.Length -lt 60 -or [Text.Encoding]::ASCII.GetString($bytes,0,4) -ne 'TILE') { throw 'The conversion tile is not a valid saved binary .tile.' }
    $width = [BitConverter]::ToInt32($bytes,32)
    $height = [BitConverter]::ToInt32($bytes,36)
    if ($width -lt 1 -or $height -lt 1 -or $width -gt 128 -or $height -gt 128) { throw 'The conversion tile size must be between 1 and 128 cells.' }
    if (!('AssetTileReferences' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'AssetTileReferences.cs') }
    $refs = [AssetTileReferences]::new()
    $refs.ReadTile($bytes,$width,$height)
    $queue = [Collections.Generic.Queue[string]]::new()
    $visited = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($path in $refs.Paths) { $queue.Enqueue($path) }
    while ($queue.Count) {
        $path = $queue.Dequeue()
        if (!$visited.Add($path)) { continue }
        $file = Resolve-ConverterResource $path $Root $Game
        if (!$file) { throw "Could not read referenced prefab $path." }
        $refs.ReadResource([IO.File]::ReadAllBytes($file))
        foreach ($nested in $refs.Paths) { if (!$visited.Contains($nested)) { $queue.Enqueue($nested) } }
    }
    $assets = @{};$allAssets = @{}
    foreach ($base in @((Join-Path $Game 'Data'), (Join-Path $Game 'Survival'), $Root)) {
        $database = Join-Path $base 'Terrain\Database\AssetSets'
        if (!(Test-Path -LiteralPath $database -PathType Container)) { continue }
        foreach ($file in Get-ChildItem -LiteralPath $database -Recurse -File -Filter '*.assetset') {
            $set = Read-ConverterJson $file.FullName
            foreach ($asset in $set.assetListRenderable) {
                if ($asset.uuid) {
                    $allAssets[[string]$asset.uuid] = $asset
                    if ($refs.UsesEntity([string]$asset.uuid)) { $assets[[string]$asset.uuid] = $asset }
                }
            }
        }
    }
    if (!$assets.Count) { return "No registered assets were found in $tile. Place assets, save the .tile, then Scan again." }
    $materials = Get-ConverterMaterials $Root $Game $description.localId
    $output = Join-Path $Root 'Kinematics\Database\KinematicSets\SMTileMakerConverted.kinematicset'
    $registry = Join-Path $Root 'Kinematics\Database\kinematicsets.kinematicdb'
    $setPath = '$CONTENT_DATA/Kinematics/Database/KinematicSets/SMTileMakerConverted.kinematicset'
    $entries = @{}
    if (Test-Path -LiteralPath $output) {
        foreach ($item in (Read-ConverterJson $output).kinematicList) { $entries[[string]$item.uuid] = $item }
    }
    foreach ($asset in $assets.Values) {
        if (!$asset.renderable) { throw "Asset $($asset.name) has no renderable." }
        $id = Get-ConvertedUuid $description.localId $asset.uuid
        $converted = New-ConvertedRenderable $asset $Root $Game $id $materials
        $kin = [ordered]@{
            uuid = $id
            name = "kin_$($asset.name)"
            renderable = $converted.Path
            color = $converted.Color
            kinematic = $true
            mass = 1000.0
            material = 'Metal'
            params = @(
                @{name='lockTag';type='string'},
                @{name='eventListen';type='string'},
                @{name='saved';type='bool';default=$true},
                @{name='track';type='track'}
            )
            script = @{
                class = 'Kinematic'
                file = '$SURVIVAL_DATA/Scripts/game/kinematics/Kinematic.lua'
                data = @{ kinematic = @{} }
            }
        }
        foreach ($name in 'col','col_box','col_sphere','navMesh','size') {
            if ($null -ne $asset.$name) { $kin[$name] = $asset.$name }
        }
        if ($asset.physics.mass) { $kin.mass = $asset.physics.mass }
        if ($asset.physics.material) { $kin.material = $asset.physics.material }
        $entries[$id] = $kin
    }
    Enable-ConvertedParenting $entries $description.localId
    $icons=Update-ConvertedAssetIcons $entries $allAssets $Root $Game $description.localId
    $db = if (Test-Path -LiteralPath $registry) { Read-ConverterJson $registry }
          else { [pscustomobject]@{kinematicSetList=@()} }
    $registered = @($db.kinematicSetList | Where-Object { $_.name -eq $setPath })
    if (!$registered.Count) {
        $db.kinematicSetList = @($db.kinematicSetList) + @(
            @{name=$setPath;categories=@('Kinematic/Converted assets')}
        )
    }
    # New entries are ordered dictionaries; retained entries are PSCustomObject.
    # Explicit expressions sort both representations by their actual values.
    Write-ConverterJson $output @{kinematicList=@($entries.Values | Sort-Object -Property @{Expression={[string]$_.name}},@{Expression={[string]$_.uuid}})}
    Write-ConverterJson $registry $db
    $detail=if ($materials.Mappings.Count) {"`r`n`r`nAsset-only shader effects use compatible native kinematic shaders; surface detail normals, grunge, pulse or metal finish can differ."} else {''}
    $iconNote=if ($icons.Missing) {"`r`n`r`n$($icons.Missing) source assets have no thumbnail to reuse; those keep the editor's default icon."} else {''}
    return "Converted $($assets.Count) asset types.`r`n`r`nReload the Custom Game in Mod Tool to find them under Kinematic/Converted assets. Each has a parent/standalone version and a _parented child version, with the original asset thumbnail where available. Set a parent's name, then select it under the child's parentedKinematic/rootName; parentName can select an intermediate child. Track and native Anim controls use the original asset model.$detail$iconNote"
}

if ($MyInvocation.InvocationName -ne '.') {
    Add-Type -AssemblyName System.Windows.Forms
    try {
        if (!$CustomGame) {
            if (!('ExplorerFolderPicker' -as [type])) {
                Add-Type -Path (Join-Path $PSScriptRoot 'ExplorerFolderPicker.cs')
            }
            $dialog = New-Object ExplorerFolderPicker (Get-ModToolModsFolder)
            try {
                $CustomGame = $dialog.ShowDialog()
                if (!$CustomGame) { return }
            } finally { $dialog.Dispose() }
        }
        if (!$GameRoot) { $GameRoot = Find-ScrapMechanic }
        [Windows.Forms.MessageBox]::Show((Invoke-AssetConversion $CustomGame $GameRoot), 'Asset to kinematics') | Out-Null
    } catch {
        [Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Asset conversion failed') | Out-Null
        exit 1
    }
}
