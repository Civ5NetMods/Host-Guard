  -- One entry per SteamID64 in a separate Civ V user-data store. Prefixing
  -- values with HG1 keeps numeric-looking names (e.g. 007) as SQLite text.
  -- Each name occupies a single line. Commas and quotes are ordinary text.
  local nameStore,records=nil,{}
  local function resetNameCache()
    nameStore=nil
    records={}
  end
  local function addNick(rec,raw)
    if type(raw)~="string" then return false end
    local name=raw:gsub("%c"," "):gsub("^%s+",""):gsub("%s+$","")
    if name=="" or name=="[unknown]" or rec.seen[name] then return false end
    rec.seen[name]=true
    rec.list[#rec.list+1]=name
    return true
  end
  local function readRecord(rec)
    if not nameStore then
      nameStore=assert(Modding.OpenUserData("Civ5HostGuardNames",1))
    end
    local raw=nameStore.GetValue(rec.key)
    if raw==nil or raw=="" then rec.new=true;return end
    -- Do not overwrite an unknown format if the package is downgraded.
    assert(type(raw)=="string" and raw:sub(1,4)=="HG1\n")
    for value in raw:sub(5):gmatch("[^\n]+") do addNick(rec,value) end
  end
  local function saveRecord(rec)
    local value="HG1\n"..table.concat(rec.list,"\n")
    nameStore.SetValue(rec.key,value)
    return nameStore.GetValue(rec.key)==value
  end
  local function remember(id,current,names)
    local rec=records[id]
    if not rec then
      rec={key="Names_"..id,list={},seen={}}
      records[id]=rec
      rec.writable=pcall(readRecord,rec)
    end
    local changed=addNick(rec,current)
    if names then
      for _,raw in ipairs(names) do
        if addNick(rec,raw) then changed=true end
      end
    end
    -- Only one write for the full Steam answer. A repeated slot refresh
    -- never needs to touch the database again for an already-known name.
    if (changed or rec.new) and rec.writable then
      rec.new=nil
      local ok,saved=pcall(saveRecord,rec)
      rec.writable=ok and saved
    end
    if not rec.writable and not rec.warned then
      rec.warned=true
      print("HG_AUTO name-history=memory-only")
    end
    return rec
  end
  local function previousNames(p,names)
    local rec=remember(p.id,p.rawName or p.name,names)
    local seen={[p.name]=true}
    local shown={}
    local function append(raw)
      local name=clean(raw)
      if name~="" and raw~="[unknown]" and not seen[name] then
        seen[name]=true
        shown[#shown+1]=name
      end
    end
    -- Preserve Steam's order, then add names that only this host remembers.
    for _,name in ipairs(names or {}) do append(name) end
    for _,name in ipairs(rec.list) do append(name) end
    return #shown>0 and table.concat(shown,", ") or uiText.noAliases,rec.writable
  end