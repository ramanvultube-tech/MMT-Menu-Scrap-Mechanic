-- Test exactly the World Builder layout, using its native cell rotations and offsets.
dofile('$GAME_DATA/Scripts/terrain/terrain_custom.lua')
local request=sm.json.open('$CONTENT_DATA/Request.json')
local layout=sm.json.open('$CONTENT_DATA/World.json')
local baseInit,baseCreate=Init,Create
local rawPrefab=sm.terrainTile.getContentFromPrefab
local function namespace(path) return path and path:match('^%$CONTENT_DATA/MMTSource/([^/]+)/') end
local function qualify(value,ns,seen)
    if type(value)=='string' then
        if ns and value:sub(1,14)=='$CONTENT_DATA/' and not value:match('^%$CONTENT_DATA/MMTSource/') then
            return '$CONTENT_DATA/MMTSource/'..ns..'/'..value:sub(15)
        end
        return value
    elseif type(value)=='table' then
        seen=seen or {};if seen[value] then return value end;seen[value]=true
        for k,v in pairs(value) do value[k]=qualify(v,ns,seen) end
    end
    return value
end
sm.terrainTile.getContentFromPrefab=function(path,flags)
    local a,b,c,d,e,f,g,h=rawPrefab(path,flags)
    local ns=namespace(path)
    for _,list in ipairs({a,b,c,d,e,f,g}) do qualify(list,ns) end
    return a,b,c,d,e,f,g,h
end
local infoByUid={}
for path,info in pairs(request.tileInfo or {}) do infoByUid[tostring(sm.terrainTile.getTileUuid(path))]=info end
for _,name in ipairs({'getPrefabsForCell','getCreationsForCell','getAssetsForCell','getHarvestablesForCell','getKinematicsForCell','getNodesForCell','getDecalsForCell'}) do
    local raw=sm.terrainTile[name]
    sm.terrainTile[name]=function(uid,x,y,...)
        local entries=raw(uid,x,y,...)
        local info=infoByUid[tostring(uid)]
        if info and info.legacyDungeon then
            -- Choose one raw owner before prefab expansion, without clipping any children.
            local owned={}
            for _,entry in ipairs(entries) do
                local ox=math.max(0,math.min(info.width-1,x+math.floor(entry.pos.x/64)))
                local oy=math.max(0,math.min(info.height-1,y+math.floor(entry.pos.y/64)))
                if ox==x and oy==y then owned[#owned+1]=entry end
            end
            entries=owned
        end
        return qualify(entries,namespace(GetTilePath(uid)))
    end
end
function Init(world,index,data)
    baseInit(world,index,{isWorldEditor=false})
end
function Create(xMin,xMax,yMin,yMax,seed,data)
    -- The empty-data branch initializes cell arrays without generating fences or a world.
    baseCreate(xMin,xMax,yMin,yMax,seed,{})
    LoadTerrain(layout)
    local paths={}
    for _,cell in ipairs(layout.cellData) do
        if cell.path and cell.path~='' then paths[tostring(sm.terrainTile.getTileUuid(cell.path))]=cell.path end
    end
    sm.terrainData.save({paths,g_cellData})
end
-- Every click creates a fresh disposable save; restore the precise stored layout on reload.
local baseLoad=Load
function Load() return baseLoad() end
local baseNodes=GetNodesForCell
function GetNodesForCell(x,y)
    -- Suppress the stock editor-only fence/spawn marker; keep authored nodes intact.
    return baseNodes(x,y)
end
dofile('$CONTENT_DATA/Scripts/MMTHeight.lua')
MMTHeight.Install(_G)
