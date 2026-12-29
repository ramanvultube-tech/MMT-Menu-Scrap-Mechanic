dofile("$SURVIVAL_DATA/Scripts/game/managers/CablebotManager.lua")
-- Scrap Mechanic permits dofile only at script scope. Instances still start on demand.
dofile("$SURVIVAL_DATA/Scripts/game/managers/UnitManager.lua")
dofile("$SURVIVAL_DATA/Scripts/game/managers/AmbienceManager.lua")
dofile("$SURVIVAL_DATA/Scripts/game/managers/FireManager.lua")
dofile("$SURVIVAL_DATA/Scripts/game/managers/WaterManager.lua")
dofile("$SURVIVAL_DATA/Scripts/game/managers/NodeScriptableManager.lua")
dofile( "$SURVIVAL_DATA/Scripts/game/managers/MiningManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/managers/RecipeManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/managers/ProgressionManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/survival_projectiles.lua" )

-- A playtest has no Survival campaign in which to award quest keys.
ProgressionManager.Sv_TrySpawnGrowlabKey = function() end

if not SpawnFromNodeOnCellCreated then dofile("$SURVIVAL_DATA/Scripts/game/survival_spawns.lua") end
local tile = sm.json.open( "$CONTENT_DATA/Request.json" )
local miningProfile = tile.miningProfile or "Overworld"
local lootShapes = tile.lootShapes or {}
local botTags = {
    "HAYBOT", "TOTEBOT_GREEN", "TOTEBOT_LEAF", "TOTEBOT_BLUE", "TOTEBOT_RED",
    "TOTEBOT_YELLOW", "SEEDBOT", "TAPEBOT", "TAPEBOT_GREEN", "TAPEBOT_YELLOW",
    "TAPEBOT_RED", "FARMBOT", "CABLEBOT", "MINERBOT", "TRASHBOT", "TRASHBOT2", "CINEMATIC_DRILLBOT"
}
local botKinds = {}
for _, tag in ipairs( botTags ) do botKinds[tag] = true end

PlaytestWorld = class()
PlaytestWorld.terrainScript = tile.terrainScript or "$CONTENT_DATA/Scripts/Terrain.lua"
local border = tile.borderCells or 1
PlaytestWorld.cellMinX = math.min((tile.minX or 0)-border, tile.spawnCellX or 0)
PlaytestWorld.cellMinY = math.min((tile.minY or 0)-border, tile.spawnCellY or 0)
PlaytestWorld.cellMaxX = math.max((tile.maxX or (tile.width - 1)) + border, tile.spawnCellX or 0)
PlaytestWorld.cellMaxY = math.max((tile.maxY or (tile.height - 1)) + border, tile.spawnCellY or 0)
PlaytestWorld.renderMode = tile.skyMode == 1 and "warehouse" or "outdoor"
PlaytestWorld.isIndoor = tile.skyMode == 1
PlaytestWorld.worldBorder = true
PlaytestWorld.enableSurface = tile.ground
PlaytestWorld.groundMaterialSet = tile.groundMaterial
PlaytestWorld.enableClutter = tile.ground
PlaytestWorld.enableAssets = true
PlaytestWorld.enableKinematics = true
PlaytestWorld.enableHarvestables = true
PlaytestWorld.enableCreations = true
PlaytestWorld.enableNodes = true
PlaytestWorld.enableNavMesh = true
PlaytestWorld.enableBuildOnAssets = true
PlaytestWorld.enableBuildOnBodies = true

PlaytestWorld.enableVoxelTerrain = true
PlaytestWorld.voxelMaterialSet = tile.voxelMaterial

function PlaytestWorld.server_onCreate( self )
    -- Match stock Overworld/DungeonWorld navigation setup. Rebuilding the
    -- navigation mesh must not consume transient voxel-triangle geometry.
    -- Keep the complete request: generators also need its tile path/bounds.
    local terrainData = {}
    for key, value in pairs( tile ) do terrainData[key] = value end
    terrainData.filterVoxelTrianglesFromNavMesh = true
    self.world:setTerrainScriptData( terrainData )
    self.world.publicData = { voxelMaterialSetName = miningProfile }
    self.sv = { rangeSpawns = {}, cells = {}, services = {} }
    self.sv.interactables = {}
    self.sv.rayProjectiles = sm.scriptableObject.createScriptableObject(
        sm.uuid.new( "8504131e-8f58-4d25-beab-3bc996b7a95e" ), nil, self.world )
end

function PlaytestWorld.client_onCreate( self )
    self.world.clientPublicData = { voxelMaterialSetName = miningProfile }
    self.clientCells,self.pendingCells={},{}

end

-- Resolve optional services from actual streamed cells, including nested prefabs.
-- The catalog supplies definitions only. Instances are created on first use.
local services = {
    cable={"cd61bf99-2669-4961-8f8c-d09dadb65091","CABLEBOT CABLEBOTPOCKET"},
    attachedFire={"23823517-1fca-49a4-81ca-3822d2c9bd28",""},
    quest={"83b0cc7e-b164-47b8-a83c-0d33ba5f72ec","HARVESTABLE_QUEST_PICKUP_EVENT COMBAT_ENCOUNTER_TRIGGER"},
    entity={"c6988ecb-0fc1-4d45-afde-dc583b8b75ee","AREATRIGGER EVENT_NODE CELL_QUEST_NODE WAYPOINT WAYPOINTTRACK ACTORTRACK QUESTMARKER QUEST_POI_PING"},
    actor={"550bc796-daa3-4933-9ed8-52b2f8d783bc","ACTORTRACK"},
    spawn={"d0c17905-d393-4ced-beea-4aada49368fa","SPAWNABLE_UNIT CABLEBOTPOCKET HARVESTABLE_LOGBOOK_PICKUP HARVESTABLE_QUEST_PICKUP_EVENT BLUEPRINT_SPAWN"},
    patrol={"e2857a3d-5abb-4eb6-a840-c09e0404d4ae","PATROL PATROL_TRIGGER"},
    waypoint={"8a281f04-9dbb-46df-a6a6-c097338e196b","MINERBOTWAYPOINT"},
    explosion={"4be9a9bf-a572-4e92-adcb-fec798211c9b","EXPLOSION_TRIGGER"},
    area={"3cd0d475-e93a-4e93-b0f1-e69e897d4716","AREA_REACTION_TRIGGER"},
    encounter={"9a1cda82-3e7b-49a5-82ed-6d8d4b413c6e","COMBAT_ENCOUNTER_TRIGGER"},
    effect={"b29621ac-e4b2-450e-a849-163e359a9a62","EFFECT CINEMATIC_TELEPORT TAGGED_EFFECT_TRIGGER RELOAD_TILE_TAG"},
    render={"54563daa-dd25-4f43-9e49-7e58bd59f66a","RENDERSETTINGS_VOLUME"},
    ambience={"635b5d17-fa35-4591-82ec-358da595bac0","AMBIENCE_OVERRIDE GLOBAL_AUDIO_PARAMETER"},
    script={"0c397c2c-21ec-4dba-bc68-fb49b12019eb","SCRIPTABLE_NODE"}
}
local function has(world,x,y,tags)
    for tag in tags:gmatch("%S+") do
        if #sm.cell.getNodesByTag(x,y,tag,world)>0 then return true end
    end
    return false
end
local function cellPlan(world,x,y,client)
    local p={water=has(world,x,y,"WATER CHEMICALS OIL LAVA"),fire=has(world,x,y,"FIRE")}
    for name,spec in pairs(services) do
        if not client or name=="effect" or name=="render" or name=="ambience" then
            p[name]=has(world,x,y,spec[2])
        end
    end
    if not client then
        if p.spawn then
            for _,node in ipairs(sm.cell.getNodesByTag(x,y,"BLUEPRINT_SPAWN",world)) do
                if node.params and node.params.burning then p.attachedFire=true;break end
            end
        end
        p.ambience=p.ambience or p.cable
        p.quest=p.quest or p.entity
        p.spawn=p.spawn or has(world,x,y,"SPAWN_ENEMY_TRIGGER SPAWN_ENEMY_VOLUME_TRIGGER") or
            #sm.cell.getNodesByTags(x,y,{"*DRILL_SPAWNER_SPAWN"},world)>0
    end
    return p
end
local function startService(self,name)
    local current=self.sv.services[name]
    if current and sm.exists(current) then return true end
    -- Destination worlds share game-wide services. Ambience belongs to a world.
    local globals={cable=g_cablebotManagerServer,attachedFire=g_attachedFireManager,quest=g_questManagerServer,entity=g_questEntityManager,actor=g_questActorManager,
        spawn=g_nodeSpawnManager,script=g_nodeScriptableManagerServer,area=g_areaReactionManagerServer,
        patrol=g_patrolManager,waypoint=g_minerbotWaypointManager,explosion=g_explosionTriggerManagerServer,
        encounter=g_combatEncounterManager,effect=g_effectManager,render=g_renderSettingsManager}
    local existing=globals[name]
    if existing and existing.scriptableObject and sm.exists(existing.scriptableObject) then
        self.sv.services[name]=existing.scriptableObject
        return true
    end
    local ok,obj=pcall(function()
        local id=sm.uuid.new(services[name][1])
        if name=="ambience" then return sm.scriptableObject.createScriptableObject(id,nil,self.world) end
        return sm.scriptableObject.createScriptableObject(id)
    end)
    if not ok or not obj then
        sm.log.warning("MMT node manager unavailable",name,tostring(obj))
        return false
    end
    self.sv.services[name]=obj
    sm.log.info("MMT node manager started",name)
    return true
end
local function safe(name,fn,...)
    local ok,err=pcall(fn,...)
    if not ok then sm.log.warning("MMT node callback failed",name,tostring(err)) end
end
local function localService(self,kind,side)
    local field=kind.."Manager"
    if not self[field] then
        self[field]=kind=="water" and WaterManager() or FireManager()
        sm.log.info("MMT node manager started",kind)
    end
    local key=side..field
    if not self[key] then
        self[field][side.."_onCreate"](self[field],self)
        self[key]=true
    end
    return self[field]
end
local function worldKey(x,y) return x..":"..y end
local function ensureUnits(self)
    if self.sv.units then return end
    -- Bot character scripts call combat audio even without an ambience volume.
    if not g_ambienceManager then
        g_ambienceManager=AmbienceManager()
        g_ambienceManager.combatMusicTimer=0
    end
    local units=UnitManager()
    units:sv_onCreate(self.world)
    self.sv.units=units
    g_unitManager=units
    for item in pairs(self.sv.interactables) do
        if sm.exists(item) then units:sv_onInteractableCreated(item) end
    end
    self.sv.interactables=nil
    sm.log.info("MMT node manager started","units")
end
local function serverCell(self,x,y,created)
    local key=worldKey(x,y)
    if self.sv.cells[key] then return false end
    local w=self.world
    local p=cellPlan(w,x,y,false)
    self.sv.cells[key]=p
    if p.patrol or p.waypoint or p.encounter or has(w,x,y,"SPAWNABLE_UNIT CABLEBOTPOCKET DRILL_SPAWNER_ENCOUNTER SPAWN_ENEMY_VOLUME_TRIGGER") then
        ensureUnits(self)
    end
    -- Survival resolves manual spawn volumes via a separate tile-size table.
    -- A single tile test has no neighbour content beyond its shorter edge.
    if not tile.isWorld and p.area and not self.sv.tileRanges and
        has(w,x,y,"SPAWN_ENEMY_VOLUME_TRIGGER RELOAD_TILE_TAG") then
        local terrain=sm.storage.loadTerrainData(w.id)
        local uid=terrain and terrain.uid and terrain.uid[y] and terrain.uid[y][x]
        if uid then
            local data={[tostring(uid)]={size=math.max(tile.width,tile.height)}}
            sm.storage.save("tileData"..w.id,data)
            if g_TileData then g_TileData[w.id]=data end
            self.sv.tileRanges=true
        end
    end
    for _,name in ipairs({"cable","attachedFire","quest","actor","entity","spawn","effect","render","ambience","encounter","patrol","waypoint","explosion","area","script"}) do
        if p[name] then p[name]=startService(self,name) end
    end
    for _,kind in ipairs({"water","fire"}) do
        if p[kind] then
            local m=localService(self,kind,"sv")
            safe(kind,created and m.sv_onCellLoaded or m.sv_onCellReloaded,m,x,y)
        end
    end
    if p.effect then safe("effects",EffectManager.Sv_OnCellLoaded,w,x,y) end
    local cell
    for _,tag in ipairs({"LOOTCRATE","EPICLOOTCRATE","LEGENDARYLOOTCRATE","WOC","GLOWGORP",
        "BUILDERGUIDE_SCRAPPER","BUILDERGUIDE_FARMER","BUILDERGUIDE_TOTEBOT","BUILDERGUIDE_GLOWGORP",
        "BUILDERGUIDE_WOC","BUILDERGUIDE_FARMERSLEEPY","BUILDERGUIDE_FARMERKO"}) do
        if has(w,x,y,tag) then
            if not tag:find("LOOTCRATE") then ensureUnits(self) end
            if not cell then
                local tags=sm.cell.getTags(x,y) or {}
                cell={x=x,y=y,worldId=w.id,tags=tags,isPoi=false,isStartArea=false}
                for _,v in ipairs(tags) do
                    if v=="POI" then cell.isPoi=true end
                    if v=="STARTAREA" then cell.isStartArea=true end
                end
            end
            safe(tag,created and SpawnFromNodeOnCellCreated or RespawnFromNodeOnCellLoaded,cell,tag)
        end
    end
    if p.entity then safe("quest entities",QuestEntityManager.Sv_OnWorldCellLoaded,w,x,y) end
    if p.spawn then safe("spawn",created and NodeSpawnManager.Sv_OnCellCreated or NodeSpawnManager.Sv_OnCellLoaded,x,y,w) end
    if p.patrol then safe("patrol",PatrolManager.Sv_OnCellLoaded,x,y,w) end
    if p.waypoint then safe("waypoint",MinerbotWaypointManager.Sv_OnCellLoaded,x,y,w) end
    if p.explosion then safe("explosion",ExplosionTriggerManager.Sv_OnCellLoaded,x,y,w) end
    if p.area then safe("area",AreaReactionManager.Sv_OnCellLoaded,w,x,y) end
    if p.script and created then
        safe("script",NodeScriptableManager.Sv_OnCellCreated,x,y,w)
    end
    return true
end
function PlaytestWorld.server_onCellLoaded(self,x,y) serverCell(self,x,y,false) end
function PlaytestWorld.server_onCellUnloaded(self,x,y)
    local key=worldKey(x,y)
    local p=self.sv.cells[key]
    if not p then return end
    self.sv.cells[key]=nil
    for _,kind in ipairs({"water","fire"}) do
        if p[kind] then local m=self[kind.."Manager"];safe(kind,m.sv_onCellUnloaded,m,x,y) end
    end
    if p.entity then safe("quest entities",QuestEntityManager.Sv_OnWorldCellUnloaded,self.world,x,y) end
    if p.spawn then safe("spawn",NodeSpawnManager.Sv_OnCellUnloaded,x,y,self.world) end
    if p.patrol then safe("patrol",PatrolManager.Sv_OnCellUnloaded,x,y,self.world) end
    if p.waypoint then safe("waypoint",MinerbotWaypointManager.Sv_OnCellUnloaded,x,y,self.world) end
    if p.explosion then safe("explosion",ExplosionTriggerManager.Sv_OnCellUnloaded,x,y,self.world) end
    if p.area then safe("area",AreaReactionManager.Sv_OnCellUnloaded,self.world,x,y) end
end
-- Scriptable clients can arrive after the cell. Keep a pending entry until ready.
local function clientReady(self,p)
    local w,x,y=self.world,p.x,p.y
    if p.effect and g_effectManager then
        safe("effects",EffectManager.Cl_AlertOnWorldLoadCell,w,x,y)
        p.effect=false;p.hasEffect=true
    end
    if p.render and g_renderSettingsManager then
        safe("render",RenderSettingsManager.Cl_onCellLoaded,x,y)
        p.render=false;p.hasRender=true
    end
    if p.ambience and g_ambienceManager and g_ambienceManager.scriptableObject then
        safe("ambience",AmbienceManager.Cl_OnCellLoaded,w,x,y)
        p.ambience=false;p.hasAmbience=true
    end
    return p.effect or p.render or p.ambience
end
function PlaytestWorld.client_onCellLoaded(self,x,y)
    local key=worldKey(x,y)
    if self.clientCells[key] then return end
    local p=cellPlan(self.world,x,y,true)
    p.x=x;p.y=y;self.clientCells[key]=p
    for _,kind in ipairs({"water","fire"}) do
        if p[kind] then local m=localService(self,kind,"cl");safe(kind,m.cl_onCellLoaded,m,x,y) end
    end
    if clientReady(self,p) then self.pendingCells[key]=p end
end
function PlaytestWorld.client_onCellUnloaded(self,x,y)
    local key=worldKey(x,y)
    local p=self.clientCells[key]
    if not p then return end
    self.clientCells[key]=nil;self.pendingCells[key]=nil
    if p.water then self.waterManager:cl_onCellUnloaded(x,y) end
    if p.hasEffect then safe("effects",EffectManager.Cl_AlertOnWorldUnloadCell,self.world,x,y) end
    if p.hasRender then safe("render",RenderSettingsManager.Cl_onCellUnloaded,x,y) end
    if p.hasAmbience then safe("ambience",AmbienceManager.Cl_OnCellUnloaded,self.world,x,y) end
end
function PlaytestWorld.client_onFixedUpdate(self)
    if g_cablebotManagerClient then CablebotManager.Cl_OnWorldFixedUpdate(self.world) end
    if g_attachedFireManagerClient then AttachedFireManager.Cl_OnWorldFixedUpdate(self.world) end
    if self.clwaterManager then self.waterManager:cl_onFixedUpdate() end
    for key,p in pairs(self.pendingCells) do
        if not clientReady(self,p) then self.pendingCells[key]=nil end
    end
end
function PlaytestWorld.sv_n_fireMsg(self,msg,player) localService(self,"fire","sv"):sv_handleMsg(msg,player) end
function PlaytestWorld.cl_n_fireMsg(self,msg) localService(self,"fire","cl"):cl_handleMsg(msg) end
function PlaytestWorld.server_onVoxelDestruction(self,destructions)
    if not self.sv.services.area then return end
    for _,d in ipairs(destructions) do
        for i,density in ipairs(d.densities) do
            if density>0 then AreaReactionManager.Sv_AlertVoxelDestruction(self.world,d.aabbsMin[i],d.aabbsMax[i]) end
        end
    end
end
function PlaytestWorld.sv_e_spawnNodeUnit(self,params)
    ensureUnits(self)
    for _,tag in ipairs(params.node.tags) do
        if tag~="SPAWNABLE_UNIT" then CreateUnit(tag,params.node,params.spawnParams) end
    end

end
function PlaytestWorld.sv_spawnHarvestable(self,params)
    local h=sm.harvestable.createHarvestable(params.uuid,params.position,params.quat)
    if h and params.harvestableParams then h:setParams(params.harvestableParams) end
end
function PlaytestWorld.sv_e_spawnCablebotPocket(self,node)
    ensureUnits(self)
    sm.log.info("MMT cablebot pocket activated",node.position)
    local params=node.params or {}
    params.radius=node.scale.x
    self:sv_spawnHarvestable({uuid=hvs_cablebot_pocket,position=node.position,quat=node.rotation,harvestableParams=params})
end

function PlaytestWorld.server_onCellCreated( self, x, y )
    if not serverCell(self,x,y,true) then return end
    KinematicManager.Sv_OnCellCreated( self.world, x, y )
    local spawned = 0
    for _, tag in ipairs( botTags ) do
        for _, node in ipairs( sm.cell.getNodesByTag( x, y, tag, self.world ) ) do
            ensureUnits(self)
            local params = node.params or {}
            local primaryTag,managed
            for _, nodeTag in ipairs( node.tags or {} ) do
                if nodeTag=="SPAWNABLE_UNIT" then managed=true end
                if not primaryTag and botKinds[nodeTag] then
                    primaryTag = nodeTag
                end
            end
            -- Survival owns tagged ranges, events, and guaranteed single spawns.
            local stock=managed and self.sv.cells[worldKey(x,y)].spawn and
                (params.eventName or (params.spawnRange or -1)>=0 or (params.singleSpawn and params.guaranteed))
            if not stock and (not primaryTag or primaryTag == tag) and not params.manualSpawn and
                (not params.eventName or params.eventName == "") then
                if params.spawnRange and params.spawnRange > 0 then
                    self.sv.rangeSpawns[#self.sv.rangeSpawns + 1] = { tag = tag, node = node, x = x, y = y }
                else
                    CreateUnit( tag, node )
                    spawned = spawned + 1
                end
            end
        end
    end
    if spawned > 0 then sm.log.info( "TILE MAKER TEST BOTS", x, y, spawned ) end
end

function PlaytestWorld.server_onFixedUpdate( self )
    if self.sv.services.cable then CablebotManager.Sv_OnWorldFixedUpdate(self.world) end
    if self.sv.services.attachedFire then AttachedFireManager.Sv_OnWorldFixedUpdate(self.world) end
    if self.svwaterManager then self.waterManager:sv_onFixedUpdate() end
    if self.svfireManager then self.fireManager:sv_onFixedUpdate() end
    if self.sv.units then self.sv.units:sv_onFixedUpdate() end
    if #self.sv.rangeSpawns == 0 or sm.game.getCurrentTick() % 10 ~= 0 then return end

    local players = sm.player.getAllPlayers()
    for i = #self.sv.rangeSpawns, 1, -1 do
        local pending = self.sv.rangeSpawns[i]
        if self.world:isCellLoadedServer( pending.x, pending.y ) then
            for _, player in ipairs( players ) do
                local character = player.character
                if sm.exists( character ) and character:getWorld() == self.world and
                    (character.worldPosition - pending.node.position):length2() <= pending.node.params.spawnRange ^ 2 then
                    CreateUnit( pending.tag, pending.node )
                    table.remove( self.sv.rangeSpawns, i )
                    break
                end
            end
        end
    end
end

function PlaytestWorld.server_onInteractableCreated( self, interactable )
    if self.sv.services.entity then QuestEntityManager.Sv_OnInteractableCreated(interactable) end
    if self.sv.units then self.sv.units:sv_onInteractableCreated(interactable)
    else self.sv.interactables[interactable]=true end
end

function PlaytestWorld.server_onInteractableDestroyed( self, interactable )
    if self.sv.services.entity then QuestEntityManager.Sv_OnInteractableDestroyed(interactable) end
    if self.sv.units then self.sv.units:sv_onInteractableDestroyed(interactable)
    else self.sv.interactables[interactable]=nil end
end

function PlaytestWorld.server_onMelee( self, hitPos, attacker, target )
    if type( attacker ) == "Player" and type( target ) == "VoxelTerrain" and sm.exists( attacker ) and sm.exists( target ) then
        local params = MiningManager.Sv_GetMeleeParams( self.world, "Player" )
        self.world:voxelDensitySubtraction( hitPos, sm.vec3.zero(), 2, params.maxDensities, params.voxelMaterialMask, false )
    end
end

function PlaytestWorld.server_onExplosion( self, center, destructionLevel, radius )
    if self.sv.services.cable then CablebotManager.Sv_Explosion(center,radius) end
    if self.sv.services.attachedFire then AttachedFireManager.Sv_OnExplosion(center,destructionLevel,self.world) end
    local filter = sm.world.voxelFilter
    local mask = bit.bor( filter.material0, filter.material1, filter.material2, filter.material3 )
    self.world:sphereVoxelDensitySubtraction( center, radius, mask, 10.0 )
end

function PlaytestWorld.server_onProjectile( self, hitPos, hitTime, hitVelocity, _, attacker, damage, userData, hitNormal, target, projectileUuid )
    if self.sv.services.cable and projectileUuid==projectile_cablebot then
        CablebotManager.Sv_AttachCablebot(hitPos,hitVelocity:safeNormalize(sm.vec3.new(0,1,0)),userData and userData.color)
        return
    end
    if userData and userData.unit and isAnyOf(projectileUuid,g_spawnerProjectiles) then
        ensureUnits(self)
        local pos=hitPos
        if hitNormal and self.world:getWeightedVoxelDensityInWorldPoint(hitPos)>0 then
            pos=hitPos+hitNormal*1.5
        end
        sm.unit.createUnit(userData.unit,pos,math.random()*math.pi*2,{aggressive=true})
    elseif userData and userData.lootUid and lootShapes[tostring( userData.lootUid )] then
        local offset = hitVelocity.z > 0 and sm.vec3.new( 0, 0, -0.5 ) or sm.vec3.zero()
        local rotation = sm.vec3.getRotation( sm.vec3.new( 0, 1, 0 ), sm.vec3.new( 0, 0, 1 ) )
        local loot = sm.harvestable.createHarvestable( hvs_loot, hitPos + offset, rotation )
        loot:setParams( { uuid = userData.lootUid, quantity = userData.lootQuantity, epic = userData.epic } )
    elseif projectileUuid == projectile_explosivetape then
        sm.physics.explode( hitPos, 7, 2.0, 6.0, 25.0, "RedTapeBot - ExplosivesHit", nil, nil, nil, 35 )
    end
end

function PlaytestWorld.sv_spawnPlaytester( self, params )
    local player = params.player
    local point = tile.spawn
    local position = sm.vec3.new( point[1], point[2], point[3] )
    if tile.isWorld and tile.hasSpawnNode then
        for _,tag in ipairs({'PLAYER_SPAWN','SPAWN_POINT'}) do
            local nodes=sm.cell.getNodesByTag(tile.spawnCellX,tile.spawnCellY,tag,self.world)
            if #nodes>0 then position=nodes[1].position+sm.vec3.new(0,0,2);break end
        end
    end
    if not tile.hasSpawnNode then
        local top = sm.vec3.new( point[1], point[2], 1024 )
        local bottom = sm.vec3.new( point[1], point[2], -1024 )
        local hit, result = sm.physics.spherecast( top, bottom, 0.3 )
        if hit then position = sm.vec3.lerp( top, bottom, result.fraction ) + sm.vec3.new( 0, 0, 0.8 ) end
    end
    player:setCharacter( sm.character.createCharacter( player, self.world, position, 0, 0 ) )
    sm.log.info( "TILE MAKER TEST PLAYER SPAWNED", position )
end
