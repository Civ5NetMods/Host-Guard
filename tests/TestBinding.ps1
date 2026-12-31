param([Parameter(Mandatory=$true)][string]$Game,[string]$LLVM=$env:CIV5_LLVM,[string]$Loader,[switch]$Release)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
if(!$Loader){$Loader=Join-Path (Split-Path $root) 'civ5-mod-loader'}
$work="$root\out\binding"
[void][IO.Directory]::CreateDirectory($work)
Push-Location -LiteralPath $work
try{
    @('LIBRARY KERNEL32.dll','EXPORTS','ExitProcess@4','GetEnvironmentVariableW@12','LoadLibraryW@4','FreeLibrary@4',
      'GetProcAddress@8','CreateFileW@28','CreateFileMappingW@24','MapViewOfFileEx@24','VirtualProtect@16','UnmapViewOfFile@4','CloseHandle@4') | Set-Content Win.def -Encoding ASCII
    & "$LLVM\llvm-dlltool.exe" -m i386 -k -d Win.def -l Win.lib
    if($LASTEXITCODE){throw 'Import library'}
    & "$LLVM\clang.exe" --target=i686-pc-windows-msvc -std=c11 -O2 -ffreestanding -Wall -Wextra -Werror -I "$Loader\src" -c "$PSScriptRoot\Binding.c" -o Binding.o
    if($LASTEXITCODE){throw 'Compile profile test'}
    & "$LLVM\ld.lld.exe" -flavor link /subsystem:console /machine:x86 /nodefaultlib /nxcompat /base:0x35000000 /entry:start /out:Binding.exe Binding.o Win.lib
    if($LASTEXITCODE){throw 'Link profile test'}
    $env:HG_CLIENT=if($Release){"$root\out\official\package\Host Guard\Civ5HostGuard.dll"}else{"$root\out\package\Host Guard\Civ5HostGuard.dll"}
    $env:HG_LUA="$Game\lua51_Win32.dll"
    $env:HG_CORE="$Game\Assets\DLC\Expansion2\CvGameCore_Expansion2.dll"
    if((Get-FileHash -LiteralPath $env:HG_LUA).Hash -ne 'B310EE97D2C847E9D48E50DC4147471DC4D8714767586CBE2C1B8CCDF397A212'){throw 'Lua version mismatch'}
    foreach($exe in 'CivilizationV.exe','CivilizationV_DX11.exe','CivilizationV_Tablet.exe'){
        $env:HG_PROFILE="$Game\$exe"
        & .\Binding.exe
        if($LASTEXITCODE){throw "$exe failed check at Binding.c line $LASTEXITCODE"}
        "PASS $exe non-executable image, Host Guard DLL profile, ABI 1/2, shared admission, Lua, room continuity, lobby lock and three reloads"
        'PASS BNW DLC reader, moved image, damaged SDK methods and per-player GUID queries'
    }
}finally{
    $env:HG_CLIENT=$null
    $env:HG_LUA=$null
    $env:HG_CORE=$null
    $env:HG_PROFILE=$null
    Pop-Location
}
