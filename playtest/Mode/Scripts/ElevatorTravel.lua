-- Disposable playtests only. Discover authored connection tags, load the chosen
-- destination before transfer, and retain the actual departure area for return.
local AREA = "UNDERGROUND_ELEVATOR_AREA"
local areaTags={[AREA]=true}
local function connections(node)
    local tags = {}
    for _,tag in ipairs(node.tags or {}) do
        if tag ~= AREA and tag:match('^UNDERGROUND_ELEVATOR_') and not tag:match('_AREA$') then tags[tag] = true end
    end
    if not next(tags) then tags.MMT_UNTAGGED=true end
    return tags
end
local function overlap(a,b)
    for tag in pairs(a) do if b[tag] then return true end end
    return false
end
local function same(a,b)
    return a.world == b.world and (a.node.position-b.node.position):length2() < 0.01
end
local function areaKey(area)
    local p=area.node.position
    return tostring(area.world.id)..':'..string.format('%.2f:%.2f:%.2f',p.x,p.y,p.z)
end
local function cellsNear(position)
    local cells={}; local cx,cy=math.floor(position.x/64),math.floor(position.y/64)
    for y=cy-1,cy+1 do for x=cx-1,cx+1 do cells[#cells+1]={x=x,y=y} end end
    return cells
end
local function areasIn(world,cells,tags)
    local found,seen={},{}
    for _,cell in ipairs(cells) do
        if world:isCellLoadedServer(cell.x,cell.y) then
            for tag in pairs(areaTags) do
            for _,node in ipairs(sm.cell.getNodesByTag(cell.x,cell.y,tag,world)) do
                local area={world=world,node=node,cell={x=cell.x,y=cell.y}}
                local key=areaKey(area)
                if not seen[key] and (not tags or overlap(tags,connections(node))) then
                    seen[key]=true; found[#found+1]=area
                end
            end
            end
        end
    end
    return found
end
local function label(area)
    local p=area.node.position
    return string.format('Elevator at %.0f, %.0f, %.0f',p.x,p.y,p.z)
end
local function sourceValid(pending)
    if not sm.exists(pending.player) then return false end
    local character=pending.player.character
    return sm.exists(character) and character:getWorld()==pending.source.world and
        (character.worldPosition-pending.source.node.position):length2() < 80*80
end
local function setDoors(area,open)
    -- Reset to the authored start/end, scoped to this entrance rather than
    -- toggling every door that shares opengate01 in the same multi-cell tile.
    local key=area.cell and TileStorageManager.Sv_GetTileStorageKeyFromCell(area.world,area.cell.x,area.cell.y)
        or TileStorageManager.Sv_GetTileStorageKeyFromPosition(area.world,area.node.position)
    if not key then return end
    local doors=KinematicManager.Sv_GetRegistered(key,'opengate01') or {}
    local nearby=areasIn(area.world,cellsNear(area.node.position))
    nearby[#nearby+1]=area
    for _,door in ipairs(doors) do
        if sm.exists(door) then
            local position=door.initialPosition or door.worldPosition
            local closest,distance
            for _,other in ipairs(nearby) do
                local d=(position-other.node.position):length2()
                if not distance or d<distance then closest,distance=other,d end
            end
            if closest and same(closest,area) then
                sm.event.sendToHarvestable(door,'sv_e_resetTrack',{toBack=open},sm.event.types.validate)
            end
        end
    end
end
function PlaytestGame.sv_initElevatorTravel(self)
    self.elevatorWorlds={main=self.world};self.elevatorRequests={main=self.tile}
    self.elevatorPending={};self.elevatorReturns={};self.elevatorPortals={};self.elevatorLocks={}
    areaTags={[AREA]=true}
    local function collect(hints)
        for _,hint in ipairs(hints or {}) do
            local tag=hint.tag:match('^MMT_AREA_TAG:(.+)$')
            if tag then areaTags[tag]=true end
        end
    end
    collect(self.tile.elevatorHints)
    for _,entry in ipairs(self.tile.elevatorDestinations or {}) do collect(entry.hints) end
end
function PlaytestGame.sv_elevatorMessage(self,player,text)
    if sm.exists(player) then self.network:sendToClient(player,'cl_n_elevatorMessage',text) end
end
function PlaytestGame.sv_finishElevator(self,pending,message)
    self.elevatorPending[pending.player.id]=nil
    if sm.exists(pending.player) then self.network:sendToClient(pending.player,'cl_n_elevatorChoices',nil) end
    if pending.lock then self.elevatorLocks[pending.lock]=nil end
    if pending.targetLock then self.elevatorLocks[pending.targetLock]=nil end
    if message then self:sv_elevatorMessage(pending.player,message) end
end
function PlaytestGame.sv_loadElevatorCells(self,pending,world,cells,phase)
    local unique,seen={},{}
    for _,cell in ipairs(cells) do
        local key=cell.x..':'..cell.y
        if not seen[key] then seen[key]=true;unique[#unique+1]=cell end
    end
    cells=unique
    pending.world,pending.phase,pending.cells=world,phase,cells
    pending.waiting={};pending.deadline=sm.game.getCurrentTick()+1200
    -- Register all callbacks first: already-loaded cells may complete immediately.
    for _,c in ipairs(cells) do pending.waiting[c.x..':'..c.y]=true end
    for _,c in ipairs(cells) do world:loadCell(c.x,c.y,pending.player,'sv_elevatorCellLoaded') end
    if not next(pending.waiting) then self:sv_elevatorCellsReady(pending) end
end
function PlaytestGame.sv_elevatorCellLoaded(self,world,x,y,player)
    local pending=self.elevatorPending[player.id]
    if not pending or pending.world~=world or not pending.waiting[x..':'..y] then return end
    pending.waiting[x..':'..y]=nil
    if not next(pending.waiting) then self:sv_elevatorCellsReady(pending) end
end
function PlaytestGame.sv_offerElevators(self,pending,choices)
    if #choices==0 then self:sv_finishElevator(pending,'No matching elevator destination was found in the available tiles.');return end
    pending.choices=choices;pending.phase='choose';pending.deadline=sm.game.getCurrentTick()+2400
    if #choices==1 then self:sv_chooseElevator(pending,choices[1]);return end
    local names={};for _,choice in ipairs(choices) do names[#names+1]=choice.label end
    self.network:sendToClient(pending.player,'cl_n_elevatorChoices',names)
end
function PlaytestGame.sv_e_playtestElevator(self,args)
    local player,source=args.player,args.source
    if not sm.exists(player) or not sm.exists(player.character) or not sm.exists(source) then return end
    if self.elevatorPending[player.id] then self:sv_elevatorMessage(player,'An elevator request is already in progress.');return end
    local world=source:getWorld()
    if player.character:getWorld()~=world or (player.character.worldPosition-source.worldPosition):length2()>80*80 then return end
    local key
    for k,w in pairs(self.elevatorWorlds) do if w==world then key=k;break end end
    if not key then return end
    local search=cellsNear(source.worldPosition)
    for _,hint in ipairs(self.elevatorRequests[key].elevatorHints or {}) do search[#search+1]={x=hint.x,y=hint.y} end
    local nearest,distance
    for _,area in ipairs(areasIn(world,search)) do
        local d=(area.node.position-source.worldPosition):length2()
        if not distance or d<distance then nearest,distance=area,d end
    end
    if not nearest or distance>80*80 then self:sv_elevatorMessage(player,'No authored elevator area is loaded nearby.');return end
    local tags=connections(nearest.node)
    if not next(tags) then self:sv_elevatorMessage(player,'This elevator area has no connection tag.');return end
    local pending={player=player,source=nearest,tags=tags,sourceKey=key}
    self.elevatorPending[player.id]=pending
    local cells=cellsNear(nearest.node.position)
    for _,hint in ipairs(self.elevatorRequests[key].elevatorHints or {}) do
        if tags[hint.tag] then cells[#cells+1]={x=hint.x,y=hint.y} end
    end
    -- Deduplicate intersecting prefab hints before asking the streaming system.
    local unique,seen={},{}
    local data=self.elevatorRequests[key];local border=data.borderCells or 1
    for _,c in ipairs(cells) do
        local id=c.x..':'..c.y
        if not seen[id] and c.x>=(data.minX or 0)-border and c.y>=(data.minY or 0)-border and
            c.x<=(data.maxX or data.width-1)+border and c.y<=(data.maxY or data.height-1)+border then
            seen[id]=true;unique[#unique+1]=c
        end
    end
    self:sv_loadElevatorCells(pending,world,unique,'discover')
end
function PlaytestGame.sv_elevatorCellsReady(self,pending)
    if not sourceValid(pending) then self:sv_finishElevator(pending,'Stay inside the departure elevator.');return end
    if pending.phase=='returnReady' then self:sv_chooseElevator(pending,pending.selected);return end
    if pending.phase=='discover' then
        local choices,seen={},{}
        local back=self.elevatorReturns[pending.player.id]
        if back and same(back.arrival,pending.source) and sm.exists(back.departure.world) then
            choices[#choices+1]={area=back.departure,key=back.key,label='Return to departure'}
            seen[areaKey(back.departure)]=true
        end
        for _,area in ipairs(areasIn(pending.world,pending.cells,pending.tags)) do
            if not same(area,pending.source) and not seen[areaKey(area)] then
                choices[#choices+1]={area=area,key=pending.sourceKey,label=label(area)};seen[areaKey(area)]=true
            end
        end
        for _,entry in ipairs(self.tile.elevatorDestinations or {}) do
            if entry.key~=pending.sourceKey and not (back and same(back.arrival,pending.source) and entry.key==back.key) then
                local matches=false
                for _,hint in ipairs(entry.hints or {}) do if pending.tags[hint.tag] then matches=true end end
                if matches then choices[#choices+1]={entry=entry,key=entry.key,label=entry.label} end
            end
        end
        self:sv_offerElevators(pending,choices)
    else
        local choices={}
        for _,area in ipairs(areasIn(pending.world,pending.cells,pending.tags)) do
            if not same(area,pending.source) then choices[#choices+1]={area=area,key=pending.targetKey,label=label(area)} end
        end
        self:sv_offerElevators(pending,choices)
    end
end
function PlaytestGame.sv_chooseElevator(self,pending,choice)
    if not sourceValid(pending) then self:sv_finishElevator(pending,'Stay inside the departure elevator.');return end
    self.network:sendToClient(pending.player,'cl_n_elevatorChoices',nil)
    if choice.entry then
        local key=choice.key
        if not self.elevatorWorlds[key] then
            local data=sm.json.open(choice.entry.request)
            self.elevatorRequests[key]=data
            self.elevatorWorlds[key]=sm.world.createWorld(choice.entry.worldScript,'PlaytestWorld',data)
        end
        pending.targetKey=key
        local cells={};local seen={}
        local data=self.elevatorRequests[key]
        for _,hint in ipairs(choice.entry.hints) do
            if pending.tags[hint.tag] then
                for y=math.max(0,hint.y-1),math.min(data.height-1,hint.y+1) do
                    for x=math.max(0,hint.x-1),math.min(data.width-1,hint.x+1) do
                        local id=x..':'..y;if not seen[id] then seen[id]=true;cells[#cells+1]={x=x,y=y} end
                    end
                end
            end
        end
        self:sv_loadElevatorCells(pending,self.elevatorWorlds[key],cells,'destination')
        return
    end
    local data=self.elevatorRequests[choice.key]
    local cells={};local ready=true;local border=data.borderCells or 1
    local search=cellsNear(choice.area.node.position)
    if choice.area.cell then search[#search+1]=choice.area.cell end
    for _,cell in ipairs(search) do
        if cell.x>=(data.minX or 0)-border and cell.y>=(data.minY or 0)-border and
            cell.x<=(data.maxX or data.width-1)+border and cell.y<=(data.maxY or data.height-1)+border then
            cells[#cells+1]=cell
            if not choice.area.world:isCellLoadedServer(cell.x,cell.y) then ready=false end
        end
    end
    if not ready then
        pending.selected=choice
        self:sv_loadElevatorCells(pending,choice.area.world,cells,'returnReady');return
    end
    pending.target,pending.targetKey=choice.area,choice.key
    local lock=areaKey(pending.source)
    if self.elevatorLocks[lock] or self.elevatorLocks[areaKey(choice.area)] then self:sv_finishElevator(pending,'This elevator is busy.');return end
    self.elevatorLocks[lock]=true;pending.lock=lock
    pending.targetLock=areaKey(choice.area);self.elevatorLocks[pending.targetLock]=true
    -- Keep portal objects for reuse, bounded by the authored routes used in this test.
    local route=lock..'>'..areaKey(choice.area)
    local portal=self.elevatorPortals[route]
    if not portal then portal=sm.portal.createPortal(pending.source.node.scale*0.5);self.elevatorPortals[route]=portal end
    portal:setOpeningA(pending.source.node.position,pending.source.node.rotation,pending.source.world)
    portal:setOpeningB(choice.area.node.position,choice.area.node.rotation,choice.area.world)
    pending.portal=portal;pending.phase='transfer';pending.deadline=sm.game.getCurrentTick()+120
end
function PlaytestGame.sv_n_chooseElevator(self,index,player)
    local pending=self.elevatorPending[player.id]
    if not pending or pending.phase~='choose' then return end
    if index==0 then self:sv_finishElevator(pending);return end
    if type(index)~='number' or index~=math.floor(index) or not pending.choices[index] then return end
    self:sv_chooseElevator(pending,pending.choices[index])
end
function PlaytestGame.server_onFixedUpdate(self)
    for _,pending in pairs(self.elevatorPending) do
        if sm.game.getCurrentTick()>pending.deadline then
            self:sv_finishElevator(pending,'The elevator destination did not become ready. No transfer was made.')
        elseif pending.phase=='transfer' then
            local inside=false
            local passengers={pending.player}
            for _,content in ipairs(pending.portal:getContentsA() or {}) do
                if content==pending.player.character then inside=true
                elseif type(content)=='Character' and content:isPlayer() then passengers[#passengers+1]=content:getPlayer() end
            end
            if inside then
                setDoors(pending.source,false)
                pending.portal:transferAToB()
                setDoors(pending.target,true)
                for _,player in ipairs(passengers) do
                    self.elevatorReturns[player.id]={arrival=pending.target,departure=pending.source,key=pending.sourceKey}
                end
                self:sv_finishElevator(pending)
            end
        end
    end
end
function PlaytestGame.cl_n_elevatorMessage(self,text) sm.gui.displayAlertText(text) end
function PlaytestGame.cl_n_elevatorChoices(self,names)
    self.elevatorClosing=true
    if self.elevatorGui then self.elevatorGui:close();self.elevatorGui:destroy();self.elevatorGui=nil end
    self.elevatorClosing=false
    if not names then return end
    self.elevatorNames=names;self.elevatorPage=0
    self.elevatorGui=sm.gui.createGuiFromLayout('$CONTENT_DATA/Gui/ElevatorDestinations.layout',false,{isHud=false,isInteractive=true,needsCursor=true})
    for i=1,8 do self.elevatorGui:setButtonCallback('Choice'..i,'cl_e_elevatorChoice') end
    for _,name in ipairs({'Previous','Next','Cancel'}) do self.elevatorGui:setButtonCallback(name,'cl_e_elevatorChoice') end
    self.elevatorGui:setOnCloseCallback('cl_e_elevatorClosed')
    self:cl_updateElevatorPage();self.elevatorGui:open()
end
function PlaytestGame.cl_updateElevatorPage(self)
    local gui=self.elevatorGui
    for i=1,8 do
        local text=self.elevatorNames[self.elevatorPage*8+i]
        gui:setVisible('Choice'..i,text~=nil);if text then gui:setText('Choice'..i,text) end
    end
    gui:setVisible('Previous',self.elevatorPage>0)
    gui:setVisible('Next',(self.elevatorPage+1)*8<#self.elevatorNames)
end
function PlaytestGame.cl_e_elevatorChoice(self,name)
    if name=='Previous' then self.elevatorPage=math.max(0,self.elevatorPage-1);self:cl_updateElevatorPage()
    elseif name=='Next' then self.elevatorPage=math.min(math.floor((#self.elevatorNames-1)/8),self.elevatorPage+1);self:cl_updateElevatorPage()
    else
        local index=name:match('^Choice(%d+)$')
        self.network:sendToServer('sv_n_chooseElevator',index and (self.elevatorPage*8+tonumber(index)) or 0)
    end
end
function PlaytestGame.cl_e_elevatorClosed(self)
    if not self.elevatorClosing and (not self.elevatorGui or not self.elevatorGui:isActive()) then
        self.network:sendToServer('sv_n_chooseElevator',0)
    end
end
