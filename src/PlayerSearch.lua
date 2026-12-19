  -- Included in Lobby.lua. Only a successful search for the current text can be confirmed.
  local search
  local function invalidateSearch()
    if not search then return end
    search.wait,search.result=nil,nil
    Controls.HGResult:SetHide(true)
    Controls.HGSearchBan:SetHide(true)
    Controls.HGSearchCancel:SetOffsetVal(225,264)
    Controls.HGFind:SetDisabled(false)
    Controls.HGSearchStatus:SetText("")
  end
  local function inputChanged()
    if search and search.input~=Controls.HGSearchEdit:GetText() then
      invalidateSearch()
      search.input=Controls.HGSearchEdit:GetText()
    end
  end
  local function status(text,color)
    Controls.HGSearchStatus:SetColorByName(color or "Red_Black")
    Controls.HGSearchStatus:SetText(text)
  end
  local function blocked(id)
    if lookup(id) then return uiText.duplicateBan end
    local me=safe(Steam.GetPlayerSteamID,Matchmaking.GetLocalID())
    -- The local slot can return a number instead of a remote player's record.
    if type(me)=="table" then me=me.ID end
    local mine=me==id
    if type(me)=="number" and me>0 and me<=4294967295 then
      local n=account(id)
      mine=me==n or me-4294967296==n
    end
    if mine and id~=AUTHOR_ID then return uiText.selfBan end
    for i=1,BAN_CAPACITY do if not entries[i] then return end end
    return uiText.full..BAN_CAPACITY.."."
  end
  -- Parse only the two leading fields of a Steam profile. Never look for IDs
  -- in user-controlled profile text or accept a different numeric account.
  local function readProfile(body,requested)
    if type(body)~="string" or #body>131072 then return end
    body=body:gsub("^%s*<%?xml[^>]*%?>%s*","")
    if body:match("^%s*<response>%s*<error><!%[CDATA%[The specified profile could not be found%.%]%]></error>%s*</response>%s*$") then
      return nil,uiText.notFound
    end
    local id,pos=body:match("^%s*<profile>%s*<steamID64>(%d+)</steamID64>%s*<steamID>()")
    if not account(id) or (requested and requested~=id) or not body:find("</profile>%s*$") then return end
    local raw=body:sub(pos):match("^<!%[CDATA%[(.-)%]%]></steamID>")
    if not raw or #raw>512 then return end
    local name=clean(raw)
    if name=="" then return end
    return {id=id,name=name}
  end
  local function showResult(v)
    search.result=v
    Controls.HGSearchBan:SetHide(true)
    Controls.HGResult:SetHide(false)
    Controls.HGResultName:SetText(v.name)
    setSteamLink(Controls.HGResultID,Controls.HGResultLink,Controls.HGResultLine,v.id)
    local reason=blocked(v.id)
    if reason then status(reason);return end
    status(uiText.found,"Green_Chat")
    Controls.HGSearchCancel:SetOffsetVal(112,264)
    Controls.HGSearchBan:SetHide(false)
  end
  searchTick=function(dt)
    inputChanged()
    if not search then return false end
    if not enabled() or Matchmaking.IsLaunchingGame() then hide();return false end
    if not search.wait then return false end
    search.wait=search.wait+dt
    local ok,code,body,requested
    if search.wait<16 then ok,code,body,requested=pcall(provider.HostGuardFindProfile,search.input) end
    if ok and code==0 then return true end
    search.wait=nil
    Controls.HGFind:SetDisabled(false)
    if ok and code==1 then
      local v,why=readProfile(body,requested)
      if v then showResult(v) else status(why or uiText.searchError) end
    else
      status(code==-3 and uiText.invalidID or code==-2 and uiText.rateLimit or uiText.searchError)
    end
    return false
  end
  local function find()
    if not search then return end
    inputChanged()
    if search.wait then return end
    invalidateSearch()
    if not search.input:find("%S") then status(uiText.invalidID);return end
    search.wait=0
    Controls.HGFind:SetDisabled(true)
    status(uiText.searching,"Gold_Medal")
    if searchTick(0) then schedule() end
  end
  local function paste()
    if not search or not enabled() then return end
    local ok,code,value=pcall(provider.HostGuardPasteProfile)
    invalidateSearch()
    if not ok or code~=1 then status(code==-3 and uiText.invalidID or uiText.pasteError);return end
    Controls.HGSearchEdit:SetText(value)
    inputChanged()
    Controls.HGSearchEdit:TakeFocus()
  end
  local function shortcut(down)
    if down and not search.pasteDown then paste() end
    search.pasteDown=down
  end
  function HG.pollPaste()
    if not search then return false end
    shortcut(provider.HostGuardPasteDown()==1)
    return true
  end
  local function cancelSearch()
    if search then panel("bans",page) end
  end
  local function openSearch()
    if not enabled() or tab~="bans" or Controls.HGPanel:IsHidden() then return end
    Controls.HGPanel:SetHide(true)
    Controls.HGSearchTitle:SetText(uiText.addTitle)
    Controls.HGSearchHint:SetText(uiText.searchHint)
    Controls.HGPasteText:SetText(uiText.paste)
    Controls.HGFindText:SetText(uiText.find)
    Controls.HGSearchCancelText:SetText(uiText.cancel)
    Controls.HGSearchBanText:SetText(uiText.ban)
    Controls.HGSearch:SetHide(false)
    search={input="",pasteDown=provider.HostGuardPasteDown()==1}
    schedule()
    invalidateSearch()
    Controls.HGSearchEdit:SetText("")
    Controls.HGSearchEdit:TakeFocus()
  end
  local function confirmSearch()
    inputChanged()
    local v=search and search.result
    if not v then return end
    if not enabled() or Matchmaking.IsLaunchingGame() then hide();return end
    local reason=blocked(v.id)
    if reason then invalidateSearch();status(reason);return end
    closeSearch()
    if v.id==AUTHOR_ID then ask(v,false,true);return end
    pending={id=v.id,name=v.name,back=true,manual=true}
    confirm()
  end
  closeSearch=function()
    search=nil
    Controls.HGSearch:SetHide(true)
  end
  function HG.searchInput(msg,key)
    if not search then return false end
    -- Virtual V or the Cyrillic М/м character on a Russian keyboard.
    local v=key==86 or key==1052 or key==1084
    if msg==KeyEvents.KeyDown then
      if key==Keys.VK_ESCAPE then cancelSearch()
      elseif key==Keys.VK_RETURN or key==13 then find()
      elseif v and UIManager:GetControl() then
        shortcut(true)
      end
    elseif msg==KeyEvents.KeyUp and v then
      shortcut(false)
    end
    return true
  end
  local function bindSearch()
    Controls.HGAdd:RegisterCallback(Mouse.eLClick,openSearch)
    Controls.HGSearchEdit:RegisterCallback(inputChanged)
    Controls.HGPaste:RegisterCallback(Mouse.eLClick,paste)
    Controls.HGFind:RegisterCallback(Mouse.eLClick,find)
    Controls.HGSearchCancel:RegisterCallback(Mouse.eLClick,cancelSearch)
    Controls.HGResultLink:RegisterCallback(Mouse.eLClick,function()
      inputChanged()
      local v=search and search.result
      if v then
        local err=requestOverlay(v.id)
        if err then status(err) else showResult(v) end
      end
    end)
    Controls.HGSearchBan:RegisterCallback(Mouse.eLClick,confirmSearch)
  end
