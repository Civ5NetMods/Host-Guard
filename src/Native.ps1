param([Parameter(Mandatory=$true)][string]$Destination,
 [string]$LLVM=$env:CIV5_LLVM,[string]$Loader,[switch]$Managed)
$ErrorActionPreference='Stop'
if(!$LLVM){$LLVM=Split-Path (Get-Command llvm-dlltool.exe -ErrorAction Stop).Source}
$root=Split-Path $PSScriptRoot
$policy=[IO.File]::ReadAllText("$PSScriptRoot\Policy.lua")
$limits=[regex]::Matches($policy,'(?m)^local BAN_CAPACITY = ([1-9][0-9]*)\r?$')
if($limits.Count -ne 1){throw 'Expected one BAN_CAPACITY in Policy.lua'}
$capacity=[int]$limits[0].Groups[1].Value
$base="$PSScriptRoot\native"
$dir="$root\out\native"
[void][IO.Directory]::CreateDirectory($dir)
Push-Location -LiteralPath $dir
try{
 (Get-Content "$base\Lua.def")+@('lua_tolstring','lua_pushlstring') | Set-Content Lua.def -Encoding ASCII
 (Get-Content "$base\Win.def")+@('GetTickCount@0','CreateThread@24','FreeLibrary@4','FreeLibraryAndExitThread@8','GlobalLock@4','GlobalUnlock@4','GlobalSize@4') | Set-Content Win.def -Encoding ASCII
 @('LIBRARY user32.dll','EXPORTS','OpenClipboard@4','GetClipboardData@4','CloseClipboard@0','GetActiveWindow@0','GetForegroundWindow@0','GetKeyState@4')|Set-Content User.def -Encoding ASCII
 @('LIBRARY winhttp.dll','EXPORTS','WinHttpOpen@20','WinHttpConnect@16','WinHttpOpenRequest@28','WinHttpSetTimeouts@20','WinHttpSetOption@16','WinHttpSendRequest@28','WinHttpReceiveResponse@8','WinHttpQueryHeaders@24','WinHttpReadData@16','WinHttpCloseHandle@4')|Set-Content Http.def -Encoding ASCII
 [IO.File]::Copy("$base\Hash.def","$dir\Hash.def",$true)
 @('WriteFile@20','CreateDirectoryW@8','GetFileAttributesW@4','GetShortPathNameW@12') | Add-Content Win.def -Encoding ASCII
 @('LIBRARY shell32.dll','EXPORTS','SHGetFolderPathW@20') | Set-Content Shell.def -Encoding ASCII
 foreach($lib in 'Win','User','Lua','Http','Hash','Shell'){
  & "$LLVM\llvm-dlltool.exe" -m i386 -k -d "$lib.def" -l "$lib.lib"
  if($LASTEXITCODE){throw $lib}
 }
 function Compile-HostGuardSource([string]$File,[string]$Object,[string[]]$Flags=@()){
  & "$LLVM\clang.exe" --target=i686-pc-windows-msvc -std=c11 -O2 -ffreestanding -Wall -Wextra -Werror @Flags -I $base -c $File -o $Object
  if($LASTEXITCODE){throw $File}
 }
 Compile-HostGuardSource "$root\tests\LinkTest.c" LinkTest.o @('-ffunction-sections')
 & "$LLVM\ld.lld.exe" -flavor link /subsystem:console /machine:x86 /nodefaultlib /opt:ref /entry:mainCRTStartup /out:LinkTest.exe LinkTest.o Win.lib User.lib Lua.lib Http.lib
 if($LASTEXITCODE){throw 'Link test build failed'}
 & "$dir\LinkTest.exe"
 if($LASTEXITCODE){throw 'Profile link test failed'}
 'PASS Steam overlay dispatch, exact SteamID64, disabled overlay, profile URLs and clipboard validation'
 $options=@('-Dluaopen_Civ5HostGuard=BaseGuardTable')
 $provider='Gate.o'
 if($Managed){
    $provider='Managed.o'
    & node "$PSScriptRoot\ScoreArt.cjs" "$dir\ScoreArt.inc"
    if($LASTEXITCODE){throw 'Score icon generation failed'}
    $options+=@('-DHG_HOOKS','-I',$dir)
    Compile-HostGuardSource "$base\HooksClient.c" Managed.o @('-I',"$Loader\src")
 }else{
    Compile-HostGuardSource "$base\Gate.c" Gate.o
 }
 Compile-HostGuardSource "$base\HostGuard.c" Guard.o ($options+@('-I',"$Loader\src"))
 Compile-HostGuardSource "$base\Filter.c" Filter.o @("-DHG_BAN_CAPACITY=$capacity")
 Compile-HostGuardSource "$PSScriptRoot\Aliases.c" Aliases.o
 & "$LLVM\ld.lld.exe" -flavor link /dll /machine:x86 /nodefaultlib /dynamicbase /nxcompat /Brepro /entry:DllMain@12 "/out:$dir\Civ5HostGuard.dll" $provider Filter.o Guard.o Aliases.o Win.lib User.lib Lua.lib Http.lib Hash.lib Shell.lib
 if($LASTEXITCODE){throw 'DLL link failed'}
 [IO.File]::Copy("$dir\Civ5HostGuard.dll","$Destination\Civ5HostGuard.dll",$true)
}finally{Pop-Location}
