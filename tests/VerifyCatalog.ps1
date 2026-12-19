param([Parameter(Mandatory=$true)][string]$Game,[string]$Loader,
 [string]$LLVM=$env:CIV5_LLVM,[switch]$Release,[switch]$CrossCheck)
$ErrorActionPreference='Stop'
if(!$LLVM){$LLVM=Split-Path (Get-Command llvm-dlltool.exe -ErrorAction Stop).Source}
$metadata=[xml][IO.File]::ReadAllText("$PSScriptRoot\..\src\HostGuard.modinfo")
$expectedVersion=[int]$metadata.Mod.Properties.ModuleVersion
if(!$Loader){
 $parent=Split-Path (Split-Path $PSScriptRoot)
 $Loader=Join-Path $parent 'Net-Mod-Loader'
 if(!(Test-Path -LiteralPath $Loader)){$Loader=Join-Path $parent 'civ5-mod-loader'}
}
$root=Split-Path $PSScriptRoot
$output=if($Release){'out\official'}else{'out'}
$package=if($Release -xor $CrossCheck){'out\official'}else{'out'}
$fixture="$root\$output\catalog"
$moduleRoot="$root\$package\package"
$lab="$Loader\$output\installer\native"
if(!(Test-Path -LiteralPath "$moduleRoot\Host Guard\C5ML.module")){throw 'Missing package'}
[void][IO.Directory]::CreateDirectory($fixture)
# Compile the catalog with the selected public key and isolated module directory.
$key=(Get-Content -LiteralPath "$lab\Key.h" -TotalCount 1)
@($key,('#define TEST_ROOT L"'+$moduleRoot.Replace('\','\\')+'"')) | Set-Content -LiteralPath "$fixture\Key.h" -Encoding ASCII
Push-Location -LiteralPath $fixture
try{
 & "$LLVM\clang.exe" --target=i686-pc-windows-msvc -std=c11 -O2 -ffreestanding -Wall -Wextra -Werror -DCML_TEST -I $fixture -c "$Loader\src\Catalog.c" -o Fixture.o
 if($LASTEXITCODE){throw 'compile'}
 & "$LLVM\ld.lld.exe" -flavor link /dll /noentry /machine:x86 /nodefaultlib /dynamicbase /nxcompat /Brepro /out:Fixture.dll Fixture.o "$lab\Win.lib" "$lab\Lua.lib" "$lab\Hash.lib" "$lab\Shell.lib"
 if($LASTEXITCODE){throw 'link'}
}finally{Pop-Location}
. "$Loader\tests\LuaVM.ps1" -Game $Game
$test=@"
local catalog=assert(package.loadlib([==[$fixture\Fixture.dll]==],"luaopen_C5MLCatalog"))
local t=catalog()
assert(t.ok==1 and t.rejected==0 and #t.items==1)
local m=t.items[1]
assert(m.managed==$([int](([IO.File]::ReadAllBytes("$moduleRoot\Host Guard\C5ML.module")[12] -band 16) -ne 0)))
assert(m.id=="HostGuard" and m.name=="Host Guard" and m.version==$expectedVersion and m.api==1 and m.native==1 and m.Lobby~=0 and m.Session~=0)
assert(not m.problem and m.base and m.check=="HostGuardNetwork" and m.expected==6)
return "PASS catalog verified Host Guard v$expectedVersion"
"@
if($CrossCheck){
 $test=@"
local catalog=assert(package.loadlib([==[$fixture\Fixture.dll]==],"luaopen_C5MLCatalog"))
local t=catalog()
assert(t.ok==1 and t.rejected==1 and #t.items==0)
return "PASS rejected package signed for the other catalog"
"@
}
[PathVM]::Check($test)
