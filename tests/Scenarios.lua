local function noop() end
local function control()
    return {SetHide=function(c,v)c.hidden=v end,SetText=function(c,v)c.text=v end,
        SetDisabled=function(c,v)c.disabled=v end,SetOffsetVal=function(c,x,y)c.x=x;c.y=y end,SetOffsetX=function(c,v)c.x=v end,SetToolTipString=function(c,v)c.tip=v end,SetColorByName=function(c,v)c.color=v end,SetTexture=noop,
        SetTextureOffsetVal=noop,GetScrollValue=function()return 0 end,SetScrollValue=noop,
        CalculateInternalSize=noop,CalculateSize=noop,ReprocessAnchoring=noop,
        UnloadTexture=noop,RegisterCallback=function(c,_,f)c.click=f end}
end
local function run(opt)
    opt=opt or {}
    local historyDB=opt.nameDB or {}
    local r={nameWrites=0,orderWrites=0,writes=0,loads=0,activations=0,cleanups=0,discoveries=0,kicks=0,hosts=0,slots={}}
    local active=opt.active or {}
    local priority={MainMenu=0,LegalScreen=1}
    local preferences=opt.prefs or {}
    local bans={Ban1="76561197960265738 Blocked"}
    local ui=setmetatable({},{__index=function(t,id)local c=control();t[id]=c;return c end})
    local function db(t)
        return {GetValue=function(k)
            if t==bans and opt.readFail==k then opt.readFail=nil;error("test read") end
            return t[k]
        end,SetValue=function(k,v)
            if t==historyDB then r.nameWrites=r.nameWrites+1 end
            if t==bans then
                if k=="Leavers" then r.markWrites=(r.markWrites or 0)+1
                elseif k=="BanOrder" then r.orderWrites=r.orderWrites+1
                elseif k=="AskLeaver" or k=="ShowGameBans" or k=="CheckDlc" or k=="WarnLeavers" then r.optionWrites=(r.optionWrites or 0)+1
                else r.writes=r.writes+1 end
            end
            if t==bans and opt.rollbackFail==k then opt.rollbackFail=nil;error("test rollback") end
            if not opt.readonly then t[k]=v end
            if t==bans and opt.afterWrite==k then
                opt.afterWrite=nil;opt.readFail=k
                if opt.refuseRollback then opt.rollbackFail=k end
            end
        end}
    end
    local ready,seq=false,0
    local provider={C5MLFailure=opt.failure,
        HostGuardUIAtlas=function()if not opt.noAtlas then return "host-guard-test.dds" end end,
        HostGuardPasteDown=function()return 0 end,
        HostGuardNetwork=function()return opt.network or 6 end,
        HostGuardBegin=function()seq=seq+1;ready=false;return seq end,
        HostGuardReady=function(t)return ready and t==seq and 1 or 0 end,
        HostGuardSlot=function(a,i,t)assert(t==seq);r.slots[i]=a;ready=true;return i end,
        HostGuardEnd=function(t)assert(t==seq);ready=false end
    }
    local env={
        PopupPriority=priority,Controls=ui,Mouse={eLClick=1,eRClick=2,eMouseEnter=3,eMouseExit=4}, ContentType={GAMEPLAY=1},ContentManager={IsActive=function(id,t)return not opt.noBNW and id=="6DA07636-4123-4018-B643-6575B4EC336B" and t==1 end},
        ContextPtr={BuildInstanceForControl=function(_,name,row,stack)
            assert(name=="C5MLModuleRow" and stack==ui.C5MLList)
            stack.count=(stack.count or 0)+1
            local index=stack.count
            setmetatable(row,{__index=function(_,id)return ui[id..index] end})
        end,SetUpdate=opt.menuTick and function(_,cb)r.menuTick=cb end,IsHotLoad=function()return opt.hot end,SetInputHandler=function(_,cb)r.input=cb end,SetShowHideHandler=noop},
        KeyEvents={KeyDown=1,KeyUp=2},Keys={VK_ESCAPE=27,V=86,VK_RETURN=13},Locale={GetCurrentLanguage=function()return {Type=opt.lang or "ru_RU"}end},
        Network={IsDedicatedServer=function()return opt.server end,IsPlayerConnected=function()return true end,
            IsEveryoneConnected=function()return not opt.connecting end},
        UI={GetVersionInfo=function()return "1.0.3.279 "..mode end,IsTouchScreenEnabled=function()return touch end,CheckForCommandLineInvitation=noop},
        UIManager={SetUICursor=noop,GetControl=function()return opt.ctrl end},Events={MultiplayerGamePlayerDisconnected={Add=function(f)r.disconnected=f end},MultiplayerGameLaunched={Add=noop},SystemUpdateUI={Add=noop}},
        PreGame={IsHotSeatGame=function()return false end,IsInternetGame=function()return true end,GameStarted=function()return false end},
        Matchmaking={IsHost=function()return true end,GetLocalID=function()return 0 end,
            GetPlayerList=function()return opt.roster or {{playerID=1}} end,IsLaunchingGame=function()return false end,
            KickPlayer=function(i)
                assert(i==1);r.kicks=r.kicks+1
                if opt.kickError then error("test kick") end
                if opt.kickRejected then return false end
            end,
            HostInternetGame=function() r.published=r.slots[0]==10 and r.slots[255]==0; r.hosts=r.hosts+1;return not opt.failHost,2 end},
        GetPlayerIDBySelectionIndex=function(i)return i end,
        Steam={SetOverlayNotificationPosition=noop,GetPlayerSteamID=function(pid)
            if pid==0 and opt.localSteamResult~=nil then return opt.localSteamResult end
            return {ID=(opt.players and opt.players[pid]) or opt.player or "76561197960265739",PlayerName=opt.playerName or "Guest"}end},
        include=noop,print=noop,os=os
    }
    for _,k in ipairs({"ipairs","pairs","tostring","tonumber","pcall","error","type","string","table","math","next"}) do env[k]=_G[k] end
    local function context() return setmetatable({},{__index=env}) end
    local function load(code,e) return setfenv(assert(loadstring(code,"TestContext")),e or context())() end
env.assert=assert
    r.children=0
    r.created=0
    r.priority=priority
    if opt.liveList then
        local real=assert(package.loadlib(dll,"BaseGuardTable"))()
        provider.HostGuardBegin=real.HostGuardBegin
        provider.HostGuardReady=real.HostGuardReady
        provider.HostGuardEnd=real.HostGuardEnd
        provider.HostGuardSlot=function(a,i,t)
            local pos=real.HostGuardSlot(a,i,t)
            if pos==i then r.slots[i]=a end
            if opt.slotError==i then opt.slotError=nil;error("test slot") end
            return pos
        end
    end
    r.g=provider
    r.network=env.Network
    r.matchmaking=env.Matchmaking
    function env.ContextPtr:LoadNewContext(stem)
        r.children=r.children+1
        if opt.broken then error("test") end
        local kind=stem:match("([^\\]+)$")
        if kind=="C5MLSampleSession" then
            assert(stem==testdir.."Sample-10\\C5MLSampleSession")
            local x=context()
            x.print=function(s)if s=="sample beforeHost" then r.sample=(r.sample or 0)+1 end end
            load(sample,x)
            return {}
        end
        assert(kind=="C5MLHostGuardSession" or kind=="C5MLHostGuardLobby")
        assert(stem==dll:sub(1,-#"Civ5HostGuard.dll"-1)..kind)
        kind=kind=="C5MLHostGuardSession" and "Session" or "Lobby"
        local child=context()
        child.Controls={}
        for id in xml:gmatch('ID="(HG%w+)"') do
            if id~="HGOpen" and id~="HGTitle" and not id:find("^HGBan") then
                child.Controls[id]=control()
                child.Controls[id].IsHidden=function(o)return o.hidden end
            end
        end
        child.ContextPtr={}
function child.ContextPtr:SetUpdate(fn) r.update=fn end
function child.ContextPtr:ClearUpdate() r.update=nil end
if kind=="Lobby" then
    child.Controls.HGAliasScroll.CalculateInternalSize=noop
    child.Controls.HGAliasScroll.SetScrollValue=noop
end
provider.HostGuardOpenProfile=function(id)r.opened=id;return opt.linkResult or 1 end
if kind=="Lobby" then
    for _,id in ipairs({"HGAskLeaver","HGShowBans","HGCheckDlc","HGWarnLeavers"}) do
        local cb=child.Controls[id]
        cb.GetTextButton=function(self)return self end
        cb.RegisterCheckHandler=function(self,f)self.change=f end
        cb.SetCheck=function(self,checked)
            self.checked=checked
            self.change(checked)
        end
    end
    for _,id in ipairs({"HGGear","HGPrevIcon","HGNextIcon","HGCloseIcon"}) do
        local icon=child.Controls[id]
        icon.SetTexture=function(self,t) self.texture=t end
        icon.SetTextureOffsetVal=function(self,x,y) self.x=x;self.y=y end
    end
    child.Controls.HGDialog.GetSizeX=function()return 520 end
    child.Controls.HGYes.GetSizeX=function()return 190 end
    child.Controls.HGYes.SetOffsetVal=function(c,x,y)c.x=x;c.y=y end
    child.Controls.HGSearchEdit.GetText=function(c)return c.text end
    child.Controls.HGSearchEdit.TakeFocus=function(c)c.focus=true end
    child.Controls.HGSearchEdit.RegisterCallback=function(c,f)c.changed=f end
    child.Controls.HGResultID.GetSizeX=function()return 150 end
    child.Controls.HGResultLine.SetSizeX=function(c,w)c.width=w end
    child.Controls.HGResultLink.SetSizeX=function(c,w)c.width=w end
    child.Controls.HGProfileHeader.CalculateSize=noop
    child.Controls.HGProfileHeader.ReprocessAnchoring=noop
    child.Controls.HGProfileID.GetSizeX=function()return 167 end
    child.Controls.HGProfileLine.SetSizeX=function(c,w)c.width=w end
    child.Controls.HGProfileLink.SetSizeX=function(c,w)c.width=w end
    for i=1,6 do
        child.Controls["HGID"..i].GetSizeX=function()return 132 end
        child.Controls["HGIDLine"..i].SetSizeX=function(c,w)c.width=w end
        child.Controls["HGIDLink"..i].SetSizeX=function(c,w)c.width=w end
    end
end
        function child.ContextPtr:SetHide(flag)r.childHidden=flag end
        if kind=="Lobby" and opt.empty then return child.ContextPtr end
        if kind=="Lobby" and opt.incomplete then child.Controls.HGTabRecent=nil end
        function child.ContextPtr:BuildInstanceForControl(template,instance,root)
            r.created=r.created+1
            assert(root and not root.created)
            root.created=instance
            local block=assert(xml:match('<Instance Name="'..template..'">(.-)</Instance>'))
            for id in block:gmatch('ID="(HG%w+)"') do
                instance[id]=control()
if id=="HGInfoFrame" then instance[id].SetTexture=function(c,t)c.texture=t end end
if id=="HGInfo" then instance[id].RegisterCallback=function(c,e,f) if e==3 then c.enter=f elseif e==4 then c.exit=f else c.click=f end end end
                instance[id].SetVoid1=function(o,v)o.void=v end
            end
        end
        if kind=="Lobby" then r.overlay=child.Controls end
        load(kind=="Session" and session or lobby,child)
        return child.ContextPtr
    end
    local function execute()
        local a=context()
        a.package={loadlib=function(file,symbol)
            if symbol=="luaopen_C5MLCatalog" then
                assert(file==catalogPath)
                if opt.noCatalog then return nil end
                return function()
                    local scan=readCatalog()
                    if opt.all then return scan end
                    local t={ok=1,rejected=0,items={},update=opt.query}
                    for _,m in ipairs(scan.items) do
                        if m.id=="HostGuard" and not opt.none then
                            m.reopen=opt.reopen
                            m.target=opt.target or m.target
                            m.version=opt.revision or m.version
                            t.items[1]=m
                        end
                    end
                    return t
                end
            end
            r.loads=r.loads+1
            assert(file==dll and symbol=="luaopen_Civ5HostGuard")
            if opt.noDLL then return nil end
            return function()return provider end
        end}
        load(opt.action or action,a)
    end
    env.Modding={
        OpenUserData=function(s,v)
            assert(v==1)
            if s=="Civ5HostGuardNames" then return db(historyDB) end; if s=="Civ5HostGuard" then return db(bans) end
            assert(s=="Civ5ModLoader")
            if not opt.noDB then return db(preferences) end
        end,
        GetActivatedMods=function()return active end,
        GetLatestInstalledModVersion=function(id)assert(id==helper);return opt.version or 1 end,
        DiscoverMods=function()r.discoveries=r.discoveries+1;if opt.discover then opt.version=1 end end,
        ActivateSpecificMod=function(id,v)
            assert(not next(active) and id==helper and v==1)
            r.activations=r.activations+1
            active={{ID=id,Version=v}}
            if opt.throw then error("test") end
            execute();execute()
            if opt.mixed then active[2]={ID="foreign"} end
        end,
        DeactivateMods=function()
            assert(#active==1 and active[1].ID==helper)
            r.cleanups=r.cleanups+1
            if opt.cleanupError then error("test") end
            active={}
        end
    }
    r.reload=function()
        ui.C5MLList.count=nil
        load(opt.main or main)
    end
    r.reload()
    r.ui,r.slot,r.prefs,r.bans,r.exec,r.load=ui,priority[key],preferences,bans,execute,load
    assert(priority.MainMenu==0 and priority.LegalScreen==1 and ui.C5MLOpen.click)
    return r
end
local lifetimeTest=...
if lifetimeTest then return lifetimeTest(run,hostCode,panelCode,action,main) end
-- @test DlcTest.lua
-- @test LeaverTest.lua
-- @test PlayerSearchTest.lua
-- @test LanguageTest.lua
-- @test AuthorTest.lua
-- @test BanCapacityTest.lua
-- @test BanRecoveryTest.lua
-- @test ProfileTest.lua
-- @test NameHistoryTest.lua
-- @test ResidentLobbyTest.lua
-- @test InGameTest.lua
local a=run()
local c=a.ui
assert(a.slot.items.HostGuard.state=="ready" and a.loads==1 and a.cleanups==1)
a.reload();a.exec()
assert(not a.slot.waiting and not a.slot.items.HostGuard.module.package)
assert(a.loads==1 and a.activations==1)
c.C5MLOpen.click()
assert(c.C5MLOpen.text=="Сетевые модификации")
assert(c.C5MLFooter.text=="")
c.C5MLToggle1.click()
assert(c.C5MLFooter.text=="Перезапустите игру, чтобы применить изменения.")
c.C5MLClose.click()
c.C5MLOpen.click()
assert(c.C5MLFooter.text=="Перезапустите игру, чтобы применить изменения.")
c.C5MLToggle1.click()
assert(c.C5MLFooter.text=="")
print("PASS restart reminder only for pending changes, cleared on undo")
assert(c.C5MLTitle.text=="Сетевые модификации от Civ5NetMods")
assert(c.C5MLCloseLabel.text=="Назад" and (c.C5MLList.count==1 or c.C5MLPage.hidden))
c.C5MLClose.click()
assert(c.C5MLOverlay.hidden)
c.C5MLOpen.click()
assert(not c.C5MLOverlay.hidden and c.C5MLState1.text=="Работает" and c.C5MLCurrent.text=="Статус" and c.C5MLAfter.text=="Управление")
c.C5MLToggle1.click()
assert(a.prefs.Enabled_HostGuard=="0" and a.slot.items.HostGuard.enabled and c.C5MLOn1.hidden and not c.C5MLOff1.hidden)
assert(a.input(1,27) and c.C5MLOverlay.hidden)
print("PASS first launch, duplicate calls, menu, Escape and deferred switch")
local off=run({prefs=a.prefs,lang="en_US"})
local host=off.load(hostCode)
local panel=off.load(panelCode)
assert(host("game",8));panel("refresh")
assert(off.loads==0 and off.activations==1 and off.children==0 and off.hosts==1 )
off.ui.C5MLOpen.click()
assert(off.ui.C5MLState1.text=="Off" and off.ui.C5MLFooter.text=="")
assert(off.ui.C5MLOpen.text=="Multiplayer Mods" and off.ui.C5MLCloseLabel.text=="Back")
assert(off.ui.C5MLTitle.text=="Multiplayer Mods by Civ5NetMods")
off.ui.C5MLToggle1.click()
assert(run({prefs=a.prefs}).loads==1)
print("PASS disabled module hidden, normal hosting and re-enable on restart")
local ok,pending=a.load(hostCode)("game",8)
assert(ok and pending==2 and a.slots[0]==10 and a.slots[255]==0)
assert(a.published and a.g.pending==1 and not a.g.lobby)
panel=a.load(panelCode)
local stack={CalculateSize=noop,ReprocessAnchoring=noop}
local rows={{Root={}},{Root={}}}
local function repaint()
    panel("refresh",stack,rows,function(i) return i end)
    panel("slot",rows[1],1)
    panel("slot",rows[2],0)
end
repaint();repaint()
assert(a.children==2 and a.created==3 and not a.priority[key.."_attach"])
assert(not a.g.pending and a.g.lobby==1)
c=a.overlay
c.HGOpen=stack.created.HGOpen
assert(not c.HGOpen.hidden and c.HGOpen.disabled==false and c.HGOpen.click)
c.HGOpen.click()
assert(not c.HGOverlay.hidden and panel("input",1,27) and c.HGOverlay.hidden)
assert(not panel("input",1,27) and c.HGShade.hidden)
local btn=rows[1].Root.created.HGBan
assert(not btn.hidden and btn.void==1 and rows[2].Root.created.HGBan.hidden)
btn.click(btn.void);c.HGYes.click()
assert(a.kicks==1 and a.bans.Ban2:match("^76561197960265739 ") and a.slots[1]==11)
c.HGOpen.click()
local index=c.HGID1.text=="76561197960265739" and 1 or 2
c["HGAction"..index].click();c.HGYes.click()
assert(a.bans.Ban2=="" and a.slots[1]==0 and a.kicks==1)
print("PASS host preparation, deferred lobby, ban and unban using simulated services")

panel("reset");panel("leave")
assert(not a.g.lobby and not a.g.pending)
local failure=run({failHost=true})
assert(not failure.load(hostCode)("game",6) and failure.published and not failure.g.pending)
local saved=run()
assert(saved.load(savedCode)("save",6) and saved.published and saved.g.pending)
saved.load(cancelCode)("cancel")
assert(not saved.g.pending)
local broken=run({broken=true})
assert(broken.load(hostCode)("game",6) and not broken.priority[key.."_attach"] and not broken.published)
print("PASS repeated refresh, callback isolation, Escape, failed host, saved game, cancel, broken context")
local all=run({all=true})
local mods=all.slot.items
assert(all.slot.status=="done" and #all.slot.order==5 and all.slot.rejected==1)
assert(mods.HostGuard.state=="ready" and all.loads==1)
assert(mods.Broken.state=="integrity" and mods.Repeat.state=="duplicate" and mods.Future.state=="api")
assert(not mods.Invalid and mods.Sample.state=="ready" and not mods.Sample.Lobby)
assert(all.slot.order[5].version==10)
all.ui.C5MLOpen.click()
assert(all.ui.C5MLName5.text=="Sample" and all.ui.C5MLToggle1.disabled)
assert(all.load(savedCode)("save",8) and all.sample==1 and all.published)
local paint=all.load(panelCode)
paint("refresh",{CalculateSize=noop,ReprocessAnchoring=noop},{{Root={}}},function()return 1 end)
assert(all.children==3 and all.created==2 and all.g.lobby)
all.ui.C5MLToggle5.click()
assert(all.prefs.Enabled_Sample=="0" and not all.prefs.Enabled_HostGuard)
local reduced=run({all=true,prefs=all.prefs})
assert(reduced.slot.items.Sample.state=="off" and reduced.loads==1 and reduced.load(hostCode)("game",6) and reduced.published and not reduced.sample)
assert(run({noCatalog=true}).slot.status=="catalog")
assert(run({noDLL=true}).slot.items.HostGuard.state=="dll")
assert(run({failure="incompatible",network=7}).slot.items.HostGuard.state=="incompatible")
assert(run({network=0}).slot.items.HostGuard.state=="network")
assert(run({active={{ID="another"}}}).activations==0)
assert(run({cleanupError=true}).slot.status=="cleanup")
assert(run({version=-1,discover=true}).loads==1)
assert(run({noDB=true}).slot.items.HostGuard.state=="storage")
assert(run({server=true}).activations==0 and run({hot=true}).activations==0)
local empty=run({none=true})
empty.ui.C5MLOpen.click()
assert(empty.loads==0 and not empty.ui.C5MLList.count and empty.load(hostCode)("save",6))
for _,case in ipairs({{empty=true},{incomplete=true}}) do
    local v=run(case)
    assert(v.load(savedCode)("save",6) and v.published)
    local f=v.load(panelCode)
    f("refresh",{},{{Root={}}},function(i)return i end)
    assert(v.childHidden and not v.priority[key.."_attach"] and not f("input",1,27))
end
assert(a.ui.TouchHelpButton.hidden==not touch)
return "PASS catalogue, version selection, multi-module host and UI"
