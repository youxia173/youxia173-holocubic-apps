from pathlib import Path
from lupa.lua54 import LuaRuntime
root=Path(__file__).resolve().parents[1]/'代码'
lua=LuaRuntime()
lua.globals().readModule=lambda p:(root/p.split('/ball_battle/')[1]).read_text('utf8')
lua.execute('''
function loadfile(p) return load(readModule(p),'@'..p) end
function lv_scr_act()return 1 end
function lv_obj_clean()end
function lv_canvas_create()return 2 end
function lv_canvas_fill_bg()end
function lv_canvas_draw_rect()end
function lv_canvas_draw_line()end
function lv_canvas_draw_text()end
function lv_canvas_draw_img()end
tmr={create=function()return {alarm=function(self,ms,m,f)frame=f end}end}
writes={};file={putcontents=function(path,data) writes[path]=data;return true end}
''')
lua.execute((root/'main.lua').read_text('utf8')+'''
mode='arena';round=1;start(rosterIndex.blasters,rosterIndex.cobweb);balls[1].hp=0;finishRound()
local original=start
local attempts=0
start=function(a,b)
 attempts=attempts+1
 if attempts<=2 then balls={};error('injected SD I/O failure') end
 return original(a,b)
end
pauseMs=0;frame()
assert(pendingRound and pendingRound[2]==10 and round==1)
local candidate=pendingRound[1]
assert(retryMs==1000)
for i=1,26 do frame() end
assert(attempts==2 and retryMs==2000)
for i=1,51 do frame() end
assert(state=='fight' and round==2 and not pendingRound)
assert(balls[1].id==candidate and balls[2].id==10)
assert(writes[rootDir..'diagnostic-error-1.txt']:find('injected SD I/O failure',1,true))
assert(writes[rootDir..'diagnostic-error-0.txt']:find('injected SD I/O failure',1,true))
local prior=writes[rootDir..'diagnostic-error-1.txt']
diagnostics.heartbeat(60000)
assert(writes[rootDir..'diagnostic-error-1.txt']==prior)
assert(writes[rootDir..'diagnostic-status-0.txt']:find('round=2',1,true) or writes[rootDir..'diagnostic-status-1.txt']:find('round=2',1,true))
file.putcontents=function() error('SD unavailable') end
assert(pcall(diagnostics.fault,'another failure'))
file=nil
assert(pcall(diagnostics.flush))
print('PASS: retained pairing, delayed retries/backoff, round increment once, heartbeat and fault retention, failed log writes')
''')
