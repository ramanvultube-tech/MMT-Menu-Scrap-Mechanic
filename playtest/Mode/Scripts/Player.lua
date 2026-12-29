dofile( "$SURVIVAL_DATA/Scripts/game/SurvivalPlayer.lua" )

PlaytestPlayer = class()

function PlaytestPlayer.server_onCreate( self )
    self.hazards={}
    self.player.publicData = { perks = {}, hazards=self.hazards }
end

function PlaytestPlayer.client_onCreate( self )
    self.player.clientPublicData = { perks = {} }
end

-- Preserve Creative invulnerability while exposing hazard contact to tile scripts.
local function contact(self,kind,value)
    self.hazards[kind]=value
    local data=self.player.publicData
    data.hazards=self.hazards
    self.player.publicData=data
end
function PlaytestPlayer.sv_e_onEnterChemical(self) contact(self,"chemical",true) end
function PlaytestPlayer.sv_e_onExitChemical(self) contact(self,"chemical",false) end
function PlaytestPlayer.sv_e_onStayChemical(self)
    if not self.hazards.chemical then contact(self,"chemical",true) end
end
function PlaytestPlayer.sv_e_onEnterOil(self) contact(self,"oil",true) end
function PlaytestPlayer.sv_e_onExitOil(self) contact(self,"oil",false) end
function PlaytestPlayer.sv_e_onEnterFire(self) contact(self,"lastFireTick",sm.game.getCurrentTick()) end
PlaytestPlayer.sv_e_onStayFire=PlaytestPlayer.sv_e_onEnterFire
