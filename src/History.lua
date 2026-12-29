-- Kept on the loader's entry, independent of screen, world and native filter lifetime.
local function account(id)
    if type(id)~="string" or #id~=17 or not id:match("^%d+$") then return end
    local n=(tonumber(id:sub(1,9))-765611979)*100000000 + tonumber(id:sub(10))-60265728
    if n<1 or n>4294967295 then return end
    if n>=2147483648 then n=n-4294967296 end
    return n
end
local function clean(name)
    return (tostring(name or ""):gsub("[%[%]%c]"," "):gsub("^%s+",""):gsub("%s+$",""))
end

-- One user-data value keeps membership, display names and order together.
-- Never add a stored leaver to the recent list until they actually join.
local function readLeavers(db)
    local raw=db.GetValue("Leavers") or ""
    local result={rows={},byId={}}
    if raw=="" then return result,raw end
    assert(type(raw)=="string" and raw:sub(1,4)=="HG1\n" and raw:sub(-1)=="\n")
    for line in raw:sub(5):gmatch("([^\n]*)\n") do
        local id,name=line:match("^(%d+) (.*)$")
        assert(account(id) and not result.byId[id])
        local row={id=id,name=clean(name)}
        result.byId[id]=row
        table.insert(result.rows,row)
    end
    return result,raw
end
local function changeLeaver(db,id,name)
    assert(account(id))
    local stored,previous=readLeavers(db)
    local lines={"HG1\n"}
    if name~=nil then lines[#lines+1]=id.." "..clean(name).."\n" end
    for _,row in ipairs(stored.rows) do
        if row.id~=id then lines[#lines+1]=row.id.." "..row.name.."\n" end
    end
    local value=table.concat(lines)
    if value==previous then return stored end
    local ok=pcall(function()
        db.SetValue("Leavers",value)
        assert(db.GetValue("Leavers")==value)
    end)
    if not ok then
        pcall(db.SetValue,"Leavers",previous)
        return nil
    end
    return readLeavers(db)
end

local function recordGuest(entry,id,name)
    if not account(id) then return end
    entry.hgRecent=entry.hgRecent or {}
    entry.hgIndex=entry.hgIndex or {}
    local guest=entry.hgIndex[id]
    if not guest then
        guest={id=id,name=""}
        entry.hgIndex[id]=guest
        table.insert(entry.hgRecent,1,guest)
    end
    if name and name~="" then guest.name=name end
    return guest
end
