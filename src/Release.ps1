# Package the tested build without recompiling or signing it again.
param([string]$Loader,[switch]$Release,[string]$Notes,[string]$NotesRu)
$ErrorActionPreference='Stop'
$stage=$PSBoundParameters.ContainsKey('Notes') -or $PSBoundParameters.ContainsKey('NotesRu')
if($stage -and (!$Release -or !$Notes -or !$NotesRu)){throw 'Use -Release, -Notes and -NotesRu together to stage an update.'}
if(!$Loader){
 $parent=Split-Path (Split-Path $PSScriptRoot)
 $Loader=Join-Path $parent 'Net-Mod-Loader'
 if(!(Test-Path -LiteralPath $Loader)){$Loader=Join-Path $parent 'civ5-mod-loader'}
}
. "$Loader\src\Sign.ps1"
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root=Split-Path $PSScriptRoot
$source=if($Release){"$root\out\official\package\Host Guard"}else{"$root\out\package\Host Guard"}
$target=if($Release){"$root\releases\official"}else{"$root\releases"}
[void][IO.Directory]::CreateDirectory($target)
$archive=Join-Path $target 'Host Guard.zip'
$names=@('C5ML.module','C5MLHostGuardLobby.lua','C5MLHostGuardLobby.xml','C5MLHostGuardSession.lua','C5MLHostGuardSession.xml','Civ5HostGuard.dll','HostGuard.modinfo')
$metadata=[xml][IO.File]::ReadAllText("$PSScriptRoot\HostGuard.modinfo")
$mod=[xml][IO.File]::ReadAllText("$source\HostGuard.modinfo")
$record=[IO.File]::ReadAllBytes("$source\C5ML.module")
$key=if($Release){Open-ReleaseSigner Modules}else{Open-LabSigner}
try{
 if($record.Length -ne 372 -or !$key.VerifyData([byte[]]$record[0..307],[byte[]]$record[308..371])){throw 'Wrong module signature'}
}finally{$key.Dispose()}
$offset=148
foreach($file in 'Civ5HostGuard.dll','C5MLHostGuardSession.lua','C5MLHostGuardSession.xml','C5MLHostGuardLobby.lua','C5MLHostGuardLobby.xml'){
 if([BitConverter]::ToString($record,$offset,32).Replace('-','') -cne (Get-FileHash -LiteralPath "$source\$file" -Algorithm SHA256).Hash){throw "Signed hash mismatch: $file"}
 $offset+=32
}
$releaseVersion=$metadata.Mod.Properties.ReleaseVersion
$moduleVersion=[int]$metadata.Mod.Properties.ModuleVersion
if($metadata.Mod.version -cne '1' -or $moduleVersion -lt 1 -or $mod.Mod.Properties.ModuleVersion -cne [string]$moduleVersion){throw 'Invalid Workshop or module version'}
if(!$releaseVersion -or $mod.Mod.Properties.ReleaseVersion -cne $releaseVersion -or $mod.Mod.version -ne $metadata.Mod.version -or $mod.Mod.id -ne $metadata.Mod.id -or
   $mod.Mod.Properties.Name -cne 'Host Guard' -or [BitConverter]::ToInt32($record,4) -ne $moduleVersion){throw 'Unexpected package version'}
if(@(Get-ChildItem -LiteralPath $source -Force).Count -ne 7){throw 'Unexpected package files'}
foreach($file in $mod.Mod.Files.File){
 if($file.InnerText -cnotin $names -or (Get-FileHash -LiteralPath (Join-Path $source $file.InnerText) -Algorithm MD5).Hash -ne $file.md5){throw 'File mismatch'}
}
$folder='Host Guard (v 1)'
$tmp=Join-Path $target ([Guid]::NewGuid().ToString('N')+'.zip')
$zip=[IO.Compression.ZipFile]::Open($tmp,'Create')
try{
 foreach($name in $names){
   [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Join-Path $source $name),"$folder/$name")
 }
}finally{$zip.Dispose()}
$zip=[IO.Compression.ZipFile]::OpenRead($tmp)
$sha=[Security.Cryptography.SHA256]::Create()
try{
 if($zip.Entries.Count -ne $names.Count){throw 'Unexpected archive contents'}
 foreach($name in $names){
  $stream=$zip.GetEntry("$folder/$name").Open()
  try{$digest=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose()}
  if($digest -ne (Get-FileHash -LiteralPath (Join-Path $source $name)).Hash){throw "Archive mismatch $name"}
 }
}finally{$zip.Dispose();$sha.Dispose()}
if(Test-Path -LiteralPath $archive){
 $previous=Join-Path $target ('Host Guard-'+(Get-FileHash -LiteralPath $archive).Hash+'.zip.bak')
 [IO.File]::Replace($tmp,$archive,$previous)
}else{[IO.File]::Move($tmp,$archive)}
[IO.File]::WriteAllText("$archive.sha256",((Get-FileHash -LiteralPath $archive).Hash+'  Host Guard.zip'+[Environment]::NewLine),[Text.Encoding]::ASCII)
"Verified $archive (Host Guard v$releaseVersion, 7 files)"
if($stage){
 & "$Loader\installer\StageModule.ps1" -Archive $archive -Id HostGuard -WorkshopId 3858250185 -Release -ReleaseVersion $releaseVersion -Notes $Notes -NotesRu $NotesRu
}elseif($Release){
 Write-Warning 'ZIP only. No release staged. To prepare Host Guard and update versions.json, supply -Release -Notes and -NotesRu.'
}
