-- Whole-file firmware APIs avoid streamed file userdata. Operation counters
-- below describe application I/O, not native file descriptors.
local R={}
local nativeLoadfile=loadfile
local counters={opens=0,closes=0,owned=0,max_owned=0,failures=0,fallbacks=0,last="",last_error="",
  operations_started=0,operations_completed=0,inflight=0,peak_inflight=0,
  reads=0,writes=0,loads=0,backend="none",
  read_retries=0,short_reads=0,recovered_reads=0,last_retry_error=""}
local function operation(kind,path,fn)
  counters[kind]=counters[kind]+1
  counters.operations_started=counters.operations_started+1
  counters.inflight=counters.inflight+1
  counters.peak_inflight=math.max(counters.peak_inflight,counters.inflight)
  counters.last=kind..":"..tostring(path)
  local ok,value,err=pcall(fn)
  counters.inflight=counters.inflight-1
  counters.operations_completed=counters.operations_completed+1
  if not ok or value==nil or value==false then
    counters.failures=counters.failures+1
    counters.last_error=tostring(err or value or ("I/O failed: "..path)):sub(1,1024)
    return nil,counters.last_error
  end
  return value
end
local function withFile(path,mode,fn)
  counters.backend="explicit-fallback";counters.fallbacks=counters.fallbacks+1
  local fd,reason=file.open(path,mode)
  if not fd then return nil,reason or ("cannot open "..path) end
  counters.opens=counters.opens+1;counters.owned=counters.owned+1
  counters.max_owned=math.max(counters.max_owned,counters.owned)
  local ok,value=pcall(fn,fd)
  local closed,closeResult=pcall(function() return fd:close() end)
  if closed and closeResult~=false then
    counters.closes=counters.closes+1;counters.owned=counters.owned-1
  else
    return nil,"close "..path..": "..tostring(closeResult)..(ok and "" or ("; operation: "..tostring(value)))
  end
  if not ok then return nil,value end
  return value
end
local function readContents(path,limit)
  local data,err
  if file and file.getcontents then
    counters.backend="whole-file"
    if not file.stat then data,err=file.getcontents(path)
    else
      -- The firmware can return a truncated string without an error. Compare
      -- against the filesystem size before allowing pixels/source to be used.
      for attempt=1,3 do
        if attempt>1 then
          counters.read_retries=counters.read_retries+1
          collectgarbage("collect")
        end
        local statOK,st=pcall(file.stat,path)
        local expected=statOK and type(st)=="table" and tonumber(st.size)
        if not expected or expected<0 then
          data=nil;err="cannot stat "..path
        elseif expected>limit then return nil,"file exceeds read limit: "..path
        else
          local ok,value,why=pcall(file.getcontents,path)
          if ok and type(value)=="string" and #value==expected then
            if attempt>1 then counters.recovered_reads=counters.recovered_reads+1 end
            return value
          end
          if ok and type(value)=="string" then
            if #value<expected then counters.short_reads=counters.short_reads+1 end
            err=string.format("read size mismatch: %s expected=%d got=%d",path,expected,#value)
          else err=tostring(why or value or ("cannot read "..path)) end
          data=nil
        end
        counters.last_retry_error=tostring(err):sub(1,1024)
      end
    end
  elseif file and file.open then
    data,err=withFile(path,"r",function(fd)
      local pieces,total={},0
      while true do
        local part,err=fd:read(4096)
        if err then error(err) end
        if not part or part=="" then break end
        total=total+#part
        assert(total<=limit,"file exceeds read limit: "..path)
        pieces[#pieces+1]=part
      end
      return table.concat(pieces)
    end)
  else return nil,"file reader unavailable: "..path end
  if type(data)~="string" then return nil,err or ("cannot read "..path) end
  if #data>limit then return nil,"file exceeds read limit: "..path end
  return data
end
function R.read(path,limit)
  return operation("reads",path,function() return readContents(path,limit or 2097152) end)
end
function R.write(path,data)
  return operation("writes",path,function()
    if file and file.putcontents then
      counters.backend="whole-file"
      local ok,err=file.putcontents(path,data)
      if not ok then return nil,err or ("cannot write "..path) end
      return true
    elseif file and file.open then
      return withFile(path,"w",function(fd)
        assert(fd:write(data),"cannot write "..path)
        return true
      end)
    end
    return nil,"file writer unavailable: "..path
  end)
end
function R.load(path)
  return operation("loads",path,function()
    -- Desktop locale tests expose a settings-only getcontents stub.
    if not (file and file.open) then
      counters.backend="loadfile-fallback";counters.fallbacks=counters.fallbacks+1
      return nativeLoadfile(path)
    end
    local source,err=readContents(path,2097152)
    if not source then return nil,err end
    -- Whole-file reading has completed before Lua compiles/executes source.
    return load(source,"@"..path,"t")
  end)
end
function R.stats()
  local copy={};for k,v in pairs(counters) do copy[k]=v end;return copy
end
return R
