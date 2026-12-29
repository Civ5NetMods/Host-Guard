do
    for _,lang in ipairs({"en_US","fr_FR","ru_RU","ru-RU"}) do
        local ru=lang=="ru_RU" or lang=="ru-RU"
        local opt={lang=lang,linkResult=-2}
        local r=run(opt)
        assert(r.load(hostCode)("game",8))
        local dispatch=r.load(panelCode)
        local stack={CalculateSize=noop,ReprocessAnchoring=noop}
        local rows={{Root={}}}
        dispatch("refresh",stack,rows,function(i)return i end)
        dispatch("slot",rows[1],1)
        local ui,buttons=r.overlay,rows[1].Root.created
        assert(stack.created.HGTitle.text==(ru and "Чёрный список" or "Ban list"))
        assert(stack.created.HGOpen.tip==(ru and "Host Guard • Фильтр подключён." or "Host Guard • Filter active."))
        assert(buttons.HGBanText.text==(ru and "Забанить" or "Ban"))
        assert(buttons.HGInfo.tip==(ru and "Профиль Steam и другие ники" or "Steam profile and other names"))
        stack.created.HGOpen.click()
        assert(ui.HGNote.text=="")
        assert(ui.HGTabBansText.text==stack.created.HGTitle.text)
        assert(ui.HGTabRecentText.text==(ru and "Недавние игроки" or "Recent players"))
        assert(ui.HGTabLeaversText.text==(ru and "Ливеры" or "Leavers"))
        assert(not ui.HGTabBansHighlight.hidden and ui.HGTabRecentHighlight.hidden and ui.HGTabLeaversHighlight.hidden)
        assert(ui.HGSettingsOpen.tip==(ru and "Настройки Host Guard" or "Host Guard settings"))
        assert(ui.HGClose.tip==(ru and "Закрыть" or "Close"))
        assert(not ui.HGCloseIcon.hidden and ui.HGCloseText.hidden and ui.HGCloseIcon.texture)
        assert(ui.HGCloseIcon.x==44 and ui.HGCloseIcon.y==38)
        ui.HGTabRecent.click()
        assert(ui.HGNote.text=="")
        assert(ui.HGAdd.hidden and not ui.HGRecentDivider.hidden and not ui.HGTabRecentHighlight.hidden)
        ui.HGTabLeavers.click()
        assert(ui.HGNote.text=="")
        assert(ui.HGTabBansHighlight.hidden and ui.HGTabRecentHighlight.hidden and not ui.HGTabLeaversHighlight.hidden)
        assert(not ui.HGEmpty.hidden and ui.HGEmpty.text~="" and ui.HGRow1.hidden and ui.HGAdd.hidden)
        ui.HGTabBans.click()
        assert(not ui.HGAdd.hidden and ui.HGRecentDivider.hidden and not ui.HGPanel.hidden and ui.HGEmpty.hidden)
        for id,pos in pairs({HGGear={0,34},HGPrevIcon={28,32},HGNextIcon={28,48}}) do
            local icon=ui[id]
            assert(not icon.hidden and icon.texture and icon.x==pos[1] and icon.y==pos[2])
        end
        ui.HGSettingsOpen.click()
        assert(ui.HGPanel.hidden and not ui.HGSettings.hidden and ui.HGSettingsTitle.text==ui.HGSettingsOpen.tip)
        assert(ui.HGSettingsBackText.text==(ru and "Назад" or "Back"))
        assert(ui.HGAskLeaver.checked and ui.HGShowBans.checked and ui.HGCheckDlc.checked)
        assert(ui.HGWarnLeavers.checked and ui.HGWarnLeavers.text==(ru and "Сообщать в чате о входе ливера в лобби" or "Announce leavers in chat when they join the lobby"))
        assert(ui.HGCheckDlc.text==(ru and "Проверять гостей на наличие всех DLC" or "Check whether guests have all DLC"))
        assert(ui.HGAskLeaver.text==(ru and "Предлагать пометить первого ливнувшего, как ливера" or "Ask whether to mark the first player to leave as a leaver"))
        assert(ui.HGShowBans.text==(ru and "Отображать кнопки бана в самой игре" or "Show ban buttons in the game"))
        assert(not r.bans.AskLeaver and not r.bans.ShowGameBans and not r.bans.CheckDlc and not r.optionWrites)
        opt.readonly=true
        ui.HGAskLeaver:SetCheck(false)
        assert(ui.HGAskLeaver.checked and ui.HGSettingsError.text~="" and r.optionWrites==1)
        ui.HGWarnLeavers:SetCheck(false)
        assert(ui.HGWarnLeavers.checked and not r.bans.WarnLeavers and r.optionWrites==2)
        opt.readonly=false
        ui.HGSettingsBack.click()
        assert(not ui.HGPanel.hidden and ui.HGSettings.hidden)
        assert(ui.HGActionText1.text==(ru and "Разбанить" or "Unban"))
        ui.HGAction1.click()
        assert(ui.HGNoText.text==(ru and "Отмена" or "Cancel") and not ui.HGNo.hidden)
        assert(ui.HGQuestion.text==(ru and "Снять блокировку?" or "Unban player?"))
        ui.HGNo.click()
        ui.HGClose.click()
        assert(ui.HGOverlay.hidden)
        r.g.HostGuardAliases=function()return -2 end
        buttons.HGInfo.click(buttons.HGInfo.void)
        assert(ui.HGProfileOtherText.text==(ru and "Предыдущие ники" or "Previous names"))
        assert(ui.HGAliases.text==(ru and "Отсутствуют" or "None"))
        assert(ui.HGProfileTip.text==(ru and "Лимит Steam. Повторите через минуту." or "Steam request limit reached. Try again in a minute."))
        ui.HGProfileLink.click()
        assert(ui.HGProfileTip.text==(ru and "Оверлей Steam выключен. Проверьте Shift+Tab." or "Steam overlay is off. Check Shift+Tab."))
        ui.HGProfileClose.click()
        buttons.HGBan.click(buttons.HGBan.void)
        assert(ui.HGQuestion.text==(ru and "Забанить игрока?" or "Ban player?"))
        ui.HGNo.click()
        opt.player="76561198157546799"
        buttons.HGBan.click(buttons.HGBan.void)
        assert(ui.HGExplanation.text==(ru and "Ошибка. Вы пытаетесь забанить автора данного мода." or "You cannot ban the author of this mod."))
        assert(ui.HGNo.hidden and ui.HGYesText.text==(ru and "Закрыть" or "Close"))
        ui.HGYes.click()
        assert(r.writes==0 and r.kicks==0)
        dispatch("leave")
    end
    local r=run({noAtlas=true,lang="ru_RU"})
    r.bans.Ban1=nil
    assert(r.load(hostCode)("game",8))
    local dispatch=r.load(panelCode)
    local stack={CalculateSize=noop,ReprocessAnchoring=noop}
    dispatch("refresh",stack,{{Root={}}},function(i)return i end)
    stack.created.HGOpen.click()
    local ui=r.overlay
    assert(not ui.HGEmpty.hidden and ui.HGEmpty.text=="Заблокированных игроков пока нет.")
    assert(ui.HGCloseIcon.hidden and not ui.HGCloseText.hidden and ui.HGClose.tip=="Закрыть")
    ui.HGClose.click()
    assert(ui.HGOverlay.hidden)
    dispatch("leave")
    print("PASS Host Guard lobby, empty list, fallback close, profile, ban dialogs and errors in RU/EN with English fallback")
end
