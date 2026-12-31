-- Loaded in a separate world context from the signed Session pair.
-- @include Strings.lua
-- @include Interface.lua
local entry=request.entry
local api=entry.module
local screen,buttons,subscriptions={},{},{}
local match,pending
local askLeaver,showBans
local function active()
    return entry.hgWorld==screen and entry.enabled and entry.state=="ready" and entry.module==api
        and Game.IsNetworkMultiPlayer() and Matchmaking.IsHost() and PreGame.IsInternetGame()
        and not Network.IsDedicatedServer()
end
local function notify(text)
    Events.GameplayAlertMessage("Host Guard  ·  "..text)
end
local function getGuest(pid)
    if pid==Game.GetActivePlayer() or pid==Matchmaking.GetHostID() or not Network.IsPlayerConnected(pid) then return end
    local p=Players[pid]
    if not p or not p:IsHuman() or p:IsObserver() then return end
    local nick=clean(p:GetNickName())
    local ok,info=pcall(function() return Steam.GetPlayerSteamID(pid) end)
    local id=ok and type(info)=="table" and info.ID
    if not account(id) then
        -- Only accept the launch snapshot while the original guest is present.
        id=match.roster[pid]
        local guest=id and entry.hgIndex and entry.hgIndex[id]
        if not guest or nick=="" or nick~=guest.name then return end
    elseif nick=="" then nick=clean(info.PlayerName) end
    local civ=GameInfo.Civilizations[p:GetCivilizationType()]
    local nation=civ and Locale.ConvertTextKey(civ.ShortDescription) or p:GetCivilizationShortDescription()
    match.roster[pid]=id
    local guest=recordGuest(entry,id,nick)
    return {pid=pid,id=id,name=guest.name,nation=nation}
end

-- The lobby releases its token on the way into the world. Own a separate
-- publication here, including when both optional UI features are disabled.
local token
local function ready()
    return token and api.HostGuardReady(token)==1 and api.HostGuardNetwork()==6
end
local function release()
    local old=token
    token=nil
    if old then pcall(api.HostGuardEnd,old) end
end
local function publish()
    if ready() then return true end
    release()
    token=hgPrepare(api,Modding)
    return token~=nil
end
local function applyBan(id,slot)
    if ready() and api.HostGuardSlot(account(id),slot-1,token)==slot-1 and ready() then return true end
    release()
    return publish()
end
local function applySavedBan(id,slot,message)
    -- Never undo a verified ban because a temporary filter update failed.
    local ok,applied=pcall(applyBan,id,slot)
    if ok and applied then return message end
    release()
    return uiText.filterPending
end
local function banSlot(db,id)
    local free
    for i=1,BAN_CAPACITY do
        local row=db.GetValue("Ban"..i)
        if not row or row=="" then free=free or i
        elseif type(row)~="string" then return nil,nil,true
        elseif row:match("^(%d+) ")==id then return i end
    end
    return nil,free
end
local function saveBan(v)
    if v.id==AUTHOR_ID then return uiText.authorError end
    local db=Modding.OpenUserData("Civ5HostGuard",1)
    local existing,free,invalid=banSlot(db,v.id)
    if invalid then return uiText.saveFailed end
    if existing then return applySavedBan(v.id,existing,uiText.duplicateBan) end
    if not free then return uiText.full..BAN_CAPACITY.."." end
    local key,value="Ban"..free,v.id.." "..v.name
    local ordered,order=pcall(db.GetValue,"BanOrder")
    local previous=db.GetValue(key) or ""
    if previous~="" then return uiText.saveFailed end
    local saved=saveSlot(db,key,previous,value)
    if saved=="uncertain" then return uiText.saveUnknown end
    if not saved then return uiText.saveFailed end
    if ordered then pcall(db.SetValue,"BanOrder","slots:"..free..","..tostring(order or ""):gsub("^slots:","")) end
    return applySavedBan(v.id,free,uiText.futureSaved)
end
local function show(v,leave)
    if pending or not active() then return end
    pending={guest=v,leave=leave}
    Controls.HGPromptTitle:SetText(leave and uiText.markLeaver or uiText.confirmBan)
    Controls.HGPromptPlayer:SetText((v.name~="" and v.name or uiText.player).."  ·  "..v.nation)
    Controls.HGPromptNote:SetText(leave and uiText.markNote or uiText.futureEffect)
    Controls.HGLeftText:SetText(leave and uiText.yes or uiText.cancel)
    Controls.HGRightText:SetText(leave and uiText.no or uiText.ban)
    Controls.HGPrompt:SetHide(false)
end
local function answer(left)
    local action=pending
    pending=nil
    Controls.HGPrompt:SetHide(true)
    if not action or not active() or match~=entry.hgMatch then return end
    local v=action.guest
    if action.leave then
        match.question=nil
        if left then
            local ok,saved=pcall(function()
                return changeLeaver(Modding.OpenUserData("Civ5HostGuard",1),v.id,v.name or "")
            end)
            if not ok or not saved then notify(uiText.leaverSaveFailed) end
        end
    elseif not left then
        local current=getGuest(v.pid)
        if current and current.id==v.id then
            local ok,message=pcall(saveBan,current)
            notify(ok and message or uiText.saveFailed)
        else notify(uiText.changedPlayer) end
    end
    if askLeaver and match.question then show(match.question,true) end
end
Controls.HGLeft:RegisterCallback(Mouse.eLClick,function() answer(true) end)
Controls.HGRight:RegisterCallback(Mouse.eLClick,function() answer(false) end)
local function highlight(b,hot)
    if b.custom then
        b.HGScoreIcon:SetTextureOffsetVal(hot and 32 or 0,0)
    else
        b.HGScoreGlow:SetHide(not hot)
    end
end
local function hideButton(b)
    b.id=nil
    highlight(b,false)
    b.HGScoreBan:SetHide(true)
end
local function scoreBan(pid,parent)
    local b={}
    ContextPtr:BuildInstanceForControl("HGScoreButton",b,parent)
    b.custom=setImage(b.HGScoreIcon,0,0)
    b.HGScoreFallback:SetHide(b.custom)
    b.HGScoreIcon:SetHide(not b.custom)
    b.HGScoreBan:SetToolTipString(uiText.futureBan)
    b.HGScoreBan:RegisterCallback(Mouse.eMouseEnter,function()
        if buttons[pid]==b and b.id then highlight(b,true) end
    end)
    b.HGScoreBan:RegisterCallback(Mouse.eMouseExit,function() highlight(b,false) end)
    b.HGScoreBan:RegisterCallback(Mouse.eLClick,function()
        if not showBans or not active() or pending or buttons[pid]~=b then return end
        local v=getGuest(pid)
        if not v or v.id~=b.id then notify(uiText.changedPlayer);return end
        if v.id==AUTHOR_ID then notify(uiText.authorError);return end
        show(v,false)
    end)
    b.parent=parent
    buttons[pid]=b
    return b
end
-- Some connections can already be past admission. Only a fresh Steam ID
-- during the game's actual hot join may trigger a kick. Never use hgMatch,
-- a cached name or the previous owner of a slot as proof of identity.
local checked={}
local function joiningID(pid)
    if pid==Game.GetActivePlayer() or pid==Matchmaking.GetHostID()
        or not Network.IsPlayerHotJoining(pid) then return end
    local info=Steam.GetPlayerSteamID(pid)
    local id=type(info)=="table" and info.ID
    if id~=AUTHOR_ID and account(id) then return id end
end
local function checkJoin(pid)
    local id=joiningID(pid)
    if not id then checked[pid]=nil;return end
    if checked[pid]==id then return end
    local banned,_,invalid=banSlot(Modding.OpenUserData("Civ5HostGuard",1),id)
    if invalid or not active() or joiningID(pid)~=id then return end
    checked[pid]=id
    if banned then
        local ok,result=pcall(Matchmaking.KickPlayer,pid)
        if not ok or result==false then notify(uiText.joinKickFailed) end
    end
end
local function refresh()
    if not active() or not match then return end
    if Network.IsPlayerHotJoining then
        for pid=0,GameDefines.MAX_MAJOR_CIVS-1 do pcall(checkJoin,pid) end
    end
    if not (askLeaver or showBans) then return end
    local rows=showBans and request.playerRows and request.playerRows() or {}
    for pid=0,GameDefines.MAX_MAJOR_CIVS-1 do
        local v=getGuest(pid)
        local b=buttons[pid]
        local parent=rows[pid] and rows[pid].HostBox
        if b and b.parent~=parent then
            buttons[pid]=nil
            pcall(hideButton,b)
            b=nil
        end
        if v then
            match.guests[pid]=v
            if parent and not b then b=scoreBan(pid,parent) end
        end
        if b and b.id~=(v and v.id) then
            highlight(b,false)
            b.id=v and v.id
            b.HGScoreBan:SetHide(not v)
        end
    end
    if askLeaver and match.question then show(match.question,true) end
end
local function disconnected(pid)
    if not active() or not pid then return end
    checked[pid]=nil
    local v=match.guests[pid]
    match.guests[pid],match.roster[pid]=nil,nil
    if buttons[pid] then hideButton(buttons[pid]) end
    if not askLeaver or not v or match.asked or (Network.IsPlayerKicked and Network.IsPlayerKicked(pid)) then return end
    match.asked=true
    match.question=v
    show(v,true)
end
local function stop(reloading)
    -- A resync destroys the view while the host still accepts requests.
    -- Only the native module can tie the published list to the live room.
    if reloading and token and entry.hgWorld==screen and type(api.HostGuardDetach)=="function" then
        local ok,kept=pcall(api.HostGuardDetach,token)
        if ok and kept==1 then token=nil end
    end
    release()
    checked={}
    for _,pair in ipairs(subscriptions) do pcall(pair[1].Remove,pair[2]) end
    subscriptions={}
    for _,b in pairs(buttons) do pcall(hideButton,b) end
    pending=nil
    Controls.HGPrompt:SetHide(true)
    if entry.hgWorld==screen then
        entry.hgWorld=nil
        -- No disconnects are observed while this screen is detached. A
        -- pending question belongs to an account, but seats can be reused.
        if match then match.roster,match.guests={},{} end
    end
    match=nil
end
local function start()
    entry.hgWorld=screen
    if not active() then
        -- A guest enters without a Host Guard lobby context. Never adopt
        -- the previous host's snapshot or question on a later migration.
        entry.hgMatch=nil
        return
    end
    local ok,db=pcall(Modding.OpenUserData,"Civ5HostGuard",1)
    askLeaver=readOption(ok and db,"AskLeaver")
    showBans=readOption(ok and db,"ShowGameBans")
    local loaded,enabled=pcall(publish)
    if not loaded or not enabled then print("HG_AUTO in-game=list-unavailable") end
    match=entry.hgMatch or {roster={}}
    entry.hgMatch=match
    match.guests=match.guests or {}
    local function listen(signal,callback)
        if not signal then return end
        signal.Add(callback)
        subscriptions[#subscriptions+1]={signal,callback}
    end
    listen(Events.MultiplayerGamePlayerDisconnected,disconnected)
    listen(Events.MultiplayerGamePlayerUpdated,refresh)
    listen(Events.MultiplayerHotJoinStarted,refresh)
    listen(Events.MultiplayerHotJoinCompleted,refresh)
    refresh()
end
local function hostChanged()
    stop()
    entry.hgMatch=nil
    start()
end
local function turn()
    if active() and match then pcall(publish) end
    refresh()
end
request.events={loaded=start,turn=turn,hostChanged=hostChanged,unload=function()stop(true)end}
