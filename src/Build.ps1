param([string]$Loader,[switch]$Release,[switch]$Managed)
if(!$Loader){
 $parent=Split-Path (Split-Path $PSScriptRoot)
 $Loader=Join-Path $parent 'Net-Mod-Loader'
 if(!(Test-Path -LiteralPath $Loader)){$Loader=Join-Path $parent 'civ5-mod-loader'}
}
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$dest=if($Release){"$root\out\official\package\Host Guard"}else{"$root\out\package\Host Guard"}
$xml=[xml][IO.File]::ReadAllText("$PSScriptRoot\HostGuard.modinfo")
$version=[int]$xml.Mod.Properties.ModuleVersion
$releaseVersion=$xml.Mod.Properties.ReleaseVersion
if($releaseVersion -cnotmatch '\A(0|[1-9][0-9]{0,3})(\.(0|[1-9][0-9]{0,3})){2}\z'){throw 'Invalid release version'}
if($xml.Mod.version -cne '1' -or $version -lt 1 -or $xml.Mod.Properties.ModuleVersion -cne [string]$version -or $xml.Mod.Properties.Name -cne 'Host Guard'){throw 'Invalid Host Guard metadata'}
$utf=[Text.UTF8Encoding]::new($false)
[void][IO.Directory]::CreateDirectory($dest)
& "$PSScriptRoot\CheckUI.ps1"
& "$Loader\src\CheckTranslations.ps1" -Source $PSScriptRoot
$managedBuild=$true
& "$PSScriptRoot\Native.ps1" -Destination $dest -Loader $Loader -Managed:$managedBuild
[IO.File]::Copy("$PSScriptRoot\Lobby.xml","$dest\C5MLHostGuardLobby.xml",$true)
[IO.File]::Copy("$PSScriptRoot\Session.xml","$dest\C5MLHostGuardSession.xml",$true)
$policy=[IO.File]::ReadAllText("$PSScriptRoot\Policy.lua")+"`n"+[IO.File]::ReadAllText("$PSScriptRoot\History.lua")
foreach($n in 'Session','Lobby'){
 $body=[IO.File]::ReadAllText("$PSScriptRoot\$n.lua")
 $includes=if($n -eq 'Lobby'){@('Strings','Interface','Aliases','NameHistory','Dlc','Profile','PlayerSearch')}else{@('InGame','Strings','Interface')}
 foreach($name in $includes){
    $marker="-- @include $name.lua"
    if(!$body.Contains($marker)){throw $marker}
    $body=$body.Replace($marker,[IO.File]::ReadAllText("$PSScriptRoot\$name.lua"))
 }
 $marker='-- @include Policy.lua'
 if($body.IndexOf($marker) -lt 0 -or $body.IndexOf($marker) -ne $body.LastIndexOf($marker)){throw "Policy include in $n"}
 [IO.File]::WriteAllText("$dest\C5MLHostGuard$n.lua",$body.Replace($marker,$policy),$utf)
}
. "$Loader\src\Sign.ps1"
Write-ModuleRecord -Path $dest -Id HostGuard -Name $xml.Mod.Properties.Name -Version $version -Method HostGuardNetwork -Expected 6 -Release:$Release -Managed:$managedBuild
$id=[regex]::Match($policy,'AUTHOR_ID = "([0-9]{17})"').Groups[1].Value
if(!$id){throw 'Missing or invalid AUTHOR_ID in Policy.lua'}
foreach($file in $xml.Mod.Files.File){
 $file.SetAttribute('md5',(Get-FileHash -LiteralPath (Join-Path $dest $file.InnerText) -Algorithm MD5).Hash)
}
Add-ModuleIcon -Metadata $xml -Path $dest -Source "$PSScriptRoot\Icon.dds" -Release:$Release
[IO.File]::WriteAllText("$dest\HostGuard.modinfo",$xml.OuterXml,$utf)
$record=[IO.File]::ReadAllBytes("$dest\C5ML.module")
$key=if($Release){Open-ReleaseSigner Modules}else{Open-LabSigner}
try{
 if($record.Length -ne 372 -or [BitConverter]::ToInt32($record,4) -ne $version -or !$key.VerifyData([byte[]]$record[0..307],[byte[]]$record[308..371])){throw 'Signature verification failed'}
}finally{$key.Dispose()}
if(@(Get-ChildItem -LiteralPath $dest -Force).Count -ne 7){throw 'Unexpected files'}
"Verified Host Guard v$releaseVersion in $dest"
