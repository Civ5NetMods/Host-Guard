-- Shared by the pre-host scan and the lobby. SteamID64 must stay a string.
-- Native.ps1 also reads this value when compiling the filter.
local BAN_CAPACITY = 1024
local AUTHOR_ID = "76561198157546799"
local function authorRow(row)
    if type(row) ~= "string" then return false end
    return row == AUTHOR_ID or row:match("^(%d+)%s") == AUTHOR_ID
end

-- A write can succeed even if its verification throws. Restore and verify
-- both sides before reporting failure. Never kick on an uncertain outcome.
local function saveSlot(db,key,previous,value,apply)
    local touched=false
    local function write(row)
        db.SetValue(key,row)
        return (db.GetValue(key) or "")==row
    end
    local function change()
        if not write(value) then return false end
        if not apply then return true end
        touched=true
        return apply(value)
    end
    local ok,saved=pcall(change)
    if ok and saved then return true end
    local restored,verified=pcall(write,previous)
    if not restored or not verified then return "uncertain" end
    if touched then
        local valid,applied=pcall(apply,previous)
        if not valid or not applied then return "uncertain" end
    end
    return false
end
