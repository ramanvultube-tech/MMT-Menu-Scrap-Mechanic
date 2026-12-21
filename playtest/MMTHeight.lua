-- World elevation shared by the editor and Test World. Source tiles are untouched.
-- dofile helpers and terrain callbacks may use different Lua script environments.
-- Each registered terrain environment owns its callbacks and elevation state.
local function create(env,diagnostics)
local H={environment=env}
local written={}
local function report(stage,extra)
    if not diagnostics or written[stage] then return end
    written[stage]=true
    local record={version=6,stage=stage,generator=H.generator or -1}
    for key,value in pairs(extra or {}) do record[key]=value end
    if env.sm and env.sm.json and env.sm.json.save then
        pcall(env.sm.json.save,record,'$USER_DATA/MMTHeightDiagnostics_'..stage..'_'..tostring(H.generator or -1)..'.json')
    end
end
local grid, samples, chunks, enabled, flatCache = {}, {}, {}, false, {}
local applied = {}
local appliedX,appliedY
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
local function at(x,y) return grid[y] and grid[y][x] or 0 end
local function sample(x,y) return samples[y] and samples[y][x] or 0 end
local function cubic(a,b,c,d,t) return b+0.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))) end
local function fineHeight(x,y)
    local cx,cy=math.floor(x/2),math.floor(y/2);local tx,ty=x/2-cx,y/2-cy;local row={}
    for i=-1,2 do row[i+2]=cubic(sample(cx-1,cy+i),sample(cx,cy+i),sample(cx+1,cy+i),sample(cx+2,cy+i),tx) end
    return cubic(row[1],row[2],row[3],row[4],ty)
end
function H.Raw(x,y)
    local cx,cy=math.floor(x/64),math.floor(y/64)
    local tx,ty=x/64-cx,y/64-cy
    -- Depend on the four corners that the native World Builder invalidates.
    -- Smoothstep keeps the height and slope continuous across cell edges.
    tx=tx*tx*(3-2*tx);ty=ty*ty*(3-2*ty)
    local south=at(cx,cy)+(at(cx+1,cy)-at(cx,cy))*tx
    local north=at(cx,cy+1)+(at(cx+1,cy+1)-at(cx,cy+1))*tx
    return south+(north-south)*ty+fineHeight(x,y)
end
function H.Reset()
    grid,samples,chunks,enabled,flatCache={},{},{},false,{}
    applied={};appliedX,appliedY=nil,nil
    if env.g_cellData then
        env.g_cellData.mmtHeightGrid=grid;env.g_cellData.mmtHeightSamples=samples
        env.g_cellData.mmtHeightChunks=chunks;env.g_cellData.mmtHeightEnabled=false
    end
end
function H.Load(data)
    grid=env.g_cellData and env.g_cellData.mmtHeightGrid or {};samples=env.g_cellData and env.g_cellData.mmtHeightSamples or {};chunks=env.g_cellData and env.g_cellData.mmtHeightChunks or {};enabled=false;flatCache={};applied={}
    for _,corner in ipairs(data and data.cornerData or {}) do
        local q=corner.mmtHeightQ
        if finite(corner.x) and finite(corner.y) then
            grid[corner.y]=grid[corner.y] or {};grid[corner.y][corner.x]=finite(q) and q/4 or 0
            local chunkKey=corner.x..':'..corner.y
            for _,old in ipairs(chunks[chunkKey] or {}) do if samples[old.y] then samples[old.y][old.x]=nil end end
            local list={};chunks[chunkKey]=list
            for key,value in pairs(corner) do
                local lx,ly=tostring(key):match('^mmtH_(-?%d+)_(-?%d+)$')
                if lx and finite(value) then
                    lx,ly=tonumber(lx),tonumber(ly)
                    if lx>=-16 and lx<16 and ly>=-16 and ly<16 then
                        local x,y=corner.x*32+lx,corner.y*32+ly
                        samples[y]=samples[y] or {};samples[y][x]=value;list[#list+1]={x=x,y=y}
                    end
                end
            end
        end
    end
    for _,row in pairs(grid) do for _,height in pairs(row) do if height~=0 then enabled=true end end end
    for _,row in pairs(samples) do for _,height in pairs(row) do if height~=0 then enabled=true end end end
    if env.g_cellData then
        env.g_cellData.mmtHeightGrid=grid;env.g_cellData.mmtHeightSamples=samples;env.g_cellData.mmtHeightChunks=chunks;env.g_cellData.mmtHeightEnabled=enabled
    end
    if enabled then
        local count=0;for _,row in pairs(samples) do for _ in pairs(row) do count=count+1 end end
        report('loaded',{fineSamples=count,corners=#(data.cornerData or {}),cellDataBound=env.g_cellData~=nil})
    end
end
function H.Restore()
    grid=env.g_cellData and env.g_cellData.mmtHeightGrid or {};samples=env.g_cellData and env.g_cellData.mmtHeightSamples or {};chunks=env.g_cellData and env.g_cellData.mmtHeightChunks or {};enabled=env.g_cellData and env.g_cellData.mmtHeightEnabled or false
    flatCache={};applied={}
end
local function has(tags,name)
    for _,tag in ipairs(tags or {}) do if tag==name then return true end end
    return false
end
local function readFlats(cx,cy)
    local key=cx..':'..cy
    if flatCache[key] then return flatCache[key] end
    local found={}
    for dy=-1,1 do for dx=-1,1 do
        local x,y=cx+dx,cy+dy
        local uid,ox,oy=env.GetCellTileUidAndOffset(x,y)
        if uid and not uid:isNil() then
            local function add(node,pos,scale)
                if has(node.tags,'FLATTEN') or has(node.tags,'FLAT') then
                    local rx,ry=env.RotateLocal(x,y,pos.x,pos.y)
                    local radius=scale and math.abs(scale.x)/2 or 0
                    if radius>0 then found[#found+1]={x=x*64+rx,y=y*64+ry,r=radius} end
                end
            end
            for _,node in ipairs(env.sm.terrainTile.getNodesForCell(uid,ox,oy)) do add(node,node.pos,node.scale) end
            local function prefabFlats(prefab,depth,ancestors)
                if depth>16 or ancestors[prefab.name] then return end
                ancestors[prefab.name]=true
                local flags=env.sm.terrainTile.loadFlags
                local _,nested,nodes=env.sm.terrainTile.getContentFromPrefab(prefab.name,flags.nodes)
                for _,node in ipairs(nodes or {}) do
                    add(node,prefab.pos+prefab.rot*(node.pos*prefab.scale),node.scale*prefab.scale)
                end
                for _,child in ipairs(nested or {}) do
                    child.pos=prefab.pos+prefab.rot*(child.pos*prefab.scale)
                    child.rot=prefab.rot*child.rot;child.scale=child.scale*prefab.scale
                    prefabFlats(child,depth+1,ancestors)
                end
                ancestors[prefab.name]=nil
            end
            if env.sm.terrainTile.getPrefabsForCell and env.sm.terrainTile.getContentFromPrefab then
                for _,prefab in ipairs(env.sm.terrainTile.getPrefabsForCell(uid,ox,oy)) do prefabFlats(prefab,0,{}) end
            end
        end
    end end
    flatCache[key]=found;return found
end
function H.Offset(x,y)
    if not enabled then return 0,false end
    local blend
    for _,flat in ipairs(readFlats(math.floor(x/64),math.floor(y/64))) do
        local dx,dy=x-flat.x,y-flat.y;local distance=math.sqrt(dx*dx+dy*dy)/flat.r
        if distance<2 then
            local t=math.max(0,math.min(1,2-distance));local weight=t*t*(3-2*t)
            if not blend or weight>blend.weight then blend={x=flat.x,y=flat.y,weight=weight,inside=distance<=1} end
        end
    end
    local height=H.Raw(x,y)
    if blend then
        local level=math.floor(H.Raw(blend.x,blend.y)*4+0.5)/4
        return height+(level-height)*blend.weight,blend.inside
    end
    return height,false
end
function H.Objects(objects,cellX,cellY,assets)
    if not enabled then return objects end
    -- Keep only the current cell's results; the sandbox has no weak-table API.
    if appliedX~=cellX or appliedY~=cellY then applied={};appliedX,appliedY=cellX,cellY end
    for _,object in ipairs(objects or {}) do
        if object.pos then
            local before=applied[object]
            if not before or before.x~=object.pos.x or before.y~=object.pos.y or before.z~=object.pos.z then
                local x,y=cellX*64+object.pos.x,cellY*64+object.pos.y
                if object.rootPrefabCenterPosition then
                    local px,py=env.RotateLocal(cellX,cellY,object.rootPrefabCenterPosition.x,object.rootPrefabCenterPosition.y)
                    x,y=cellX*64+px,cellY*64+py
                end
                local offset,flat=H.Offset(x,y)
                object.pos=env.sm.vec3.new(object.pos.x,object.pos.y,object.pos.z+offset)
                if assets then
                    if flat then object.slopeNormal=nil
                    else
                        local a=H.Offset(x-1,y);local b=H.Offset(x+1,y)
                        local c=H.Offset(x,y-1);local d=H.Offset(x,y+1)
                        local normal=env.sm.vec3.normalize(env.sm.vec3.new(a-b,c-d,2))
                        if normal.z<0.999848 then object.slopeNormal=normal end
                    end
                end
                applied[object]={x=object.pos.x,y=object.pos.y,z=object.pos.z}
            end
        end
    end
    return objects
end
function H.Install()
    if H.installed and env.LoadTerrain==H.loadWrapper then return H end
    H.installed=true
    local init=env.Init
    if init then env.Init=function(world,index,data,...)
        H.generator=index
        return init(world,index,data,...)
    end end
    local create=env.Create
    if create then env.Create=function(xMin,xMax,yMin,yMax,seed,data,...)
        H.Reset()
        local result=create(xMin,xMax,yMin,yMax,seed,data,...)
        H.Load(data)
        return result
    end end
    local loadTerrain=env.LoadTerrain
    assert(type(loadTerrain)=='function','MMT Height: no terrain LoadTerrain callback in this environment')
    env.LoadTerrain=function(data,...)
        local result=loadTerrain(data,...);H.Load(data);return result
    end
    H.loadWrapper=env.LoadTerrain
    local load=env.Load
    if load then env.Load=function(...)
        local result=load(...);H.Restore();return result
    end end
    local height=env.GetHeightAt
    assert(type(height)=='function','MMT Height: no terrain GetHeightAt callback in this environment')
    env.GetHeightAt=function(x,y,lod)
        local base=height(x,y,lod)
        local offset
        if diagnostics and not written.height then
            local ok,value=pcall(H.Offset,x,y)
            if not ok then report('error',{message=tostring(value)});error(value) end
            offset=value
        else offset=H.Offset(x,y) end
        if offset~=0 then report('height',{x=x,y=y,base=base,offset=offset,result=base+offset}) end
        return base+offset
    end
    for _,name in ipairs({'GetAssetsForCell','GetHarvestablesForCell','GetKinematicsForCell','GetNodesForCell','GetCreationsForCell','GetDecalsForCell'}) do
        local getter=env[name]
        if getter then env[name]=function(x,y,...)
            return H.Objects(getter(x,y,...),x,y,name=='GetAssetsForCell' or name=='GetHarvestablesForCell')
        end end
    end
    report('installed',{loadCallbackBound=env.LoadTerrain==H.loadWrapper,heightCallbackBound=env.GetHeightAt~=height})
    return H
end
return H
end

local loader={}
function loader.Install(env,diagnostics)
    env=env or _G
    local current=env.MMTHeight
    if type(current)=='table' and current.environment==env then return current.Install() end
    local instance=create(env,diagnostics)
    env.MMTHeight=instance
    return instance.Install()
end
MMTHeight=loader
return loader
