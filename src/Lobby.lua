local request=PopupPriority["__Civ5ModLoader_12b7b28e_4384_4337_bdca_855387c8b75e_attach"]
if not request or request.kind~="Lobby" then return end
local function initialize()
    -- @include Strings.lua
    -- @include Interface.lua
    request.stage="controls"
    Controls.HGShade:SetHide(true)
    Controls.HGOverlay:SetHide(true)
local function hgEntry() return request.entry end
local function hgModule()
    local entry=hgEntry()
    local g=entry and entry.state=="ready" and entry.module
    if type(g)=="table" and type(g.HostGuardNetwork)=="function" then
        local valid,state=pcall(g.HostGuardNetwork)
        if valid and state==6 then return g end
    end
end
local function hgCancelPending()
    local g=hgModule()
    if g and g.pending then
        local token=g.pending
        g.pending=nil
        g.HostGuardEnd(token)
    end
end
local function hgLeave()
    hgCancelPending()
    local g=hgModule()
    if g and g.lobby then
        local token=g.lobby
        g.lobby=nil
        g.HostGuardEnd(token)
    end
end
-- Host Guard. The UI stores SteamID64 as text to preserve every digit.
local HG = {}
local rows,action,actions,playerAt={},{},nil,nil
-- IconFrame32CheckOff has a tick in the art itself. The BNW icon
-- frame is a single, empty image. Use a base-game disc without BNW.
local function hasEmptyFrame()
    if not ContentManager or not ContentManager.IsActive or not ContentType then return false end
    local ok,active=pcall(ContentManager.IsActive,"6DA07636-4123-4018-B643-6575B4EC336B",ContentType.GAMEPLAY)
    return ok and active
end
local function attach(stack,slots,resolve)
    if not actions then
        ContextPtr:BuildInstanceForControl("HGActionButton",action,stack)
        assert(action.HGOpen and action.HGTitle,"action button")
        actions=stack
    end
    playerAt=resolve
    if HG.useFrame==nil then HG.useFrame=hasEmptyFrame() end
    for i,slot in ipairs(slots) do
        if slot.Root and not rows[slot.Root] then
            local row={}
            row.index=i
            ContextPtr:BuildInstanceForControl("HGBanButton",row,slot.Root)
            assert(row.HGBan and row.HGBanText,"row button")
            row.HGBan:SetVoid1(i)
            row.HGBan:RegisterCallback(Mouse.eLClick,HG.click)
            row.HGBan:SetToolTipString(uiText.banTip)
            row.HGInfo:SetToolTipString(uiText.infoTip)
            if HG.useFrame then row.HGInfoFrame:SetTexture("IconFrame_32.dds") end
            row.HGInfo:RegisterCallback(Mouse.eMouseEnter,function() row.HGInfoGlow:SetHide(false) end)
            row.HGInfo:RegisterCallback(Mouse.eMouseExit,function() row.HGInfoGlow:SetHide(true) end)
            row.HGInfo:SetVoid1(i)
            row.HGInfo:RegisterCallback(Mouse.eLClick,HG.profile)
            rows[slot.Root]=row
        end
    end
end


do
  -- @include Policy.lua
  local authorError=uiText.authorError
  local db, retry, entries, leavers, page, pending, tab
  local checkDlc,warnLeavers
  local list, visible = {}, {}
  local function hosting()
    return Matchmaking.IsHost() and PreGame.IsInternetGame() and not PreGame.IsHotSeatGame()
      and not PreGame.GameStarted() and not Network.IsDedicatedServer()
  end
  local session,finish,provider
  local function available()
    local g=hgModule()
    return g and type(g.HostGuardSlot)=="function" and type(Steam.GetPlayerSteamID)=="function"
  end
  local function ready()
    return session and provider and provider==hgModule() and provider.lobby==session
      and provider.HostGuardReady(session)==1
  end
  local function enabled()
    return hosting() and available() and ready()
  end
  local function player(pid)
    if not pid or pid<0 or pid==Matchmaking.GetLocalID() or
       not Network.IsPlayerConnected(pid) then return end
    local info=Steam.GetPlayerSteamID(pid)
    if type(info)=="table" and account(info.ID) then
      return {id=info.ID, name=clean(info.PlayerName), rawName=info.PlayerName, pid=pid}
    end
  end
  local function key(i) return "Ban"..i end
  -- Filter slots are stable and can be reused. Only the UI needs insertion order.
  local banOrder
  local function restoreOrder()
    banOrder={}
    local seen={}
    local ok,saved=pcall(db.GetValue,"BanOrder")
    if ok and type(saved)=="string" then
      for token in saved:gmatch("%d+") do
        local i=tonumber(token)
        if entries[i] and not seen[i] then
          table.insert(banOrder,i)
          seen[i]=true
        end
      end
    end
    -- Keep all pre-existing bans visible even with missing or partial metadata.
    for i=1,BAN_CAPACITY do
      if entries[i] and not seen[i] then table.insert(banOrder,i) end
    end
  end
  local function native(i,n)
    return provider.HostGuardSlot(n,i-1,session)==i-1
  end
  local function load()
    if entries then return true end
    if not session then
      provider=hgModule()
      if not provider then return false end
      local token=provider.pending
      provider.pending=nil
      if token and provider.HostGuardReady(token)==1 then
        session=token
      else
        session=provider.HostGuardBegin()
      end
      if type(session)~="number" or session<1 then session=nil;return false end
      finish=provider.HostGuardEnd
      provider.lobby=session
      hgEntry().hgMatch=nil
    end
    db=Modding.OpenUserData("Civ5HostGuard",1)
    if not db then return false end
    checkDlc=readOption(db,"CheckDlc")
    warnLeavers=readOption(db,"WarnLeavers")
    local loaded,marks=pcall(readLeavers,db)
    leavers=loaded and marks or nil
    local fresh={}
    for i=1,BAN_CAPACITY do
      local row=db.GetValue(key(i))
      if row and row~="" and not authorRow(row) then
        local id,name=tostring(row):match("^(%d+) (.*)$")
        if not account(id) then return false end
        fresh[i]={id=id,name=clean(name)}
      end
    end
    for i=1,BAN_CAPACITY do
      if not native(i,fresh[i] and account(fresh[i].id) or 0) then return false end
    end
    if not ready() then return false end
    entries=fresh
    restoreOrder()
    print("HG_AUTO lobby=list-ready")
    return true
  end
  local function lookup(id)
    for i,v in pairs(entries) do if v.id==id then return i end end
  end
  local function safe(f,...)
    if pcall then
      local ok,result=pcall(f,...)
      if not ok then print("HostGuard: "..tostring(result)); return nil end
      return result
    end
    return f(...)
  end
  -- @include Aliases.lua
  -- @include NameHistory.lua
  local closeSearch,searchTick,schedule
  -- Space both kinds of lobby warnings even when a guest triggers both.
  local chatGap=0
  local function chatName(who)
    return clean((who.rawName or ""):gsub("%[COLOR[^%]]*%]",""):gsub("%[ENDCOLOR%]",""))
  end
  local function sendWarning(msg)
    if chatGap>0 or not enabled() or Matchmaking.IsLaunchingGame() then return nil end
    chatGap=1.5
    local ok,result=pcall(Network.SendChat,msg)
    return ok and result~=false
  end
  -- @include Dlc.lua
  -- @include Profile.lua
  local function hide()
    closeSearch()
    closeProfile()
    pending=nil
    Controls.HGShade:SetHide(true)
    Controls.HGOverlay:SetHide(true)
    Controls.HGDialog:SetHide(true)
    Controls.HGPanel:SetHide(true)
    Controls.HGSettings:SetHide(true)
  end
  local function release()
    clearVisits()
    resetNameCache()
    if finish then safe(finish,session) end
    if provider and provider.lobby==session then provider.lobby=nil end
    session=nil
    finish=nil
    provider=nil
  end
  function HG.reset()
    release()
    hide()
    entries=nil
    leavers=nil
    db=nil
    retry=nil
  end
  -- Civ V can reuse this screen. A disabled module receives no subsequent
  -- refresh, so release all of its visible controls while leaving the room.
  function HG.leave()
    HG.reset()
    hgLeave()
    playerAt=nil
    if action.HGOpen then action.HGOpen:SetHide(true) end
    for _,row in pairs(rows) do
      row.HGBan:SetHide(true)
      row.HGInfo:SetHide(true)
      row.HGInfoGlow:SetHide(true)
    end
    if actions then
      actions:CalculateSize()
      actions:ReprocessAnchoring()
    end
  end
  function HG.suspend()
    hide()
    clearLeaverNotices()
    if session and not hosting() then HG.reset() end
  end
  local function backFromSettings()
    if not enabled() then hide(); return end
    Controls.HGSettings:SetHide(true)
    Controls.HGPanel:SetHide(false)
  end
  function HG.escape()
    if Controls.HGOverlay:IsHidden() then return false end
    if not Controls.HGSettings:IsHidden() then backFromSettings(); return true end
    hide()
    return true
  end
  local function listStatus()
    local active=retry and safe(ready)
    action.HGOpen:SetToolTipString(retry and (active and uiText.listRetry or uiText.listError) or uiText.filterReady)
    action.HGTitle:SetText(retry and (active and uiText.listActive or uiText.bansOff) or uiText.banList)
  end
  local function reloadList()
    if session and not safe(ready) then release() end
    if safe(load) then
      retry=nil
    else
      -- A failed read must not release this room's already published filter.
      if not safe(ready) then release() end
      if not retry then print("HG_AUTO lobby=list-retry") end
      retry=2
      schedule()
    end
  end
  function HG.retry(dt)
    if not retry then return false end
    local g=hgModule()
    if not g or g.pending or g.lobby~=session or not hosting() then
      HG.reset()
      return false
    end
    retry=retry-dt
    if retry<=0 then
      reloadList()
      listStatus()
      if entries then
        safe(reconcile)
        for _,row in pairs(rows) do HG.slot(row,safe(playerAt,row.index)) end
      end
    end
    return retry~=nil
  end
  function HG.refresh()
    local entry=hgEntry()
    local on=hosting() and not (entry and entry.state=="off")
    local g=hgModule()
    if g and g.pending and g.pending~=session then HG.reset() end
    action.HGOpen:SetHide(not on)
    if not on then HG.reset(); return end
    action.HGOpen:SetDisabled(not available())
    if not available() then
      HG.reset()
      action.HGTitle:SetText(uiText.bansOff)
      action.HGOpen:SetToolTipString(uiText.filterMissing)
      return
    end
    if entries and not ready() then HG.reset() end
    if not entries and not retry then reloadList() end
    if entries then safe(reconcile) end
    listStatus()
  end
  function HG.slot(slot,pid)
    local who=entries and enabled() and safe(player,pid)
    slot.HGBan:SetHide(not who)
    slot.HGInfo:SetHide(not who)
    if not who then slot.HGInfoGlow:SetHide(true) end
    if not who then return end
    recordGuest(hgEntry(),who.id,who.name)
    remember(who.id,who.rawName)
    slot.HGBanText:SetText(uiText.ban)
  end
  function HG.snapshot() safe(reconcile) end
  local iconsReady=false
  local function panelIcons()
    if iconsReady then return end
    local function draw(icon,fallback,x,y)
      local loaded=setImage(icon,x,y)
      icon:SetHide(not loaded)
      fallback:SetHide(loaded)
    end
    draw(Controls.HGGear,Controls.HGGearFallback,0,34)
    draw(Controls.HGCloseIcon,Controls.HGCloseText,44,38)
    draw(Controls.HGPrevIcon,Controls.HGPrevFallback,28,32)
    draw(Controls.HGNextIcon,Controls.HGNextFallback,28,48)
    Controls.HGSettingsOpen:SetToolTipString(uiText.settings)
    Controls.HGClose:SetToolTipString(uiText.close)
    iconsReady=true
  end
  local updating=false
  local function setOption(control,value)
    updating=true
    control:SetCheck(value)
    updating=false
  end
  local function bindOption(control,key,onSaved)
    control:RegisterCheckHandler(function(value)
      if updating or Controls.HGSettings:IsHidden() or not enabled() then return end
      local before=readOption(db,key)
      local target=value and 1 or 0
      local ok=pcall(function()
        db.SetValue(key,tostring(target))
        assert(tonumber(db.GetValue(key))==target)
      end)
      if not ok then setOption(control,before)
      elseif onSaved then onSaved(target==1) end
      Controls.HGSettingsError:SetText(ok and "" or uiText.settingsError)
    end)
  end
  local function openSettings()
    if not enabled() or Controls.HGPanel:IsHidden() then return end
    Controls.HGSettingsTitle:SetText(uiText.settings)
    Controls.HGSettingsBackText:SetText(uiText.back)
    Controls.HGSettingsError:SetText("")
    Controls.HGAskLeaver:GetTextButton():SetText(uiText.askLeaver)
    Controls.HGShowBans:GetTextButton():SetText(uiText.showBans)
    Controls.HGCheckDlc:GetTextButton():SetText(uiText.checkDlc)
    Controls.HGWarnLeavers:GetTextButton():SetText(uiText.warnLeavers)
    setOption(Controls.HGAskLeaver,readOption(db,"AskLeaver"))
    setOption(Controls.HGShowBans,readOption(db,"ShowGameBans"))
    setOption(Controls.HGCheckDlc,checkDlc)
    setOption(Controls.HGWarnLeavers,warnLeavers)
    Controls.HGPanel:SetHide(true)
    Controls.HGSettings:SetHide(false)
  end
  local tabs={
    bans={id="HGTabBans",title=uiText.banList,empty=uiText.noBans},
    recent={id="HGTabRecent",title=uiText.recent,empty=uiText.noRecent},
    leavers={id="HGTabLeavers",title=uiText.leavers,empty=uiText.noLeavers}
  }
  local panelNote
  local function panel(mode,n,note)
    if not enabled() then hide(); return end
    closeSearch()
    tab=mode
    pending=nil
    panelIcons()
    Controls.HGSettings:SetHide(true)
    Controls.HGDialog:SetHide(true)
    Controls.HGPanel:SetHide(false)
    Controls.HGAdd:SetHide(mode~="bans")
    Controls.HGRecentDivider:SetHide(mode=="bans")
    Controls.HGAddText:SetText(uiText.add)
    for key,item in pairs(tabs) do
      Controls[item.id.."Text"]:SetText(item.title)
      Controls[item.id.."Highlight"]:SetHide(key~=mode)
    end
    list={}
    if entries then
      if mode=="bans" then
        for _,i in ipairs(banOrder) do table.insert(list,entries[i]) end
      elseif mode=="leavers" then
        local recent=hgEntry().hgIndex or {}
        for _,v in ipairs(leavers and leavers.rows or {}) do
          local current=recent[v.id]
          table.insert(list,current and current.name~="" and current or v)
        end
      else
        for _,v in ipairs(hgEntry().hgRecent or {}) do table.insert(list,v) end
      end
    end
    Controls.HGHeading:SetText(tabs[mode].title.." · "..#list)
    local pages=math.max(1,math.ceil(#list/6))
    page=math.max(1,math.min(pages,n or 1))
    Controls.HGPage:SetText(page.." / "..pages)
    Controls.HGPrev:SetDisabled(page==1)
    Controls.HGNext:SetDisabled(page==pages)
    local unavailable=mode=="leavers" and not leavers
    panelNote=note or (not entries and uiText.loadFailed or unavailable and uiText.leaverLoadFailed or "")
    Controls.HGNote:SetText(panelNote)
    Controls.HGEmpty:SetHide(not entries or unavailable or #list>0)
    Controls.HGEmpty:SetText(tabs[mode].empty)
    for i=1,6 do
      local v=list[(page-1)*6+i]
      visible[i]=v
      Controls["HGRow"..i]:SetHide(not v)
      if v then
        Controls["HGName"..i]:SetText(v.name~="" and v.name or uiText.player)
        setSteamLink(Controls["HGID"..i],Controls["HGIDLink"..i],Controls["HGIDLine"..i],v.id)
        Controls["HGLeaver"..i]:SetHide(mode~="recent" or not leavers or not leavers.byId[v.id])
        Controls["HGLeaverText"..i]:SetText(uiText.leaver)
        Controls["HGUnmark"..i]:SetHide(mode~="leavers")
        Controls["HGUnmarkText"..i]:SetText(uiText.unmark)
        Controls["HGActionText"..i]:SetText(lookup(v.id) and uiText.unban or uiText.ban)
      end
    end
    Controls.HGShade:SetHide(false)
    Controls.HGOverlay:SetHide(false)
  end
  local function ask(v,operation,back)
    if not v or not entries or not enabled() then hide(); return end
    local remove,unmark=operation=="unban",operation=="unmark"
    local blocked=not unmark and not remove and v.id==AUTHOR_ID
    pending={id=v.id,name=v.name,remove=remove,back=back,unmark=unmark}
    Controls.HGNoText:SetText(uiText.cancel)
    Controls.HGNo:SetHide(blocked)
    -- The same dialog is reused for subsequent bans and unbans.
    Controls.HGYes:SetOffsetVal(blocked and (Controls.HGDialog:GetSizeX()-Controls.HGYes:GetSizeX())/2 or 280,200)
    Controls.HGPanel:SetHide(true)
    Controls.HGQuestion:SetText(unmark and uiText.confirmUnmark or blocked and uiText.cannotBan or remove and uiText.confirmUnban or uiText.confirmBan)
    Controls.HGWho:SetText(v.name~="" and v.name or uiText.player)
    Controls.HGSteam:SetText("SteamID  "..v.id)
    Controls.HGExplanation:SetText(unmark and uiText.unmarkEffect or blocked and authorError or remove and uiText.unbanEffect or
      uiText.banEffect)
    Controls.HGYesText:SetText(unmark and uiText.unmark or blocked and uiText.close or remove and uiText.unban or uiText.ban)
    Controls.HGDialog:SetHide(false)
    Controls.HGShade:SetHide(false)
    Controls.HGOverlay:SetHide(false)
  end
  function HG.profile(selection)
    if not enabled() or not entries then return end
    local v=safe(player,playerAt(selection))
    hide()
    if not v then return end
    local ok,err=pcall(beginProfile,v)
    if not ok then
      hide()
      print("HG_AUTO profile=unavailable "..tostring(err))
    end
  end
  function HG.click(selection)
    if not enabled() or not entries then return end
    local v=safe(player,playerAt(selection))
    if v then ask(v,"ban",false) else panel("recent",1,uiText.left) end
  end
  local function commit(v)
    if v.id==AUTHOR_ID then return "author" end
    local i=lookup(v.id)
    if v.remove and not i then return false end
    if not i then for k=1,BAN_CAPACITY do if not entries[k] then i=k;break end end end
    if not i then return "full" end
    local nextValue=v.remove and "" or v.id.." "..v.name
    local previous=db.GetValue(key(i)) or ""
    local old=entries[i]
    if old then
      if type(previous)~="string" or previous:match("^(%d+) ")~=old.id then return "uncertain" end
    elseif previous~="" and not authorRow(previous) then return "uncertain" end
    local saved=saveSlot(db,key(i),previous,nextValue,function(row)
      local id=row:match("^(%d+) ")
      return ready() and native(i,not authorRow(row) and account(id) or 0)
    end)
    if saved~=true then return saved end
    for pos,slot in ipairs(banOrder) do
      if slot==i then table.remove(banOrder,pos);break end
    end
    if v.remove then
      entries[i]=nil
    else
      entries[i]={id=v.id,name=v.name}
      table.insert(banOrder,1,i)
    end
    -- A display preference must not undo an already applied network ban.
    safe(db.SetValue,"BanOrder","slots:"..table.concat(banOrder,","))
    return true
  end
  local function confirm()
    local v=pending
    if not v or not enabled() or not entries or Matchmaking.IsLaunchingGame() then hide();return end
    hide()
    if v.unmark then
      local saved=safe(changeLeaver,db,v.id)
      if saved then
        leavers=saved
        leaverVisits[v.id]=nil
      end
      panel("leavers",page,saved and uiText.unmarked or uiText.leaverSaveFailed)
      return
    end
    if v.id==AUTHOR_ID then
      if v.back then panel(tab,page) end
      return
    end
    local result=safe(commit,v)
    if result=="uncertain" then
      entries=nil
      reloadList()
      listStatus()
      if entries then panel("bans",1,uiText.saveUnknown) end
      return
    end
    if result~=true then
      panel("bans",1,result=="full" and (uiText.full..BAN_CAPACITY..".") or uiText.saveFailed)
      return
    end
    -- Resolve the account again after saving. Never kick the current occupant
    -- of a stale row. A player who left needs no kick at all.
    if not v.remove and enabled() then
      local ok,roster=pcall(Matchmaking.GetPlayerList)
      if not ok or not roster then panel("bans",1,uiText.kickFailed);return end
      for _,info in ipairs(roster) do
        local current=safe(player,info.playerID)
        if current and current.id==v.id and enabled() then
          local sent,result=pcall(Matchmaking.KickPlayer,current.pid)
          if not sent or result==false then panel("bans",1,uiText.kickFailed);return end
          break
        end
      end
    end
    if v.manual then
      panel("bans",1,uiText.banned)
    elseif v.back then panel(tab,page,v.remove and uiText.unbanned or uiText.banned) end
  end
  -- @include PlayerSearch.lua
  function HG.bind()
    bindSearch()
    action.HGOpen:RegisterCallback(Mouse.eLClick,function()
      if retry then HG.retry(retry) end
      if not entries then return end
      print("HG_AUTO documents=open")
      panel("bans",1)
    end)
  end
  request.stage="callbacks"
  Controls.HGSettingsOpen:RegisterCallback(Mouse.eLClick,openSettings)
  Controls.HGSettingsBack:RegisterCallback(Mouse.eLClick,backFromSettings)
  bindOption(Controls.HGAskLeaver,"AskLeaver")
  bindOption(Controls.HGShowBans,"ShowGameBans")
  bindOption(Controls.HGCheckDlc,"CheckDlc",function(value)
    checkDlc=value
    if value then safe(reconcile) else clearDlc() end
  end)
  bindOption(Controls.HGWarnLeavers,"WarnLeavers",function(value)
    warnLeavers=value
    if not value then clearLeaverNotices() end
  end)
  for key,item in pairs(tabs) do
    local mode=key
    Controls[item.id]:RegisterCallback(Mouse.eLClick,function()
      if mode~=tab then panel(mode,1) end
    end)
  end
  Controls.HGPrev:RegisterCallback(Mouse.eLClick,function() panel(tab,page-1) end)
  Controls.HGNext:RegisterCallback(Mouse.eLClick,function() panel(tab,page+1) end)
  Controls.HGClose:RegisterCallback(Mouse.eLClick,hide)
  Controls.HGProfileClose:RegisterCallback(Mouse.eLClick,hide)
  Controls.HGProfileLink:RegisterCallback(Mouse.eLClick,openSteam)
  Controls.HGNo:RegisterCallback(Mouse.eLClick,function()
    if pending and pending.back then panel(tab,page) else hide() end
  end)
  Controls.HGYes:RegisterCallback(Mouse.eLClick,confirm)
  for i=1,6 do
    local row=i
    Controls["HGIDLink"..row]:RegisterCallback(Mouse.eLClick,function()
      -- Read the current page, including players who have already left.
      local v=visible[row]
      if not v or Controls.HGPanel:IsHidden() or not enabled() then return end
      Controls.HGNote:SetText(requestOverlay(v.id) or panelNote)
    end)
    Controls["HGUnmark"..row]:RegisterCallback(Mouse.eLClick,function()
      local v=visible[row]
      if tab=="leavers" and v and not Controls.HGPanel:IsHidden() then ask(v,"unmark",true) end
    end)
    Controls["HGAction"..row]:RegisterCallback(Mouse.eLClick,function()
      local v=visible[row]
      if v then ask(v,lookup(v.id) and "unban" or "ban",true) end
    end)
  end
  HG.reset()
end

local bound=false
local function refresh(stack,slots,resolve)
    attach(stack,slots,resolve)
    if not bound then
        HG.bind()
        bound=true
        print("HG_AUTO documents=attached rows="..tostring(#slots))
    end
    HG.refresh()
    actions:CalculateSize()
    actions:ReprocessAnchoring()
end
return {
    refresh=refresh, reset=HG.reset, suspend=HG.suspend,
    beforeLaunch=HG.snapshot,
    leave=HG.leave,
    slot=function(slot,pid)
        local row=rows[slot.Root]
        if row then HG.slot(row,pid) end
    end,
    input=function(msg,key)
        if Controls.HGOverlay:IsHidden() then return false end
        if HG.searchInput(msg,key) then return true end
        if msg==KeyEvents.KeyDown and key==Keys.VK_ESCAPE then HG.escape() end
        return true
    end
}

end
local ok,events=pcall(initialize)
if ok then
    request.events=events
    request.stage="ready"
    print("HG_AUTO lobby=callbacks-ready")
else
    request.problem=tostring(events)
    print("HG_AUTO lobby=init-failed "..tostring(request.stage).." "..request.problem)
    pcall(function() ContextPtr:SetHide(true) end)
end
