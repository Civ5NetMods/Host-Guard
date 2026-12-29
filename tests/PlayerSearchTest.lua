do
    local id="76561197968575517"
    local author="76561198157546799"
    local function xml(account,name)
        return '<?xml version="1.0" encoding="UTF-8"?><profile>\n<steamID64>'..account..'</steamID64>\n<steamID><![CDATA['..name..']]></steamID></profile>'
    end
    for _,lang in ipairs({"ru_RU","en_US"}) do
        local ru=lang=="ru_RU"
        local opt={lang=lang,players={[0]="76561197960265744"},roster={}}
        local r=run(opt)
        assert(r.load(hostCode)("game",8))
        local dispatch=r.load(panelCode)
        local stack={CalculateSize=noop,ReprocessAnchoring=noop}
        dispatch("refresh",stack,{},function(i)return i end)
        local c=r.overlay
        local pasted,requests=0,0
        local clip=id
        local held=false
        r.g.HostGuardPasteDown=function() return held and 1 or 0 end
        r.g.HostGuardPasteProfile=function()
            pasted=pasted+1
            if not clip then return -3 end
            return 1,clip
        end
        local code,body,expected=0
        r.g.HostGuardFindProfile=function(raw)
            requests=requests+1
            assert(raw==c.HGSearchEdit.text)
            return code,body,expected
        end
        local function set(raw)
            c.HGSearchEdit:SetText(raw)
            c.HGSearchEdit.changed()
            assert(c.HGResult.hidden and c.HGSearchBan.hidden)
        end
        local function result(value,nick)
            set(value)
            code,body,expected=1,xml(value,nick),value
            c.HGFind.click()
            assert(not c.HGResult.hidden and c.HGResultID.text==value)
        end
        stack.created.HGOpen.click()
        assert(not c.HGAdd.hidden and c.HGAddText.text==(ru and "+ Добавить" or "+ Add"))
        c.HGTabRecent.click()
        assert(c.HGAdd.hidden)
        c.HGTabBans.click()
        c.HGAdd.click()
        assert(c.HGPanel.hidden and not c.HGSearch.hidden and c.HGSearchEdit.focus)
        assert(c.HGSearchTitle.text==(ru and "Добавить в чёрный список" or "Add to ban list"))
        assert(c.HGPasteText.text==(ru and "Вставить" or "Paste"))
        assert(c.HGFindText.text==(ru and "Найти" or "Find"))
        assert(c.HGSearchCancelText.text==(ru and "Отмена" or "Cancel"))
        assert(c.HGSearchBanText.text==(ru and "Забанить" or "Ban") and c.HGSearchBan.hidden)
        c.HGFind.click()
        assert(requests==0 and pasted==0)
        dispatch("input",1,86)
        assert(pasted==0)
        opt.ctrl=true
        held=true
        dispatch("input",1,ru and 1084 or 86)
        r.update(0.01)
        dispatch("input",1,86)
        held=false
        dispatch("input",2,86)
        assert(pasted==1 and c.HGSearchEdit.text==id and requests==0)
        dispatch("input",1,13)
        assert(r.update and c.HGFind.disabled and requests==1)
        set("another")
        code,body,expected=1,xml(id,"Previous"),id
        r.update(0.2)
        assert(c.HGResult.hidden and r.update and requests==1)
        -- Focused edit consumes both events. Process once even on short frames.
        held=true
        r.update(0.01)
        r.update(0.01)
        assert(pasted==2 and c.HGSearchEdit.text==id and requests==1)
        held=false
        r.update(0.01)
        clip=nil
        c.HGPaste.click()
        assert(c.HGResult.hidden and c.HGSearchStatus.text:find("SteamID64",1,true))
        clip="https://steamcommunity.com/id/Example"
        c.HGPaste.click()
        assert(c.HGSearchEdit.text==clip and requests==1)
        code=0
        c.HGFind.click()
        local oldTick=r.update
        dispatch("input",1,27)
        assert(c.HGSearch.hidden and not c.HGPanel.hidden)
        oldTick(0.2)
        assert(not r.update and requests==2)
        dispatch("input",1,86)
        assert(pasted==4)
        c.HGAdd.click()
        assert(c.HGSearchEdit.text=="")
        set(id)
        code=0
        c.HGFind.click()
        r.update(17)
        assert(c.HGSearchBan.hidden and r.update and not c.HGFind.disabled)
        for _,failure in ipairs({-3,-2,-1}) do
            code=failure
            c.HGFind.click()
            assert(c.HGSearchStatus.text~="" and c.HGSearchBan.hidden)
        end
        code=1
        body="<response><error><![CDATA[The specified profile could not be found.]]></error></response>"
        c.HGFind.click()
        assert(c.HGSearchStatus.text==(ru and "Игрок не найден." or "Player not found."))
        for _,bad in ipairs({"<html>error</html>",xml(author,"Other"),xml(id,""),xml("1","Bad"),"<profile>"}) do
            body=bad
            c.HGFind.click()
            assert(c.HGSearchBan.hidden and c.HGResult.hidden and c.HGSearchStatus.text~="")
        end
        result(opt.players[0],"Self")
        assert(c.HGSearchBan.hidden)
        opt.localSteamResult=16
        c.HGFind.click()
        assert(c.HGSearchBan.hidden and c.HGSearchStatus.text==(ru and "Нельзя забанить себя." or "You cannot ban yourself."))
        opt.localSteamResult=0
        result("76561197960265738","Already on the list")
        assert(c.HGSearchBan.hidden)
        result(author,"Author")
        c.HGSearchBan.click()
        assert(not c.HGDialog.hidden and c.HGNo.hidden)
        c.HGYes.click()
        assert(r.writes==0 and not c.HGPanel.hidden)
        c.HGAdd.click()
        result(id,"Test")
        c.HGSearchEdit:SetText("changed without callback")
        c.HGSearchBan.click()
        assert(r.writes==0 and c.HGSearchBan.hidden)
        set(id)
        code=0
        c.HGFind.click()
        code,body,expected=1,xml(id,"  Гость [A]  "),id
        r.update(0.2)
        assert(r.update and not c.HGSearchBan.hidden and c.HGResultName.text=="Гость  A")
        c.HGResultLink.click()
        assert(r.opened==id and r.writes==0)
        c.HGSearchCancel.click()
        assert(c.HGSearch.hidden and not c.HGPanel.hidden and r.writes==0)
        c.HGAdd.click()
        opt.localSteamResult=-1
        result(id,"Example")
        assert(not c.HGSearchBan.hidden and c.HGSearchBanText.text==(ru and "Забанить" or "Ban"))
        c.HGSearchBan.click()
        assert(r.writes==1 and r.orderWrites==1 and r.bans.Ban2==id.." Example" and r.slots[1]==8309789 and r.kicks==0)
        assert(c.HGSearch.hidden and not c.HGPanel.hidden and c.HGID1.text==id)
        c.HGAction1.click()
        c.HGYes.click()
        assert(r.bans.Ban2=="" and r.slots[1]==0)
        opt.roster={{playerID=1}}
        opt.players[1]=id
        c.HGAdd.click()
        result(id,"Online")
        c.HGSearchBan.click()
        assert(r.kicks==1 and r.bans.Ban2==id.." Online" and c.HGID1.text==id)
        c.HGAdd.click()
        set(id)
        code=0
        c.HGFind.click()
        dispatch("leave")
        assert(not r.update and c.HGSearch.hidden)
    end
    print("PASS RU/EN manual Steam ban, numeric local Steam result, Ctrl+V with and without KeyDown, stale response, no automatic writes, exact account, confirmation, kick, unban")
end
