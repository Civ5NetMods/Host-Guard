# Package the tested build without recompiling or signing it again.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root=Split-Path $PSScriptRoot
$source=Join-Path $root 'out\package\Host Guard'
$target=Join-Path $root 'releases'
[void][IO.Directory]::CreateDirectory($target)
$archive=Join-Path $target 'Host Guard.zip'
$names=@('C5ML.module','C5MLHostGuardLobby.lua','C5MLHostGuardLobby.xml','C5MLHostGuardSession.lua','C5MLHostGuardSession.xml','Civ5HostGuard.dll','HostGuard.modinfo')
$metadata=[xml][IO.File]::ReadAllText("$PSScriptRoot\HostGuard.modinfo")
$mod=[xml][IO.File]::ReadAllText("$source\HostGuard.modinfo")
$record=[IO.File]::ReadAllBytes("$source\C5ML.module")
if($mod.Mod.version -ne $metadata.Mod.version -or $mod.Mod.id -ne $metadata.Mod.id -or
   $mod.Mod.Properties.Name -cne 'Host Guard' -or [BitConverter]::ToInt32($record,4) -ne [int]$mod.Mod.version){throw 'Unexpected package version'}
if(@(Get-ChildItem -LiteralPath $source -Force).Count -ne 7){throw 'Unexpected package files'}
foreach($file in $mod.Mod.Files.File){
 if($file.InnerText -cnotin $names -or (Get-FileHash -LiteralPath (Join-Path $source $file.InnerText) -Algorithm MD5).Hash -ne $file.md5){throw 'File mismatch'}
}
$tmp=Join-Path $target ([Guid]::NewGuid().ToString('N')+'.zip')
$zip=[IO.Compression.ZipFile]::Open($tmp,'Create')
try{
 foreach($name in $names){
   [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Join-Path $source $name),"Host Guard/$name")
 }
}finally{$zip.Dispose()}
$zip=[IO.Compression.ZipFile]::OpenRead($tmp)
$sha=[Security.Cryptography.SHA256]::Create()
try{
 if($zip.Entries.Count -ne $names.Count){throw 'Unexpected archive contents'}
 foreach($name in $names){
  $stream=$zip.GetEntry("Host Guard/$name").Open()
  try{$digest=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose()}
  if($digest -ne (Get-FileHash -LiteralPath (Join-Path $source $name)).Hash){throw "Archive mismatch $name"}
 }
}finally{$zip.Dispose();$sha.Dispose()}
if(Test-Path -LiteralPath $archive){
 $previous=Join-Path $target ('Host Guard-'+(Get-FileHash -LiteralPath $archive).Hash+'.zip.bak')
 [IO.File]::Replace($tmp,$archive,$previous)
}else{[IO.File]::Move($tmp,$archive)}
[IO.File]::WriteAllText("$archive.sha256",((Get-FileHash -LiteralPath $archive).Hash+'  Host Guard.zip'+[Environment]::NewLine),[Text.Encoding]::ASCII)
"Verified $archive (Host Guard v$($mod.Mod.version), 7 files)"