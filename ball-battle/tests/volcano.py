"""Compare the optimized volcano with its captured, unmodified device source.

Run with Python + lupa. The baseline comes from the v1.6.7 complete package in
安装包/ or 归档/. A captured work/volcano/baseline.lua or --baseline PATH also works.
"""
from pathlib import Path
import argparse
import time
from zipfile import ZipFile
from lupa.lua54 import LuaRuntime

APP = Path(__file__).resolve().parents[1]
ROOT = APP / "代码"
WORKSPACE = APP.parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--baseline", type=Path)
args = parser.parse_args()
if args.baseline:
    baseline_source = args.baseline.read_text("utf8")
else:
    packages = [p for folder in ("归档", "安装包") for p in (APP / folder).glob("*v1.6.7_*.zip")]
    if packages:
        with ZipFile(packages[0]) as package:
            baseline_source = package.read("ball_battle/battle/characters_volcano.lua").decode("utf8")
    else:
        baseline_source = (WORKSPACE / "work/volcano/baseline.lua").read_text("utf8")

EXPOSE = """
____exports.__touch = function(p,b,d,r)
  if touchesGrown then return touchesGrown(p,b,d,r) end
  return distanceToGrown(p,b,d)<r
end
____exports.__grown = grownPoints
"""


def runtime(volcano_source):
    lua = LuaRuntime()

    def read(path):
        name = path.partition("/ball_battle/")[2]
        source = volcano_source if name == "battle/characters_volcano.lua" else (ROOT / name).read_text("utf8")
        if name == "battle/characters_volcano.lua":
            prefix, end = source.rsplit("return ____exports", 1)
            source = prefix + EXPOSE + "return ____exports" + end
        return source

    lua.globals().readModule = read
    lua.execute("""
    function loadfile(path)
      local f,err=load(readModule(path),'@'..path)
      if not f then return nil,err end
      return function(...)
        local result=f(...)
        if path:match('/characters_volcano.lua$') then volcanoModule=result end
        return result
      end
    end
    local root='/sd/apps/ball_battle/'
    roster=assert(loadfile(root..'fighters.lua'))()
    duel=assert(loadfile(root..'duel.lua'))(root,roster)
    local w=duel(31,31,function()end)
    touch=volcanoModule.__touch; grown=volcanoModule.__grown
    function value(v)
      if type(v)=='number' then return string.format('%.17g',v) end
      return tostring(v)
    end
    function dump(values)
      local parts={};for i,v in ipairs(values) do parts[i]=value(v) end
      return table.concat(parts,'|')
    end
    """)
    return lua


COLLISIONS = r"""
math.randomseed(49371)
local output={}
local fixtures={
 {{0,0},{0,0},{100,0},{120,20},{120,20},{70,55}},
 {{300,300},{350,315},{390,290},{440,306},{600,310}},
 {{10,10},{10.000000001,10},{10.000000002,10},{11,11}},
 {{600,600},{590,570},{595,550},{598,480},{600,0}},
}
for f,points in ipairs(fixtures) do
  local b={pts={},cum={0},embers={}}
  for i,p in ipairs(points) do
    b.pts[i]={x=p[1],y=p[2]}
    if i>1 then local q=points[i-1];b.cum[i]=b.cum[i-1]+math.sqrt((p[1]-q[1])^2+(p[2]-q[2])^2) end
  end
  b.length=b.cum[#points]
  local distances={0,1e-14,b.length+1,b.length/2,b.length,0,b.length*0.1,b.length}
  for _,d in ipairs(b.cum) do
    distances[#distances+1]=math.max(0,d-1e-10)
    distances[#distances+1]=d
    distances[#distances+1]=d+1e-10
  end
  for n=1,32 do distances[#distances+1]=math.random()*b.length end
  for _,d in ipairs(distances) do
    local pts=grown(b,d);local coords={f,d,#pts}
    for _,p in ipairs(pts) do coords[#coords+1]=p.x;coords[#coords+1]=p.y end
    output[#output+1]='G|'..dump(coords)
    for _,reach in ipairs({0,1e-9,0.25,6.3,25,100}) do
      for _,p in ipairs(b.pts) do
        for _,scale in ipairs({0,1-1e-12,1,1+1e-12,-1}) do
          local q={x=p.x+reach*scale,y=p.y}
          output[#output+1]=touch(q,b,d,reach) and '1' or '0'
          q={x=p.x,y=p.y+reach*scale}
          output[#output+1]=touch(q,b,d,reach) and '1' or '0'
        end
      end
      for n=1,12 do
        local q={x=math.random()*650-25,y=math.random()*650-25}
        output[#output+1]=touch(q,b,d,reach) and '1' or '0'
      end
    end
  end
end
return table.concat(output,'\n')
"""

SIMULATIONS = r"""
local output={}
local function snapshot(w,seed,other,n)
  local row={seed,other,n,w.phase,w.winner or -1,w.time,w.fightTime,w.rng.state,w.effects.rng.state}
  for _,b in ipairs(w.balls) do
    for _,k in ipairs({'hp','alive','pinned','invulnerable','disarmed','radius','speedFactor',
                      'slowTimer','slowFactor','rootTimer','disarmTimer'}) do row[#row+1]=value(b[k]) end
    row[#row+1]=b.pos.x;row[#row+1]=b.pos.y;row[#row+1]=b.vel.x;row[#row+1]=b.vel.y
  end
  for _,s in ipairs(w.stats) do
    for _,k in ipairs({'damageDealt','healing','hits','biggestHit'}) do row[#row+1]=value(s[k]) end
  end
  for _,a in ipairs(w.abilities) do
    if a.owner.charId=='volcano' then
      for _,k in ipairs({'charge','nextLavaTick','burnTicksLeft','burnTimer','onLava'}) do row[#row+1]=value(a[k]) end
      local er=a.eruption
      row[#row+1]=er and dump({er.t,er.holding,er.crumbled}) or '-'
    end
  end
  output[#output+1]=dump(row)
end
for _,seed in ipairs({173,90817}) do
  for other=1,#roster do
    math.randomseed(seed+other)
    local w=other%2==0 and duel(other,31,function()end) or duel(31,other,function()end)
    for n=1,1300 do
      w:step(.01)
      if n%25==0 or w.phase=='finished' then snapshot(w,seed,other,n) end
      if w.phase=='finished' then break end
    end
  end
end
-- More seeds and longer mirror matches cover repeated eruption/crumble cycles.
for _,seed in ipairs({1,19,173,899,9401,65535}) do
  math.randomseed(seed)
  local w=duel(31,31,function()end)
  for n=1,4000 do
    w:step(.01)
    if n%25==0 or w.phase=='finished' then snapshot(w,seed,31,n) end
    if w.phase=='finished' then break end
  end
end
return table.concat(output,'\n')
"""

RENDERING = r"""
local output={}
local function line(...) output[#output+1]='L|'..dump({...}) end
local function rect(...) output[#output+1]='R|'..dump({...}) end
local function text(...) output[#output+1]='T|'..dump({...}) end
local ctx=assert(loadfile('/sd/apps/ball_battle/battle_canvas.lua'))(line,rect,text,function()end)
local samples={[180]=true,[201]=true,[220]=true,[239]=true,[270]=true,[350]=true,[510]=true,[550]=true,[590]=true}
for _,seed in ipairs({173,9109}) do
  math.randomseed(seed)
  local w=duel(31,31,function()end)
  for n=1,600 do
    w:step(.01)
    if samples[n] then
      output[#output+1]='FRAME|'..seed..'|'..n
      for _,layer in ipairs({'renderBack','renderUnderBall','renderFront'}) do
        for _,a in ipairs(w.abilities) do ctx:reset();a[layer](a,ctx) end
      end
    end
  end
end
return table.concat(output,'\n')
"""

RENDERING_BATCHED = RENDERING.replace(
    "local ctx=", """polylineCalls=0
local function polyline(points,count,col,width)
  polylineCalls=polylineCalls+1
  for i=3,count*2,2 do line(points[i-2],points[i-1],points[i],points[i+1],col,width) end
end
local ctx=""",
).replace("(line,rect,text,function()end)", "(line,rect,text,function()end,polyline)")

BATCH_BOUNDARIES = r"""
local function capture(batched)
  local output={}
  local function line(...) output[#output+1]=dump({...}) end
  local function polyline(points,count,col,width)
    assert(count>=2 and #points>=count*2)
    for i=3,count*2,2 do line(points[i-2],points[i-1],points[i],points[i+1],col,width) end
  end
  local ctx=assert(loadfile('/sd/apps/ball_battle/battle_canvas.lua'))(
    line,function()error('unexpected fill')end,function()end,function()end,polyline)
  for _,budget in ipairs({0,1,2,4,180}) do
    for _,alpha in ipairs({0,0.099,0.1,1}) do
      for _,width in ipairs({0,1,4.2,120}) do
        for _,rotated in ipairs({false,true}) do
          ctx:reset();ctx.budget=budget;ctx.globalAlpha=alpha;ctx.lineWidth=width;ctx.strokeStyle='#abc'
          if rotated then ctx:translate(11,19);ctx:rotate(.37) end
          ctx:beginPath()
          ctx:moveTo(-100,-100);ctx:lineTo(-100,-100);ctx:lineTo(0,0);ctx:lineTo(.01,.01)
          ctx:lineTo(400,200);ctx:lineTo(400,200);ctx:lineTo(600,600);ctx:lineTo(900,900)
          ctx:moveTo(600,0);ctx:lineTo(600,0);ctx:lineTo(0,600);ctx:closePath()
          if batched then ctx:strokeBatched() else ctx:stroke() end
          output[#output+1]='budget='..ctx.budget
          -- Reuse the same scratch table with a shorter path. Stale tail points
          -- must not become segments when the native count is supplied.
          ctx.budget=4;ctx:beginPath();ctx:moveTo(100,200);ctx:lineTo(300,200)
          if batched then ctx:strokeBatched() else ctx:stroke() end
          output[#output+1]='short-budget='..ctx.budget
        end
      end
    end
  end
  return table.concat(output,'\n')
end
assert(capture(false)==capture(true),'batched clipping, zero-length segments, budgets or stale tail differ')
return 'PASS'
"""


def compare(label, code):
    results = [lua.execute(code) for lua in engines]
    if results[0] != results[1]:
        a, b = [s.splitlines() for s in results]
        for i, (left, right) in enumerate(zip(a, b), 1):
            if left != right:
                raise AssertionError(f"{label} record {i}\nbaseline: {left}\ncandidate: {right}")
        raise AssertionError(f"{label} record counts differ: {len(a)} vs {len(b)}")
    print(f"PASS {label}: {len(results[0].splitlines())} exact records", flush=True)


started = time.monotonic()
engines = [runtime(baseline_source), runtime((ROOT / "battle/characters_volcano.lua").read_text("utf8"))]
compare("contact boundaries and growth", COLLISIONS)
compare("154 seeded roster matchups + 6 longer volcano mirrors; HP/state/positions/RNG", SIMULATIONS)
compare("canvas primitives at growth, hold, fade and crumble frames", RENDERING)
compare("native batch path expanded to identical segment primitives", RENDERING_BATCHED)
assert engines[0].globals().polylineCalls == 0
assert engines[1].globals().polylineCalls > 0, "candidate did not exercise native batching"
assert engines[1].execute(BATCH_BOUNDARIES) == "PASS"
print("PASS batch edge cases: clipped/duplicate vertices, alpha, widths, budgets and reused point buffers")

# Exercise the actual main.lua wrappers, including their retained header damage
# flag, rather than duplicating the formula from those wrappers in the test.
main_source = (ROOT / "main.lua").read_text("utf8")
wrappers = main_source[main_source.index("local function line("):main_source.index("local imageStyle=")]
engines[1].globals().wrappers = wrappers
engines[1].execute(r"""
lv_canvas_draw_line=function()end;lv_canvas_draw_polyline=function()end
local make=assert(load('local headerTouched=false;local headerHeight=16;local canvas=1;local floor=math.floor;\n'
  ..wrappers..'\nreturn line,polyline,function(v)if v~=nil then headerTouched=v end;return headerTouched end'))
local line,polyline,touched=make()
for _,width in ipairs({1,2,4,12}) do
  for _,y in ipairs({-1,0,15,16,16+width-1,16+width,200}) do
    local points={63,y,100,100,255,y+1,100,0} -- tail must be ignored for count=2/3
    for count=2,3 do
      touched(false)
      for i=3,count*2,2 do line(points[i-2],points[i-1],points[i],points[i+1],0xff4400,width) end
      local expected=touched()
      touched(false);polyline(points,count,0xff4400,width)
      assert(touched()==expected,'retained header damage differs for batch wrapper')
    end
  end
end
""")
print("PASS actual main.lua line/polyline header invalidation")
print(f"Volcano regression passed in {time.monotonic()-started:.1f}s")
