local request=PopupPriority["__Civ5ModLoader_12b7b28e_4384_4337_bdca_855387c8b75e_attach"]
if not request then return end
-- @include Policy.lua
if request.kind=="InGame" then
    -- @include InGame.lua
    return
end
if request.kind~="Session" then return end
local function hgEntry() return request.entry end
local function hgModule()
    local entry=hgEntry()
    local g=entry and entry.state=="ready" and entry.module
    if type(g)=="table" and type(g.HostGuardNetwork)=="function" then
        local valid,state=pcall(g.HostGuardNetwork)
        if valid and state==6 then return g end
    end
end
local function hgCancelPending()
    local g=hgModule()
    if g and g.pending then
        local token=g.pending
        g.pending=nil
        g.HostGuardEnd(token)
    end
end
local function hgLeave()
    hgCancelPending()
    local g=hgModule()
    if g and g.lobby then
        local token=g.lobby
        g.lobby=nil
        g.HostGuardEnd(token)
    end
end
local hgPrepare=(function()
-- Call from a context that owns both the private module and the Civ V user
-- database, before hosting. A returned token means the list was published.
-- The result does not certify delivery of any request by Steam.
local function account(row)
    if authorRow(row) then return 0 end
    if row==nil or row=="" then return 0 end
    if type(row)~="string" then return nil end
    local id=row:match("^(%d+) ")
    if not id or #id~=17 then return nil end
    -- Do not round a 64-bit Steam ID through a Lua double.
    local value=(tonumber(id:sub(1,9))-765611979)*100000000+tonumber(id:sub(10))-60265728
    if value<1 or value>4294967295 then return nil end
    if value>=2147483648 then value=value-4294967296 end
    return value
end
return function(g,modding)
    if not g or type(g.HostGuardNetwork)~="function" or g.HostGuardNetwork()~=6 then
        return nil,"network-unavailable"
    end
    local token=g.HostGuardBegin()
    if type(token)~="number" or token<1 then return nil,"begin" end
    local function fill()
        local db=modding.OpenUserData("Civ5HostGuard",1)
        if not db then return false end
        local slots={}
        for i=1,BAN_CAPACITY do
            slots[i]=account(db.GetValue("Ban"..i))
            if slots[i]==nil then return false end
        end
        for i=1,BAN_CAPACITY do
            if g.HostGuardSlot(slots[i],i-1,token)~=i-1 then return false end
        end
        return g.HostGuardReady(token)==1 and g.HostGuardNetwork()==6
    end
    local ok,ready=pcall(fill)
    if not ok or not ready then
        g.HostGuardEnd(token)
        return nil,"list-unavailable"
    end
    return token
end
end)()
local function beforeHost()
    local function prepare()
        hgLeave()
        hgEntry().hgMatch=nil
        local g=hgModule()
        if not g then return "no-module" end
        local token,why=hgPrepare(g,Modding)
        g.pending=token
        return token and "published" or why
    end
    local ok,reason=pcall(prepare)
    print("HG_AUTO before-host="..tostring(ok and reason or "error"))
end
request.events={beforeHost=beforeHost, cancel=hgCancelPending, leave=hgLeave}
