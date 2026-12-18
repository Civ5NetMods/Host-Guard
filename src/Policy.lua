-- Shared by the pre-host scan and the lobby. SteamID64 must stay a string.
-- Native.ps1 also reads this value when compiling the filter.
local BAN_CAPACITY = 1024
local AUTHOR_ID = "76561198157546799"
local function authorRow(row)
    if type(row) ~= "string" then return false end
    return row == AUTHOR_ID or row:match("^(%d+)%s") == AUTHOR_ID
end