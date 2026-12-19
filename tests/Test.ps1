param([Parameter(Mandatory=$true)][string]$Game,[string]$Loader)
if(!$Loader){
 $parent=Split-Path (Split-Path $PSScriptRoot)
 $Loader=Join-Path $parent 'Net-Mod-Loader'
 if(!(Test-Path -LiteralPath $Loader)){$Loader=Join-Path $parent 'civ5-mod-loader'}
}
$ErrorActionPreference='Stop'
$hgRoot=$PSScriptRoot
$hgPath=Join-Path (Split-Path $hgRoot) 'out\package\Host Guard'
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
