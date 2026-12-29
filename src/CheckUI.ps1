param([string]$Source)
if(!$Source){$Source=$PSScriptRoot}
$ErrorActionPreference='Stop'
$screen=[xml][IO.File]::ReadAllText("$Source\Session.xml")
$play=[IO.File]::ReadAllText("$Source\InGame.lua")
foreach($id in 'HGLeft','HGRight'){
 $anchor=if($id -eq 'HGLeft'){'L,B'}else{'R,B'}
 if(!$screen.SelectSingleNode("//GridButton[@ID='$id' and @Anchor='$anchor']/Label[@ID='$($id)Text']") -or
    !$play.Contains("Controls.$($id)Text:SetText(") -or !$play.Contains("Controls.$id"+':RegisterCallback(')){throw "Game control missing $id"}
}
$ban=$screen.SelectSingleNode('//Instance[@Name="HGScoreButton"]/Button[@ID="HGScoreBan" and @Size="24,24" and not(@Texture) and @ConsumeMouse="1"]')
if(!$ban -or !$ban.SelectSingleNode('./Image[@ID="HGScoreIcon" and @Anchor="C,C" and @Size="24,24" and @Hidden="1"]') -or
   !$ban.SelectSingleNode('./Container[@ID="HGScoreFallback"]/Image[@ID="HGScoreGlow"]') -or
   $ban.SelectSingleNode('.//*[not(@ConsumeMouse="0")]') -or
   !$play.Contains('HGScoreBan:RegisterCallback(Mouse.eMouseEnter,') -or !$play.Contains('HGScoreBan:RegisterCallback(Mouse.eMouseExit,') -or
   $play.Contains('[ICON_PRODUCTION]') -or !$play.Contains('HGScoreBan:SetToolTipString(') -or !$play.Contains('HGScoreBan:RegisterCallback(Mouse.eLClick,')){
 throw 'Invalid scoreboard ban button or mouse states'
}
# Reject untranslated inline Cyrillic. Some Civ V contexts silently leave
# XML literals blank. Use a named control and set its text in Lua instead.
foreach($file in Get-ChildItem -LiteralPath $Source -File -Filter '*.xml'){
 $xml=[xml][IO.File]::ReadAllText($file.FullName)
 foreach($a in $xml.SelectNodes('//@String|//@ToolTip')){
  if($a.Value -match '[\u0400-\u04FF]'){throw "$($file.Name) inline Cyrillic on $($a.OwnerElement.ID). Use SetText or SetToolTipString from Lua."}
 }
}
$xml=[xml][IO.File]::ReadAllText("$Source\Lobby.xml")
$lua=[IO.File]::ReadAllText("$Source\Profile.lua")
$ids=@($xml.SelectNodes('//*[@ID]') | ForEach-Object {$_.GetAttribute('ID')})
if(($ids | Sort-Object -Unique).Count -ne $ids.Count){throw 'Duplicate UI control ID'}
$lobby=[IO.File]::ReadAllText("$Source\Lobby.lua")
$panel=$xml.SelectSingleNode('//*[@ID="HGPanel"]')
$settings=$xml.SelectSingleNode('//*[@ID="HGSettings" and @Hidden="1"]')
if(!$panel.SelectSingleNode('./GridButton[@ID="HGSettingsOpen" and @Size="40,40" and @Anchor="L,T"]/Image[@ID="HGGear" and @Size="28,28" and @Anchor="C,C" and @ConsumeMouse="0"]') -or
   !$lobby.Contains('Controls.HGSettingsOpen:SetToolTipString(') -or !$lobby.Contains('Controls.HGSettingsOpen:RegisterCallback(') -or
   !$settings.SelectSingleNode('./GridButton[@ID="HGSettingsBack"]/Label[@ID="HGSettingsBackText"]') -or
   !$lobby.Contains('Controls.HGSettingsBackText:SetText(') -or !$lobby.Contains('Controls.HGSettingsBack:RegisterCallback(')){
 throw 'Missing lobby settings controls'
}
foreach($id in 'HGAskLeaver','HGShowBans','HGCheckDlc','HGWarnLeavers'){
 if(!$settings.SelectSingleNode("./CheckBox[@ID='$id' and @ConsumeMouse='1']") -or
    !$lobby.Contains("Controls.$id"+':GetTextButton():SetText(') -or !$lobby.Contains("bindOption(Controls.$id,")){throw "Missing check box $id"}
}
foreach($id in 'HGTabBans','HGTabRecent','HGTabLeavers'){
 $button=$panel.SelectSingleNode("./Box[@ID='HGTabs']/Stack/Button[@ID='$id' and @ConsumeMouse='1']")
 if(!$button -or !$button.SelectSingleNode("./Label[@ID='$($id)Text' and @ConsumeMouse='0']") -or
    !$button.SelectSingleNode("./Grid[@ID='$($id)Highlight' and @Style='Grid9FrameTurns' and @ConsumeMouse='0']") -or
    !$button.SelectSingleNode('./ShowOnMouseOver/AlphaAnim/Grid[@Style="Grid9FrameTurnsHL"]')){
  throw "Invalid lobby tab $id"
 }
}
if(!$panel.SelectSingleNode('./GridButton[@ID="HGClose" and @Anchor="R,T" and @Size="40,40"]/Label[@ID="HGCloseText" and @String="X" and @ConsumeMouse="0"]') -or
   !$lobby.Contains('Controls.HGClose:SetToolTipString(') -or !$lobby.Contains('Controls.HGClose:RegisterCallback(')){
 throw 'Missing close button, tooltip or fallback'
}
foreach($id in 'HGPrev','HGNext','HGClose'){
 $size=if($id -eq 'HGClose'){'20,20'}else{'16,16'}
 if(!$panel.SelectSingleNode("./GridButton[@ID='$id']/Image[@ID='$($id)Icon' and @Anchor='C,C' and @Size='$size' and not(@Offset) and @ConsumeMouse='0']")){
   throw "Icon is not centred on $id"
 }
}
foreach($id in 'HGProfileCloseText','HGProfileOtherText'){
 if($ids -cnotcontains $id -or !$lua.Contains("Controls.$id"+':SetText(')){throw "Missing Lua label $id"}
}
if(!$xml.SelectSingleNode('//GridButton[@ID="HGProfileClose"]/Label[@ID="HGProfileCloseText"]')){throw 'Missing close label'}
if(!$xml.SelectSingleNode('//Button[@ID="HGProfileLink" and not(@String)]') -or !$xml.SelectSingleNode('//Box[@ID="HGProfileLine"]')){throw 'Expected underlined profile link'}
$header=$xml.SelectSingleNode('//Stack[@ID="HGProfileHeader" and @StackGrowth="Right"]')
if(!$header -or !$header.SelectSingleNode('./*[1][@ID="HGProfileName"]') -or !$header.SelectSingleNode('./*[2][@ID="HGProfileDash" and @String="-"]') -or !$header.SelectSingleNode('./*[3]/Button[@ID="HGProfileLink"]')){throw 'Expected nickname - clickable SteamID'}
$group=$xml.SelectSingleNode('//Instance[@Name="HGBanButton"]/Container')
$ban=$group.SelectSingleNode('./GridButton[@ID="HGBan"]')
$info=$group.SelectSingleNode('./Button[@ID="HGInfo" and not(@Texture)]')
if(!$ban -or !$info -or $ban.Anchor -ne 'L,T' -or $info.Anchor -ne 'L,T' -or $group.Offset -ne '0,0'){throw 'Invalid row anchor'}
if($ban.Offset -ne '230,5' -or $ban.Size -ne '130,32'){throw 'Expected original ban button'}
if($info.Offset -ne '128,5' -or $info.Size -ne '32,32' -or !$info.SelectSingleNode('./Label[@ID="HGInfoMark" and @String="i" and @FontStyle="Stroke" and @Color0=@Color1 and @Anchor="C,C" and @Offset="0,-4" and @ConsumeMouse="0"]')){throw 'Expected lowercase information symbol'}
if(!$info.SelectSingleNode('./Image[@ID="HGInfoFrame" and @Texture="CityStateMeterBlack32.dds" and @ConsumeMouse="0"]') -or
   !$info.SelectSingleNode('./Image[@ID="HGInfoGlow" and @Texture="CityStateMeterBlue32.dds" and @Hidden="1" and @ConsumeMouse="0"]')){throw 'Missing empty disc or hover highlight'}
if(!$lua.Contains('setSteamLink(Controls.HGProfileID,Controls.HGProfileLink,Controls.HGProfileLine,p.id)')){throw 'Missing SteamID link'}
foreach($i in 1..6){
 $row=$xml.SelectSingleNode("//Grid[@ID='HGRow$i']")
 if(!$row.SelectSingleNode("./Box[@ID='HGLeaver$i' and @Hidden='1']/Label[@ID='HGLeaverText$i']")){throw "Missing leaver badge $i"}
 if(!$row.SelectSingleNode("./GridButton[@ID='HGUnmark$i' and @Hidden='1']/Label[@ID='HGUnmarkText$i' and @ConsumeMouse='0']") -or
    !$lobby.Contains('Controls["HGUnmarkText"..i]:SetText(') -or !$lobby.Contains('Controls["HGUnmark"..row]:RegisterCallback(')){
   throw "Missing unmark control $i"
 }
 if(!$row.SelectSingleNode("./Label[@ID='HGID$i' and not(@FontStyle)]") -or
    !$row.SelectSingleNode("./Button[@ID='HGIDLink$i' and @ConsumeMouse='1']") -or
    !$row.SelectSingleNode("./Box[@ID='HGIDLine$i' and @ConsumeMouse='0']")){throw "Missing SteamID link on row $i"}
}
if(!$header.SelectSingleNode('./*[3]/Label[@ID="HGProfileID" and not(@FontStyle) and not(@MouseOverStyle)]')){throw 'Expected plain SteamID label'}
$search=[IO.File]::ReadAllText("$Source\PlayerSearch.lua")
foreach($id in 'HGPaste','HGFind','HGSearchCancel','HGSearchBan'){
 if(!$xml.SelectSingleNode("//GridButton[@ID='$id']/Label[@ID='$($id)Text']") -or
    !$search.Contains("Controls.$($id)Text:SetText(") -or !$search.Contains("Controls.$id"+':RegisterCallback(')){throw "Search control missing $id"}
}
if(!$xml.SelectSingleNode("//EditBox[@ID='HGSearchEdit' and @CallOnChar='1' and @MaxLength='256' and not(@FontStyle)]")){throw 'Missing Steam profile input'}
'PASS UI placement, search, runtime captions and SteamID link'
