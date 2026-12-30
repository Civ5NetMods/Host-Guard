  -- Keep parsed successes (including []) for one continuous lobby visit.
  -- Each entry is keyed by the exact SteamID64, never by a slot or nickname.
  local visits={}
  local profile,updating
  -- Keep membership separate from the profile cache. A visitor can be
  -- recognised without ever opening a Steam profile or checking their DLC.
  local leaverVisits={}
  local function clearLeaverNotices()
    for _,v in pairs(leaverVisits) do v.pending=false end
  end
  local function trackLeaver(guest,pid)
    if not leavers or not leavers.byId[guest.id] then return end
    local visit=leaverVisits[guest.id]
    if visit then visit.pid=pid; return end
    local pending=warnLeavers and type(Network.SendChat)=="function"
    leaverVisits[guest.id]={pid=pid,pending=pending}
    if pending then schedule() end
  end
  local function leaverTick()
    if not warnLeavers or not next(leaverVisits) then return false end
    if not enabled() or Matchmaking.IsLaunchingGame() then
      clearLeaverNotices()
      return false
    end
    local waiting=false
    for id,v in pairs(leaverVisits) do
      if v.pending then
        local who=safe(player,v.pid)
        local nick=who and who.id==id and
          not (Network.IsPlayerHotJoining and Network.IsPlayerHotJoining(v.pid)) and chatName(who)
        -- Require the same account and visible Steam name twice. A slot can
        -- change hands between the two reads, or while a DLC message is sent.
        if nick and nick~="" and nick==v.nick and chatGap==0 then
          local fmt="[COLOR:255:215:100:255]"..uiText.leaverJoined.."[ENDCOLOR]"
          local room=255-#string.format(fmt,"")
          if #nick>room then
            local cut=room-#"…"
            while cut>0 and nick:byte(cut+1)>=128 and nick:byte(cut+1)<192 do cut=cut-1 end
            nick=nick:sub(1,cut).."…"
          end
          -- A failed send must not retry on every refresh.
          v.pending=false
          local sent=sendWarning(string.format(fmt,nick))
          if sent==false then print("HG_AUTO leaver=send-failed") end
        else
          v.nick=nick
          waiting=true
        end
      end
    end
    return waiting
  end
  local function stopProfile()
    if updating then
      updating=nil
      ContextPtr:ClearUpdate()
    end
  end
  local function clearVisits()
    stopProfile()
    clearDlc()
    chatGap=0
    leaverVisits={}
    visits={}
  end
  local function closeProfile()
    profile=nil
    Controls.HGProfile:SetHide(true)
  end
  local function forget(id)
    local v=visits[id]
    -- Let a pending read finish even after the player leaves. The result
    -- goes to storage, never to the next occupant of this slot.
    if v.wait then v.departed=true else visits[id]=nil end
    if profile and profile.visit==v then
      closeProfile()
      Controls.HGOverlay:SetHide(true)
      Controls.HGShade:SetHide(true)
    end
  end
  local function reconcile(disconnected)
    local track=entries and enabled()
    if not track and not next(visits) then return end
    -- Refresh can run before the slot controls are updated. Read the actual
    -- roster to distinguish a seat swap from a player leaving the lobby.
    local roster=Matchmaking.GetPlayerList()
    local present,unknown,ids={},{},{}
    for _,info in ipairs(roster or {}) do
      local pid=info.playerID
      if pid and pid>=0 and pid~=Matchmaking.GetLocalID() and Network.IsPlayerConnected(pid) then
        local who=safe(player,pid)
        if who then
          present[who.id]=pid
          if track and pid~=disconnected then
            local guest=recordGuest(hgEntry(),who.id,who.name)
            trackLeaver(guest,pid)
            ids[pid]=who.id
          end
        else unknown[pid]=true end
      end
    end
    -- Saved games skip beforeLaunch. Keep a plain snapshot without UI handles.
    if track and roster then hgEntry().hgMatch={roster=ids} end
    if track and roster then safe(trackDlc,present,unknown,disconnected) end
    for id,v in pairs(leaverVisits) do
      if v.pid==disconnected or (roster and not present[id] and not unknown[v.pid]) then
        leaverVisits[id]=nil
      end
    end
    for id,v in pairs(visits) do
      local pid=present[id]
      if pid and pid~=disconnected then
        v.pid=pid
      elseif v.pid==disconnected or (roster and not pid and not unknown[v.pid]) then
        forget(id)
      end
    end
  end
  if Events and Events.MultiplayerGamePlayerDisconnected then
    Events.MultiplayerGamePlayerDisconnected.Add(function(pid) safe(reconcile,pid) end)
  end
  local function history(text)
    Controls.HGAliases:SetText(text)
    local sc=Controls.HGAliasScroll
    sc:CalculateInternalSize()
    sc:SetScrollValue(0)
  end
  local function showNames(p,names,notice)
    local text,writable=previousNames(p,names)
    history(text)
    p.notice=notice or (not writable and uiText.memoryOnly or "")
    Controls.HGProfileTip:SetText(p.overlayError or p.notice)
  end
  local function poll(id,v)
    local p=profile
    if p and p.visit~=v then p=nil end
    -- A closed card may collect an already started request, never start one.
    local lookup=p and provider.HostGuardAliases or provider.HostGuardCachedAliases
    local status,body=lookup(id)
    if status==0 then return false end
    if status==1 then
      local parsed,names=pcall(parseAliases,body)
      if parsed and names then
        v.names=names
        if p then showNames(p,names) else remember(id,nil,names) end
        return true
      end
    end
    if p then
      showNames(p,nil,status==-2 and uiText.rateLimit or
        uiText.offline)
    end
    return true
  end
  local function step(id,v)
    local ok,done=pcall(poll,id,v)
    if not ok and profile and profile.visit==v then
      showNames(profile,nil,uiText.offline)
    end
    if not ok or done then v.wait=nil end
  end
  schedule=function()
    if updating then return end
    local elapsed=0
    local function tick(dt)
      if updating~=tick then return end
      local watching=HG.pollPaste()
      elapsed=elapsed+dt
      if elapsed<0.15 then return end
      local pending=HG.retry(elapsed)
      if updating~=tick then return end
      for id,v in pairs(visits) do
        if v.wait then
          v.wait=v.wait+elapsed
          if v.wait>16 then
            v.wait=nil
            if profile and profile.visit==v then showNames(profile,nil,uiText.timeout) end
          else
            step(id,v)
            if v.wait then pending=true end
          end
          if not v.wait and v.departed then visits[id]=nil end
        end
      end
      -- Only one update callback can be installed on this context.
      if searchTick(elapsed) then pending=true end
      chatGap=math.max(0,chatGap-elapsed)
      if safe(leaverTick) then pending=true end
      if safe(dlcTick,elapsed) then pending=true end
      if chatGap>0 then pending=true end
      elapsed=0
      if not pending and not watching then stopProfile() end
    end
    updating=tick
    ContextPtr:SetUpdate(tick)
  end
  local function setSteamLink(label,link,line,id)
    label:SetText(id)
    link:SetToolTipString(uiText.profileTip)
    local width=label:GetSizeX()
    if width and width>0 then
      width=math.min(width,208)
      line:SetSizeX(width)
      link:SetSizeX(width)
    end
  end
  local function beginProfile(p)
    remember(p.id,p.rawName or p.name)
    local v=visits[p.id] or {}
    v.departed=nil
    visits[p.id]=v
    v.pid=p.pid
    p.visit=v
    profile=p
    -- All local controls are populated before any access to WinHTTP.
    Controls.HGProfileName:SetText(p.name~="" and p.name or uiText.player)
    Controls.HGProfileName:SetToolTipString(p.name)
    -- Civ V can leave Cyrillic XML literals blank. Assign all captions in Lua.
    Controls.HGProfileCloseText:SetText(uiText.close)
    Controls.HGProfileOtherText:SetText(uiText.previousNames)
    Controls.HGProfileOtherText:SetHide(false)
    setSteamLink(Controls.HGProfileID,Controls.HGProfileLink,Controls.HGProfileLine,p.id)
    Controls.HGProfileTip:SetText("")
    Controls.HGProfile:SetHide(false)
    Controls.HGProfileHeader:CalculateSize()
    Controls.HGProfileHeader:ReprocessAnchoring()
    Controls.HGShade:SetHide(false)
    Controls.HGOverlay:SetHide(false)
    if v.names then showNames(p,v.names);return end
    history(uiText.loadingNames)
    if v.wait then return end
    v.wait=0
    step(p.id,v)
    if v.wait then schedule() end
  end
  local function requestOverlay(id)
    local ok,result=pcall(provider.HostGuardOpenProfile,id)
    if ok and result==1 then
      print("HG_AUTO profile-overlay requested")
      return nil
    end
    print("HG_AUTO profile-overlay unavailable "..tostring(result))
    return ok and result==-2 and uiText.overlayOff or
      uiText.overlayFailed
  end
  local function openSteam()
    if not profile or not provider then return end
    profile.overlayError=requestOverlay(profile.id)
    Controls.HGProfileTip:SetText(profile.overlayError or profile.notice or "")
  end
