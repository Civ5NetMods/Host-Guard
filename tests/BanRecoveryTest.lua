-- Use the packaged filter with synthetic storage, users and matchmaking.
do
    local function room(opt)
        opt.liveList=true
        local r=run(opt)
        local host,dispatch=r.load(hostCode),r.load(panelCode)
        local stack={CalculateSize=noop,ReprocessAnchoring=noop}
        local rows={{Root={}}}
        local function paint()
            dispatch("refresh",stack,rows,function(i)return i end)
            dispatch("slot",rows[1],1)
        end
        local function ban()
            local b=rows[1].Root.created.HGBan
            assert(not b.hidden)
            b.click(b.void)
            r.overlay.HGYes.click()
        end
        assert(host("game",8) and r.g.HostGuardReady(r.g.pending)==1)
        return r,paint,stack,ban,dispatch,host
    end
    for _,lang in ipairs({"ru_RU","en_US"}) do
        local opt={lang=lang}
        local r,paint,stack,ban,dispatch,host=room(opt)
        local token=r.g.pending
        opt.readFail="Ban12"
        paint()
        local b=stack.created
        assert(not opt.readFail and r.g.lobby==token and r.g.HostGuardReady(token)==1)
        assert(b.HGTitle.text==(lang=="ru_RU" and "Баны активны" or "Bans active"))
        assert(r.slots[0]==10 and r.update and not b.HGOpen.disabled)
        r.update(1)
        assert(r.g.lobby==token)
        r.update(1.1)
        assert(r.g.lobby==token and r.g.HostGuardReady(token)==1)
        b.HGOpen.click()
        assert(r.overlay.HGID1.text=="76561197960265738")
        dispatch("leave")
        assert(r.g.HostGuardReady(token)==0)
        r.bans.Ban150="unreadable"
        assert(host("game",8) and not r.g.pending)
        paint()
        assert(not r.g.lobby and b.HGTitle.text==(lang=="ru_RU" and "Баны отключены" or "Bans disabled"))
        local late=r.update
        r.update(2.1)
        assert(not r.g.lobby and r.update and r.bans.Ban150=="unreadable")
        r.bans.Ban150=nil
        b.HGOpen.click()
        assert(r.g.lobby and r.g.HostGuardReady(r.g.lobby)==1 and not r.overlay.HGPanel.hidden)
        dispatch("leave")
        late(3)
        assert(not r.g.lobby and not r.update)
        assert(host("game",8))
        opt.readFail="BanOrder"
        paint()
        assert(not opt.readFail and r.g.HostGuardReady(r.g.lobby)==1)
        ban()
        assert(r.kicks==1 and r.slots[1]==11)
        dispatch("leave")
    end
    for _,op in ipairs({"ban","unban","slot","rollback","replace","kick","rejected"}) do
        local opt={}
        local r,paint,stack,ban,dispatch,host=room(opt)
        paint()
        if op=="unban" then
            stack.created.HGOpen.click()
            r.overlay.HGAction1.click()
            opt.afterWrite="Ban1"
            r.overlay.HGYes.click()
        elseif op=="replace" then
            local row=r.overlay
            stack.created.HGOpen.click();row.HGTabRecent.click();row.HGAction1.click()
            opt.player="76561197960265740"
            row.HGYes.click()
        else
            if op=="ban" or op=="rollback" then opt.afterWrite="Ban2" end
            opt.refuseRollback=op=="rollback"
            if op=="slot" then opt.slotError=1 end
            opt.kickError=op=="kick"
            opt.kickRejected=op=="rejected"
            ban()
        end
        local kicked=op=="kick" or op=="rejected"
        local saved=kicked or op=="replace" or op=="rollback"
        assert(r.kicks==(kicked and 1 or 0) and r.slots[0]==10 and r.bans.Ban1=="76561197960265738 Blocked")
        assert(r.slots[1]==(saved and 11 or 0) and (r.bans.Ban2 or "")==(saved and "76561197960265739 Guest" or ""))
        if kicked then
            assert(not r.overlay.HGPanel.hidden and r.overlay.HGNote.text:find("Бан сохранён"))
        elseif op=="rollback" then
            assert(r.overlay.HGNote.text:find("проверить сохранение"))
        elseif not saved then
            assert(r.overlay.HGNote.text:find("Не удалось сохранить"))
        end
        paint()
        assert(r.kicks==(kicked and 1 or 0))
        dispatch("leave")
        assert(host("again",8) and r.slots[0]==10 and r.slots[1]==(saved and 11 or 0))
        paint();dispatch("leave")
    end
    print("PASS list retry, isolated rooms, order fallback, ban/unban rollback, slot failure and kick error")
end
