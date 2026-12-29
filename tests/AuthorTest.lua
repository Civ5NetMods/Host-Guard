do
    local id="76561198157546799"
    local warning="Ошибка. Вы пытаетесь забанить автора данного мода."
    for _,hostSource in ipairs({hostCode,savedCode}) do
        local opt={player=id}
        local r=run(opt)
        r.bans.Ban2=id.." Author"
        r.bans.Ban3=id
        r.bans.Ban256=id.." Manual"
        assert(r.load(hostSource)("test",8) and r.published)
        assert(r.slots[0]==10 and r.slots[1]==0 and r.slots[2]==0 and r.slots[255]==0)
        local dispatch=r.load(panelCode)
        local stack={CalculateSize=noop,ReprocessAnchoring=noop}
        local rows={{Root={}}}
        dispatch("refresh",stack,rows,function(i)return i end)
        dispatch("slot",rows[1],1)
        assert(stack.created.HGOpen.tip=="Host Guard • Фильтр подключён.",stack.created.HGOpen.tip)
        local ui=r.overlay
        local btn=rows[1].Root.created.HGBan
        local function unchanged()
            assert(r.writes==0 and r.kicks==0 and r.bans.Ban2==id.." Author" and r.bans.Ban3==id and r.bans.Ban256==id.." Manual")
            assert(r.slots[0]==10 and r.slots[1]==0 and r.slots[2]==0 and r.slots[255]==0)
        end
        local function denied()
            assert(not ui.HGDialog.hidden and ui.HGExplanation.text==warning and ui.HGSteam.text=="SteamID  "..id)
            assert(ui.HGYesText.text=="Закрыть" and ui.HGNo.hidden)
            assert(ui.HGYes.x==165 and ui.HGYes.y==200)
            ui.HGYes.click()
            unchanged()
        end
        unchanged()
        btn.click(btn.void)
        denied()
        assert(ui.HGOverlay.hidden)
        stack.created.HGOpen.click()
        assert(ui.HGID1.text=="76561197960265738" and ui.HGRow2.hidden)
        ui.HGTabRecent.click()
        assert(ui.HGID1.text==id)
        opt.player="76561198157546800"
        ui.HGAction1.click()
        denied()
        assert(not ui.HGPanel.hidden)
        ui.HGClose.click()
        dispatch("reset")
        dispatch("refresh",stack,rows,function(i)return i end)
        unchanged()
        dispatch("leave")
    end
    for _,guest in ipairs({"76561198157546798","76561198157546800"}) do
        local opt={player=id}
        local r=run(opt)
        assert(r.load(hostCode)("test",8))
        local dispatch=r.load(panelCode)
        local stack={CalculateSize=noop,ReprocessAnchoring=noop}
        local rows={{Root={}}}
        dispatch("refresh",stack,rows,function(i)return i end)
        dispatch("slot",rows[1],1)
        local ui=r.overlay
        local btn=rows[1].Root.created.HGBan
        btn.click(btn.void)
        assert(dispatch("input",1,27) and ui.HGOverlay.hidden)
        opt.player=guest
        dispatch("slot",rows[1],1)
        btn.click(btn.void)
        assert(not ui.HGNo.hidden and ui.HGYesText.text=="Забанить")
        assert(ui.HGYes.x==280 and ui.HGYes.y==200)
        ui.HGYes.click()
        assert(r.kicks==1 and r.writes==1 and r.orderWrites==1 and r.bans.Ban2==guest.." Guest" and r.slots[1]~=0)
        stack.created.HGOpen.click()
        assert(ui.HGID1.text==guest)
        ui.HGAction1.click()
        assert(not ui.HGNo.hidden and ui.HGYesText.text=="Разбанить")
        assert(ui.HGYes.x==280 and ui.HGYes.y==200)
        ui.HGYes.click()
        assert(r.bans.Ban2=="" and r.slots[1]==0 and r.kicks==1)
        dispatch("leave")
    end
    print("PASS author, centered close, ban/unban positions, recent, manual rows, no writes, nearby IDs")
end
