# Use a disposable source tree and the development signer. No game installation is touched.
param([string]$Loader)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
if(!$Loader){
 $Loader=Join-Path (Split-Path $root) 'Net-Mod-Loader'
 if(!(Test-Path -LiteralPath $Loader)){$Loader=Join-Path (Split-Path $root) 'civ5-mod-loader'}
}
$Loader=(Resolve-Path -LiteralPath $Loader).ProviderPath
$work=Join-Path $root ('out\version-tests\'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($work)
Copy-Item -LiteralPath "$root\src" -Destination $work -Recurse
[void][IO.Directory]::CreateDirectory("$work\tests")
Copy-Item -LiteralPath "$root\tests\LinkTest.c" -Destination "$work\tests"
$source="$work\src\HostGuard.modinfo"
$doc=[xml][IO.File]::ReadAllText($source)
$doc.Mod.Properties.ModuleVersion='2'
$doc.Mod.Properties.ReleaseVersion='1.0.1'
[IO.File]::WriteAllText($source,$doc.OuterXml,[Text.UTF8Encoding]::new($false))
& "$work\src\Build.ps1" -Loader $Loader
& "$work\src\Release.ps1" -Loader $Loader
Add-Type -Path "$Loader\installer\ModulePackage.cs","$Loader\installer\WorkshopUpdate.cs","$Loader\installer\VersionCatalog.cs" -ReferencedAssemblies System.dll,System.Core.dll,System.Xml.dll,System.IO.Compression.dll,System.Web.Extensions.dll
. "$Loader\src\Sign.ps1"
$key=Open-LabSigner
try{$pin=[Convert]::ToBase64String($key.Key.Export([Security.Cryptography.CngKeyBlobFormat]::EccPublicBlob))}
finally{$key.Dispose()}
$archive="$work\releases\Host Guard.zip"
$zip=[IO.Compression.ZipFile]::OpenRead($archive)
try{
 if($zip.Entries.Count -ne 7 -or @($zip.Entries | Where-Object {!$_.FullName.StartsWith('Host Guard (v 1)/')}).Count){throw 'Workshop folder changed'}
}finally{$zip.Dispose()}
$bytes=[IO.File]::ReadAllBytes($archive)
if([ModulePackage]::ValidateArchive('HostGuard',$bytes,$pin) -ne 2){throw 'Wrong signed module version'}
$package=[ModulePackage]::new('HostGuard',0,$pin,"$work\profile","$work\backups")
$stream=[IO.MemoryStream]::new($bytes)
try{$files=$package.Unpack($stream,2)}finally{$stream.Dispose()}
$package.Prepare($files)
$null=$package.Apply($files,$null)
$dir="$work\profile\MODS\Host Guard (v 1)"
$mod=([xml][IO.File]::ReadAllText("$dir\HostGuard.modinfo")).Mod
if($mod.version -cne '1' -or $mod.Properties.ModuleVersion -cne '2' -or $mod.Properties.ReleaseVersion -cne '1.0.1'){throw 'Mixed version fields'}
$doc.Mod.version='2'
[IO.File]::WriteAllText($source,$doc.OuterXml,[Text.UTF8Encoding]::new($false))
$rejected=$false
try{& "$work\src\Build.ps1" -Loader $Loader}catch{if($_.Exception.Message -ne 'Invalid Host Guard metadata'){throw};$rejected=$true}
if(!$rejected){throw 'Workshop version change accepted'}
'PASS Workshop v1 folder and manifest, signed module 2, release 1.0.1'
