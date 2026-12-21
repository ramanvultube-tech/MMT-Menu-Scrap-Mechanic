dofile( "$SURVIVAL_DATA/Scripts/game/managers/MiningManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/managers/UnitManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/managers/NodeScriptableManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/managers/AmbienceManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/managers/RecipeManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/managers/ProgressionManager.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/survival_projectiles.lua" )

-- A playtest has no Survival campaign in which to award quest keys.
ProgressionManager.Sv_TrySpawnGrowlabKey = function() end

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
    self.sv = { rangeSpawns = {} }
    g_unitManager = UnitManager()
    g_unitManager:sv_onCreate( self.world )
    self.sv.rayProjectiles = sm.scriptableObject.createScriptableObject(
        sm.uuid.new( "8504131e-8f58-4d25-beab-3bc996b7a95e" ), nil, self.world )
end

function PlaytestWorld.client_onCreate( self )
    self.world.clientPublicData = { voxelMaterialSetName = miningProfile }
    g_ambienceManager = AmbienceManager()
    g_ambienceManager.combatMusicTimer = 0
end

function PlaytestWorld.server_onCellCreated( self, x, y )
    NodeScriptableManager.Sv_OnCellCreated( x, y, self.world )
    KinematicManager.Sv_OnCellCreated( self.world, x, y )
    local spawned = 0
    for _, tag in ipairs( botTags ) do
        for _, node in ipairs( sm.cell.getNodesByTag( x, y, tag, self.world ) ) do
            local params = node.params or {}
            local primaryTag
            for _, nodeTag in ipairs( node.tags or {} ) do
                if botKinds[nodeTag] then
                    primaryTag = nodeTag
                    break
                end
            end
            if (not primaryTag or primaryTag == tag) and not params.manualSpawn and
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
    g_unitManager:sv_onFixedUpdate()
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
    g_unitManager:sv_onInteractableCreated( interactable )
end

function PlaytestWorld.server_onInteractableDestroyed( self, interactable )
    g_unitManager:sv_onInteractableDestroyed( interactable )
end

function PlaytestWorld.server_onMelee( self, hitPos, attacker, target )
    if type( attacker ) == "Player" and type( target ) == "VoxelTerrain" and sm.exists( attacker ) and sm.exists( target ) then
        local params = MiningManager.Sv_GetMeleeParams( self.world, "Player" )
        self.world:voxelDensitySubtraction( hitPos, sm.vec3.zero(), 2, params.maxDensities, params.voxelMaterialMask, false )
    end
end

function PlaytestWorld.server_onExplosion( self, center, destructionLevel, radius )
    local filter = sm.world.voxelFilter
    local mask = bit.bor( filter.material0, filter.material1, filter.material2, filter.material3 )
    self.world:sphereVoxelDensitySubtraction( center, radius, mask, 10.0 )
end

function PlaytestWorld.server_onProjectile( self, hitPos, hitTime, hitVelocity, _, attacker, damage, userData, hitNormal, target, projectileUuid )
    if userData and userData.lootUid and lootShapes[tostring( userData.lootUid )] then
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
