"""Run with Python, lupa (Lua 5.4), and Pillow. Device files are read unmodified."""
from pathlib import Path
from lupa.lua54 import LuaRuntime
from PIL import Image

root = Path(__file__).resolve().parents[1] / "代码"
lua = LuaRuntime()
lua.globals().readModule = lambda path: (root / path.split("/ball_battle/")[1]).read_text("utf8")
lua.globals().hasImage = lambda s: (root / s.split("/ball_battle/")[1]).is_file()
lua.execute("""
function loadfile(p) return load(readModule(p),'@'..p) end
function lv_scr_act()return 1 end
function lv_obj_clean()end
function lv_canvas_create()return 2 end
function lv_canvas_fill_bg()end
function lv_canvas_draw_rect()end
function lv_canvas_draw_line()end
function lv_canvas_draw_text()end
function lv_canvas_draw_img(c,x,y,path) assert(hasImage(path),path); imagePath=path end
tmr={create=function()return {alarm=function(self,ms,repeatMode,f)frame=f end}end}
""")
lua.execute("""
handlers={}
key={LEFT=1, RIGHT=2, UP=3, DOWN=4, HOME=5, START=1, SHORT=2,
     LONG_START=3, LONG_REPEAT=4, LONG_END=5,
     off=function() handlers={} end, on=function(k,f) handlers[k]=f end}
""")
lua.execute((root / "main.lua").read_text("utf8") + "\n" +
            Path(__file__).with_name("tilt.lua").read_text("utf8"))
lua.execute("BALL_BATTLE_APP=nil")  # Start a fresh instance for the roster suite.
for locale, folder in [("zh-CN", ""), ("zh_Hant_HK", "tw/"), ("en-US", "en/"), ("ja-JP", "ja/")]:
    lua.globals().testLocale = locale
    lua.globals().expectedAssets = "S:/apps/ball_battle/assets/" + folder
    lua.execute("""
    file={getcontents=function(p) return p=="/sd/settings.json" and testLocale or "invalid" end}
    json={decode=function(raw) assert(raw~="invalid"); return {locale=raw} end}
    """)
    lua.execute((root / "main.lua").read_text("utf8") + """
    assert(imagePath==expectedAssets.."menu_arena.png")
    action("right");action("ok")
    for i=1,#labels do action("left");action("right") end
    action("ok");render();action("back");action("back");action("right");action("ok")
    for i=1,#labels do
      assert(imagePath==expectedAssets.."guide"..i..".png")
      action("right")
    end
    BALL_BATTLE_APP=nil
    """)
lua.execute("file=nil;json=nil")
lua.execute((root / "main.lua").read_text("utf8") + """
action("right");action("ok");action("ok")
local now=160
millis=function() return now end
local simulate=step
step=function() simulate();now=now+5 end
frame()
assert(tick==4 and carry==120)
step=simulate;now=200;frame()
assert(tick==20 and carry==0)
millis=nil;BALL_BATTLE_APP=nil
""")
lua.execute((root / "main.lua").read_text("utf8") + """
assert(#labels==77)
action('right'); action('right'); action('ok')
for i=1,#labels do assert(imagePath:match('/guide'..i..'.png$'));action('right') end
assert(guidePage==1);action('back'); action('left');action('ok')
for i=1,#labels do
  assert(left==i and right==i%#labels+1);action('left');action('right')
end

-- Capture actual canvas rectangles. Decode each digit independently and
-- check the three-digit health readout fits the 22-pixel ball.
local oldRect=lv_canvas_draw_rect
local samples={{1,0},{4,1},{4,5},{1,8},{0,5},{0,1},{1,4}}
local expected={'1111110','0110000','1101101','1111001','0110011',
                '1011011','1011111','1110000','1111111','1111011'}
for _,hp in ipairs({0,1,9,10,99,100,101,115,128,999}) do
  local pixels={}
  lv_canvas_draw_rect=function(_,x,y,w,h,style)
    assert(style.bg_opa==255)
    assert(style.bg_color==0 and (w==1 or h==1))
    for py=y,y+h-1 do for px=x,x+w-1 do
      assert((px-100)^2+(py-100)^2<=11^2)
      pixels[py*320+px]=true
    end end
  end
  drawBallHP(100,100,hp,0)
  local str=tostring(hp)
  local left=100-math.floor((#str*6-1)/2)
  for i=1,#str do
    local bits=''
    for _,p in ipairs(samples) do
      bits=bits..(pixels[(96+p[2])*320+left+(i-1)*6+p[1]] and '1' or '0')
    end
    assert(bits==expected[tonumber(str:sub(i,i))+1],str)
  end
end
lv_canvas_draw_rect=oldRect

-- Measure the actual HUD rectangles after RGB565 quantization.
local function luminance565(c)
  local function linear(v)
    if v<=0.04045 then return v/12.92 end
    return ((v+0.055)/1.055)^2.4
  end
  return 0.2126*linear((c>>19)/31)+0.7152*linear(((c>>10)&63)/63)
       + 0.0722*linear(((c>>3)&31)/31)
end
for id=1,#labels do
  start(id,id)
  for _,hp in ipairs({100,50,1,0}) do
    if hp==50 then balls[1].tint=0xffffff; balls[2].tint=0x000000
    elseif hp==1 then balls[1].tint=0x000000; balls[2].tint=0xffffff end
    balls[1].hp=hp
    balls[2].hp=hp
    local bars={[9]={},[169]={}}
    lv_canvas_draw_rect=function(_,x,y,w,h,style)
      if y==232 and bars[x] then
        assert(h==5)
        table.insert(bars[x],{w,luminance565(style.bg_color)})
      end
    end
    drawFight()
    for _,ball in ipairs(balls) do
      local light=luminance565(ball.tint or colors[id])
      local black,white=(light+0.05)/0.05,1.05/(light+0.05)
      assert(ball.hpInk==(black>=white and 0 or 0xffffff))
    end
    for _,bar in pairs(bars) do
      assert(bar[1][1]==142)
      if hp==0 then assert(#bar==1)
      else
        assert(#bar==2 and bar[2][1]==math.floor(142*hp/100))
        assert((bar[2][2]+0.05)/(bar[1][2]+0.05)>=5,labels[id])
      end
    end
  end
end
lv_canvas_draw_rect=oldRect

-- Isolate each weapon from overtime, physics and other sources of damage.
local function pair(id)
  start(id,2)
  local b,e=balls[1],balls[2]
  b.x,b.y,b.vx,b.vy=200,200,300,0
  e.x,e.y,e.vx,e.vy=290,200,0,0
  return b,e
end
local function run(b,e,last)
  for i=tick+1,last do tick=i;extra.update(b,e,tick) end
end
local b,e=pair(7);run(b,e,20);assert(e.hp<100 and b.head and e.vx<0,'anchor')
b,e=pair(8);run(b,e,100);assert(e.hp<100 and not e.held and b.ready>tick,'fishhook')
b,e=pair(9);e.x=34;extra.wall(b,0,200,1,0);run(b,e,20);assert(e.hp==97 and #e.poison==1)
for t=21,320 do extra.poison(e,t) end;assert(e.hp==94 and #e.poison==0)
b,e=pair(10);e.x=100;extra.wall(b,0,200,1,0);run(b,e,1);assert(e.hp==99 and e.webSlow==36)
b,e=pair(11);run(b,e,130);assert(e.hp==95 and #b.objects==0)
b,e=pair(12);run(b,e,150);assert(#b.objects==1)
local grenade=b.objects[1];run(b,e,grenade.boom-1);e.x,e.y=grenade.x,grenade.y
run(b,e,grenade.boom);assert(e.hp==95)
b,e=pair(13);e.x=302;run(b,e,1);assert(e.hp==90 and e.disarm==251)
b,e=pair(14);run(b,e,320);assert(b.web and b.web.untilTick and e.frozen>tick and e.hp<100)
b,e=pair(15);run(b,e,210);assert(e.hp==86 and not e.held and not b.planted)
b,e=pair(16);e.x,e.y=300,300;run(b,e,490);assert(b.board and b.immune)
run(b,e,850);assert(e.hp<100 and not b.immune)
-- Same-step hits stay separate, and healing cannot cancel a damage label.
b,e=pair(5); b.facing=0;latch(b,e,1,0);tick=10
drain(b,e);damage(b,3)
assert(b.hp==100 and e.hp==97 and #hitLabels==2)
damage(e,2);assert(#hitLabels==3 and hitLabels[3].lane~=hitLabels[1].lane)
e.immune=true;damage(e,10);assert(#hitLabels==3)
e.immune=false;e.hp=4;damage(e,15);assert(hitLabels[4].label=='-4')
start(9,3);assert(#hitLabels==0)
e=balls[2];e.poison={{left=3,due=100}}
for t=1,300 do tick=t;extra.poison(e,t) end
assert(#hitLabels==3 and hitLabels[3].label=='-1')
local drawn={}
lv_canvas_draw_text=function(c,x,y,w,value,style)
  if value:match('^%-') then drawn[#drawn+1]={x=x,y=y,value=value,alpha=style.opa} end
end
drawDamage();assert(#drawn==2 and drawn[2].value=='-1')
tick=tick+55;drawDamage();assert(drawn[4].y<drawn[2].y and drawn[4].alpha<255)
tick=tick+13;drawDamage();assert(#hitLabels==0 and #drawn==4)
lv_canvas_draw_text=function() end
-- Every ordered matchup must finish without invalid coordinates or a missing sprite.
for a=1,16 do for c=1,16 do
  start(a,c);render()
  for i=1,60000 do
    step(); if i%50==0 then render() end
    if state=='result' then break end
  end
  assert(state=='result',a..' vs '..c)
  for _,p in ipairs(balls) do assert(p.x==p.x and p.y==p.y) end
end end
-- Borrowed powers must instantiate actual ability classes, and rebirth must
-- precede the world KO check. Both hooks cross the lazy module boundary.
local ids={}
for i,r in ipairs(roster) do ids[r[2]]=i end
start(ids.thief,ids.phoenix)
local thief,phoenix=world.balls[1],world.balls[2]
world.abilities[1]:onBallContact({other=phoenix,point=phoenix.pos,normal={x=1,y=0},closingSpeed=100})
assert(world.abilities[1].loot and phoenix.disarmed and phoenix.hp<100)
world:damage(phoenix,999,{kind='overtime'})
assert(phoenix.alive and phoenix.hp>0 and phoenix.invulnerable)
world:damage(phoenix,999,{kind='overtime'})
assert(not phoenix.alive)
-- Exercise original ability hooks and rendering on both sides, including
-- mirror matches, borrowed abilities and matches across engine generations.
local function runPorted(a,c)
  start(a,c);render()
  local healthChanged=false
  for i=1,60000 do
    step()
    if i%47==0 then render() end
    if balls[1].hp~=100 or balls[2].hp~=100 then healthChanged=true end
    if state=='result' then break end
  end
  assert(state=='result' and healthChanged,labels[a]..' / '..labels[c])
end
for i=17,#labels do
  local ok,err=pcall(function()
    runPorted(i,1+i%16)
    runPorted(17+(i+9)%61,i)
    runPorted(i,i)
  end)
  assert(ok,labels[i]..': '..tostring(err))
end
mode='arena';round=0;nextRound()
local seen={}
for n=1,256 do
  local p,q=balls[1],balls[2];seen[p.id]=true;seen[q.id]=true
  assert(p.id~=q.id)
  for i=1,60000 do step();if state=='result' then break end end
  assert(state=='result');nextRound()
  if p.hp>q.hp then assert(balls[1].id==p.id and balls[2].id~=q.id)
  elseif q.hp>p.hp then assert(balls[2].id==q.id and balls[1].id~=p.id) end
end
for id=1,#labels do if not seen[id] then print('Not drawn in this random series:',labels[id]) end end
""")
for image in (root / "assets").rglob("*.png"):
    with Image.open(image) as im:
        im.verify()
print("Passed: 10 ability checks, 77 guide pages, 256 legacy matchups, 183 mixed and mirror matches, 256 arena rounds.")

# Lua integers on the device are signed 32 bit. Desktop Lua can silently
# accept a uint32 mask that raises during Phoenix's first volley on device.
for module in (root / "battle").glob("*.lua"):
    assert " & 4294967295" not in module.read_text("utf8"), module.name
