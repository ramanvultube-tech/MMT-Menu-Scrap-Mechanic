dofile( "$SURVIVAL_DATA/Scripts/game/interactables/UndergroundElevatorCallButton.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/interactables/UndergroundSimpleElevator.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/interactables/UndergroundMainElevator.lua" )
dofile( "$SURVIVAL_DATA/Scripts/game/interactables/DepthBot.lua" )
dofile( "$GAME_DATA/Scripts/game/managers/TileStorageManager.lua" )
dofile( "$GAME_DATA/Scripts/game/managers/KinematicManager.lua" )

local DoorEvent = "opengate01"
local SearchDistance = 80

local function findEntrance( position )
    return FindClosestMatchingNode( position, { "UNDERGROUND_ELEVATOR_AREA" }, SearchDistance )
end

local function moveDoors( source, position )
    local tileKey = TileStorageManager.Sv_GetTileStorageKeyFromObject( source )
    local entrance = findEntrance( position )
    if not tileKey or not entrance then return false, "No elevator doors are loaded nearby." end

    local openEvent = KinematicManager.Sv_GetRegistered( tileKey, DoorEvent ) or {}
    local doors = {}
    for _, door in ipairs( openEvent ) do
        if sm.exists( door ) then
            local doorEntrance = findEntrance( door.initialPosition or door.worldPosition )
            if doorEntrance and (doorEntrance.position - entrance.position):length2() < 0.01 then
                if door.publicData and door.publicData.moving then return false, "The elevator doors are moving." end
                doors[#doors + 1] = door
            end
        end
    end

    for _, door in ipairs( doors ) do
        sm.event.sendToHarvestable( door, "sv_e_activate", {}, sm.event.types.validate )
    end
    if #doors > 0 then
        sm.log.info( "TILE MAKER TEST ELEVATOR DOORS", #doors, entrance.position )
        return true
    end
    return false, "No elevator doors are loaded nearby."
end

local function showResult( self, player, message )
    if message and sm.exists( player ) then
        self.network:sendToClient( player, "cl_n_doorMessage", message )
    end
end

local function doorMessage( self, message )
    sm.gui.displayAlertText( message )
end

PlaytestElevatorCallButton = class( UndergroundElevatorCallButton )

function PlaytestElevatorCallButton.server_onCreate( self )
    self.network:setClientData( { unlocked = true } )
end

function PlaytestElevatorCallButton.client_canInteract( self )
    sm.gui.setInteractionText( "", sm.gui.getKeyBinding( "Use", true ), "Call Elevator" )
    return self.cl.unlocked
end

PlaytestElevatorCallButton.cl_n_doorMessage = doorMessage

function PlaytestElevatorCallButton.sv_n_onInteract( self, _, player )
    local _, message = moveDoors( self.interactable, self.shape.worldPosition )
    showResult( self, player, message )
end

PlaytestElevatorPanel = class( UndergroundSimpleElevator )
PlaytestElevatorPanel.poseWeightCount = 2

function PlaytestElevatorPanel.server_onCreate( self )
    self.network:setClientData( { goingUp = false, canGo = true, doorOpen = false } )
end

function PlaytestElevatorPanel.server_onFixedUpdate( self )
end

function PlaytestElevatorPanel.client_canInteract( self )
    sm.gui.setInteractionText( "", sm.gui.getKeyBinding( "Use", true ), "Travel" )
    return true
end

PlaytestElevatorPanel.cl_n_doorMessage = doorMessage

function PlaytestElevatorPanel.sv_n_onInteract( self, _, player )
    sm.event.sendToGame( "sv_e_playtestElevator", { source = self.harvestable, player = player }, sm.event.types.instant )
end

-- Preserve the main panel's native hit areas, button poses and effects. The
-- campaign floor/quest/log managers cannot describe arbitrary authored tiles;
-- use the same discovered destinations as the simple playtest panel instead.
PlaytestMainElevatorPanel = class( UndergroundMainElevator )
PlaytestMainElevatorPanel.poseWeightCount = 3

function PlaytestMainElevatorPanel.server_onCreate( self )
    self.network:setClientData( { locked = false, canGo = true } )
end

function PlaytestMainElevatorPanel.server_onFixedUpdate( self ) end

PlaytestMainElevatorPanel.cl_n_doorMessage = doorMessage

function PlaytestMainElevatorPanel.sv_n_onInteract( self, button, player )
    if button ~= "UP" and button ~= "DOWN" and button ~= "USE" then return end
    self.network:sendToClients( "cl_n_playButtonEffect", button )
    sm.event.sendToGame( "sv_e_playtestElevator", { source = self.harvestable, player = player }, sm.event.types.instant )
end

function PlaytestMainElevatorPanel.sv_e_callButtonPressed( self )
    moveDoors( self.harvestable, self.harvestable.worldPosition )
end

-- The native display still owns its effects, submeshes and animations. Only
-- campaign registration is omitted: isolated tests have no campaign floor map.
PlaytestDepthBot = class( DepthBot )

function PlaytestDepthBot.server_onCreate( self )
    self.network:setClientData( { selectedFloor = 1, numLocked = 0, scrapyardUnlocked = true }, 1 )
end
