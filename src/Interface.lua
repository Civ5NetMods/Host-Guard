-- Shared by the lobby and the in-game screen. Missing settings keep the old behaviour.
local function readOption(db,key)
    local ok,value=pcall(function() return db.GetValue(key) end)
    return not ok or tonumber(value)~=0
end
local atlas
local function setImage(image,x,y)
    if atlas==nil then
        local api=request.entry.module
        local ok,path=pcall(api and api.HostGuardUIAtlas)
        atlas=ok and type(path)=="string" and path~="" and path or false
    end
    if not atlas then return false end
    local ok=pcall(function()
        assert(image:SetTexture(atlas)~=false)
        image:SetTextureOffsetVal(x,y)
    end)
    return ok
end
