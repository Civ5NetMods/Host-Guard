param([Parameter(Mandatory=$true)][string]$Loader)
. "$Loader\src\Sign.ps1"
$work=[IO.Path]::GetFullPath("$PSScriptRoot\..\out\catalog-lab")
& "$Loader\src\Compile.ps1" -CatalogDirectory $work
$stage=[IO.Path]::GetFullPath("$PSScriptRoot\..\out\package")
$mods="$work\MODS"
[void][IO.Directory]::CreateDirectory($mods)
$hg="$mods\First package - renamed"
[void][IO.Directory]::CreateDirectory($hg)
foreach($f in Get-ChildItem -LiteralPath "$stage\Host Guard" -File){
 [IO.File]::Copy($f.FullName,"$hg\$($f.Name)",$true)
}
function New-Example([string]$id,[int]$version,[int]$api=1,[string]$suffix=""){
 $dir="$mods\$id-$version$suffix"
 [void][IO.Directory]::CreateDirectory($dir)
 $stem="C5ML$($id)Session"
 [IO.File]::WriteAllText("$dir\$stem.xml",('<Context Name="'+$stem+'"/>'))
 [IO.File]::WriteAllText("$dir\$stem.lua",'local r=PopupPriority["__Civ5ModLoader_12b7b28e_4384_4337_bdca_855387c8b75e_attach"];r.events={beforeHost=function() print("sample beforeHost") end}')
 Write-ModuleRecord -Path $dir -Id $id -Name $id -Version $version -Api $api
}
New-Example Sample 9
New-Example Sample 10
New-Example Sample 11 2
New-Example Repeat 2
New-Example Repeat 2 1 '-copy'
New-Example Future 1 2
New-Example Broken 1
[IO.File]::AppendAllText("$mods\Broken-1\C5MLBrokenSession.lua","-- changed")
New-Example Invalid 1
$bad="$mods\Invalid-1\C5ML.module"
$bytes=[IO.File]::ReadAllBytes($bad)
$bytes[26]=$bytes[26] -bxor 8
[IO.File]::WriteAllBytes($bad,$bytes)
[void][IO.Directory]::CreateDirectory("$mods\Ordinary")
[IO.File]::WriteAllText("$mods\Ordinary\Ordinary.modinfo","<Mod/>")
