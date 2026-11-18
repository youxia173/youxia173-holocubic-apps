-- Bounded diagnostics: RAM event ring, alternating minute snapshots, fault files.
local root,snapshot,resources=...
local D={}
local startedAt=millis and millis() or 0
local events,faults,elapsed,slot,errorSlot={}, {},0,0,0
local writeFailures,lastWriteError=0,""
local route="/api/ball-battle/diagnostics"
local registered=false
local function status()
  local usage=""
  if sys and sys.usage then
    local ok,u=pcall(sys.usage)
    if ok and type(u)=="table" then
      for _,k in ipairs({"heap_free","heap_used","psram_free"}) do
        usage=usage.." "..k.."="..tostring(u[k])
      end
    end
  end
  if resources and resources.stats then
    local s=resources.stats()
    -- Application operation accounting; these are not native FD counts.
    usage=usage..string.format(" io_active=%d io_started=%d io_completed=%d io_failures=%d io_backend=%s io_reads=%d io_writes=%d io_loads=%d read_retries=%d short_reads=%d recovered_reads=%d last_file=%s last_retry_error=%s",
      s.inflight,s.operations_started,s.operations_completed,s.failures,s.backend,s.reads,s.writes,s.loads,
      s.read_retries,s.short_reads,s.recovered_reads,s.last,s.last_retry_error)
  end
  return "v1.6.8 run_start_ms="..tostring(startedAt).." ms="..tostring(millis and millis() or 0).." "..snapshot()
    .." lua_kb="..string.format("%.1f",collectgarbage("count"))..usage
end
local function write(name,data)
  local writer=resources and resources.write or (file and file.putcontents)
  if writer then
    local ok,result,err=pcall(writer,root..name,data)
    if not ok or not result then
      writeFailures=writeFailures+1
      lastWriteError=tostring(err or result or "write failed"):sub(1,1024)
      print("[ball-battle] diagnostic write failed",name,lastWriteError)
    end
  end
end
function D.event(kind,detail)
  if #events>=24 then table.remove(events,1) end
  events[#events+1]=status().." event="..kind.." "..tostring(detail or ""):sub(1,512)
end
function D.flush()
  slot=1-slot
  write("diagnostic-status-"..slot..".txt",status().."\n"..table.concat(events,"\n"))
end
function D.fault(err)
  -- Keep both an old and a recent failure; startup/heartbeats never overwrite them.
  errorSlot=1-errorSlot
  local message=status().."\n"..tostring(err):sub(1,4096).."\n"..table.concat(events,"\n")
  if #faults>=2 then table.remove(faults,1) end
  faults[#faults+1]=message
  print("[ball-battle] "..message)
  write("diagnostic-error-"..errorSlot..".txt",message)
end
function D.heartbeat(ms)
  elapsed=elapsed+ms
  if elapsed>=60000 then elapsed=0;D.flush() end
end
function D.report()
  return status().."\nlog_write_failures="..writeFailures.." last_log_error="..lastWriteError
    .."\nRECENT EVENTS\n"..table.concat(events,"\n")
    .."\nRECENT FAULTS\n"..table.concat(faults,"\n---\n")
end
function D.stop()
  if registered and httpd and httpd.unregister then
    pcall(httpd.unregister,httpd.GET,route)
  end
  registered=false
end
if httpd and httpd.dynamic then
  local ok,err=pcall(httpd.dynamic,httpd.GET,route,function()
    return {status="200 OK",type="text/plain; charset=utf-8",
      headers={["Cache-Control"]="no-store"},body=D.report()}
  end)
  registered=ok and not err
  if not registered then D.event("diagnostic-route-failed",tostring(err)) end
end
D.event("boot");D.flush()
return D
