# Windows PowerShell. A separate x86 process holds a disposable copy of the
# native filter. No game, Steam, real profile, or network registration is used.
param([Parameter(Mandatory=$true)][string]$Game,
      [Parameter(Mandatory=$true)][string]$Loader,
      [switch]$Official,[string]$Trial)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$out=Join-Path $root 'out'
$channel=if($Official){'official\package'}else{'package'}
$source=Join-Path $out "$channel\Host Guard"
$name='Civ5HostGuard.dll'
$original=Join-Path $source $name
$hash=(Get-FileHash -LiteralPath $original).Hash
$record=[IO.File]::ReadAllBytes((Join-Path $source 'C5ML.module'))
if($record.Length -ne 372 -or [BitConverter]::ToString($record,148,32).Replace('-','') -cne $hash){throw 'Wrong test DLL'}
$child=[bool]$Trial
if(!$child){$Trial=[guid]::NewGuid().ToString('N')}
if($Trial -cnotmatch '^[0-9a-f]{32}$'){throw 'Invalid trial ID'}
$work=Join-Path $out "resident-$Trial"
$folder=Join-Path $work 'Module'
$pending=Join-Path $work 'Pending'
$dll=Join-Path $folder $name
$retired=Join-Path $pending $name
if(!$child){
    [void](New-Item -ItemType Directory -Path $work)
    [void](New-Item -ItemType Directory -Path $folder,$pending)
    Copy-Item -LiteralPath $original -Destination $dll
    $args32=@('-NoProfile','-ExecutionPolicy','RemoteSigned','-File',$PSCommandPath,'-Game',$Game,'-Loader',$Loader,'-Trial',$Trial)
    if($Official){$args32+='-Official'}
    & "$env:WINDIR\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" @args32
    if($LASTEXITCODE){throw "Resident filter failed. Fixture kept in $work"}
    # Simulate the following launch. Only touch the two verified lab files.
    foreach($path in $dll,$retired){
        if((Resolve-Path -LiteralPath $path).ProviderPath -ne $path -or
           (Get-FileHash -LiteralPath $path).Hash -cne $hash){throw 'Fixture changed'}
        Remove-Item -LiteralPath $path -ErrorAction Stop
    }
    foreach($dir in $folder,$pending,$work){[IO.Directory]::Delete($dir,$false)}
    "PASS next process removed both disposable copies, SHA256 $hash"
    return
}
foreach($path in $out,$work,$folder,$pending,$dll){
    if((Resolve-Path -LiteralPath $path).ProviderPath -ne $path -or
       ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Invalid path $path"}
}
if((Test-Path -LiteralPath $retired) -or (Get-FileHash -LiteralPath $dll).Hash -cne $hash){throw 'Unexpected fixture'}
. "$Loader\tests\LuaVM.ps1" -Game $Game
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class ResidentGuard {
    const string Lib=@"$dll";
    const CallingConvention C=CallingConvention.Cdecl;
    [DllImport(Lib,CallingConvention=C)] static extern void HG_BeginLobby();
    [DllImport(Lib,CallingConvention=C)] static extern void HG_EndLobby();
    [DllImport(Lib,CallingConvention=C)] static extern int HG_Ready();
    [DllImport(Lib,CallingConvention=C)] static extern int HG_SetSlot(uint id,uint slot);
    [DllImport(Lib,CallingConvention=C)] static extern int HG_ShouldDeny(int host,uint low,uint high);
    static bool Deny(uint id){return HG_ShouldDeny(1,id,0x01100001)==1;}
    public static void Check(uint current,uint previous){
        HG_BeginLobby();
        for(uint i=0;i<1024;i++){
            if(HG_Ready()!=0 || Deny(previous) || HG_SetSlot(i==0?current:0,i)!=i)
                throw new Exception("Stale or partial filter");
        }
        if(HG_Ready()!=1 || !Deny(current) || Deny(previous))throw new Exception("Wrong active list");
        HG_EndLobby();
        if(HG_Ready()!=0 || Deny(current) || HG_SetSlot(current,0)!=-1)
            throw new Exception("Inactive filter accepted stale state");
    }
}
"@
[ResidentGuard]::Check(10,9)
$process=Get-Process -Id $PID
$loaded=@($process.Modules | Where-Object {$_.FileName -eq $dll})
if($loaded.Count -ne 1){throw 'Expected one native module'}
$address=$loaded[0].BaseAddress
Move-Item -LiteralPath $dll -Destination $retired
if((Test-Path -LiteralPath $dll) -or (Get-FileHash -LiteralPath $retired).Hash -cne $hash){throw 'Move failed'}
[IO.Directory]::Delete($folder,$false)
[void](New-Item -ItemType Directory -Path $folder)
Copy-Item -LiteralPath $original -Destination $dll
for($i=11;$i -le 35;$i++){[ResidentGuard]::Check($i,($i-1))}
$process.Refresh()
$now=@($process.Modules | Where-Object {$_.ModuleName -eq $name})
if($now.Count -ne 1 -or $now[0].BaseAddress -ne $address){throw 'Original module replaced'}
'PASS resident DLL moved, directory recreated, replacement staged, same module remained loaded'
'PASS 25 filter reactivations without stale bans or partial lists'
