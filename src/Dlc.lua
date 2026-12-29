  -- Temporary samples belong to the visit. The last announcement belongs
  -- to the existing recent-player record, scoped by the lobby session.
  local dlcVisits,dlcDelay,dlcGap={},0,0
  local dlcNames={}
  for name in uiText.dlcNames:gmatch("[^|]+") do table.insert(dlcNames,name) end
  local function clearDlc()
    dlcVisits,dlcDelay,dlcGap={},0,0
  end
  local function trackDlc(present,unknown,disconnected)
    if not checkDlc then return end
    if type(provider.HostGuardDlcMask)~="function" or type(Network.SendChat)~="function" then return end
    for id,v in pairs(dlcVisits) do
      if not present[id] and (v.pid==disconnected or not unknown[v.pid]) then dlcVisits[id]=nil end
    end
    for id,pid in pairs(present) do
      local v=dlcVisits[id]
      if pid==disconnected then
        dlcVisits[id]=nil
      elseif not v or not v.done then
        if not v or v.pid~=pid then dlcVisits[id]={pid=pid} end
        schedule()
      else
        v.pid=pid
      end
    end
  end
  local function dlcMessage(nick,host,guest)
    local missing={}
    for i=#dlcNames,1,-1 do
      local flag=2^(i-1)
      if host%(flag*2)>=flag and guest%(flag*2)<flag then
        table.insert(missing,dlcNames[i])
      end
    end
    if #missing==0 then return end
    -- One chat entry, including Civ V colour tags, fits in 255 UTF-8 bytes.
    local start,stop="[COLOR:255:180:65:255]","[ENDCOLOR]"
    local line=start..string.format(uiText.dlcWarning,nick)
    for count=math.min(2,#missing),1,-1 do
      local names=table.concat(missing,", ",1,count)
      if count<#missing then names=names..string.format(uiText.dlcMore,#missing-count) end
      local msg=line..string.format(uiText.dlcMissing,names)..stop
      if #msg<=255 then return msg end
    end
    if #line+#stop<=255 then return line..stop end
    local brief=start..string.format(uiText.dlcBrief,nick)..stop
    if #brief<=255 then return brief end
  end
  local function readDlc(pid)
    local mask=safe(provider.HostGuardDlcMask,pid,session)
    if type(mask)=="number" and mask>0 and mask<2^#dlcNames and mask%1==0 then return mask end
  end
  local function dlcTick(dt)
    if not checkDlc then return false end
    dlcGap=math.max(0,dlcGap-dt)
    if not next(dlcVisits) then return false end
    local waiting=false
    for _,v in pairs(dlcVisits) do if not v.done then waiting=true end end
    if not waiting or not enabled() or Matchmaking.IsLaunchingGame() then return false end
    dlcDelay=dlcDelay+dt
    if dlcDelay<0.5 then return true end
    dlcDelay=0
    local host
    for id,v in pairs(dlcVisits) do
      if not v.done then
        local who=safe(player,v.pid)
        local guest,recent,nick
        if who and who.id==id and who.name~="" and
           not (Network.IsPlayerHotJoining and Network.IsPlayerHotJoining(v.pid)) then
          nick=clean(who.rawName:gsub("%[COLOR[^%]]*%]",""):gsub("%[ENDCOLOR%]",""))
          recent=recordGuest(hgEntry(),id,who.name)
          -- Keep observing the Steam name, without querying DLC on every tick.
          if nick~="" and (recent.dlcSession~=session or recent.dlcNick~=nick) then
            host=host or readDlc(Matchmaking.GetLocalID())
            if host then guest=readDlc(v.pid) end
          end
        end
        -- Recheck the new nickname and both DLC lists before announcing.
        if guest and nick==v.nick and host==v.host and guest==v.guest then
          local msg=dlcMessage(nick,host,guest)
          if not msg then
            v.done=true
          elseif dlcGap==0 and enabled() and not Matchmaking.IsLaunchingGame() then
            dlcGap=1.5
            local ok,result=pcall(Network.SendChat,msg)
            if ok and result~=false then
              recent.dlcSession,recent.dlcNick=session,nick
            else
              v.done=true
              print("HG_AUTO dlc=send-failed")
            end
            return true
          end
        end
        v.host,v.guest,v.nick=host,guest,nick
      end
    end
    return true
  end
