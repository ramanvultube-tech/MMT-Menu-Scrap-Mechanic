dofile( "$GAME_DATA/Scripts/game/managers/KinematicManager.lua" )
dofile( "$GAME_DATA/Scripts/game/managers/TileStorageManager.lua" )

PlaytestGame = class()
PlaytestGame.enableLimitedInventory = false
PlaytestGame.enableAmmoConsumption = false
PlaytestGame.enableFuelConsumption = false
PlaytestGame.enableRecipes = false
PlaytestGame.enableAggro = true

function PlaytestGame.server_onCreate( self )
    self.tile = sm.json.open( "$CONTENT_DATA/Request.json" )
    g_kinematicManager = KinematicManager()
    g_kinematicManager:sv_onCreate()
    self.tileStorage = sm.scriptableObject.createScriptableObject(
        sm.uuid.new( "fdf98b3f-6c3d-4ad6-bf11-03498fa41ed4" ) )
    self.nodeScriptables = sm.scriptableObject.createScriptableObject(
        sm.uuid.new( "0c397c2c-21ec-4dba-bc68-fb49b12019eb" ) )
    self.world = self.storage:load()
    if self.world then
        sm.world.loadWorld( self.world )
    else
        self.world = sm.world.createWorld( self.tile.worldScript or "$CONTENT_DATA/Scripts/World.lua", "PlaytestWorld", self.tile )
        self.storage:save( self.world )
    end
    sm.log.info( "TILE MAKER TEST STARTED", self.tile.name, self.tile.width, self.tile.height )
    sm.log.info( "TILE MAKER TEST CREATIVE", not sm.game.getLimitedInventory(), self.tile.inventoryCount, self.tile.iconCount )
    sm.log.info( "TILE MAKER TEST MATERIALS", self.tile.groundMaterial, self.tile.voxelMaterial, self.tile.miningProfile )
    self:sv_initElevatorTravel()
end

function PlaytestGame.server_onPlayerJoined( self, player )
    if not sm.exists( player.character ) then
        local ownerX = math.max(self.tile.minX or 0, math.min(self.tile.maxX or (self.tile.width - 1), self.tile.spawnCellX))
        local ownerY = math.max(self.tile.minY or 0, math.min(self.tile.maxY or (self.tile.height - 1), self.tile.spawnCellY))
        if ownerX ~= self.tile.spawnCellX or ownerY ~= self.tile.spawnCellY then
            -- Load the source tile's owner before the empty border cell, so
            -- outside prefab floors/collisions exist before creating the player.
            self.world:loadCell(ownerX, ownerY, player, "sv_loadSpawnBorder")
        else
            self.world:loadCell(self.tile.spawnCellX, self.tile.spawnCellY, player, "sv_spawnPlaytester")
        end
    end
end

function PlaytestGame.sv_spawnPlaytester( self, world, x, y, player )
    sm.event.sendToWorld( world, "sv_spawnPlaytester", { player = player } )
end

function PlaytestGame.sv_loadSpawnBorder(self, world, x, y, player)
    world:loadCell(self.tile.spawnCellX, self.tile.spawnCellY, player, "sv_spawnPlaytester")
end

dofile( "$CONTENT_DATA/Scripts/ElevatorTravel.lua" )
