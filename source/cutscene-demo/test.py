import ctypes as C,sys,pathlib
lua=C.CDLL(sys.argv[1])
P=C.c_void_p
lua.luaL_newstate.restype=P
lua.luaL_openlibs.argtypes=[P]
lua.luaL_loadbuffer.argtypes=[P,C.c_char_p,C.c_size_t,C.c_char_p]
lua.lua_pcall.argtypes=[P,C.c_int,C.c_int,C.c_int]
lua.lua_tolstring.argtypes=[P,C.c_int,P];lua.lua_tolstring.restype=C.c_char_p
pre=b"""
Game={}
local function lerp(a,b,t) return a+(b-a)*t end
debug.setmetatable(0,{__index={length2=function(v)return v*v end}})
local origin=setmetatable({x=1,y=1},{__add=function(a,b)return a.x+b end,__sub=function(a,b)return a-b.x end})
local p={character={worldPosition=origin,getWorld=function()return 1 end},clientPublicData={}}
local pos,state,msg,fov
local nodes={}
sm={localPlayer={getPlayer=function()return p end},exists=function()return true end,game={bindChatCommand=function()end},camera={state={default=1,cutsceneTP=2},setPosition=function(x)pos=x end,setRotation=function()end,setCameraState=function(x)state=x end,setFov=function(x)fov=x end,getFov=function()return 75 end,getRight=function()return 1 end,getPosition=function()return 5 end,getRotation=function()return 1 end},gui={chatMessage=function(m)msg=m end},cell={getNodesByTag=function(x,y)if x==0 and y==0 then return nodes end end},vec3={lerp=lerp,new=function()return 2 end},quat={slerp=lerp}}
Game.network={sendToServer=function(_,f,d)Game[f](Game,d,p)end,sendToClient=function(_,_,f,d)Game[f](Game,d)end}
"""
post=b"""
Game:client_onCreate()
Game:cl_runShot()
assert(msg and not Game.shot)
sm.vec3.new=function(x)return x end
sm.quat.fromEuler=function(x)return 1 end
nodes={{position=10,rotation=1,scale=0.5,params={track={track={track={
{position={4,0,0},duration=4,overrideFOV=true,FOV=80},
{position={12,0,0},overrideFOV=true,FOV=40}
}}}}}}
nodes[2]={position=50,rotation=1,params={startAtNode=true}}
Game:cl_runShot()
Game:client_onUpdate(2)
assert((pos or p.clientPublicData.customCameraData.cameraPosition)==14)
assert((fov or p.clientPublicData.customCameraData.cameraFov)==60)
for name,v in pairs({linear=.25,easeInQuad=.0625,easeOutQuad=.4375,easeInOutCubic=.0625}) do
 nodes[1].params.track.track.track[1].easing=name
 Game:cl_runShot()
 Game:client_onUpdate(1)
 assert((pos or p.clientPublicData.customCameraData.cameraPosition)==12+4*v,name)
 assert((fov or p.clientPublicData.customCameraData.cameraFov)==80-40*v,name)
end
local param=nodes[1].params
param.nodeEasing="easeInQuad"
param.seconds=2
param.fov=30
for _,start in ipairs({false,true}) do
 for _,finish in ipairs({false,true}) do
  param.startAtNode=start
  param.endAtNode=finish
  Game:cl_runShot()
  assert(#Game.shot.keys==2+(start and 2 or 0)+(finish and 1 or 0))
  if start then
   Game:client_onUpdate(1)
   assert((pos or p.clientPublicData.customCameraData.cameraPosition)==6.25)
   assert((fov or p.clientPublicData.customCameraData.cameraFov)==63.75)
   Game:client_onUpdate(2)
   assert((pos or p.clientPublicData.customCameraData.cameraPosition)==10.5)
   Game:client_onUpdate(1)
  end
  Game:client_onUpdate(4)
  assert((pos or p.clientPublicData.customCameraData.cameraPosition)==16)
  if finish then
   origin.x=3
   Game:client_onUpdate(1)
   assert((pos or p.clientPublicData.customCameraData.cameraPosition)==13.75)
   Game:client_onUpdate(1)
   assert((pos or p.clientPublicData.customCameraData.cameraPosition)==7)
   assert((fov or p.clientPublicData.customCameraData.cameraFov)==75)
   origin.x=1
  end
  Game:client_onUpdate(.01)
  assert(not Game.shot)
 end
end
param.track.track.track[1].position={0,0,0}
param.track.track.track[1].FOV=30
param.startAtNode=true
param.endAtNode=false
Game:cl_runShot()
assert(#Game.shot.keys==3 and Game.shot.keys[1].time==2 and Game.shot.keys[2].time==4)
Game:client_onUpdate(2)
assert((pos or p.clientPublicData.customCameraData.cameraPosition)==10)
Game:client_onUpdate(.5)
assert((pos or p.clientPublicData.customCameraData.cameraPosition)>10)
"""
for file in sys.argv[2:]:
 v=lua.luaL_newstate();lua.luaL_openlibs(v)
 code=pre+pathlib.Path(file).read_bytes()+(b'\ninstallShots(Game,true)' if file.startswith('playtest') else b'')+post
 if lua.luaL_loadbuffer(v,code,len(code),b'demo') or lua.lua_pcall(v,0,0,0):raise Exception(lua.lua_tolstring(v,-1,None))
 print('PASS',file)
