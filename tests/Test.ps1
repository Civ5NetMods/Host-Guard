param([Parameter(Mandatory=$true)][string]$Game,[string]$Loader)
if(!$Loader){
 $parent=Split-Path (Split-Path $PSScriptRoot)
 $Loader=Join-Path $parent 'Net-Mod-Loader'
 if(!(Test-Path -LiteralPath $Loader)){$Loader=Join-Path $parent 'civ5-mod-loader'}
}
$ErrorActionPreference='Stop'
$hgRoot=$PSScriptRoot
$hgPath=Join-Path (Split-Path $hgRoot) 'out\package\Host Guard'
$score=[xml][IO.File]::ReadAllText("$Game\Assets\UI\InGame\WorldView\MPList.xml")
$sessionUI=[xml][IO.File]::ReadAllText("$hgPath\C5MLHostGuardSession.xml")
$kick=$score.SelectSingleNode('//Button[@ID="KickButton"]')
$ban=$sessionUI.SelectSingleNode('//Button[@ID="HGScoreBan"]')
foreach($attr in 'Size','Offset','Anchor'){
 if($kick.GetAttribute($attr) -ine $ban.GetAttribute($attr)){throw "Scoreboard button differs from kick button in $attr"}
}
if($score.SelectSingleNode('//Box[@ID="HostBox"]').Size -ne $score.SelectSingleNode('//Box[@ID="KickBox"]').Size){throw 'Scoreboard slot size'}
$xml=[xml][IO.File]::ReadAllText("$hgPath\HostGuard.modinfo")
$sourceMod=[xml][IO.File]::ReadAllText("$hgRoot\..\src\HostGuard.modinfo")
if($xml.Mod.version -cne '1' -or $xml.Mod.Properties.ModuleVersion -cne $sourceMod.Mod.Properties.ModuleVersion -or $xml.Mod.Properties.Name -cne 'Host Guard'){throw 'Wrong version or name'}
foreach($row in $xml.Mod.Files.File){
 if($row.md5 -ne (Get-FileHash -Algorithm MD5 -LiteralPath (Join-Path $hgPath $row.InnerText)).Hash){throw $row.InnerText}
}
$record=[IO.File]::ReadAllBytes("$hgPath\C5ML.module")
if([BitConverter]::ToInt32($record,4) -ne [int]$xml.Mod.Properties.ModuleVersion){throw 'Inconsistent module versions'}
$i=148
foreach($name in 'Civ5HostGuard.dll','C5MLHostGuardSession.lua','C5MLHostGuardSession.xml','C5MLHostGuardLobby.lua','C5MLHostGuardLobby.xml'){
 if([BitConverter]::ToString($record,$i,32).Replace('-','') -ne (Get-FileHash -LiteralPath "$hgPath\$name").Hash){throw $name}
 $i+=32
}
# Internet host with Back, Invite and Save visible. Leave one stock gap before Launch or Countdown.
$room=[xml][IO.File]::ReadAllText("$Game\Assets\UI\FrontEnd\Multiplayer\StagingRoom.xml")
$panel=[xml][IO.File]::ReadAllText("$hgPath\C5MLHostGuardLobby.xml")
$list=$panel.SelectSingleNode('//Box[@ID="HGPanel" and @Color="13,25,38,255"]')
if(!$list -or !$list.SelectSingleNode('./Grid[@Style="Grid9Frame" and @Anchor="C,C" and @Size=../@Size]')){throw 'List frame must fit the panel'}
$listWidth,$listHeight=$list.Size.Split(',') -as [int[]]
function Get-ListRect($id,$anchor){
 $c=$list.SelectSingleNode("./*[@ID='$id' and @Anchor='$anchor']")
 if(!$c){throw "Missing $id at $anchor"}
 $dx,$dy=$c.Offset.Split(',') -as [int[]]
 $w,$h=$c.Size.Split(',') -as [int[]]
 $x=switch($anchor[0]){'C'{($listWidth-$w)/2+$dx} 'L'{$dx} 'R'{$listWidth-$w-$dx}}
 $y=if($anchor[2] -eq 'B'){$listHeight-$h-$dy}else{$dy}
 return @{left=$x;right=$x+$w;top=$y;bottom=$y+$h;cx=$x+$w/2;cy=$y+$h/2}
}
$gear=Get-ListRect 'HGSettingsOpen' 'L,T'
$close=Get-ListRect 'HGClose' 'R,T'
$tabs=Get-ListRect 'HGTabs' 'C,T'
$status=Get-ListRect 'HGStatus' 'C,B'
$first=Get-ListRect 'HGRow1' 'L,T'
$title=Get-ListRect 'HGHeaderTitle' 'C,T'
$heading=$list.SelectSingleNode('./Container[@ID="HGHeaderTitle"]/Label[@ID="HGHeading" and @Anchor="C,C" and not(@Offset)]')
if($gear.cx+$close.cx -ne $listWidth -or $gear.cy -ne $close.cy -or
   $title.cy -ne $gear.cy -or $title.left -le $gear.right -or $title.right -ge $close.left -or
   $title.cx -ne $listWidth/2 -or !$heading -or [int]$heading.TruncateWidth -gt $title.right-$title.left){throw 'List header alignment'}
$buttons=$list.SelectNodes('./Box[@ID="HGTabs"]/Stack/Button')
$tabWidth=0
foreach($button in $buttons){$tabWidth+=[int]$button.Size.Split(',')[0]}
if($list.SelectSingleNode('.//*[@ID="HGToggle"]') -or $buttons.Count -ne 3 -or $tabWidth -ne $tabs.right-$tabs.left -or
   $tabs.top -le $title.bottom -or $list.SelectSingleNode('.//*[@ID="HGNoteBar"]') -or
   $first.top-$tabs.bottom-6 -ne 9){throw 'List tab alignment'}
$last=Get-ListRect 'HGRow6' 'L,T'
$add=Get-ListRect 'HGAdd' 'C,B'
if($add.bottom-$add.top -ne 32 -or
   $listHeight-$add.cy -ne [int]$list.SelectSingleNode('./Box[@ID="HGRecentDivider"]').Offset.Split(',')[1]){
 throw 'List button heights or add button alignment'
}
$prev=Get-ListRect 'HGPrev' 'C,B'
$next=Get-ListRect 'HGNext' 'C,B'
if($last.bottom -gt $status.top -or $status.bottom -gt $add.top -or $add.cx -ne $listWidth/2 -or $add.bottom -ge $prev.top -or
   $prev.cy -ne $next.cy -or
   $prev.cx+$next.cx -ne $listWidth -or $next.left-$prev.right -lt 90){throw 'List footer alignment'}
"PASS list header and footer, title centre $($title.cx) of $listWidth px, three tabs span $tabWidth px"
$stack=$room.SelectSingleNode('//*[@ID="BackButton"]/..')
$grid=$room.SelectSingleNode('//*[@ID="MainGrid"]')
function Get-LobbyX([string]$pair){return [int]$pair.Split(',')[0]}
$width=Get-LobbyX $grid.Size
$right=($width-(Get-LobbyX $stack.ParentNode.Size))/2+(Get-LobbyX $stack.Offset)
foreach($id in 'BackButton','InviteButton','SaveButton'){
 $right+=(Get-LobbyX $stack.SelectSingleNode("*[@ID='$id']").Size)+[int]$stack.Padding
}
$right+=Get-LobbyX $panel.SelectSingleNode('//*[@ID="HGOpen"]').Size
foreach($id in 'LaunchButton','CountdownButton'){
 $other=$grid.SelectSingleNode("*[@ID='$id']")
 $gap=$width-(Get-LobbyX $other.Offset)-(Get-LobbyX $other.Size)-$right
 if($gap -lt [int]$stack.Padding){throw "Insufficient space between HGOpen and $id ($gap px)"}
 "PASS HGOpen to $id gap $gap px"
}
. "$Loader\tests\LuaVM.ps1" -Game $Game
& "$hgRoot\Fixtures.ps1" -Loader $Loader
& "$hgRoot\TestBanFilter.ps1" -Dll "$hgPath\Civ5HostGuard.dll"
$encoded=node "$hgRoot\Assemble.cjs" $Loader $Game
if($LASTEXITCODE){throw 'Scenario assembly failed'}
$body=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encoded))
foreach($mode in 'DX9','DX11','Tablet'){
 $flag=if($mode -eq 'Tablet'){'true'}else{'false'}
 $scenario="local mode='$mode';local touch=$flag"+[char]10+$body
 try{$res=[PathVM]::Check($scenario)}catch{
  $msg=$_.Exception.Message
  $tail=$msg.Substring([Math]::Max(0,$msg.Length-200))
  if($tail -match ':(\d+):'){
   $line=[int]$Matches[1];$lines=$scenario -split "\r\n|\n|\r";$lines[($line-3)..($line+1)]
  }
  throw $tail
 }
 if($res -notlike 'PASS catalogue*'){throw $res}
 "Host Guard v$($sourceMod.Mod.Properties.ReleaseVersion) $mode PASS persistent history, profile, visit cache, reconnect, ban/unban, loader integration"
}
