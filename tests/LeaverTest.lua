do
    local opt={lang="ru_RU",players={},roster={},playerName="Guest"}
    local r=run(opt)
    r.bans.CheckDlc="0"
    local dispatch=r.load(panelCode)
    local stack={CalculateSize=noop,ReprocessAnchoring=noop}
    local rows={{Root={}},{Root={}}}
    local function refresh()
        dispatch("refresh",stack,rows,function(i)return i end)
    end
    local function tick(dt)if r.update then r.update(dt or 0.2) end end
    local function room()
        assert(r.load(hostCode)("game",8))
        refresh()
    end
    local chat={}
    r.network.SendChat=function(msg)chat[#chat+1]=msg end
    local ids={}
    for i=1,8 do
        ids[i]="7656119796026580"..i
    end
    r.bans.Leavers="HG1\n"
    for i=7,1,-1 do r.bans.Leavers=r.bans.Leavers..ids[i].." Guest\n" end
    room()
    local ui=r.overlay
    stack.created.HGOpen.click()
    ui.HGTabRecent.click()
    assert(not ui.HGEmpty.hidden)
    ui.HGTabLeavers.click()
    assert(ui.HGHeading.text=="Ливеры · 7" and ui.HGID1.text==ids[7])
    ui.HGClose.click()
    for i=1,8 do
        opt.players[1]=ids[i]
        dispatch("slot",rows[1],1)
    end
    stack.created.HGOpen.click()
    ui.HGTabLeavers.click()
    assert(ui.HGHeading.text=="Ливеры · 7" and ui.HGPage.text=="1 / 2")
    assert(ui.HGID1.text==ids[7] and ui.HGAdd.hidden and ui.HGLeaver1.hidden)
    for i=1,6 do
        assert(not ui["HGUnmark"..i].hidden and ui["HGUnmarkText"..i].text=="Снять метку")
    end
    ui.HGNext.click()
    assert(ui.HGID1.text==ids[1] and ui.HGRow2.hidden and ui.HGNext.disabled)
    ui.HGIDLink1.click()
    assert(r.opened==ids[1])
    ui.HGAction1.click()
    ui.HGNo.click()
    assert(ui.HGPage.text=="2 / 2" and not ui.HGTabLeaversHighlight.hidden)
    ui.HGUnmark1.click()
    ui.HGNo.click()
    assert(ui.HGID1.text==ids[1] and ui.HGPage.text=="2 / 2")
    opt.readonly=true
    ui.HGUnmark1.click()
    ui.HGYes.click()
    assert(ui.HGID1.text==ids[1] and ui.HGNote.text:find("Не удалось") and r.bans.Leavers:find(ids[1]))
    opt.readonly=false
    ui.HGTabRecent.click()
    assert(ui.HGHeading.text=="Недавние игроки · 8" and ui.HGLeaver1.hidden and not ui.HGLeaver2.hidden)
    ui.HGClose.click()

    -- Same nickname, different account. Neither a ban nor a warning.
    opt.roster={{playerID=1}}
    refresh()
    tick()
    assert(#chat==0)
    opt.players[1]=ids[1]
    opt.playerName="[COLOR_RED]Renamed[ENDCOLOR]"
    refresh()
    tick()
    assert(#chat==0)
    tick()
    assert(#chat==1 and chat[1]=="[COLOR:255:215:100:255]Host Guard • Игрок «Renamed» был отмечен как ливер.[ENDCOLOR]")
    -- A seat swap, renaming or repeated refresh must not repeat the warning.
    opt.roster={{playerID=2}}
    opt.players[2]=ids[1]
    opt.playerName="New"
    refresh()
    refresh()
    tick(2)
    tick()
    assert(#chat==1 and not r.update)
    r.disconnected(2)
    refresh()
    tick()
    tick()
    assert(#chat==2 and chat[2]:find("New"))
    opt.players[2]=ids[2]
    refresh()
    tick()
    stack.created.HGOpen.click()
    ui.HGSettingsOpen.click()
    ui.HGWarnLeavers:SetCheck(false)
    tick(2)
    assert(#chat==2 and r.bans.WarnLeavers=="0")
    dispatch("leave")
    room()
    tick()
    assert(#chat==2 and not r.update)
    stack.created.HGOpen.click()
    ui.HGSettingsOpen.click()
    assert(not ui.HGWarnLeavers.checked)
    ui.HGWarnLeavers:SetCheck(true)
    ui.HGSettingsBack.click()
    ui.HGClose.click()
    refresh()
    tick()
    assert(#chat==2 and r.bans.WarnLeavers=="1")
    opt.roster={}
    refresh()
    opt.roster={{playerID=1},{playerID=2}}
    opt.playerName=""
    refresh()
    tick()
    tick()
    assert(#chat==2)
    opt.playerName=string.rep("Я",120)
    tick()
    tick()
    assert(#chat==3 and chat[3]:find("Я…»") and #chat[3]<=255)
    tick(1)
    assert(#chat==3)
    tick(0.6)
    assert(#chat==4)
    dispatch("leave")
    assert(not r.update)
    assert(r.writes==0 and r.kicks==0 and r.bans.CheckDlc=="0")

    -- A DLC notification must not swallow a leaver warning or vice versa.
    r.bans.CheckDlc="1"
    r.g.HostGuardDlcMask=function(pid)return pid==0 and 8191 or 1 end
    opt.roster={{playerID=1}}
    opt.playerName="Both"
    room()
    tick(0.55)
    tick(0.55)
    assert(#chat==5 and chat[5]:find("ливер"))
    tick(1)
    assert(#chat==5)
    tick(0.55)
    assert(#chat==6 and chat[6]:find("DLC"))
    dispatch("leave")
    r.bans.CheckDlc="0"
    room()
    tick()
    opt.players[1]=ids[8]
    tick()
    refresh()
    tick(2)
    assert(#chat==6)
    opt.players[1]=ids[1]
    refresh()
    tick()
    r.matchmaking.IsLaunchingGame=function()return true end
    tick()
    assert(#chat==6 and not r.update)
    dispatch("leave")
    print("PASS leaver tabs, public warnings, rejoin, late name, swaps, UTF-8, concurrent DLC, settings and launch")
end
