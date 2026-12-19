# Test-only detachable build. The standard development package supplies the
# import libraries. Compile all four sources afresh, outside the package.
param([Parameter(Mandatory=$true)][string]$Loader,
      [Parameter(Mandatory=$true)][string]$Work,
      [Parameter(Mandatory=$true)][string]$LLVM)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$src="$root\src"
$libs="$root\out\native"
& "$src\CheckUI.ps1"
$policy=[IO.File]::ReadAllText("$src\Policy.lua")
$capacity=[regex]::Match($policy,'(?m)^local BAN_CAPACITY = ([1-9][0-9]*)\r?$').Groups[1].Value
if(!$capacity){throw 'Missing ban capacity'}
Push-Location -LiteralPath $Work
try{
    $flags=@('--target=i686-pc-windows-msvc','-std=c11','-O2','-ffreestanding','-Wall','-Wextra','-Werror',
        '-I',"$Loader\src",'-I',"$Loader\tests\Lifetime",'-I',"$src\native",'-DHG_MANAGED','-Dluaopen_Civ5HostGuard=BaseGuardTable',"-DHG_BAN_CAPACITY=$capacity")
    foreach($part in 'HostGuard','Aliases','Filter','Managed'){
        $source=if($part -eq 'Aliases'){"$src\Aliases.c"}else{"$src\native\$part.c"}
        $opts=if($part -eq 'HostGuard'){$flags}else{$flags | Where-Object {$_ -notlike '-Dluaopen*'}}
        & "$LLVM\clang.exe" @opts -c $source -o "$part.o"
        if($LASTEXITCODE){throw "Compile $part"}
    }
    & "$LLVM\ld.lld.exe" -flavor link /dll /machine:x86 /nodefaultlib /dynamicbase /nxcompat /Brepro /entry:DllMain@12 /out:Civ5HostGuard.dll Managed.o Filter.o HostGuard.o Aliases.o "$libs\Win.lib" "$libs\User.lib" "$libs\Lua.lib" "$libs\Http.lib"
    if($LASTEXITCODE){throw 'Link detachable Host Guard'}
    $imports=(& "$LLVM\llvm-readobj.exe" --coff-imports --coff-exports Civ5HostGuard.dll) -join [char]10
    if($LASTEXITCODE -or $imports -match 'VirtualProtect' -or $imports -notmatch 'Name: C5MLBindAdmission\b' -or
       $imports -notmatch 'Name: luaopen_Civ5HostGuard\b'){throw 'Unexpected detachable DLL imports or exports'}
    & "$LLVM\clang.exe" --target=i686-pc-windows-msvc -std=c11 -O2 -ffreestanding -Wall -Wextra -Werror -I "$Loader\src" -I "$Loader\tests\Lifetime" -I "$src\native" -c "$src\native\Resident.c" -o Resident.o
    if($LASTEXITCODE){throw 'Compile resident adapter'}
    # Check the real object contract without installing the game provider.
    & "$LLVM\clang.exe" --target=i686-pc-windows-msvc -std=c11 -O2 -ffreestanding -Wall -Wextra -Werror -I "$src\native" -c "$src\native\Gate.c" -o Gate.o
    if($LASTEXITCODE){throw 'Compile legacy provider fixture'}
    $required=& "$LLVM\llvm-nm.exe" --undefined-only Gate.o
    if($LASTEXITCODE){throw 'Missing standard provider object'}
    $defined=& "$LLVM\llvm-nm.exe" --defined-only Resident.o
    if($LASTEXITCODE){throw 'Missing adapter'}
    $names=@($required | ForEach-Object { if($_ -match '\b(_HG_\w+|_OpenGuardTable)$'){$Matches[1]} })
    if($names.Count -ne 6){throw 'Unexpected provider dependencies'}
    foreach($name in $names){
        if(!($defined -match (" T "+$name+'$'))){throw "Missing adapter symbol $name"}
    }
    'PASS detached Host Guard built without Gate.o, all six provider dependencies resolved'
}finally{Pop-Location}
