from pathlib import Path
import ctypes as C
import sys
game=Path(sys.argv[1])
lua=C.CDLL(str(game/'Release/lua51.dll'))
P=C.c_void_p
lua.luaL_newstate.restype=P
lua.luaL_openlibs.argtypes=[P]
lua.luaL_loadbuffer.argtypes=[P,C.c_char_p,C.c_size_t,C.c_char_p]
lua.lua_pcall.argtypes=[P,C.c_int,C.c_int,C.c_int]
lua.lua_tolstring.argtypes=[P,C.c_int,P];lua.lua_tolstring.restype=C.c_char_p
v=lua.luaL_newstate()
lua.luaL_openlibs(v)
def run(code,label):
 if lua.luaL_loadbuffer(v,code,len(code),label.encode()) or lua.lua_pcall(v,0,0,0):
  raise RuntimeError(lua.lua_tolstring(v,-1,None))
run(b"""
function dofile() end
function class() return {} end
function noop() end
function CellKey(x,y) return x..','..y end
function isAnyOf(v,list) for _,n in ipairs(list) do if v==n then return true end end return false end
ProgressionManager={}
KinematicManager={Sv_OnCellCreated=noop}
TileStorageManager={Sv_GetTileStorageKeyFromPosition=function()return 'tile' end}
function AmbienceManager()return {} end
function UnitManager()return {sv_onCreate=noop,sv_onFixedUpdate=noop,sv_onInteractableCreated=noop} end
calls={}
function bump(k) calls[k]=(calls[k] or 0)+1 end
function CreateUnit(tag) bump(tag) end
function mockLocal()
 return setmetatable({},{__index=function(_,k)return function() bump(k) end end})
end
WaterManager=mockLocal
FireManager=mockLocal
local node={tags={'SPAWNABLE_UNIT','HAYBOT'},params={eventName='ambush',name='bot1'}}
QuestEntityManager={Sv_OnWorldCellLoaded=function()bump('entity')end,Sv_OnWorldCellUnloaded=function()bump('exit')end}
tags={[6]={AREA_REACTION_TRIGGER={{}},SPAWN_ENEMY_VOLUME_TRIGGER={{}}},[5]={WAYPOINT={{}}},[1]={SPAWNABLE_UNIT={node},HAYBOT={node}},[2]={WATER={{}},FIRE={{}}},
 [3]={EFFECT={{}},SCRIPTABLE_NODE={{}}},[4]={TOTEBOT_GREEN={{tags={'TOTEBOT_GREEN'}}}}}
sm={storage={load=noop,save=function(key,data)if key=='tileData1' then assert(data.tile.size==5);bump('size')end end,loadTerrainData=function()return {uid={[0]={[6]='tile'}}}end},exists=function(x)return x~=nil end,
 json={open=function()return {width=5,height=1} end},uuid={new=function(v)return v end},
 cell={getNodesByTag=function(x,y,t)return (tags[x] or {})[t] or {} end,getNodesByTags=function()return {}end},
 log={info=noop,warning=function(...)error(table.concat({...},' '))end},event={types={instant=1},sendToWorld=function(w,f,p)playerWorld[f](playerWorld,p)end},
 scriptableObject={createScriptableObject=function(id)
   bump(id)
   if id=='d0c17905-d393-4ced-beea-4aada49368fa' then
      local manager=setmetatable({},{__index=NodeSpawnManager})
      manager:server_onCreate()
   end
   return {}
 end}}
NodeScriptableManager={Sv_OnCellCreated=function()bump('script')end}
EffectManager={Sv_OnCellLoaded=noop,Cl_AlertOnWorldLoadCell=function()bump('effect')end,
 Cl_AlertOnWorldUnloadCell=function()bump('unload')end}
""","harness")
run((game/'Survival/Scripts/game/managers/NodeSpawnManager.lua').read_bytes(),'stock spawn')
run((game/'Survival/Scripts/game/managers/AreaReactionManager.lua').read_bytes(),'stock area')
root=Path(sys.argv[2]) if len(sys.argv)>2 else Path('playtest')
for name in ['Player','Game']:
 run(b'return function()\n'+(root/'Mode/Scripts'/(name+'.lua')).read_bytes()+b'\nend',name)
run((root/'Mode/Scripts/World.lua').read_bytes(),'world')
run(b"""
function dofile()error('runtime import blocked')end
local w={getWeightedVoxelDensityInWorldPoint=function()return 1 end,id=1,setTerrainScriptData=noop,isCellLoadedServer=function()return true end}
local s=setmetatable({world=w},{__index=PlaytestWorld})
playerWorld=s
s:server_onCreate()
s:client_onCreate()
s:server_onCellCreated(0,0)
assert(not next(s.sv.services) and not s.sv.units and not s.waterManager and not s.fireManager)
s:server_onCellCreated(1,0)
assert(s.sv.services.spawn and s.sv.units and not calls.HAYBOT)
local area=setmetatable({},{__index=AreaReactionManager})
area:sv_handleTriggers({nodeTag='SPAWN_ENEMY_TRIGGER',nodeParams={eventName='ambush',repeatable=true},world=w})
assert(calls.HAYBOT==1)
NodeSpawnManager.Sv_ActivateSpawnTrigger('ambush',w)
s:server_onCellUnloaded(1,0)
s:server_onCellLoaded(1,0)
assert(calls.HAYBOT==1)
s:server_onCellCreated(2,0)
s:client_onCellLoaded(2,0)
assert(calls.sv_onCellLoaded==2 and calls.cl_onCellLoaded==2)
s:server_onCellUnloaded(2,0)
s:client_onCellUnloaded(2,0)
assert(calls.sv_onCellUnloaded==2 and calls.cl_onCellUnloaded==1)
s:server_onCellCreated(3,0)
s:client_onCellLoaded(3,0)
assert(calls.script==1 and not calls.effect)
g_effectManager={}
s:client_onFixedUpdate()
s:client_onFixedUpdate()
s:client_onCellUnloaded(3,0)
assert(calls.effect==1 and calls.unload==1)
s:server_onCellCreated(4,0)
s:server_onCellCreated(4,0)
assert(calls.TOTEBOT_GREEN==1)
assert(not s.sv.services.quest)
s:server_onCellCreated(5,0)
assert(s.sv.services.quest and s.sv.services.entity and not s.sv.services.actor and calls.entity==1)
s:server_onCellUnloaded(5,0)
assert(calls.exit==1)
s:server_onCellCreated(6,0)
assert(calls.size==1 and s.sv.services.area and not s.sv.services.encounter)
kin_drillspawner='b503c372-bc0d-4e11-8b2a-a7dfbbe50183'
local drill={position=15,rotation=1,params={name='shaft',trigger='launch',drillSpawner={spawns={drillDistance=5,units={{uuid='bot',amount=2}}}}}}
sm.vec3={new=function()return 1 end}
sm.cell.getNodesByTags=function(x,y,q)if x==7 and q[1]=='*DRILL_SPAWNER_SPAWN' then return {drill} end return {} end
sm.harvestable={createHarvestable=function(id,pos)
 assert(id==kin_drillspawner and pos==10)
 bump('drill')
 return {setParams=function(_,data)assert(data.destination==15 and #data.units==2)end}
end}
s:server_onCellCreated(7,0)
assert(not calls.drill)
NodeSpawnManager.Sv_ActivateSpawnTrigger('launch',w)
NodeSpawnManager.Sv_ActivateSpawnTrigger('launch',w)
assert(calls.drill==1)
g_spawnerProjectiles={'pod'}
sm.unit={createUnit=function(unit,pos,yaw,params)assert(unit=='bot' and pos==13 and params.aggressive);bump('pod')end}
for _,id in ipairs({'pod','ordinary'}) do
 s:server_onProjectile(10,0,nil,nil,nil,0,{unit='bot'},2,nil,id)
end
assert(calls.pod==1)
assert(not s.sv.services.cable)
local pocket={position=11,rotation=1,scale={x=0.25},params={ambushers=5}}
tags[8]={CABLEBOTPOCKET={pocket}}
s:server_onCellCreated(8,0)
assert(s.sv.services.cable and calls['cd61bf99-2669-4961-8f8c-d09dadb65091']==1)
hvs_cablebot_pocket='pocket'
sm.harvestable.createHarvestable=function(id,pos)
 assert(id=='pocket' and pos==11)
 return {setParams=function(_,data)assert(data.radius==0.25 and data.ambushers==5);bump('pocket')end}
end
function GetTileRanges()return 8,8,0,0 end
function IsPositionInBox(pos)return pos==11 end
assert(not calls.pocket)
NodeSpawnManager.Sv_ActivateManualSpawnsInArea(10,2,w,nil)
assert(calls.pocket==1)
""","tests")
print('PASS empty cell, stock event spawn, reload, liquids, fire, scriptable, deferred effect, normal bot, waypoint, volume metadata, triggered drill, pod impact and cablebot pocket')
