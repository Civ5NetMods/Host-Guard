param([Parameter(Mandatory=$true)][string]$Game,[string]$Loader)
$ErrorActionPreference='Stop'
$source=$PSScriptRoot
if(!$Loader){
 $parent=Split-Path (Split-Path $PSScriptRoot)
 $Loader=Join-Path $parent 'Net-Mod-Loader'
 if(!(Test-Path -LiteralPath $Loader)){$Loader=Join-Path $parent 'civ5-mod-loader'}
}
. "$Loader\tests\LuaVM.ps1" -Game $Game
$module=[IO.File]::ReadAllText("$source\..\src\NameHistory.lua")
$common=@"
local id="76561198157546798"
local raw,writes=nil,0
local Modding={OpenUserData=function(s,v)
    assert(s=="Civ5HostGuardNames" and v==1)
    return {
        SetValue=function(k,val) assert(k=="Names_"..id); raw=val; writes=writes+1 end,
        GetValue=function(k) assert(k=="Names_"..id); return raw end
    }
end}
local function clean(s) return s end
local names={"007", "O'Neil, Jr.", "\208\144\208\189\208\189\208\176", "\240\159\154\128"}
for i=1,100 do names[#names+1]="guest_"..i end
"@
$write=@"
remember(id,"007",names)
assert(writes==1)
return (raw:gsub(".",function(c)return string.format("%02x",c:byte())end))
"@
$read=@"
raw=("@HEX@"):gsub("%x%x",function(c)return string.char(tonumber(c,16))end)
local history,ok=previousNames({id=id,name="007"},{"007",names[2],names[2]})
assert(ok and writes==0 and history==table.concat(names,", ",2))
return "PASS SQLite reopen in second Lua VM, 104 aliases, no duplicate writes"
"@
$start=$common+[char]10+$module+[char]10
$hex=[PathVM]::Check($start+$write)
node --no-warnings "$source\TestStorage.cjs" write $hex
if($LASTEXITCODE){throw 'SQLite write failed'}
$row=node --no-warnings "$source\TestStorage.cjs" read
if($LASTEXITCODE -or $row -cne $hex){throw 'SQLite mismatch'}
[PathVM]::Check($start+$read.Replace('@HEX@',$row))

# Carry only the serialized value between independent Lua VMs and DB handles.
$history=[IO.File]::ReadAllText("$source\..\src\History.lua")+[char]10+@'
local raw
local db={
    GetValue=function(k) assert(k=="Leavers");return raw end,
    SetValue=function(k,value) assert(k=="Leavers");raw=value end
}
local first,second="76561197960265739","76561197960265740"
local function restore(s)raw=s:gsub("%x%x",function(c)return string.char(tonumber(c,16))end)end
local function hex()return (raw:gsub(".",function(c)return string.format("%02x",c:byte())end))end
'@ + [char]10
$writeMarks=@'
assert(changeLeaver(db,first,"007"))
assert(changeLeaver(db,second,"O'Neil\nJr."))
assert(changeLeaver(db,first,"\208\144\208\189\208\189\208\176"))
return hex()
'@
$removeMark=@'
restore("@HEX@")
local marks=readLeavers(db)
assert(#marks.rows==2 and marks.rows[1].id==first and marks.byId[first].name=="\208\144\208\189\208\189\208\176")
assert(marks.byId[second].name=="O'Neil Jr.")
assert(changeLeaver(db,first,nil))
return hex()
'@
$checkMarks=@'
restore("@HEX@")
local marks=readLeavers(db)
assert(#marks.rows==1 and not marks.byId[first] and marks.rows[1].id==second)
raw="HG1\ninvalid\n"
assert(not pcall(changeLeaver,db,second,nil) and raw=="HG1\ninvalid\n")
return "PASS SQLite leavers: mark, rename, restart, remove, restart, retain other marks, reject malformed data"
'@
foreach($step in $writeMarks,$removeMark){
    $hex=[PathVM]::Check($history+$step.Replace('@HEX@',$row))
    node --no-warnings "$source\TestStorage.cjs" write $hex leavers
    if($LASTEXITCODE){throw 'Leaver SQLite write failed'}
    $row=node --no-warnings "$source\TestStorage.cjs" read - leavers
    if($LASTEXITCODE -or $row -cne $hex){throw 'Leaver SQLite mismatch'}
}
[PathVM]::Check($history+$checkMarks.Replace('@HEX@',$row))
