dofile( "$SURVIVAL_DATA/Scripts/game/SurvivalPlayer.lua" )

PlaytestPlayer = class()

function PlaytestPlayer.server_onCreate( self )
    self.player.publicData = { perks = {} }
end

function PlaytestPlayer.client_onCreate( self )
    self.player.clientPublicData = { perks = {} }
end
