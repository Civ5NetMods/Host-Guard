# Run in Test.ps1's 32-bit process with Civ V's Lua runtime already loaded.
param([Parameter(Mandatory=$true)][string]$Dll)
$ErrorActionPreference='Stop'
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class BanTableCheck {
    const string Lib=@"$Dll";
    const CallingConvention C=CallingConvention.Cdecl;
    [DllImport(Lib,CallingConvention=C)] static extern void HG_BeginLobby();
    [DllImport(Lib,CallingConvention=C)] static extern void HG_EndLobby();
    [DllImport(Lib,CallingConvention=C)] static extern int HG_Ready();
    [DllImport(Lib,CallingConvention=C)] static extern int HG_SetSlot(uint id,uint slot);
    [DllImport(Lib,CallingConvention=C)] static extern int HG_ShouldDeny(int host,uint low,uint high);
    static void Check(bool ok,string msg){if(!ok)throw new Exception(msg);}
    static bool Deny(uint id){return HG_ShouldDeny(1,id,0x01100001)==1;}
    public static void Run(){
        HG_BeginLobby();
        try {
            for(uint i=0;i<1023;i++) Check(HG_SetSlot(i+1,i)==i,"fill");
            Check(HG_Ready()==0 && !Deny(1),"partial list");
            Check(HG_SetSlot(1,1024)==-1 && HG_Ready()==0,"invalid index");
            Check(HG_SetSlot(1024,1023)==1023 && HG_Ready()==1,"publish");
            for(uint i=1;i<=1024;i++) Check(Deny(i),"missing id "+i);
            Check(!Deny(1025) && HG_ShouldDeny(0,1024,0x01100001)==0,"unrelated user");
            Check(HG_SetSlot(0,256)==256 && !Deny(257) && Deny(1024),"hole");
            Check(HG_SetSlot(0,1023)==1023 && !Deny(1024) && Deny(1023),"shrink");
            Check(HG_SetSlot(uint.MaxValue,1023)==1023 && Deny(uint.MaxValue),"grow");
            HG_EndLobby();
            Check(!Deny(1) && !Deny(uint.MaxValue),"closed");
            HG_BeginLobby();
            for(uint i=0;i<1024;i++) Check(HG_SetSlot(0,i)==i,"empty");
            Check(HG_Ready()==1 && !Deny(1) && !Deny(uint.MaxValue),"stale account");
            Check(HG_SetSlot(21,1023)==1023 && Deny(21),"sparse list");
            Check(HG_SetSlot(0,1023)==1023 && !Deny(21),"clear last");
        } finally { HG_EndLobby(); }
    }
}
"@
[BanTableCheck]::Run()
$test=@"
local g=assert(package.loadlib([==[$Dll]==],"luaopen_Civ5HostGuard"))()
assert(g.C5MLCanToggle()==1)
local t=g.HostGuardBegin()
assert(g.C5MLCanToggle()==0)
for i=0,1022 do assert(g.HostGuardSlot(0,i,t)==i) end
assert(g.HostGuardReady(t)==0 and g.HostGuardSlot(1,1024,t)==-1)
assert(g.HostGuardSlot(-1,1023,t)==1023 and g.HostGuardReady(t)==1)
assert(g.C5MLCanToggle()==0)
assert(g.HostGuardEnd(t)==1 and g.C5MLCanToggle()==1)
local nextToken=g.HostGuardBegin()
assert(g.HostGuardEnd(t)==0 and g.C5MLCanToggle()==0)
assert(g.HostGuardEnd(nextToken)==1 and g.C5MLCanToggle()==1)
return "PASS capacity native filter and Lua bridge, all 1024 slots"
"@
[PathVM]::Check($test)
