-- Cutscene tech demo. No external files or MMT calls.
local function installShots(G, direct)
    local create, update, destroy = G.client_onCreate, G.client_onUpdate, G.client_onDestroy
    local function stop(self)
        self.shotRequest = (self.shotRequest or 0)+1
        if self.shot and direct then
            sm.camera.setCameraState(sm.camera.state.default)
            sm.camera.setFov(self.shot.originalFov)
        end
        self.shot = nil
    end
    function G.client_onCreate(self,...)
        if create then create(self,...) end
        sm.game.bindChatCommand("/shot", {}, "cl_runShot", "Play nearby Cutscene Keys")
        sm.game.bindChatCommand("/shotdemo", {}, "cl_demoShot", "Preview a six-second camera move")
        sm.game.bindChatCommand("/shotstop", {}, "cl_endShot", "Release the camera")
    end
    function G.cl_endShot(self) stop(self) end
    function G.cl_demoShot(self)
        stop(self)
        local pos, rot = sm.camera.getPosition(), sm.camera.getRotation()
        local right = sm.camera.getRight()
        self.shot = { i=1, t=0, originalFov=sm.camera.getFov(), keys={
            {p=pos,r=rot,time=3,fov=sm.camera.getFov()},
            {p=pos+right*3+sm.vec3.new(0,0,2),r=rot,time=3,fov=45},
            {p=pos,r=rot,fov=sm.camera.getFov()}
        }}
    end
    function G.cl_runShot(self)
        stop(self)
        self.network:sendToServer("sv_readShot", self.shotRequest)
    end
    -- Server-side routing is local to this Custom Game. Never edit stock managers.
    local fixed,created=G.server_onFixedUpdate,G.server_onCreate
    local function on(v) return v==true or v==1 end
    local function named(v) return type(v)=="string" and v:find("%S")~=nil end
    local function identity(world,n)
        local p=n.position
        return tostring(world.id)..":"..string.format("%.3f/%.3f/%.3f",p.x,p.y,p.z)..":"..tostring((n.params or {}).eventListen or "")
    end
    local function sendCamera(self,id,player,nearest,world)
        local keys={}
        local function vector(v)
            if type(v)=="table" then return sm.vec3.new(v[1] or v.x or 0,v[2] or v.y or 0,v[3] or v.z or 0) end
            return v or sm.vec3.new(0,0,0)
        end
        local tooMany=false
        local n=nearest
        if n then
            local a=n.params or {}
            local k={p=n.position,r=n.rotation,
                fov=math.max(10,math.min(170,tonumber(a.fov) or 60)),
                time=math.max(0.1,math.min(60,tonumber(a.seconds) or 3))}
            local track=a.track and a.track.track
            local rows=track and (track.track or track)
            local mode=a.nodeEasing
            if type(mode)~="string" or mode=="" then mode="easeInOutSine" end
            local first=a.startAtNode==true or a.startAtNode==1
            if k.p and k.r and rows and #rows>0 then
                if first then
                    keys[#keys+1]={p=k.p,r=k.r,fov=k.fov,
                        time=k.time,easing=mode,entry=mode}
                end
                for index,row in ipairs(rows) do
                    if index>64 then tooMany=true break end
                    local delta=vector(row.position)
                    if n.scale then delta=delta*n.scale end
                    local f={easing=row.easing or "linear",
                        p=k.p+k.r*delta,r=k.r*sm.quat.fromEuler(vector(row.rotation)),
                        time=math.max(0.1,math.min(60,tonumber(row.duration) or k.time)),
                        fov=math.max(10,math.min(170,row.overrideFOV and tonumber(row.FOV) or k.fov))}
                    local r=vector(row.rotation)
                    if first and index==1 and delta:length2()<1e-8 and r:length2()<1e-8 and math.abs(f.fov-k.fov)<.001 then
                        f.entry=mode
                        f.entryTime=k.time
                        keys[1]=f
                    else
                        keys[#keys+1]=f
                    end
                end
            elseif k.p and k.r then

                if first then k.entry=mode end
                keys[#keys+1]=k
            end
            -- Preserve the serialized checkbox name for existing tiles.
            if (a.endAtNode==true or a.endAtNode==1) and #keys>0 then
                local last=keys[#keys]
                last.entryTime=last.entryTime or last.time
                last.time=k.time
                last.easing=mode
                keys[#keys+1]={returnToPlayer=true}
            end
        end
        local msg
        if not nearest then msg="No Cutscene Key nearby."
        elseif #keys<2 and not (keys[1] and keys[1].entry) then msg="Add keys to this camera track or enable startAtNode."
        elseif tooMany then msg="Demo supports up to 64 track keys." end
        local once
        if id==nil and nearest and on((nearest.params or {}).playOnce) then once=identity(world,nearest) end
        self.network:sendToClient(player,"cl_beginShot",{id=id,automatic=id==nil,once=once,keys=not msg and keys or {},message=msg})
    end
    function G.sv_readShot(self, id, player)
        local c=player.character
        if not c or not sm.exists(c) or type(id)~="number" then return end
        local pos,world=c.worldPosition,c:getWorld()
        local x,y=math.floor(pos.x/64),math.floor(pos.y/64)
        local nearest,best=nil,math.huge
        for i=x-1,x+1 do
            for j=y-1,y+1 do
                for _,node in ipairs(sm.cell.getNodesByTag(i,j,"CUTSCENE_KEY",world) or {}) do
                    if node.position and node.rotation then
                        local d=(node.position-pos):length2()
                        if d<best then best=d nearest=node end
                    end
                end
            end
        end
        sendCamera(self,id,player,nearest,world)
    end
    local function inside(n,pos)
        if not n.rotation or not n.scale then return false end
        local v=n.rotation:inverse()*(pos-n.position)
        local s=n.scale
        return math.abs(v.x)<=s.x*.5 and math.abs(v.y)<=s.y*.5 and math.abs(v.z)<=s.z*.5
    end
    local function nearestCamera(list,pos,event,spawn,storage)
        local best,dist=nil,math.huge
        for _,n in ipairs(list) do
            local a=n.params or {}
            if (not event or a.eventListen==event) and (not spawn or on(a.playOnSpawn))
                and (not storage or n.shotStorage==storage) then
                local d=(n.position-pos):length2()
                if d<dist then best=n dist=d end
            end
        end
        return best
    end
    local function findInput(n,world)
        local radius=math.min(4,math.max(.15,tonumber(n.params.radius) or .6))
        local contacts=sm.physics.getSphereContacts(n.position,radius,world,sm.physics.filter.staticBody+sm.physics.filter.dynamicBody)
        local best,dist=nil,radius*radius
        for _,body in ipairs(contacts and contacts.bodies or {}) do
            if sm.exists(body) then
                for _,shape in ipairs(body:getShapes()) do
                    local uuid=tostring(shape.uuid)
                    if uuid=="7cf717d7-d167-4f2d-a6e7-6b2c70aa3986" or uuid=="1e8d93a4-506b-470d-9ada-9c0a321e2db5" then
                        local d=(shape.worldPosition-n.position):length2()
                        if d<=dist and shape.interactable then best=shape.interactable dist=d end
                    end
                end
            end
        end
        return best
    end
    local function refresh(st,x,y,world)
        local cameras,signals,names={},{},{}
        local function scan(tag,fn)
            for i=x-1,x+1 do for j=y-1,y+1 do
                for _,n in ipairs(sm.cell.getNodesByTag(i,j,tag,world) or {}) do
                    if n.position and n.params then fn(n) end
                end
            end end
        end
        scan("CUTSCENE_KEY",function(n)
            if not n.rotation then return end
            cameras[#cameras+1]=n
            if named(n.params.eventListen) then
                names[n.params.eventListen]=true
                if TileStorageManager and TileStorageManager.Sv_GetTileStorageKeyFromPosition then
                    n.shotStorage=TileStorageManager.Sv_GetTileStorageKeyFromPosition(world,n.position)
                end
            end
        end)
        if next(names) then
            local function collect(tag,field)
                scan(tag,function(n)
                    local name=n.params[field]
                    if not names[name] then return end
                    local item={name=name,node=n,tag=tag,id=tag..identity(world,n)..name}
                    if tag=="CUTSCENE_INPUT" then
                        local ok,input=pcall(findInput,n,world)
                        if ok then item.input=input
                        elseif not st.warnedInput then
                            st.warnedInput=true
                            sm.log.warning("Camera input",tostring(input))
                        end
                    end
                    signals[#signals+1]=item
                end)
            end
            collect("AREATRIGGER","name")
            collect("CUTSCENE_EVENT","eventName")
            collect("KINEMATIC_AREA_TRIGGER","kinematicEventTrigger")
            collect("CUTSCENE_INPUT","eventName")
        end
        st.x,st.y,st.cameras,st.signals=x,y,cameras,signals
    end
    local function emit(self,player,st,n)
        if not n then return end
        local key=identity(st.world,n)
        if st.sent[key] and self.shotClock-st.sent[key]<.15 then return end
        st.sent[key]=self.shotClock
        sendCamera(self,nil,player,n,st.world)
    end
    local function signal(self,name,storage,world,recipient)
        if not named(name) then return end
        for player,st in pairs(self.shotPlayers or {}) do
            if (not recipient or player==recipient) and (not world or st.world==world)
                and sm.exists(player) and sm.exists(st.character) and st.cameras then
                local pos=st.character.worldPosition
                local area=false
                if storage then
                    -- Stock kinematic areas activate on exit too. Use the entry detector below.
                    for _,s in ipairs(st.signals) do
                        if s.tag=="KINEMATIC_AREA_TRIGGER" and s.name==name
                            and TileStorageManager.Sv_GetTileStorageKeyFromPosition(st.world,s.node.position)==storage then
                            area=true break
                        end
                    end
                end
                if not area then emit(self,player,st,nearestCamera(st.cameras,pos,name,false,storage)) end
            end
        end
    end
    function G.sv_e_cutsceneEvent(self,data)
        if type(data)=="table" and (data.world or data.player) then
            signal(self,data.eventName,nil,data.world,data.player)
        end
    end
    function G.server_onCreate(self,...)
        self.shotClock=0
        self.shotPlayers={}
        if created then created(self,...) end
        local mgr=g_kinematicManager
        if mgr and mgr.sv_activate then
            local original=mgr.sv_activate
            mgr.sv_activate=function(manager,key,event,...)
                local result=original(manager,key,event,...)
                if key then
                    local ok,err=pcall(signal,self,event,key)
                    if not ok then sm.log.warning("Camera event",tostring(err)) end
                end
                return result
            end
        end
    end
    local function tickPlayer(self,player)
        local c=player.character
        if not c or not sm.exists(c) then self.shotPlayers[player]=nil return end
        local world,pos=c:getWorld(),c.worldPosition
        if not world then return end
        local now=self.shotClock
        local st=self.shotPlayers[player]
        if not st or st.character~=c or st.world~=world then
            st={character=c,world=world,edges={},used={},sent={},spawn=now+.75,refresh=now}
            self.shotPlayers[player]=st
        end
        local x,y=math.floor(pos.x/64),math.floor(pos.y/64)
        if now>=st.refresh or x~=st.x or y~=st.y then
            st.refresh=now+1
            refresh(st,x,y,world)
        end
        if st.spawn and now>=st.spawn then
            local node=nearestCamera(st.cameras,pos,nil,true)
            if node or now>st.spawn+5 then st.spawn=nil end
            emit(self,player,st,node)
        end
        for _,s in ipairs(st.signals) do
            local active
            if s.tag=="CUTSCENE_INPUT" then
                active=s.input and sm.exists(s.input) and s.input.active or false
            else
                active=inside(s.node,pos)
            end
            local previous=st.edges[s.id]
            local single=on(s.node.params.singleTrigger)
            if active and not previous and (previous~=nil or s.tag~="CUTSCENE_INPUT")
                and not (single and st.used[s.id]) then
                if single then st.used[s.id]=true end
                emit(self,player,st,nearestCamera(st.cameras,pos,s.name))
            end
            st.edges[s.id]=active
        end
    end
    function G.server_onFixedUpdate(self,dt)
        if fixed then fixed(self,dt) end
        self.shotClock=self.shotClock+(dt or .025)
        for player in pairs(self.shotPlayers) do
            if not sm.exists(player) then self.shotPlayers[player]=nil end
        end
        for _,player in ipairs(sm.player.getAllPlayers()) do
            local ok,err=pcall(tickPlayer,self,player)
            if not ok and not self.shotWarned then
                self.shotWarned=true
                sm.log.warning("Camera trigger",tostring(err))
            end
        end
    end
    function G.cl_beginShot(self, data)
        if data.automatic then
            self.shotPlayed=self.shotPlayed or {}
            if self.shot or (data.once and self.shotPlayed[data.once]) then return end
        elseif data.id~=self.shotRequest then return end
        if data.message then sm.gui.chatMessage(data.message) return end
        local first=data.keys[1]
        local originalFov=sm.camera.getFov()
        local last=data.keys[#data.keys]
        if last.returnToPlayer then
            local player=sm.localPlayer.getPlayer()
            if not player or not player.character then return end
            last.p=sm.camera.getPosition()
            last.r=sm.camera.getRotation()
            last.fov=originalFov
            last.offset=last.p-player.character.worldPosition
        end
        if first and first.entry then
            table.insert(data.keys,1,{p=sm.camera.getPosition(),r=sm.camera.getRotation(),
                fov=originalFov,time=first.entryTime or first.time,easing=first.entry})
        end
        if data.once then self.shotPlayed[data.once]=true end
        self.shot={i=1,t=0,originalFov=originalFov,keys=data.keys}
    end
    -- Same easing functions as the editor preview. A legacy standalone
    -- camera node without a track still uses the original smoothstep.
    local function easeIn(f,t)
        if t<=0 or t>=1 then return t end
        if f=="Quad" then return t*t end
        if f=="Cubic" then return t^3 end
        if f=="Quart" then return t^4 end
        if f=="Quint" then return t^5 end
        if f=="Sine" then return 1-math.cos(t*math.pi/2) end
        if f=="Expo" then return 2^(10*t-10) end
        if f=="Circ" then return 1-math.sqrt(1-t*t) end
        if f=="Back" then return 2.70158*t^3-1.70158*t^2 end
        if f=="Elastic" then return -(2^(10*t-10))*math.sin((10*t-10.75)*2*math.pi/3) end
        if f=="Bounce" then
            local x=1-t
            if x<1/2.75 then return 1-7.5625*x*x end
            if x<2/2.75 then return .25-7.5625*(x-1.5/2.75)^2 end
            if x<2.5/2.75 then return .0625-7.5625*(x-2.25/2.75)^2 end
            return .015625-7.5625*(x-2.625/2.75)^2
        end
        return t
    end
    local function progress(name,t)
        if not name then return t*t*(3-2*t) end
        if name:sub(1,9)=="easeInOut" then
            local family=name:sub(10)
            if t<.5 then return .5*easeIn(family,2*t) end
            return 1-.5*easeIn(family,2-2*t)
        end
        if name:sub(1,7)=="easeOut" then return 1-easeIn(name:sub(8),1-t) end
        if name:sub(1,6)=="easeIn" then return easeIn(name:sub(7),t) end
        return t
    end
    local function frame(self,dt)
        local s=self.shot
        local player=sm.localPlayer.getPlayer()
        if not player or not player.character or s.finished then stop(self) return end
        s.t=s.t+dt
        local a,b=s.keys[s.i],s.keys[s.i+1]
        while s.t>=a.time and s.i+1<#s.keys do
            s.t=s.t-a.time
            s.i=s.i+1
            a,b=b,s.keys[s.i+1]
        end
        local u=math.min(1,s.t/a.time)
        s.finished=u==1
        u=progress(a.easing,u)
        -- Follow the character during the return even if they walked during playback.
        local target=b.returnToPlayer and (player.character.worldPosition+b.offset) or b.p
        local pos=a.p+(target-a.p)*u
        local fov=math.max(10,math.min(170,a.fov+(b.fov-a.fov)*u))
        local rot=sm.quat.slerp(a.r,b.r,u)
        if direct then
            sm.camera.setCameraState(sm.camera.state.cutsceneTP)
            sm.camera.setPosition(pos)
            sm.camera.setRotation(rot)
            sm.camera.setFov(fov)
        else
            local d=player.clientPublicData
            if d then
                d.customCameraData={cameraPosition=pos,cameraFov=fov,cameraRotation=rot,
                    cameraState=sm.camera.state.cutsceneTP,lockedControls=false,hideGui=false}
            end
        end
    end
    function G.client_onUpdate(self,dt)
        if update then update(self,dt) end
        if self.shot then
            local ok,err=pcall(frame,self,dt)
            if not ok then stop(self) sm.gui.chatMessage(tostring(err)) end
        end
    end
    function G.client_onDestroy(self,...)
        stop(self)
        if destroy then destroy(self,...) end
    end
end
