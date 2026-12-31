do
    local function signal()
        local callbacks={}
        return {Add=function(f)callbacks[f]=true end,Remove=function(f)callbacks[f]=nil end,
            send=function(pid)for f in pairs(callbacks) do f(pid) end end,empty=function()return not next(callbacks)end}
    end
    for _,ru in ipairs({true,false}) do
        local one,two="76561197960265739","76561197960265740"
        local opt={lang=ru and "ru_RU" or "en_US",players={[1]=one,[2]=two},roster={{playerID=1},{playerID=2}}}
        opt.liveList=true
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
        local disconnected,update,joining,joined=signal(),signal(),signal(),signal()
        local hot,removed,swap={},{}
        local alerts={}
        local function play(failTexture)
            local ctx,ui,score={},{},{}
            local function build(pid)
                score[pid]={HostBox={}}
            end
            for i=0,3 do build(i) end
            function ctx:BuildInstanceForControl(kind,b,parent)
                assert(kind=="HGScoreButton")
                b.HGScoreBan=control()
                b.HGScoreIcon,b.HGScoreFallback,b.HGScoreGlow=control(),control(),control()
                function b.HGScoreBan:RegisterCallback(event,fn)
                    if event==1 then self.click=fn
                    elseif event==3 then self.enter=fn
                    elseif event==4 then self.exit=fn
                    else error("unexpected mouse event") end
                end
                function b.HGScoreIcon:SetTexture(path)
                    assert(path=="host-guard-test.dds")
                    return not failTexture
                end
                function b.HGScoreIcon:SetTextureOffsetVal(x,y)
                    assert((x==0 or x==32) and y==0)
                    self.frame=x
                end
                parent.banButton=b
            end
            for id in gameXml:gmatch('ID="(HG%w+)"') do ui[id]=control() end
            local link={entry=entry,kind="InGame",playerRows=function()return score end}
            local env={ContextPtr=ctx,Controls=ui,GameDefines={MAX_MAJOR_CIVS=4},
                PopupPriority={[key.."_attach"]=link},Mouse={eLClick=1,eMouseEnter=3,eMouseExit=4},
                Locale={GetCurrentLanguage=function()return opt.lang end,ConvertTextKey=function(t)return t end},
                Game={IsNetworkMultiPlayer=function()return true end,GetActivePlayer=function()return 0 end},
                Matchmaking={IsHost=function()return hosting end,GetHostID=function()return 0 end,
                    KickPlayer=function(pid)
                        removed[#removed+1]=pid
                        return not opt.refuseKick
                    end},
                PreGame={IsInternetGame=function()return true end},
                Network={IsPlayerKicked=function()return kicked end,IsDedicatedServer=function()return false end,
                    IsPlayerConnected=function(pid)return human[pid] end,
                    IsPlayerHotJoining=function(pid)return hot[pid] end},
                Steam={GetPlayerSteamID=function(pid)
                    if swap and pid==1 then local old=opt.players[pid];opt.players[pid]=swap;swap=nil;return {ID=old} end
                    if noSteam~=true and noSteam~=pid then return {ID=opt.players[pid]} end
                end},
                GameInfo={Civilizations={[1]={ShortDescription="Greece"},[2]={ShortDescription="India"}}},
                Events={MultiplayerGamePlayerDisconnected=disconnected,MultiplayerGamePlayerUpdated=update,
                    MultiplayerHotJoinStarted=joining,MultiplayerHotJoinCompleted=joined,
                    GameplayAlertMessage=function(text)alerts[#alerts+1]=text end},
                Modding={OpenUserData=function(db,v)
                    assert(db=="Civ5HostGuard" and v==1)
                    return {GetValue=function(k)
                            if opt.readFail==k then opt.readFail=nil;error("test read") end
                            return r.bans[k]
                        end,
                        SetValue=function(k,value)
                            if not opt.readonly then r.bans[k]=value end
                            if opt.afterWrite==k then opt.afterWrite=nil;opt.readFail=k end
                        end}
                end},Players={}}
            for i=1,2 do
                local pid=i
                env.Players[i]={IsHuman=function()return true end,IsObserver=function()return false end,
                    GetNickName=function()return "Guest" end,GetCivilizationType=function()return pid end}
            end
            local reads=0
            entry.module.HostGuardUIAtlas=function()
                reads=reads+1
                return "host-guard-test.dds"
            end
            r.load(session,setmetatable(env,{__index=_G}))
            link.events.loaded()
            assert(not hosting or reads==(r.bans.ShowGameBans=="0" and 0 or 1))
            return link.events,ui,score
        end
        noSteam=true
        local ev,c,s=play()
        local b=s[1].HostBox.banButton
        assert(not s[0].HostBox.banButton and not s[3].HostBox.banButton)
        assert(not b.HGScoreBan.hidden and b.HGScoreBan.tip and #b.HGScoreBan.tip>0)
        assert(not b.HGScoreIcon.hidden and b.HGScoreFallback.hidden and b.HGScoreIcon.frame==0)
        b.HGScoreBan.enter()
        update.send()
        assert(b.HGScoreIcon.frame==32 and s[2].HostBox.banButton.HGScoreIcon.frame==0)
        b.HGScoreBan.exit()
        assert(b.HGScoreIcon.frame==0)
        b.HGScoreBan.click()
        assert(c.HGPrompt.hidden==false and c.HGPromptPlayer.text=="Guest  ·  Greece")
        assert(c.HGRightText.text==(ru and "Забанить" or "Ban") and c.HGLeftText.text==(ru and "Отмена" or "Cancel"))
        c.HGLeft.click()
        assert(not r.bans.Ban2)
        noSteam=false
        b.HGScoreBan.click()
        opt.players[1]=two
        c.HGRight.click()
        assert(not r.bans.Ban2)
        opt.players[1]=one
        update.send()
        opt.readonly=true
        b.HGScoreBan.click()
        c.HGRight.click()
        assert(not r.bans.Ban2)
        opt.readonly=false
        b.HGScoreBan.click()
        c.HGRight.click()
        assert(r.bans.Ban2==one.." Guest" and r.slots[1]==11 and r.kicks==0)
        update.send()
        assert(#removed==0)
        b.HGScoreBan.click()
        c.HGRight.click()
        assert(not r.bans.Ban3)
        b.HGScoreBan.enter()
        human[1]=false
        disconnected.send(1)
        assert(b.HGScoreIcon.frame==0 and b.HGScoreBan.hidden)
        disconnected.send(2)
        assert(not c.HGPrompt.hidden and c.HGPromptPlayer.text=="Guest  ·  Greece")
        assert(c.HGLeftText.text==(ru and "Да" or "Yes") and c.HGRightText.text==(ru and "Нет" or "No"))
        assert(c.HGPromptTitle.text==(ru and "Пометить как ливера?" or "Mark as a leaver?"))
        c.HGLeft.click()
        assert(r.bans.Leavers=="HG1\n"..one.." Guest\n")
        ev.unload()
        assert(disconnected.empty() and update.empty() and joining.empty() and joined.empty())
        -- New loader, fresh recent list, only the saved user data carried over.
        do
            local opts={lang=opt.lang,roster={},player=one,playerName="Renamed"}
            local restart=run(opts)
            for k,value in pairs(r.bans) do restart.bans[k]=value end
            local chat={}
            restart.network.SendChat=function(msg)chat[#chat+1]=msg end
            assert(restart.load(hostCode)("game",8))
            local panel=restart.load(panelCode)
            local bar={CalculateSize=noop,ReprocessAnchoring=noop}
            local slots={{Root={}}}
            local function refresh()panel("refresh",bar,slots,function(i)return i end)end
            refresh()
            local view=restart.overlay
            bar.created.HGOpen.click()
            view.HGTabRecent.click()
            assert(not view.HGEmpty.hidden)
            view.HGTabLeavers.click()
            assert(view.HGID1.text==one and view.HGName1.text=="Guest" and view.HGRow2.hidden)
            assert(view.HGUnmarkText1.text==(ru and "Снять метку" or "Unmark"))
            assert(view.HGActionText1.text==(ru and "Разбанить" or "Unban"))
            opts.roster={{playerID=1}}
            refresh()
            restart.update(0.5)
            restart.update(0.5)
            assert(#chat==1 and chat[1]:find("Renamed"))
            view.HGTabRecent.click()
            assert(not view.HGLeaver1.hidden and view.HGUnmark1.hidden)
            view.HGTabLeavers.click()
            assert(view.HGName1.text=="Renamed")
            view.HGUnmark1.click()
            assert(view.HGQuestion.text==(ru and "Снять метку «Ливер»?" or "Remove the leaver mark?"))
            view.HGYes.click()
            assert(not view.HGEmpty.hidden and view.HGRow1.hidden and restart.bans.Leavers=="HG1\n")
            assert(restart.bans.Ban2==r.bans.Ban2 and restart.slots[1]==11 and restart.kicks==0)
            view.HGTabRecent.click()
            assert(view.HGLeaver1.hidden and view.HGID1.text==one)
            panel("leave")
            assert(restart.load(hostCode)("next room",8))
            refresh()
            assert(not restart.update and #chat==1)
            panel("leave")
        end
        ev,c,s=play(true)
        local fallback=s[2].HostBox.banButton
        assert(fallback.HGScoreIcon.hidden and not fallback.HGScoreFallback.hidden)
        fallback.HGScoreBan.enter()
        assert(not fallback.HGScoreGlow.hidden)
        fallback.HGScoreBan.exit()
        assert(fallback.HGScoreGlow.hidden)
        disconnected.send(2)
        assert(not c.HGPromptTitle.text)
        ev.unload()
        human[1]=true
        lobby,stack,rows=lobbyScreen()
        assert(r.slots[1]==11 and #entry.hgRecent==57)
        stack.created.HGOpen.click()
        local ui=r.overlay
        ui.HGTabLeavers.click()
        assert(ui.HGHeading.text==(ru and "Ливеры · 1" or "Leavers · 1"))
        assert(ui.HGID1.text==one and ui.HGRow2.hidden and ui.HGAdd.hidden)
        ui.HGTabRecent.click()
        assert(ui.HGHeading.text==(ru and "Недавние игроки · 57" or "Recent players · 57"))
        for i=1,9 do ui.HGNext.click() end
        assert(ui.HGID3.text==one and ui.HGLeaver3.hidden==false)
        ui.HGSettingsOpen.click()
        assert(not ui.HGSettings.hidden and lobby("input",1,27))
        assert(ui.HGSettings.hidden and not ui.HGPanel.hidden and ui.HGPage.text=="10 / 10")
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
        c.HGRight.click()
        assert(r.bans.Leavers=="HG1\n"..one.." Guest\n")
        hosting=false
        ev.hostChanged()
        assert(s[2].HostBox.banButton.HGScoreBan.hidden and disconnected.empty())
        ev.unload()
        hosting=true
        -- A missed disconnect invalidates the slot even when the name matches.
        lobby,stack,rows=lobbyScreen()
        lobby("beforeLaunch",noop);lobby("leave")
        ev,c,s=play()
        hosting=false;ev.hostChanged()
        noSteam=1;opt.players[1]="76561197960265741"
        hosting=true;ev.hostChanged()
        local old=s[1].HostBox.banButton
        assert(old.HGScoreBan.hidden and not s[2].HostBox.banButton.HGScoreBan.hidden)
        old.HGScoreBan.click();c.HGRight.click()
        assert(r.bans.Ban2=="")
        noSteam=false;update.send()
        assert(not old.HGScoreBan.hidden)
        opt.afterWrite="Ban2"
        old.HGScoreBan.click();c.HGRight.click()
        assert(r.bans.Ban2=="" and r.kicks==0)
        opt.readFail="BanOrder"
        old.HGScoreBan.click();c.HGRight.click()
        assert(r.bans.Ban2==opt.players[1].." Guest")
        disconnected.send(2)
        assert(c.HGPrompt.hidden==false)
        ev.unload()
        ev,c,s=play()
        assert(c.HGPrompt.hidden==false and c.HGPromptPlayer.text=="Guest  ·  India")
        ev.unload()
        -- The next world is entered as a guest, without a host lobby.
        hosting=false
        ev,c,s=play()
        hosting=true;ev.hostChanged()
        assert(not c.HGPromptTitle.text)
        c.HGLeft.click()
        assert(r.bans.Leavers=="HG1\n"..one.." Guest\n")
        ev.unload()
        opt.players[1]=one
        for _,flags in ipairs({{false,true},{true,false},{false,false},{true,true}}) do
            local ask,buttons=flags[1],flags[2]
            lobby,stack,rows=lobbyScreen()
            stack.created.HGOpen.click()
            ui=r.overlay
            ui.HGSettingsOpen.click()
            assert(ui.HGAskLeaver.checked==(r.bans.AskLeaver~="0"))
            assert(ui.HGShowBans.checked==(r.bans.ShowGameBans~="0"))
            ui.HGAskLeaver:SetCheck(ask)
            ui.HGShowBans:SetCheck(buttons)
            assert(r.bans.AskLeaver==(ask and "1" or "0") and r.bans.ShowGameBans==(buttons and "1" or "0"))
            ui.HGSettingsBack.click()
            ui.HGClose.click()
            lobby("beforeLaunch",noop)
            lobby("leave")
            ev,c,s=play()
            assert((s[1].HostBox.banButton~=nil)==buttons)
            disconnected.send(1)
            assert((c.HGPromptTitle.text~=nil)==ask)
            if ask then c.HGRight.click() end
            disconnected.send(2)
            assert(not c.HGPromptTitle.text or c.HGPrompt.hidden)
            ev.unload()
        end
        assert(not run().slot.items.HostGuard.hgRecent)
        -- Reconnects into a running game. Never use the launch roster or a
        -- former occupant. Check with both user interface features disabled.
        r.bans.AskLeaver,r.bans.ShowGameBans="0","0"
        r.bans.Ban31=one.." Previous name"
        local began,ended,lastToken=0,0
        local begin,finish=r.g.HostGuardBegin,r.g.HostGuardEnd
        r.g.HostGuardBegin=function()began=began+1;lastToken=begin();return lastToken end
        r.g.HostGuardEnd=function(t)ended=ended+1;return finish(t)end
        opt.readFail="Ban31"
        ev,c,s=play()
        assert(began==1 and ended==1 and r.g.HostGuardReady(lastToken)==0)
        ev.turn()
        assert(began==2 and r.slots[30]==11 and r.g.HostGuardReady(lastToken)==1)
        ev.turn()
        assert(began==2 and #removed==0)
        hot[1]=true
        noSteam=1;joining.send()
        assert(#removed==0)
        noSteam=false;swap=two;update.send()
        assert(opt.players[1]==two and #removed==0)
        update.send()
        assert(#removed==0)
        opt.players[1]=one
        update.send();joining.send();ev.turn()
        assert(#removed==1 and removed[1]==1)
        disconnected.send(1);joining.send()
        assert(#removed==2 and removed[2]==1)
        hot[1]=nil;joined.send()
        opt.players[2]=one;hot[2]=true
        opt.refuseKick=true;local n=#alerts
        joining.send();update.send()
        assert(#removed==3 and removed[3]==2 and #alerts==n+1)
        hosting=false;ev.hostChanged()
        assert(ended==2 and r.g.HostGuardReady(lastToken)==0 and joining.empty())
        joining.send();ev.turn()
        assert(#removed==3)
        hot[2]=nil;hosting=true;ev.hostChanged()
        assert(began==3 and r.g.HostGuardReady(lastToken)==1)
        local held
        r.g.HostGuardDetach=function(t)held=t;return 1 end
        ev.unload()
        assert(held==lastToken and ended==2 and joining.empty())
        local previous=ev
        ev,c,s=play()
        previous.unload()
        assert(began==4 and lastToken~=held and r.g.HostGuardReady(lastToken)==1)
        r.g.HostGuardDetach=function()return 0 end
        ev.unload()
        assert(ended==3 and r.g.HostGuardReady(lastToken)==0 and joining.empty())
    end
    print("PASS session history, live bans, hot join and slot reuse, first leaver, migration, all four settings combinations, RU/EN")
end
