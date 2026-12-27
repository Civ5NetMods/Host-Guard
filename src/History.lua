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
