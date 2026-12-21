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
post=b"Game:client_onCreate()\n"+pathlib.Path(__file__).with_name("trigger_cases.lua").read_bytes()
for file in sys.argv[2:]:
 v=lua.luaL_newstate();lua.luaL_openlibs(v)
 code=pre+pathlib.Path(file).read_bytes()+(b'\ninstallShots(Game,true)' if file.startswith('playtest') else b'')+post
 if lua.luaL_loadbuffer(v,code,len(code),b'demo') or lua.lua_pcall(v,0,0,0):raise Exception(lua.lua_tolstring(v,-1,None))
 print('PASS',file)
