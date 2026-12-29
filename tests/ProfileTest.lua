do
    local opt={noBNW=true}
    local r=run(opt)
    for i=1,7 do r.bans["Ban"..i]="7656119796026580"..i.." Player" end
    assert(r.load(hostCode)("test",8))
    local dispatch=r.load(panelCode)
    local stack={CalculateSize=noop,ReprocessAnchoring=noop}
    local rows={{Root={}}}
    dispatch("refresh",stack,rows,function(i)return i end)
    assert(not rows[1].Root.created.HGInfoFrame.texture)
    for i=1,7 do
        opt.player="7656119796026590"..i
        dispatch("slot",rows[1],1)
    end
    dispatch("slot",rows[1],0)
    local ui=r.overlay
    local function click(i,id)
        local link=ui["HGIDLink"..i]
        assert(ui["HGID"..i].text==id and link.width==132 and ui["HGIDLine"..i].width==132)
        r.opened=nil
        link.click()
        assert(r.opened==id and not ui.HGPanel.hidden and ui.HGDialog.hidden and ui.HGProfile.hidden)
        assert(r.kicks==0 and r.writes==0)
    end
    stack.created.HGOpen.click()
    for i=1,6 do click(i,"7656119796026580"..i) end
    ui.HGNext.click()
    click(1,"76561197960265807")
    r.opened=nil
    ui.HGIDLink2.click()
    assert(not r.opened)
    ui.HGTabRecent.click()
    for i=1,6 do click(i,"7656119796026590"..(8-i)) end
    ui.HGNext.click()
    local note=ui.HGNote.text
    opt.linkResult=-2
    click(1,"76561197960265901")
    assert(ui.HGNote.text:find("Shift+Tab",1,true))
    opt.linkResult=1
    click(1,"76561197960265901")
    assert(ui.HGNote.text==note)
    ui.HGClose.click()
    r.opened=nil
    ui.HGIDLink1.click()
    assert(not r.opened)
    dispatch("leave")
    print("PASS profile links on both lists, page changes, departed players, inactive rows and overlay errors")
end
do
    local id="76561198157546798"
    local opt={player=id}
    local r=run(opt)
    assert(r.load(hostCode)("test",8))
    local dispatch=r.load(panelCode)
    local stack={CalculateSize=noop,ReprocessAnchoring=noop}
    local rows={{Root={},HostBox={}},{Root={},HostBox={}}}
    local calls,status,json=0,0,nil
    local last
    r.g.HostGuardAliases=function(steam)
        calls=calls+1
        last=steam
        return status,json
    end
    dispatch("refresh",stack,rows,function(i)return i end)
    dispatch("slot",rows[1],1)
    dispatch("slot",rows[2],0)
    local ui=r.overlay
    local button=rows[1].Root.created.HGInfo
    assert(calls==0 and button and not button.hidden and rows[2].Root.created.HGInfo.hidden)
    dispatch("slot",rows[1],0)
    assert(button.hidden and rows[1].Root.created.HGInfoGlow.hidden)
    dispatch("slot",rows[1],1)
    local frame=rows[1].Root.created
    assert(frame.HGInfoFrame.texture=="IconFrame_32.dds")
    button.enter()
    assert(frame.HGInfoGlow.hidden==false and rows[2].Root.created.HGInfoGlow.hidden)
    button.exit()
    assert(frame.HGInfoGlow.hidden==true)
    assert(not button.hidden and rows[1].Root.created.HGBanText.text=="Забанить")
    local function open()button.click(button.void)end
    open()
    assert(calls==1 and last==id and ui.HGProfile.hidden==false and ui.HGProfileName.text=="Guest" and ui.HGProfileID.text==id)
    assert(r.update and ui.HGAliases.text:find("Загружаем"))
    ui.HGProfileLink.click()
    assert(r.opened==id and ui.HGProfileTip.text=="")
    assert(ui.HGProfileCloseText.text=="Закрыть" and ui.HGProfileOtherText.text=="Предыдущие ники")
    assert(ui.HGProfileLine.width==167 and ui.HGProfileLink.width==167)
    opt.linkResult=-2
    ui.HGProfileLink.click()
    assert(ui.HGProfileTip.text:find("Shift+Tab",1,true))
    opt.linkResult=0
    ui.HGProfileLink.click()
    assert(ui.HGProfileTip.text=="Не удалось вызвать оверлей Steam.")
    opt.linkResult=1
    ui.HGProfileLink.click()
    assert(ui.HGProfileTip.text=="")
    local background=0
    r.g.HostGuardCachedAliases=function(steam)
        assert(steam==id)
        background=background+1
        return 1,'[{"newname":"Previous guest"}]'
    end
    local previous=r.update
    ui.HGProfileClose.click()
    assert(r.update and ui.HGOverlay.hidden and ui.HGProfile.hidden)
    r.update(0.20)
    assert(not r.update and calls==1 and background==1 and ui.HGProfile.hidden)
    open()
    assert(calls==1 and not r.update and ui.HGAliases.text=="Previous guest")
    ui.HGProfileClose.click()
    opt.player="76561198157546800"
    open()
    assert(last==opt.player and ui.HGProfileID.text==opt.player)
    previous(1)
    assert(calls==2 and ui.HGProfileID.text==opt.player)
    status=1
    json=[==[ [{"timechanged":"Apr 21","newname":"Guest"},{"newname":"\u0418\u0433\u0440\u043e\u043a","timechanged":"2025"},{"newname":"Игрок"},{"newname":"Red \"fox\" \ud83d\ude80"},{"newname":"[ICON_TEST]"}] ]==]
    r.update(0.20)
    assert(not r.update and ui.HGAliases.text=='Игрок, Red "fox" 🚀, ICON_TEST',ui.HGAliases.text)
    assert(dispatch("input",1,27) and ui.HGOverlay.hidden)
    opt.player="76561198157546801"
    json="[]"
    open()
    assert(ui.HGAliases.text=="Отсутствуют" and not r.update)
    opt.player="76561198157546802"
    for _,bad in ipairs({"<html>", "[", '[{"newname":false}]', '[{"newname":"name"}]trailing', '[{"x":1}]', '[{"newname":"\\uD800"}]'}) do
        json=bad
        open()
        assert(ui.HGAliases.text=="Отсутствуют" and ui.HGProfileTip.text:find("Локальная история") and not r.update)
    end
    status=-2;open();assert(ui.HGProfileTip.text:find("минуту"))
    status=-1;open();assert(ui.HGAliases.text=="Отсутствуют" and ui.HGProfileTip.text:find("Локальная история"))
    status=0;open();r.update(17);assert(not r.update and ui.HGProfileTip.text:find("вовремя"))
    open();dispatch("reset")
    assert(not r.update and ui.HGOverlay.hidden and r.kicks==0 and r.writes==0)
    dispatch("leave")
    print("PASS profile button, Cyrillic labels, SteamID link, overlay only, empty frame, hover, visibility, delayed response, stale UI, aliases, unicode, escaping, Steam errors, timeout, reset")
end
do
    local a,b="76561198157546798","76561198157546800"
    local opt={players={[1]=a,[2]=b},roster={{playerID=1},{playerID=2}}}
    local r=run(opt)
    assert(r.load(hostCode)("test",8))
    local dispatch=r.load(panelCode)
    local stack={CalculateSize=noop,ReprocessAnchoring=noop}
    local rows={{Root={},HostBox={}},{Root={},HostBox={}}}
    local function redraw()
        dispatch("refresh",stack,rows,function(i)return i end)
        for i=1,2 do dispatch("slot",rows[i],i) end
    end
    redraw()
    local ui=r.overlay
    local clock,hits,http=0,0,0
    local expires={}
    local function lookup(id)
        -- Even the initial DLL call must see an already populated local card.
        assert(not ui.HGOverlay.hidden and not ui.HGProfile.hidden and ui.HGProfileID.text==id)
        assert(ui.HGProfileName.text==(opt.playerName or "Guest"))
        hits=hits+1
        if not expires[id] or expires[id]<=clock then
            expires[id]=clock+300
            http=http+1
        end
        return 1,id==a and '[{"newname":"Guest"},{"newname":"Alpha"}]' or '[]'
    end
    r.g.HostGuardAliases=lookup
    local function show(i,expected)
        local button=rows[i].Root.created.HGInfo
        button.click(i)
        assert(ui.HGAliases.text==expected,ui.HGAliases.text)
        assert(not r.update)
        ui.HGProfileClose.click()
    end
    local empty="Отсутствуют"
    show(1,"Alpha");show(2,empty)
    assert(http==2 and hits==2)
    clock=3600
    dispatch("suspend")
    opt.players[1],opt.players[2]=b,a
    redraw()
    show(1,empty);show(2,"Alpha")
    assert(http==2 and hits==2,"Seat swap invalidated aliases")
    opt.playerName="Renamed"
    show(2,"Guest, Alpha")
    assert(http==2 and hits==2,"Name change invalidated aliases")
    opt.playerName=nil
    opt.roster={{playerID=1}}
    r.disconnected(2)
    opt.roster={{playerID=1},{playerID=2}}
    redraw()
    show(2,"Alpha, Renamed");show(1,empty)
    assert(http==3 and hits==3,"Expired cache survived actual departure")
    clock=3620
    opt.roster={{playerID=1}}
    redraw()
    opt.roster={{playerID=1},{playerID=2}}
    redraw()
    show(2,"Alpha, Renamed")
    assert(http==3 and hits==4,"Short reconnect must reuse native five-minute cache")
    clock=7200
    dispatch("reset");redraw()
    show(2,"Alpha, Renamed")
    assert(http==4 and hits==5,"Reset did not end visit")
    dispatch("leave")
    print("PASS local-first UI, one-hour visit, empty history, seat swap, nickname change, reconnect, lobby reset")
end
