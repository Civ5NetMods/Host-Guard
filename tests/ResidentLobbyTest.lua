-- Simulate the loader disabling a resident entry between two lobbies.
-- Use the same screen objects on re-entry so stale UI cannot hide behind a reload.
do
    local r=run()
    local entry=r.slot.items.HostGuard
    local menu=r.ui
    r.g.C5MLCanToggle=function()return (r.g.lobby or r.g.pending) and 0 or 1 end
    local function toggle()
        menu.C5MLOpen.click()
        menu.C5MLToggle1.click()
        menu.C5MLClose.click()
    end
    local host,dispatch=r.load(hostCode),r.load(panelCode)
    local stack={CalculateSize=noop,ReprocessAnchoring=noop}
    local rows={{Root={}}}
    local function paint()
        dispatch("refresh",stack,rows,function(i)return i end)
        dispatch("slot",rows[1],1)
    end
    local calls=0
    r.g.HostGuardAliases=function()calls=calls+1;return 0 end
    local original=r.bans.Ban1
    assert(host("first",8))
    paint()
    local token=r.g.lobby
    toggle()
    assert(entry.enabled and entry.next==false and not menu.C5MLApply.hidden)
    toggle()
    assert(entry.enabled and menu.C5MLApply.hidden)
    local row=rows[1].Root.created
    local open=stack.created.HGOpen
    assert(r.g.HostGuardReady(token)==1 and not open.hidden)
    row.HGInfo.enter()
    row.HGInfo.click(row.HGInfo.void)
    local late=r.update
    assert(late and calls==1 and not r.overlay.HGProfile.hidden)
    local writes=r.nameWrites
    dispatch("leave")
    assert(not r.g.lobby and not r.g.pending and r.g.HostGuardReady(token)==0)
    assert(not r.update and r.overlay.HGProfile.hidden and r.overlay.HGOverlay.hidden)
    toggle()
    assert(entry.state=="off" and not entry.enabled and entry.paused and entry.module==r.g)
    assert(r.prefs.Enabled_HostGuard=="0" and menu.C5MLApply.hidden)
    r.reload()
    assert(host("disabled",8))
    paint()
    assert(not r.g.pending and not r.g.lobby)
    assert(open.hidden and row.HGBan.hidden and row.HGInfo.hidden and row.HGInfoGlow.hidden,
        "Host Guard controls survived leave")
    late(1)
    r.disconnected(1)
    row.HGBan.click(row.HGBan.void)
    r.overlay.HGYes.click()
    row.HGInfo.click(row.HGInfo.void)
    assert(r.kicks==0 and calls==1 and r.nameWrites==writes and r.writes==0)
    toggle()
    assert(entry.state=="ready" and entry.enabled and not entry.paused and entry.module==r.g)
    assert(r.prefs.Enabled_HostGuard=="1" and menu.C5MLApply.hidden)
    assert(host("again",8))
    paint()
    assert(r.g.lobby~=token and r.g.HostGuardReady(r.g.lobby)==1 and r.slots[0]==10)
    assert(r.loads==1 and r.children==2 and r.created==2)
    assert(not open.hidden and not row.HGBan.hidden and not row.HGInfo.hidden)
    open.click()
    assert(not r.overlay.HGPanel.hidden and r.overlay.HGID1.text=="76561197960265738")
    assert(r.bans.Ban1==original and r.writes==0)
    dispatch("leave")
    r.g.C5MLCanToggle=function()error("not ready")end
    toggle()
    assert(entry.enabled and entry.next==false and not menu.C5MLApply.hidden)
    print("PASS resident module, leave, late profile callback, inactive room and re-enable")
end
