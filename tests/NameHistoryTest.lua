do
    local id="76561198157546798"
    local other="76561198157546799"
    local saved={}
    local function join(steam,name,db,readonly)
        local opt={player=steam,playerName=name,nameDB=db or saved,readonly=readonly}
        local r=run(opt)
        assert(r.load(hostCode)("test",8))
        local dispatch=r.load(panelCode)
        local stack={CalculateSize=noop,ReprocessAnchoring=noop}
        local rows={{Root={}}}
        local function paint()
            dispatch("refresh",stack,rows,function(i)return i end)
            dispatch("slot",rows[1],1)
        end
        local fetches=0
        local status,body=0,nil
        r.g.HostGuardAliases=function(requested)
            assert(requested==steam)
            fetches=fetches+1
            return status,body
        end
        paint()
        assert(fetches==0)
        local card=r.overlay
        local function check()
            local b=rows[1].Root.created.HGInfo
            b.click(1)
            assert(card.HGProfileOtherText.text=="Предыдущие ники" and not card.HGProfileOtherText.hidden)
            assert(card.HGProfileID.text==steam)
            assert(card.HGAliases.text=="Загружаем ники из Steam…")
        end
        local function answer(s,b,expected)
            status,body=s,b
            r.update(0.20)
            assert(not r.update and card.HGAliases.text==expected,card.HGAliases.text)
            assert(r.writes==0 and r.kicks==0)
        end
        return {r=r,ui=card,paint=paint,check=check,answer=answer,
          leave=function()dispatch("leave")end,opt=opt,
          disconnected=function()opt.roster={};r.disconnected(1)end}
    end
    local a=join(id,"007")
    assert(saved["Names_"..id]=="HG1\n007")
    for i=1,100 do a.paint() end
    assert(a.r.nameWrites==1)
    a.opt.playerName="О'Брайен, II"
    a.paint()
    assert(a.r.nameWrites==2)
    a.leave()
    local b=join(id,"New")
    b.check()
    b.answer(1,[==[ [{"newname":"New"},{"newname":"007"},{"newname":"Another"},{"newname":"Another"},{"newname":"Ёж"}] ]==],
        "007, Another, Ёж, О'Брайен, II")
    assert(b.r.nameWrites==2 and saved["Names_"..id]=="HG1\n007\nО'Брайен, II\nNew\nAnother\nЁж")
    b.leave()
    local c=join(id,"New")
    c.check()
    c.answer(1,"[]","007, О'Брайен, II, Another, Ёж")
    assert(c.r.nameWrites==0)
    c.leave()
    local d=join(id,"Another")
    d.check()
    d.answer(-1,nil,"007, О'Брайен, II, New, Ёж")
    assert(d.ui.HGProfileTip.text:find("Локальная история"))
    d.leave()
    local e=join(other,"New")
    e.check()
    e.answer(1,"[]","Отсутствуют")
    assert(saved["Names_"..other]=="HG1\nNew")
    e.leave()
    local f=join(id,"New")
    f.check()
    f.disconnected()
    f.r.g.HostGuardCachedAliases=function(steam)
        assert(steam==id)
        return 1,'[{"newname":"Late"}]'
    end
    f.r.update(0.2)
    assert(f.ui.HGProfile.hidden and saved["Names_"..id]:match("\nLate$"))
    f.leave()
    local bad={["Names_"..id]="other version"}
    local h=join(id,"New",bad)
    h.check()
    h.answer(1,'[{"newname":"Test"}]',"Test")
    assert(h.ui.HGProfileTip.text:find("памяти") and bad["Names_"..id]=="other version")
    h.leave()
    local locked={}
    local ro=join(id,"New",locked,true)
    ro.check()
    ro.answer(1,'[{"newname":"Test"}]',"Test")
    assert(not next(locked) and ro.ui.HGProfileTip.text:find("памяти"))
    ro.leave()
    print("PASS persistent names, multiple lobbies, rename, no write on repaint, deduplication, delayed answers, storage errors")
end
