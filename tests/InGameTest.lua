do
    local function signal()
        local callbacks={}
        return {Add=function(f)callbacks[f]=true end,Remove=function(f)callbacks[f]=nil end,
            send=function(pid)for f in pairs(callbacks) do f(pid) end end,empty=function()return not next(callbacks)end}
    end
    for _,ru in ipairs({true,false}) do
        local one,two="76561197960265739","76561197960265740"
        local opt={lang=ru and "ru_RU" or "en_US",players={[1]=one,[2]=two},roster={{playerID=1},{playerID=2}}}
        local r=run(opt)
        local entry=r.slot.items.HostGuard
        local host=r.load(hostCode)
        local function lobbyScreen()
            assert(host("game",8))
            local dispatch=r.load(panelCode)
            local stack={CalculateSize=noop,ReprocessAnchoring=noop}
            local rows={{Root={}},{Root={}}}
            dispatch("refresh",stack,rows,function(i)return i end)
            dispatch("slot",rows[1],1)
            dispatch("slot",rows[2],2)
            return dispatch,stack,rows
        end
        local lobby,stack,rows=lobbyScreen()
        for i=1,55 do
            opt.players[1]="76561197960266"..string.format("%03d",i)
            lobby("slot",rows[1],1)
        end
        opt.players[1]=one
        lobby("leave")
        r.reload()
        lobby,stack,rows=lobbyScreen()
        assert(#entry.hgRecent==57)
        lobby("beforeLaunch",noop)
        lobby("leave")
        local human={[0]=true,[1]=true,[2]=true}
        local kicked,hosting,noSteam=false,true,false
        local disconnected,update=signal(),signal()
        local alerts={}
        local function play()
            local ctx,ui,score={},{},{}
            local function build(pid)
                score[pid]={HostBox={}}
            end
            for i=0,3 do build(i) end
            function ctx:BuildInstanceForControl(kind,b,parent)
                assert(kind=="HGScoreButton")
                b.HGHammer=control()
                b.HGHammerIcon=control()
                parent.hammer=b
            end
            for id in gameXml:gmatch('ID="(HG%w+)"') do ui[id]=control() end
            local link={entry=entry,kind="InGame",playerRows=function()return score end}
            local env={ContextPtr=ctx,Controls=ui,GameDefines={MAX_MAJOR_CIVS=4},
                PopupPriority={[key.."_attach"]=link},Mouse={eLClick=1},
                Locale={GetCurrentLanguage=function()return opt.lang end,ConvertTextKey=function(t)return t end},
                Game={IsNetworkMultiPlayer=function()return true end,GetActivePlayer=function()return 0 end},
                Matchmaking={IsHost=function()return hosting end,GetHostID=function()return 0 end,
                    KickPlayer=function()error("must not kick")end},
                PreGame={IsInternetGame=function()return true end},
                Network={IsPlayerKicked=function()return kicked end,IsDedicatedServer=function()return false end,
                    IsPlayerConnected=function(pid)return human[pid] end},
                Steam={GetPlayerSteamID=function(pid)if not noSteam then return {ID=opt.players[pid]} end end},
                GameInfo={Civilizations={[1]={ShortDescription="Greece"},[2]={ShortDescription="India"}}},
                Events={MultiplayerGamePlayerDisconnected=disconnected,MultiplayerGamePlayerUpdated=update,
                    GameplayAlertMessage=function(text)alerts[#alerts+1]=text end},
                Modding={OpenUserData=function(db,v)
                    assert(db=="Civ5HostGuard" and v==1)
                    return {GetValue=function(k)return r.bans[k]end,
                        SetValue=function(k,value)if not opt.readonly then r.bans[k]=value end end}
                end},Players={}}
            for i=1,2 do
                local pid=i
                env.Players[i]={IsHuman=function()return true end,IsObserver=function()return false end,
                    GetNickName=function()return "Guest" end,GetCivilizationType=function()return pid end}
            end
            r.load(session,setmetatable(env,{__index=_G}))
            link.events.loaded()
            return link.events,ui,score
        end
        noSteam=true
        local ev,c,s=play()
        local b=s[1].HostBox.hammer
        assert(not s[0].HostBox.hammer and not s[3].HostBox.hammer)
        assert(b.HGHammerIcon.text=="[ICON_PRODUCTION]" and not b.HGHammer.hidden and b.HGHammer.tip~="")
        b.HGHammer.click()
        assert(c.HGPrompt.hidden==false and c.HGPromptPlayer.text=="Guest  ·  Greece")
        assert(c.HGAcceptText.text==(ru and "Забанить" or "Ban") and c.HGDeclineText.text==(ru and "Отмена" or "Cancel"))
        c.HGDecline.click()
        assert(not r.bans.Ban2)
        noSteam=false
        b.HGHammer.click()
        opt.players[1]=two
        c.HGAccept.click()
        assert(not r.bans.Ban2)
        opt.players[1]=one
        update.send()
        opt.readonly=true
        b.HGHammer.click()
        c.HGAccept.click()
        assert(not r.bans.Ban2)
        opt.readonly=false
        b.HGHammer.click()
        c.HGAccept.click()
        assert(r.bans.Ban2==one.." Guest" and r.slots[1]==0 and r.kicks==0)
        b.HGHammer.click()
        c.HGAccept.click()
        assert(not r.bans.Ban3)
        human[1]=false
        disconnected.send(1)
        disconnected.send(2)
        assert(not c.HGPrompt.hidden and c.HGPromptPlayer.text=="Guest  ·  Greece")
        assert(c.HGAcceptText.text==(ru and "Да" or "Yes") and c.HGDeclineText.text==(ru and "Нет" or "No"))
        assert(c.HGPromptTitle.text==(ru and "Пометить как ливера?" or "Mark as a leaver?"))
        c.HGAccept.click()
        assert(entry.hgIndex[one].leaver and not entry.hgIndex[two].leaver)
        ev.unload()
        assert(disconnected.empty() and update.empty())
        ev,c,s=play()
        disconnected.send(2)
        assert(not c.HGPromptTitle.text)
        ev.unload()
        human[1]=true
        lobby,stack,rows=lobbyScreen()
        assert(r.slots[1]==11 and #entry.hgRecent==57)
        stack.created.HGOpen.click()
        local ui=r.overlay
        ui.HGToggle.click()
        for i=1,9 do ui.HGNext.click() end
        assert(ui.HGID3.text==one and ui.HGLeaver3.hidden==false)
        assert(ui.HGActionText3.text==(ru and "Разбанить" or "Unban"))
        assert(ui.HGLeaverText3.text==(ru and "Ливер" or "Leaver"))
        ui.HGAction3.click()
        ui.HGYes.click()
        assert(r.bans.Ban2=="" and r.slots[1]==0 and r.kicks==0)
        lobby("beforeLaunch",noop)
        lobby("leave")
        ev,c,s=play()
        kicked=true
        disconnected.send(1)
        assert(not c.HGPromptTitle.text)
        kicked=false
        disconnected.send(2)
        assert(c.HGPromptPlayer.text=="Guest  ·  India")
        c.HGDecline.click()
        assert(not entry.hgIndex[two].leaver)
        hosting=false
        ev.hostChanged()
        assert(s[2].HostBox.hammer.HGHammer.hidden and disconnected.empty())
        ev.unload()
        assert(not run().slot.items.HostGuard.hgRecent)
    end
    print("PASS session history, future ban without kick, reconnect safety, first leaver, migration, RU/EN")
end
