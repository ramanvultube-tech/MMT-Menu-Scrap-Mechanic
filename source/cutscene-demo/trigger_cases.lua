local mt={}
local function v(x,y,z) return setmetatable({x=x,y=y or 0,z=z or 0},mt) end
mt.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__index={length2=function(a)return a.x*a.x+a.y*a.y+a.z*a.z end}
local q={inverse=function()return 1 end}
mt.__mul=function(a,b) return b end
local world={id=5}
local c=p.character
c.getWorld=function()return world end
c.worldPosition=v(9)
sm.player={getAllPlayers=function()return {p}end}
sm.log={warning=function(a,b)error(tostring(b))end}
local button={active=false}
local shape={uuid="1e8d93a4-506b-470d-9ada-9c0a321e2db5",worldPosition=v(6),interactable=button}
sm.physics={filter={staticBody=1,dynamicBody=2},getSphereContacts=function()return {bodies={{getShapes=function()return {shape}end}}}end}
local function node(x,a)return {position=v(x),rotation=q,scale=v(2,2,2),params=a} end
local cam=node(12,{startAtNode=true,eventListen="intro",playOnce=true})
local tags={CUTSCENE_KEY={node(9,{startAtNode=true,eventListen="other"}),cam},
 CUTSCENE_EVENT={node(0,{eventName="intro"})},AREATRIGGER={node(2.5,{name="intro"})},
 KINEMATIC_AREA_TRIGGER={node(-4,{kinematicEventTrigger="intro"})},
 CUTSCENE_INPUT={node(6,{eventName="intro"})}}
sm.cell.getNodesByTag=function(i,j,tag) if i==0 and j==0 then return tags[tag] end end
local forwarded=0
g_kinematicManager={sv_activate=function()forwarded=forwarded+1 end}
TileStorageManager={Sv_GetTileStorageKeyFromPosition=function()return "tile" end}
Game:server_onCreate()
local function tick(dt) Game:server_onFixedUpdate(dt or .2) end
local function played()
 assert(Game.shot and Game.shot.keys[2].p.x==12,"wrong camera or missing trigger")
 Game:cl_endShot()
end
tick()
assert(not Game.shot)
c.worldPosition=v(0)
tick();played()
tick();assert(not Game.shot)
c.worldPosition=v(9);tick()
c.worldPosition=v(0);tick();assert(not Game.shot,"playOnce")
c.worldPosition=v(12);Game:cl_runShot();played()
cam.params.playOnce=false
c.worldPosition=v(2.5);tick();played()
c.worldPosition=v(-4);tick();played()
c.worldPosition=v(9);tick()
g_kinematicManager:sv_activate("tile","intro");assert(not Game.shot,"exit")
tags.KINEMATIC_AREA_TRIGGER={}
tick(1.1)
g_kinematicManager:sv_activate("wrong","intro");assert(not Game.shot)
g_kinematicManager:sv_activate("tile","intro");played()
assert(forwarded==3)
tick();button.active=true;tick();played()
tick();assert(not Game.shot)
button.active=false;tick()
shape.uuid="7cf717d7-d167-4f2d-a6e7-6b2c70aa3986"
tick(1.1);button.active=true;tick();played()
tick()
Game:sv_e_cutsceneEvent({player=p,eventName="intro"});played()
cam.params.playOnSpawn=true
p.character=nil;tick();p.character=c;tick()
tick(1);played();tick(2);assert(not Game.shot)
print("PASS named events, entry, playOnce, manual, kinematics, button, switch, spawn")


