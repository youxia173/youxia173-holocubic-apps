"""File ownership and SD-independent diagnostics tests (Python + lupa)."""
from pathlib import Path
from lupa.lua54 import LuaRuntime

root = Path(__file__).resolve().parents[1] / "代码"
lua = LuaRuntime()
lua.execute("""
storage={script='assert(live==0); return 173',broken='not valid Lua !',data=string.rep('x',9000)}
live,closed=0,0
file={open=function(path,mode)
  if openFail then return nil end
  live=live+1
  local pos=1
  return {
    read=function(self,n)
      if readFail then error('read exploded') end
      local data=storage[path] or ''
      if pos>#data then return nil end
      local part=data:sub(pos,pos+n-1);pos=pos+#part;return part
    end,
    write=function(self,data)
      if writeThrow then error('write exploded') end
      if writeFail then return nil end
      storage[path]=data;return true
    end,
    close=function() live=live-1;closed=closed+1 end
  }
end}
httpd={GET=1,dynamic=function(method,path,handler) routePath=path;routeHandler=handler end,
       unregister=function(method,path) assert(path==routePath);unregistered=true end}
""")
lua.globals().resources = lua.execute((root / "file_resources.lua").read_text("utf8"))
lua.execute("""
assert(#resources.read('data')==9000 and live==0)
assert(resources.load('script')()==173 and live==0)
assert(not resources.load('broken') and live==0)
readFail=true;assert(not resources.read('data') and live==0);readFail=false
assert(not resources.read('data',8) and live==0)
writeThrow=true;assert(not resources.write('out','a') and live==0);writeThrow=false
writeFail=true;assert(not resources.write('out','a') and live==0);writeFail=false
assert(resources.write('out','ok') and storage.out=='ok' and live==0)
openFail=true;assert(not resources.read('data') and live==0);openFail=false
local s=resources.stats()
assert(s.owned==0 and s.opens==s.closes and s.opens==closed and s.max_owned==1 and s.failures==6)
""")
diagnostic_factory = lua.eval("function(source) return assert(load(source)) end")(
    (root / "diagnostics.lua").read_text("utf8")
)
lua.globals().diagnostics = diagnostic_factory(
    "/test/", lua.eval("function()return 'round=72 p1=mimic' end"), lua.globals().resources
)
lua.execute("""
assert(routePath=='/api/ball-battle/diagnostics')
openFail=true
diagnostics.fault('too many open files')
diagnostics.flush()
local before=resources.stats().opens
local response=routeHandler()
assert(response.status=='200 OK' and response.body:find('too many open files',1,true))
assert(response.body:find('log_write_failures=2',1,true))
assert(response.body:find('io_active=0',1,true))
assert(resources.stats().opens==before) -- HTTP diagnostics do not touch SD.
diagnostics.stop();assert(unregistered)
openFail=false
""")
# Desktop harnesses expose either whole-file helpers or loadfile only.
lua.execute("""
file={getcontents=function(p) return p=='script' and 'return 12' or 'abc' end,
      putcontents=function()return true end,
      open=function() error('whole-file APIs must take priority') end}
loadfile=function() return function()return 12 end end
""")
lua.globals().fallback = lua.execute((root / "file_resources.lua").read_text("utf8"))
lua.execute("""
assert(fallback.read('x')=='abc' and fallback.write('x','y'))
assert(fallback.load('script')()==12 and fallback.stats().fallbacks==0)
local s=fallback.stats()
assert(s.operations_started==3 and s.operations_completed==3 and s.inflight==0)
assert(s.backend=='whole-file' and s.opens==0 and s.reads==1 and s.writes==1 and s.loads==1)
file.getcontents=function() error('whole read failed') end
assert(not fallback.read('x') and fallback.stats().inflight==0)
file.getcontents=function() return 'recovered' end
assert(fallback.read('x')=='recovered')
file.putcontents=function() return nil end
assert(not fallback.write('x','y') and fallback.stats().inflight==0)
file.putcontents=function()return true end
assert(fallback.write('x','y'))
s=fallback.stats();assert(s.operations_started==7 and s.operations_completed==7 and s.failures==2)
file=nil
assert(fallback.load('x')()==12 and fallback.stats().backend=='loadfile-fallback')
""")
lua.execute("""
attempts=0
file={stat=function()return {size=6} end,
      open=function()error('must use whole file')end,
      getcontents=function() attempts=attempts+1;return attempts==1 and 'abc' or 'abcdef' end}
""")
lua.globals().checked = lua.execute((root / "file_resources.lua").read_text("utf8"))
lua.execute("""
assert(checked.read('short-once')=='abcdef')
local s=checked.stats()
assert(s.read_retries==1 and s.short_reads==1 and s.recovered_reads==1 and s.failures==0)
file.getcontents=function()return 'abc' end
local data,err=checked.read('always-short')
assert(not data and err:find('expected=6 got=3',1,true))
s=checked.stats()
assert(s.read_retries==3 and s.short_reads==4 and s.recovered_reads==1 and s.failures==1)
assert(s.operations_started==2 and s.operations_completed==2 and s.inflight==0)
attempts=0
file.stat=function()return {size=9}end
file.getcontents=function()attempts=attempts+1;return attempts==1 and 'return' or 'return 42'end
assert(checked.load('source')()==42)
s=checked.stats();assert(s.short_reads==5 and s.recovered_reads==2 and s.failures==1)
""")
print("PASS: explicit ownership, whole-file priority, short-read size checks/recovery, source verification, SD-independent HTTP")
