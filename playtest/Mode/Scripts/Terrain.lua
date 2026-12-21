dofile( "$SURVIVAL_DATA/Scripts/terrain/terrain_util2.lua" )
dofile( "$SURVIVAL_DATA/Scripts/util.lua" )
dofile( "$SURVIVAL_DATA/Scripts/kinematic_util.lua" )
dofile( "$GAME_DATA/Scripts/terrain/terrain_prepare_cell_util.lua" )

local path = "$CONTENT_DATA/Terrain/Tiles/Playtest.tile"
local tile, uid, groups

-- World tests mount each Custom Game in its own namespace. A destination
-- loaded as a separate tile world must keep the same resource mount.
local function qualify(value, ns, seen)
    if type(value) == 'string' then
        if ns and value:sub(1,14) == '$CONTENT_DATA/' and not value:match('^%$CONTENT_DATA/MMTSource/') then
            return '$CONTENT_DATA/MMTSource/'..ns..'/'..value:sub(15)
        end
    elseif type(value) == 'table' then
        seen = seen or {}; if seen[value] then return value end; seen[value] = true
        for k,v in pairs(value) do value[k] = qualify(v,ns,seen) end
    end
    return value
end
for _,name in ipairs({'getPrefabsForCell','getCreationsForCell','getAssetsForCell','getHarvestablesForCell','getKinematicsForCell','getNodesForCell','getDecalsForCell'}) do
    local raw = sm.terrainTile[name]
    sm.terrainTile[name] = function(...)
        return qualify(raw(...), path:match('^%$CONTENT_DATA/MMTSource/([^/]+)/'))
    end
end
local rawPrefab = sm.terrainTile.getContentFromPrefab
sm.terrainTile.getContentFromPrefab = function(prefab,flags)
    local a,b,c,d,e,f,g,h = rawPrefab(prefab,flags)
    local ns = prefab:match('^%$CONTENT_DATA/MMTSource/([^/]+)/')
    for _,list in ipairs({a,b,c,d,e,f,g}) do qualify(list,ns) end
    return a,b,c,d,e,f,g,h
end

function Init( world, generatorIndex, data )
    g_world = world
    tile = data or sm.json.open( "$CONTENT_DATA/Request.json" )
    path = tile.tilePath or path
    uid = sm.terrainTile.getTileUuid( path )
    groups = {}
    for y = 0, tile.height - 1 do
        groups[y] = {}
        for x = 0, tile.width - 1 do groups[y][x] = 0 end
    end
    -- CalculateTileStorageKey runs inside the terrain worker as well as in
    -- gameplay. Give both the same tile origin rather than querying game APIs
    -- from the worker or treating each cell as a separate tile.
    g_cellData = { version = 1, uid = {}, rotation = groups, xOffset = {}, yOffset = {} }
    for y = 0, tile.height - 1 do
        g_cellData.uid[y], g_cellData.xOffset[y], g_cellData.yOffset[y] = {}, {}, {}
        for x = 0, tile.width - 1 do
            g_cellData.uid[y][x] = uid
            g_cellData.xOffset[y][x] = x
            g_cellData.yOffset[y][x] = y
        end
    end
    if generatorIndex <= 1 then
        sm.log.info( "TILE MAKER TEST TERRAIN", tostring( uid ), tile.width, tile.height, generatorIndex )
    end
end

function Create()
    -- The stock tile storage manager uses these offsets to give every cell of this tile one key.
    sm.terrainData.save( g_cellData )
end

function Load()
    return sm.terrainData.exists()
end

local function includes( x, y )
    return x >= 0 and y >= 0 and x < tile.width and y < tile.height
end

function GetTilePath( id )
    return id == uid and path or ""
end

function GetCellTileUidAndOffset( x, y )
    if includes( x, y ) then return uid, x, y end
    return sm.uuid.getNil(), 0, 0
end

function GetCellRotation() return 0 end
function GetCellGroups() return groups end
function GetCullingZoneTree() return {}, {} end
function GetEffectMaterialAt() return "Dirt" end

local function atPoint( getter, x, y, lod )
    local cx = math.max( 0, math.min( tile.width - 1, math.floor( x / 64 ) ) )
    local cy = math.max( 0, math.min( tile.height - 1, math.floor( y / 64 ) ) )
    local lx = math.max( 0, math.min( 64, x - cx * 64 ) )
    local ly = math.max( 0, math.min( 64, y - cy * 64 ) )
    return getter( uid, cx, cy, lod, lx, ly )
end

function GetHeightAt( x, y, lod )
    if not tile.ground then return 0 end
    return atPoint( sm.terrainTile.getHeightAt, x, y, lod )
end

function GetColorAt( x, y, lod )
    if not tile.ground then return 0, 0, 0 end
    return atPoint( sm.terrainTile.getColorAt, x, y, lod )
end

function GetMaterialAt( x, y, lod )
    if not tile.ground then return 1, 0, 0, 0, 0, 0, 0, 0 end
    return atPoint( sm.terrainTile.getMaterialAt, x, y, lod )
end

function GetClutterIdxAt( x, y )
    -- Clutter is sampled at twice the height map resolution.
    local cx, cy = math.floor( x / 128 ), math.floor( y / 128 )
    if not tile.ground or not includes( cx, cy ) then return -1 end
    return sm.terrainTile.getClutterIdxAt( uid, cx, cy, x - cx * 128, y - cy * 128 )
end

local function owns( entry, x, y )
    if tile.ground or tile.partitionedDungeon then return true end
    -- Some Dungeon saves store duplicated entries with their position relative to each cell.
    local ownerX = math.max( 0, math.min( tile.width - 1, x + math.floor( entry.pos.x / 64 ) ) )
    local ownerY = math.max( 0, math.min( tile.height - 1, y + math.floor( entry.pos.y / 64 ) ) )
    return ownerX == x and ownerY == y
end

function PrepareCell( x, y, loadFlags )
    if tile.ground or not includes( x, y ) then
        DefaultPrepareCell( x, y, loadFlags )
        return
    end

    g_prefabNodes, g_prefabCreations, g_prefabHarvestables = {}, {}, {}
    g_prefabDecals, g_prefabAssets, g_prefabKinematics = {}, {}, {}
    g_connectionNodeCount = 65536
    local prefabs = sm.terrainTile.getPrefabsForCell( uid, x, y )
    for index, prefab in ipairs( prefabs ) do
        if owns( prefab, x, y ) then
            DefaultLoadPrefabProcedure( prefab, loadFlags, index, prefab.name )
        end
    end
end

local function content( getter, prefabs, x, y, ... )
    if not includes( x, y ) then return {} end
    local entries = getter( uid, x, y, ... )
    local result = {}
    for _, entry in ipairs( entries ) do
        if owns( entry, x, y ) then result[#result + 1] = entry end
    end
    for _, entry in ipairs( prefabs or {} ) do result[#result + 1] = entry end
    return result
end

local function prepared( name )
    local entries = _G[name]
    _G[name] = {}
    return entries
end

function GetAssetsForCell( x, y, lod ) return content( sm.terrainTile.getAssetsForCell, prepared( 'g_prefabAssets' ), x, y, lod ) end
function GetHarvestablesForCell( x, y, lod ) return content( sm.terrainTile.getHarvestablesForCell, prepared( 'g_prefabHarvestables' ), x, y, lod ) end
function GetKinematicsForCell( x, y, lod, terrainTaskTick )
    local prefabs = g_prefabKinematics
    g_prefabKinematics = {}
    local entries = content( sm.terrainTile.getKinematicsForCell, prefabs, x, y, lod )
    if #entries > 0 then
        -- Use the same storage restoration as the game's terrain loaders,
        -- including kinematics supplied entirely by a prefab. Positions in
        -- the returned list stay cell-local; storage evaluates in world space.
        local key = CalculateTileStorageKey( g_world.id, x, y )
        local stored = sm.terrainGeneration.loadGameStorage( key )
        for _, entry in ipairs( entries ) do
            local worldPosition = entry.pos + sm.vec3.new( x * 64, y * 64, 0 )
            LoadKinematicFromStorage( entry, stored, worldPosition, terrainTaskTick, g_world, x, y )
        end
    end
    return entries
end
function GetDecalsForCell( x, y ) return content( sm.terrainTile.getDecalsForCell, prepared( 'g_prefabDecals' ), x, y ) end
function GetCreationsForCell( x, y ) return content( sm.terrainTile.getCreationsForCell, prepared( 'g_prefabCreations' ), x, y ) end
function GetNodesForCell( x, y ) return content( sm.terrainTile.getNodesForCell, prepared( 'g_prefabNodes' ), x, y ) end

function GetVoxelTerrainForCell( x, y )
    if includes( x, y ) then sm.voxelTerrainCell.copyTileCellVoxels( uid, x, y, 0 ) end
end
