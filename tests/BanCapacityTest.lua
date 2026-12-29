-- Use a synthetic database. Keep every SteamID as a string.
do
    local function id(i) return "765611979602"..tostring(65728+i) end
    local function sample(count)
        local opt={player=id(count+1)}
        local r=run(opt)
        for i=1,count do r.bans["Ban"..i]=id(i).." Guest" end
        return r,opt
    end
    local function start(r,host)
        assert(r.load(host)("test",8) and r.g.pending)
        assert(r.slots[1023]~=nil and r.slots[1024]==nil)
        local dispatch=r.load(panelCode)
        local stack={CalculateSize=noop,ReprocessAnchoring=noop}
        local row={Root={}}
        dispatch("refresh",stack,{row},function(i)return i end)
        dispatch("slot",row,1)
        local button=row.Root.created.HGBan
        local function ban()
            button.click(button.void)
            r.overlay.HGYes.click()
        end
        return dispatch,ban,stack.created.HGOpen.click
    end
    local old=sample(256)
    local room,ban=start(old,hostCode)
    assert(old.slots[255]==256 and old.slots[256]==0 and old.slots[1023]==0)
    ban()
    assert(old.bans.Ban256==id(256).." Guest" and old.bans.Ban257==id(257).." Guest")
    assert(old.slots[256]==257 and old.kicks==1 and old.writes==1 and old.orderWrites==1)
    room("leave")
    local full,opt=sample(1023)
    local dispatch,add=start(full,hostCode)
    add()
    assert(full.slots[1023]==1024 and full.bans.Ban1024==id(1024).." Guest")
    opt.player=id(1025)
    add()
    local ui=full.overlay
    assert(full.writes==1 and full.orderWrites==1 and full.kicks==1 and not full.bans.Ban1025)
    assert(not ui.HGPanel.hidden and ui.HGNote.text:find("1024",1,true))
    assert(ui.HGHeading.text:find(" · 1024$"))
    assert(ui.HGPage.text=="1 / 171" and ui.HGID1.text==id(1024))
    full.g.HostGuardFindProfile=function()
        return 1,"<profile><steamID64>"..id(1026).."</steamID64><steamID><![CDATA[Other]]></steamID></profile>",id(1026)
    end
    ui.HGAdd.click()
    ui.HGSearchEdit:SetText(id(1026))
    ui.HGFind.click()
    assert(ui.HGSearchBan.hidden and ui.HGSearchStatus.text:find("1024",1,true))
    ui.HGSearchCancel.click()
    assert(full.writes==1 and full.orderWrites==1 and full.kicks==1)
    for p=2,171 do ui.HGNext.click() end
    assert(ui.HGPage.text=="171 / 171" and ui.HGNext.disabled and ui.HGRow5.hidden)
    assert(ui.HGID4.text==id(1023))
    ui.HGIDLink4.click()
    assert(full.opened==id(1023))
    ui.HGAction4.click()
    ui.HGYes.click()
    assert(full.slots[1022]==0 and full.bans.Ban1023=="" and full.kicks==1)
    ui.HGClose.click()
    add()
    assert(full.bans.Ban1023==id(1025).." Guest" and full.slots[1022]==1025 and full.kicks==2)
    assert(full.writes==3 and full.orderWrites==3)
    dispatch("leave")
    local again=sample(0)
    for k,v in pairs(full.bans) do again.bans[k]=v end
    local nextRoom,_,open=start(again,hostCode)
    open()
    assert(again.overlay.HGID1.text==id(1025) and again.overlay.HGID2.text==id(1024))
    assert(again.overlay.HGID3.text==id(1) and again.writes==0 and again.orderWrites==0)
    nextRoom("leave")
    local saved=sample(1)
    saved.bans.Ban1024=full.bans.Ban1023
    saved.bans.BanOrder="slots:1,1,7,9999"
    local restored,_,show=start(saved,savedCode)
    assert(saved.slots[0]==1 and saved.slots[256]==0 and saved.slots[1023]==1025)
    show()
    assert(saved.overlay.HGID2.text==id(1025) and saved.overlay.HGRow3.hidden)
    restored("leave")
    print("PASS capacity 256->257, 1024, overflow, last page, removal, newest first after reuse and reload, sparse saved game")
end
