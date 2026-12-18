-- Narrow JSON decoder for Steam's array of alias records. Never evaluate remote text.
local function parseAliases(s)
  if type(s)~="string" or #s>16384 then return nil end
  local p=1
  local function ws()
    while p<=#s do
      local b=s:byte(p)
      if b~=32 and b~=9 and b~=10 and b~=13 then return end
      p=p+1
    end
  end
  local function take(c)
    ws()
    if s:sub(p,p)~=c then return false end
    p=p+1
    return true
  end
  local function u16()
    local h=s:sub(p,p+3)
    assert(#h==4 and h:match("^%x+$"))
    p=p+4
    return tonumber(h,16)
  end
  local function utf8(n)
    local f=math.floor
    if n<128 then return string.char(n) end
    if n<2048 then return string.char(192+f(n/64),128+n%64) end
    if n<65536 then return string.char(224+f(n/4096),128+f(n/64)%64,128+n%64) end
    return string.char(240+f(n/262144),128+f(n/4096)%64,128+f(n/64)%64,128+n%64)
  end
  local escapes={['"']='"',['\\']='\\',['/']='/',b='\b',f='\f',n='\n',r='\r',t='\t'}
  local function quoted()
    assert(take('"'))
    local parts={}
    while p<=#s do
      local b=s:byte(p)
      assert(b>=32)
      if b==34 then p=p+1;return table.concat(parts) end
      if b==92 then
        local c=s:sub(p+1,p+1)
        p=p+2
        if c=='u' then
          local n=u16()
          if n>=55296 and n<=56319 then
            assert(s:sub(p,p+1)=="\\u")
            p=p+2
            local tail=u16()
            assert(tail>=56320 and tail<=57343)
            n=65536+(n-55296)*1024+tail-56320
          end
          assert(n<55296 or n>57343)
          parts[#parts+1]=utf8(n)
        else
          parts[#parts+1]=assert(escapes[c])
        end
      else
        local start=p
        repeat p=p+1;b=s:byte(p) until not b or b==34 or b==92 or b<32
        parts[#parts+1]=s:sub(start,p-1)
      end
    end
    error("missing quote")
  end
  local names={}
  assert(take('['))
  if not take(']') then
    repeat
      assert(take('{') and #names<32)
      local name
      repeat
        local k=quoted()
        assert(take(':'))
        ws()
        if k=="newname" then
          assert(not name)
          name=quoted()
        elseif s:sub(p,p)=='"' then
          quoted()
        else
          local first=p
          while p<=#s and s:sub(p,p):match("[%d%.%+%-eEalntruf]") do p=p+1 end
          local v=s:sub(first,p-1)
          assert(v=='null' or v=='true' or v=='false' or tonumber(v))
        end
      until not take(',')
      assert(take('}') and name and #name<=512)
      names[#names+1]=name
    until not take(',')
    assert(take(']'))
  end
  ws()
  assert(p>#s)
  return names
end