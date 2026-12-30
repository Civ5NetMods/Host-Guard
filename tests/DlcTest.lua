do
    local function room(lang)
        local opt={lang=lang,playerName="[COLOR_RED]Alex[ENDCOLOR]",roster={{playerID=0},{playerID=1}}}
        local r=run(opt)
        local sent,mask={},{}
        r.dlcReads=0
        r.g.HostGuardDlcMask=function(pid,token)
            assert(token==r.g.lobby)
            r.dlcReads=r.dlcReads+1
            return mask[pid]
        end
        r.network.SendChat=function(msg)
            assert(#msg<=255 and msg:sub(1,1)=="[")
            sent[#sent+1]=msg
        end
        assert(r.load(hostCode)("test",8))
        local dispatch=r.load(panelCode)
        local stack={CalculateSize=noop,ReprocessAnchoring=noop}
        local rows={{Root={}},{Root={}}}
        local function refresh() dispatch("refresh",stack,rows,function(i)return i end) end
        local function tick(n)for _=1,n do if r.update then r.update(0.55) end end end
        refresh()
        local function settings()
            stack.created.HGOpen.click()
            r.overlay.HGSettingsOpen.click()
            return r.overlay.HGCheckDlc
        end
        return r,opt,sent,mask,refresh,tick,dispatch,settings
    end
    do
        local ignored=64+256+512+1024
        for _,missing in ipairs({64,256,512,1024,ignored}) do
            local r,_,sent,mask,_,tick,dispatch=room("ru_RU")
            mask[0],mask[1]=8191,8191-missing
            tick(3)
            assert(#sent==0 and not r.update)
            dispatch("leave")
        end
        local r,_,sent,mask,_,tick,dispatch=room("ru_RU")
        mask[0],mask[1]=8191,8191-128
        tick(1)
        mask[1]=8191-ignored-128
        tick(1)
        assert(#sent==1 and sent[1]:find("Не хватает Вавилон.",1,true))
        dispatch("leave")
        print("PASS DLC ignores all map packs and Complete, including mixed missing content")
    end
    do
        -- Returning player takes a slot still reporting the previous guest's expansions.
        local r,opt,sent,mask,refresh,tick,dispatch=room("en_US")
        mask[0],mask[1]=8191,8191
        tick(2)
        opt.roster={}
        r.disconnected(1)
        opt.roster={{playerID=2}}
        opt.player,opt.playerName="76561197960265750","First"
        mask[2]=8191-2048-4096
        refresh()
        tick(2)
        assert(#sent==1 and sent[1]:find("First"))
        opt.roster={}
        r.disconnected(2)
        opt.roster={{playerID=2}}
        opt.player,opt.playerName=nil,"Returning"
        opt.connecting=true
        refresh()
        local reads=r.dlcReads
        tick(8) -- IsPlayerConnected is already true for all 4.4 seconds.
        assert(#sent==1 and r.dlcReads==reads and r.update,"read stale DLC while registering")
        mask[2]=8191
        opt.connecting=false
        tick(3) -- No further roster refresh is needed to resume.
        assert(#sent==1 and r.dlcReads==reads+4 and not r.update)
        dispatch("leave")
    end
    do
        local r,opt,sent,mask,refresh,tick,dispatch=room("en_US")
        mask[0],mask[1]=8191,4095
        tick(1)
        opt.connecting=true
        refresh() -- A brief connection change between ticks invalidates the first sample.
        opt.connecting=false
        tick(1)
        assert(#sent==0)
        opt.connecting=true
        tick(3) -- Also catch changes without a roster refresh.
        opt.connecting=false
        tick(1)
        assert(#sent==0)
        tick(1)
        assert(#sent==1 and sent[1]:find("Brave New World"))
        dispatch("leave")
        print("PASS DLC waits for registration, reused slot, fresh samples and real missing DLC")
    end
    do
        local r,opt,sent,mask,refresh,tick,dispatch,settings=room("ru_RU")
        mask[0],mask[1]=8191,1
        tick(1) -- Disable between the two matching samples.
        local reads=r.dlcReads
        assert(reads>0 and #sent==0)
        local box=settings()
        box:SetCheck(false)
        refresh()
        tick(4)
        assert(r.bans.CheckDlc=="0" and r.dlcReads==reads and #sent==0)
        box:SetCheck(true)
        tick(1)
        assert(r.dlcReads>reads and #sent==0)
        tick(1)
        assert(#sent==1)
        box:SetCheck(false)
        box:SetCheck(true)
        tick(4)
        assert(#sent==1) -- A toggle must not repeat a sent warning.
        box:SetCheck(false)
        dispatch("leave")
        reads=r.dlcReads
        assert(r.load(hostCode)("next room",8))
        refresh()
        tick(4)
        box=settings()
        assert(not box.checked and r.dlcReads==reads and #sent==1)
        opt.readonly=true
        box:SetCheck(true)
        tick(4)
        assert(not box.checked and r.dlcReads==reads and #sent==1)
        opt.readonly=false
        box:SetCheck(true)
        tick(3)
        assert(r.bans.CheckDlc=="1" and #sent==2 and r.kicks==0)
        assert(not r.bans.AskLeaver and not r.bans.ShowGameBans)
        dispatch("leave")
        print("PASS DLC setting, pending cancellation, fresh samples, deduplication, persistence and failed writes")
    end
    local r,opt,sent,mask,refresh,tick,dispatch=room("ru_RU")
    tick(2)
    mask[0]=8191
    tick(2)
    mask[1]=0
    tick(2)
    assert(#sent==0)
    mask[1]=1
    tick(1)
    mask[1]=4095
    tick(1)
    assert(#sent==0)
    tick(1)
    assert(sent[1]=="[COLOR:255:180:65:255]Host Guard • У игрока Alex нет полного набора DLC. Не хватает Brave New World.[ENDCOLOR]")
    local entry=r.slot.items.HostGuard
    local first=entry.hgRecent[1]
    local reads=r.dlcReads
    for i=1,5 do
        opt.roster={}
        r.disconnected(1)
        opt.roster={{playerID=1}}
        refresh()
        tick(4)
    end
    assert(#sent==1 and #entry.hgRecent==1 and entry.hgRecent[1]==first and r.dlcReads==reads)
    refresh()
    tick(3)
    opt.roster={{playerID=2}}
    mask[2]=1
    refresh()
    tick(5)
    assert(#sent==1 and r.kicks==0)
    opt.roster={}
    r.disconnected(2)
    opt.roster={{playerID=1}}
    opt.playerName="Игорь"
    mask[1]=1
    refresh()
    tick(4)
    assert(#sent==2 and sent[2]:find("Игорь") and sent[2]:find("Gods & Kings") and #sent[2]<=255)
    opt.playerName="Олег"
    tick(4) -- The Steam name can change without a roster refresh.
    assert(#sent==3 and sent[3]:find("Олег") and first.name=="Олег")
    opt.playerName="Игорь"
    refresh()
    tick(4)
    assert(#sent==4 and sent[4]:find("Игорь") and first.name=="Игорь")
    opt.playerName="[COLOR_GREEN]Игорь[ENDCOLOR]"
    tick(6)
    assert(#sent==4 and #entry.hgRecent==1)
    dispatch("leave")
    tick(3)
    assert(#sent==4 and not r.update)
    assert(r.load(hostCode)("next room",8))
    refresh()
    tick(5)
    assert(#sent==5 and sent[5]:find("Игорь") and entry.hgRecent[1]==first)
    local e,o,msg,m,update,step=room("en_US")
    m[0],m[1]=8191,8191
    step(3)
    assert(#msg==0 and not e.update)
    o.player="76561197960265749"
    m[1]=1
    update()
    step(1)
    o.player="76561197960265750"
    step(2)
    assert(#msg==0)
    o.playerName="Newcomer"
    update()
    step(4)
    assert(#msg==1 and msg[1]:find("Newcomer is missing DLC") and not msg[1]:find("Alex"))
    local h,params,chat,lists,check,pump=room("en_US")
    lists[0],lists[1]=8191,1
    h.network.IsPlayerHotJoining=function()return true end
    pump(2)
    h.network.IsPlayerHotJoining=function()return false end
    pump(1)
    h.matchmaking.IsHost=function()return false end
    pump(4)
    assert(#chat==0 and h.kicks==0)
    local t,opts,both,dlc,paint,advance=room("ru_RU")
    opts.roster={{playerID=1},{playerID=2}}
    opts.players={[1]="76561197960265739",[2]="76561197960265740"}
    opts.playerName=string.rep("Я",64)
    dlc[0],dlc[1],dlc[2]=8191,1,8191-16
    paint()
    advance(2)
    assert(#both==1)
    advance(6)
    assert(#both==2 and #both[1]<=255 and #both[2]<=255)
    for _,msg in ipairs(both) do assert(msg:find(opts.playerName) and msg:sub(-10)=="[ENDCOLOR]") end
    print("PASS DLC chat, recent players, repeated joins, renames, new lobby, delayed data, swaps, role loss and UTF-8 limits")
end
