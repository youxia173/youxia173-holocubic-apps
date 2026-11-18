-- Ball Battle v1.6.8, Cubic Lua / 320x240.
if BALL_BATTLE_APP then BALL_BATTLE_APP.stop() end
local game = {}
BALL_BATTLE_APP = game
local colors = {0x43caba, 0xff923c, 0xc28aff, 0xffdb53, 0xf67387, 0x9695ff,0x88bacb,0x59d9df,0xa8d65e,0xbcc7ed,0xb9d6f6,0xf6ad55,0xf5ba82,0xc68ffe,0x89caf1,0xf0d8a3}
local rootDir="/sd/apps/ball_battle/"
local resources=assert(loadfile(rootDir.."file_resources.lua"))()
local imageRoot="S:/apps/ball_battle/assets/"..assert(resources.load(rootDir.."language.lua"))(resources)
local roster=assert(resources.load(rootDir.."fighters.lua"))()
local labels,rosterIndex={},{}
local barColors={}
-- Lift dim team colors once at startup, keeping their hue on the dark track.
local function linearLight(channel)
  local v=channel/255
  if v<=0.04045 then return v/12.92 end
  return ((v+0.055)/1.055)^2.4
end
for i,r in ipairs(roster) do
  labels[i]=r[1]
  rosterIndex[r[2]]=i
  if not colors[i] then colors[i]=tonumber(r[5]:sub(2),16) end
  local c=colors[i]
  local red,green,blue=c>>16,(c>>8)&255,c&255
  if 0.2126*linearLight(red)+0.7152*linearLight(green)+0.0722*linearLight(blue)<0.32 then
    c=((153+red*2//5)<<16) | ((153+green*2//5)<<8) | (153+blue*2//5)
  end
  barColors[i]=c
end
local newDuel,world,context

local bg, ink, muted = 0x0c1420, 0xf1f6fc, 0x9eb1c6
local modes={"arena","free","guide"}
local menuIndex, guidePage=1,1
local state, mode = "menu", "arena"
local left, right = 1, 2 -- free battle selections
local round, pauseMs, carry = 0, 0, 0
local balls, tick, stopped, padLast = {}, 0, false, 0
local champion,streak=0,0
local rawUI
local diagnostics=assert(resources.load(rootDir.."diagnostics.lua"))(rootDir,function()
  local a,b=balls[1] or {},balls[2] or {}
  return string.format("mode=%s state=%s round=%d tick=%d champion=%d streak=%d p1=%s hp1=%s p2=%s hp2=%s",
    mode,state,round,tick,champion,streak,labels[a.id] or "-",tostring(a.hp),labels[b.id] or "-",tostring(b.hp)).." p1_id="..(roster[a.id] and roster[a.id][2] or "-").." p2_id="..(roster[b.id] and roster[b.id][2] or "-")..(rawUI and (" ui_pack_bytes="..rawUI.stats().packed_bytes.." ui_bytes="..rawUI.stats().bytes.." ui_misses="..rawUI.stats().misses) or "")
end,resources)
local floor, sqrt = math.floor, math.sqrt
math.randomseed(millis and millis() or 1)

-- Keep hit events separate from healing and from other hits in the same step.
local hitLabels={}
local hitLifetime=68 -- simulation ticks
local resultAge=0
local hitOffsets={0,-12,12,-22,22}
local function showHit(target,loss)
  if loss>0 then
    if #hitLabels>=64 then table.remove(hitLabels,1) end
    local lane=1
    if target.lastHit and tick-target.lastHit<24 then
      lane=target.hitLane%#hitOffsets+1
    end
    target.hitLane,target.lastHit=lane,tick
    hitLabels[#hitLabels+1]={x=target.x,y=target.y,born=tick,lane=lane,
      label="-"..loss,heavy=loss>=10}
  end
end
local function damage(target,amount,overtime)
  if target.immune and not overtime then return 0 end
  local loss=math.min(amount,math.max(0,target.hp))
  target.hp=target.hp-amount
  showHit(target,loss)
  return loss
end
local extra=assert(resources.load(rootDir..'skills.lua'))(damage)

local function fighter(id, x, side)
  local angle = (math.random() - 0.5) * 2.4
  local b = {id=id, x=x, y=220+math.random(160), vx=side*300*math.cos(angle),
    vy=300*math.sin(angle), hp=100, lines={}, beam=false, laserWait=20,
    shockEnd=0, zapAt=0, frozen=0, ready=0, pulses=0, pulseAt=0}
  if id==5 then b.facing=math.atan(b.vy,b.vx) end
  if id==6 then b.trains={}; b.departures=0 end
  if id>=7 then b.color=colors[id];extra.init(b) end
  return b
end

local hudDirty,primeNextFrame=true,false
local function start(first, second)
  -- The display can coalesce the launch render with the first timer frame.
  hudDirty,primeNextFrame=true,true
  hitLabels={}
  resultAge=0
  world=nil
  if rawUI then rawUI.releaseBrowse() end
  -- Reclaim the previous round before firmware I/O and new ability construction.
  collectgarbage("collect")
  if first>16 or second>16 then
    if not newDuel then newDuel=assert(resources.load(rootDir.."duel.lua"))(rootDir,roster,resources) end
    balls={{id=first,lines={},x=150,y=300,hp=100,frozen=0,shockEnd=0},
           {id=second,lines={},x=450,y=300,hp=100,frozen=0,shockEnd=0}}
    world=newDuel(first,second,function(ball,loss)
      local target=balls[ball.team+1]
      target.x,target.y=ball.pos.x,ball.pos.y
      showHit(target,loss)
    end)
  else
    balls={fighter(first,150,1),fighter(second,450,-1)}
  end
  carry = 0
  tick, state = 0, "fight"
end

local function challenger(first, second)
  local pool = {}
  for id=1,#labels do
    if id~=first and id~=second then pool[#pool+1]=id end
  end
  return pool[math.random(#pool)]
end

local function finishRound()
  state="result";pauseMs=2000
  diagnostics.event("result")
  local a,b=balls[1].hp,balls[2].hp
  if mode=="arena" and a~=b then
    local side=a>b and 1 or 2
    streak=champion==side and math.min(999,streak+1) or 1
    champion=side
  end
end

local pendingRound
local function nextRound()
  local a,b
  if pendingRound then a,b=pendingRound[1],pendingRound[2]
  else
  if round==0 then
    champion,streak=0,0
    a=math.random(#labels)
    b=challenger(a)
  else
    local p,q=balls[1],balls[2]
    a,b=p.id,q.id
    if p.hp>q.hp then b=challenger(a,b)
    elseif q.hp>p.hp then a=challenger(a,b) end
    -- A draw replays the same pairing.
  end
    pendingRound={a,b}
  end
  diagnostics.event("next",a..","..b)
  start(a,b)
  round=round+1
  pendingRound=nil
  diagnostics.event("started")
end

-- Track vertices are recorded at changes of direction. Straight motion needs
-- only its endpoints, even on a long diagonal across the arena.
local function trackPoint(track,x,y)
  local last=track[#track]
  local length=0
  if last then
    local dx,dy=x-last.x,y-last.y
    length=sqrt(dx*dx+dy*dy)
    if length<0.1 then return end
    last.ux,last.uy=dx/length,dy/length
  end
  track[#track+1]={x=x,y=y,s=(last and last.s or 0)+length}
end

local function railBounce(b,x,y)
  if not b.rail then
    b.rail={}
    b.stops=0
    trackPoint(b.rail,x,y)
    trackPoint(b.rail,b.x,b.y)
    return
  end
  trackPoint(b.rail,b.x,b.y)
  b.stops=b.stops+1
  if b.stops==3 then
    trackPoint(b.rail,x,y)
    local wagons=math.min(24,8+3*b.departures)
    b.trains[#b.trains+1]={track=b.rail,head=0,go=tick+25,wagons=wagons,hits={},total=0}
    b.departures=b.departures+1
    b.rail=nil
  end
end

local function release(b,e)
  local cx,cy=math.cos(b.angle),math.sin(b.angle)
  b.latched=false
  b.ready=tick+100
  b.vx,b.vy=e.vx*0.3+375*cx,e.vy*0.3+375*cy
  b.x,b.y=b.x+5*cx,b.y+5*cy
  b.facing=math.atan(b.vy,b.vx)
  b.recover=true
end

local function latch(b,e,nx,ny)
  if b.id~=5 or b.held or e.held or e.immune or (b.disarm or 0)>tick or e.latched or tick<b.ready then return end
  if nx*math.cos(b.facing)+ny*math.sin(b.facing)<-0.173648 then return end
  b.latched=true
  b.angle=math.atan(-ny,-nx)
  b.spin=math.random(2)==1 and -0.009 or 0.009
  b.detachAt,b.biteAt=tick+200,tick+10
end

local function turn(from,to,fraction)
  local delta=(to-from+math.pi)%(2*math.pi)-math.pi
  return from+delta*fraction
end

local function drain(b,e)
  if not b.latched then return end
  if e.immune or b.held then release(b,e);return end
  b.angle=b.angle+b.spin
  local x=e.x+64*math.cos(b.angle)
  local y=e.y+64*math.sin(b.angle)
  if x<34 or y<34 or x>566 or y>566 then
    b.angle=turn(b.angle,math.atan(300-e.y,300-e.x),0.113)
    x=e.x+64*math.cos(b.angle); y=e.y+64*math.sin(b.angle)
  end
  b.x,b.y=math.min(566,math.max(34,x)),math.min(566,math.max(34,y))
  b.facing=b.angle+math.pi
  if tick>=b.biteAt then
    local drained=damage(e,math.min(3,math.max(0,e.hp)))
    b.hp=b.hp+drained
    b.biteAt=b.biteAt+42
  end
  if tick>=b.detachAt then release(b,e) end
end

-- Visit visible cars from tail to engine in a single pass over the rails.
local function visitCars(train,visit,enemy,owner)
  if tick<train.go then return end
  local track=train.track
  local segment=1
  for car=train.wagons,0,-1 do
    local length=car==0 and 46 or 34
    local front=train.head-(car==0 and 0 or 52+(car-1)*40)
    local back=math.max(0,front-length)
    front=math.min(front,track[#track].s)
    if front>back then
      local mid=(front+back)*0.5
      while segment<#track-1 and mid>track[segment+1].s do segment=segment+1 end
      local p=track[segment]
      local offset=mid-p.s
      if visit(train,car,p.x+offset*p.ux,p.y+offset*p.uy,p.ux,p.uy,(front-back)*0.5,enemy,owner) then return end
    end
  end
end

local function trainHit(train,car,x,y,ux,uy,half,e,owner)
  if e.immune or train.hits[car] then return end
  local dx,dy=e.x-x,e.y-y
  local along=dx*ux+dy*uy
  local across=dy*ux-dx*uy
  local ax=along-math.max(-half,math.min(half,along))
  local ay=across-math.max(-12,math.min(12,across))
  local dist=sqrt(ax*ax+ay*ay)
  if dist>=34 then return end
  if dist<0.001 then ax,ay=0,1 else ax,ay=ax/dist,ay/dist end
  local kx,ky=(ax*ux-ay*uy)*200+ux*240,(ax*uy+ay*ux)*200+uy*240
  if e.latched and kx*kx+ky*ky>=150*150 then release(e,owner) end
  if not e.latched then
    if e.rail then trackPoint(e.rail,e.x,e.y) end
    e.vx,e.vy=e.vx+kx,e.vy+ky
    e.recover=true
  end
  damage(e,car==0 and 15 or 10)
  train.hits[car]=true
  train.total=train.total+1
  return true
end

local function runTrains(b,e)
  for i=#b.trains,1,-1 do
    local train=b.trains[i]
    if tick>=train.go then
      train.head=train.head+8.2
      if train.head>train.track[#train.track].s+46+40*train.wagons then
        table.remove(b.trains,i)
      elseif train.total<3 then visitCars(train,trainHit,e,b) end
    end
  end
end

local function bounce(b, x, y, wall)
  if (b.disarm or 0)>tick then return end
  if b.id>=7 then extra.wall(b,x,y,wall,tick);return end
  if b.id==6 then railBounce(b,x,y); return end
  if b.id ~= 1 and b.id ~= 3 then return end
  local old = b.anchor
  b.anchor = {x=x, y=y, wall=wall}
  if not old then return end
  local dx, dy = x-old.x, y-old.y
  if b.id == 1 and (wall == old.wall or dx*dx+dy*dy < 68*68) then return end
  local wire = {old, hit=-100}
  if b.id == 1 then
    -- Sample the bowed cable once; painting and touch detection share these points.
    local bow = math.random(2)==1 and 0.1 or -0.1
    for i=1,7 do
      local t=i/8
      local k=4*t*(1-t)*bow
      wire[#wire+1]={x=old.x+dx*t-dy*k, y=old.y+dy*t+dx*k}
    end
    wire.expires=tick+400
  end
  wire[#wire+1]=b.anchor
  if b.id==1 then b.anchor=nil end
  table.insert(b.lines, wire)
  if #b.lines > (b.id==1 and 6 or 8) then table.remove(b.lines,1) end
end

local function move(b)
  if b.latched or b.planted or b.held then return end
  if b.id==5 then b.facing=turn(b.facing,math.atan(b.vy,b.vx),0.086) end
  if b.frozen > tick then return end
  if b.recover then
    local speed=sqrt(b.vx*b.vx+b.vy*b.vy)
    if speed>0 then
      local scale=1+(300-speed)*0.022/speed
      b.vx,b.vy=b.vx*scale,b.vy*scale
    end
    if math.abs(speed-300)<1 then b.recover=false end
  end
  local dt = b.shockEnd > tick and 0.0012 or 0.01
  if (b.webSlow or 0)>tick then dt=dt*0.72 end
  b.x, b.y = b.x+b.vx*dt, b.y+b.vy*dt
  if b.x < 34 then b.x,b.vx=34,math.abs(b.vx); bounce(b,0,b.y,1)
  elseif b.x > 566 then b.x,b.vx=566,-math.abs(b.vx); bounce(b,600,b.y,2) end
  if b.y < 34 then b.y,b.vy=34,math.abs(b.vy); bounce(b,b.x,0,3)
  elseif b.y > 566 then b.y,b.vy=566,-math.abs(b.vy); bounce(b,b.x,600,4) end
end

local function stun(b, enemy)
  if b.id==4 and not enemy.immune and (b.disarm or 0)<=tick and tick>=b.ready then
    b.ready,b.pulses,b.pulseAt=tick+350,5,tick+50
    enemy.frozen=tick+300
  end
end

local function collide(a,b)
  if a.latched or b.latched or a.held or b.held or a.board or b.board then return end
  if (a.web and a.web.untilTick) or (b.web and b.web.untilTick) then return end
  local dx,dy=b.x-a.x,b.y-a.y
  local d=sqrt(dx*dx+dy*dy)
  if d>=68 then return end
  local nx,ny=1,0
  if d>0 then nx,ny=dx/d,dy/d end
  local half=(68-d)/2
  a.x,a.y=a.x-half*nx,a.y-half*ny
  b.x,b.y=b.x+half*nx,b.y+half*ny
  local closing=(a.vx-b.vx)*nx+(a.vy-b.vy)*ny
  if closing>0 then
    a.vx,a.vy=a.vx-closing*nx,a.vy-closing*ny
    b.vx,b.vy=b.vx+closing*nx,b.vy+closing*ny
  end
  if a.rail then trackPoint(a.rail,a.x,a.y) end
  if b.rail then trackPoint(b.rail,b.x,b.y) end
  latch(a,b,nx,ny); latch(b,a,-nx,-ny)
  stun(a,b)
  stun(b,a)
end

local function touches(wire,b,r)
  for i=2,#wire do
    local a,c=wire[i-1],wire[i]
    local dx,dy=c.x-a.x,c.y-a.y
    local len=dx*dx+dy*dy
    local t=len==0 and 0 or math.max(0, math.min(1,((b.x-a.x)*dx+(b.y-a.y)*dy)/len))
    local ex,ey=b.x-a.x-dx*t,b.y-a.y-dy*t
    if ex*ex+ey*ey < r*r then return true end
  end
  return false
end

local function attack(b,e)
  if b.id>=7 then extra.update(b,e,tick)
  elseif b.id==5 then drain(b,e)
  elseif b.id==6 then runTrains(b,e)
  elseif b.id==2 then
    local dx,dy=b.x-e.x,b.y-e.y
    b.beam=(b.disarm or 0)<=tick and not e.immune and dx*dx+dy*dy < 289*289
    if b.beam then
      b.laserWait=b.laserWait-1
      if b.laserWait<=0 then damage(e,1); b.laserWait=20 end
    end
  elseif b.id==4 then
    if b.pulses>0 and tick>=b.pulseAt then
      damage(e,4); b.pulses=b.pulses-1; b.pulseAt=tick+50
    end
  else
    for i=#b.lines,1,-1 do
      local w=b.lines[i]
      if w.expires and tick>=w.expires then table.remove(b.lines,i)
      elseif not e.immune and tick-w.hit>=100 and touches(w,e,38) then
        if b.id==3 then damage(e,2); w.hit=tick
        else
          if e.shockEnd<=tick then e.zapAt=tick end
          e.shockEnd=tick+150
        end
      end
    end
    if b.id==1 and not e.immune and e.shockEnd>tick and tick>=e.zapAt then
      damage(e,3); e.zapAt=tick+50
    end
  end
end

local function step()
  tick=tick+1
  if world then
    world:step(0.01)
    for i,b in ipairs(balls) do
      local body=world.balls[i]
      b.x,b.y,b.hp=body.pos.x,body.pos.y,math.max(0,math.floor(body.hp+0.5))
      b.radius=math.max(4,floor(body.radius*body.drawScale*0.32+0.5))
      b.hidden=body.opacity<0.08
      if b.faceHex~=body.color then
        b.faceHex,b.tint=body.color,tonumber(body.color:sub(2),16)
      end
      b.immune=body.invulnerable
    end
    if world.phase=="ending" or world.phase=="finished" then finishRound() end
    return
  end
  local a,b=balls[1],balls[2]
  move(a); move(b); collide(a,b)
  extra.poison(a,tick);extra.poison(b,tick)
  attack(a,b); attack(b,a)
  if tick>=9000 and tick%50==0 then
    local drain=1+floor((tick-9000)/1500)
    damage(a,drain,true); damage(b,drain,true)
  end
  if a.hp<=0 or b.hp<=0 then
    a.hp,b.hp=math.max(0,a.hp),math.max(0,b.hp)
    finishRound()
  end
end

local root=lv_scr_act()
lv_obj_clean(root)
local fmt=LV_IMG_CF_TRUE_COLOR or CANVAS_FMT_TRUE_COLOR
local canvas
if fmt then canvas=lv_canvas_create(root,320,240,fmt) else canvas=lv_canvas_create(root,320,240) end
if lv_obj_set_pos then lv_obj_set_pos(canvas,0,0) end
local beginFrame=lv_canvas_frame_begin or lv_canvas_begin
local endFrame=lv_canvas_frame_end or lv_canvas_end
local fill=lv_canvas_fill_bg or lv_canvas_fill
local rd={bg_opa=255,border_width=0}
local td={align=LV_TEXT_ALIGN_CENTER or 1,opa=255,letter_space=0}
local headerTouched,lastClockSecond=false,nil
local headerHeight=16
local function rect(x,y,w,h,col,r)
  if w<=0 then return end
  if y<headerHeight then headerTouched=true end
  rd.bg_color,rd.radius=col,r or 0
  lv_canvas_draw_rect(canvas,floor(x),floor(y),floor(w),floor(h),rd)
end
local function text(x,y,w,s,col,size,opacity)
  if y<headerHeight then headerTouched=true end
  td.opa=opacity or 255
  td.color,td.font_handle=col,size
  lv_canvas_draw_text(canvas,x,y,w,s,td)
end
local function line(x,y,u,v,col,width)
  if y<headerHeight+width or v<headerHeight+width then headerTouched=true end
  lv_canvas_draw_line(canvas,floor(x),floor(y),floor(u),floor(v),col,255,width)
end
local function polyline(points,count,col,width)
  for i=2,count*2,2 do
    if points[i]<headerHeight+width then headerTouched=true;break end
  end
  lv_canvas_draw_polyline(canvas,points,count,col,255,width)
end
local imageStyle={opa=255}
rawUI=lv_canvas_blit_rgb565 and assert(resources.load(rootDir.."raw_ui.lua"))(rootDir,resources,canvas,imageRoot)
local function image(x,y,name)
  if rawUI then return rawUI.draw(x,y,name) end
  lv_canvas_draw_img(canvas,x,y,imageRoot..name..".png", imageStyle)
end
local f12,f16=LV_FONT_MONTSERRAT_12 or 12,LV_FONT_MONTSERRAT_16 or 16
local function sx(x) return 63+x*0.32 end
local function sy(y) return 16+y*0.32 end

-- Seven segments in a fixed five-pixel cell. Three digits occupy 17 x 9
-- pixels, independently of the active firmware font and text wrapping.
local segments={
  {1,0,3,1},{4,1,1,3},{4,5,1,3},{1,8,3,1},
  {0,5,1,3},{0,1,1,3},{1,4,3,1}
}
local digitMasks={0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f}
local digitStrokes={}
for i,mask in ipairs(digitMasks) do
  local strokes={}
  for j,seg in ipairs(segments) do
    if mask & (1 << (j-1)) ~= 0 then strokes[#strokes+1]=seg end
  end
  digitStrokes[i+47]=strokes
end
local digitStyle={bg_opa=255,border_width=0,radius=0}
local function hpInk(color)
  -- Compare black and white against the ball's displayed RGB565 color.
  local light=0.2126*linearLight((color>>19)*255/31)
             +0.7152*linearLight(((color>>10)&63)*255/63)
             +0.0722*linearLight(((color>>3)&31)*255/31)
  if (light+0.05)^2 >= 0.05*1.05 then return 0x000000 end
  return 0xffffff
end
local function drawBallHP(cx,cy,hp,col)
  local digits=tostring(hp)
  local x=floor(cx)-floor((#digits*6-1)/2)
  local y=floor(cy)-4
  if y<headerHeight then headerTouched=true end
  digitStyle.bg_color=col
  for i=1,#digits do
    local strokes=digitStrokes[digits:byte(i)]
    for j=1,#strokes do
      local seg=strokes[j]
      lv_canvas_draw_rect(canvas,x+seg[1],y+seg[2],seg[3],seg[4],digitStyle)
    end
    x=x+6
  end
end

local function drawClock(seconds)
  if mode=="arena" then
    image(69,0,"round")
    text(118,-1,29,tostring(round),muted,f12)
  end
  text(135,-1,59,string.format("%d:%02d",floor(seconds/60),seconds%60),muted,f12)
  if tick>=9000 then image(196,0,"ot") end
end

local function drawDamage()
  local now=tick+resultAge
  for i=#hitLabels,1,-1 do
    if now-hitLabels[i].born>=hitLifetime then table.remove(hitLabels,i) end
  end
  for _,hit in ipairs(hitLabels) do
    local age=now-hit.born
    local offset=hitOffsets[hit.lane]
    local x=floor(sx(hit.x)+offset*(1+age/120))-18
    local y=math.max(1,floor(sy(hit.y)-28-age*0.32))
    local alpha=math.min(255,floor((hitLifetime-age)*10))
    local col=hit.heavy and 0xffcf66 or 0xff8880
    text(x+1,y+1,36,hit.label,bg,f16,alpha)
    text(x,y,36,hit.label,col,f16,alpha)
  end
end

-- Render both battle engines on the same 192 px arena. Merge the desktop
-- engine's dense straight-line samples before drawing rails and sleepers.
local function drawTrack(track,tip)
  local i=1
  local count=#track+(tip and 1 or 0)
  local sleeper=13
  while i<count do
    local p=track[i]
    local j=i+1
    local q=track[j] or tip
    local dx,dy=q.x-p.x,q.y-p.y
    local length=sqrt(dx*dx+dy*dy)
    if length>0.1 then
      local ux,uy=dx/length,dy/length
      while j<count do
        local nextPoint=track[j+1] or tip
        local vx,vy=nextPoint.x-q.x,nextPoint.y-q.y
        if vx*ux+vy*uy<=0 or math.abs((nextPoint.x-p.x)*uy-(nextPoint.y-p.y)*ux)>1 then break end
        j=j+1;q=nextPoint
      end
      dx,dy=q.x-p.x,q.y-p.y;length=sqrt(dx*dx+dy*dy)
      ux,uy=dx/length,dy/length
      local nx,ny=-uy,ux
      local x,y,u,v=sx(p.x),sy(p.y),sx(q.x),sy(q.y)
      while sleeper<length do
        local tx,ty=x+ux*sleeper*0.32,y+uy*sleeper*0.32
        line(tx-3*nx,ty-3*ny,tx+3*nx,ty+3*ny,0xb17d52,2)
        sleeper=sleeper+36
      end
      sleeper=sleeper-length
      for side=-2,2,4 do
        line(x+side*nx,y+side*ny,u+side*nx,v+side*ny,0xa4b7c5,1)
      end
    end
    i=j
  end
end
local function drawCar(train,car,x,y,ux,uy,half)
  local extent=math.max(0,half*0.32-1)
  x,y=sx(x),sy(y)
  local a,b=x-ux*extent,y-uy*extent
  local c,d=x+ux*extent,y+uy*extent
  line(a,b,c,d,car==0 and 0xe79b38 or 0x486a9e,6)
  if extent>=2 then
    line(a+ux,b+uy,x,y,car==0 and 0x733e22 or 0xafdcf2,3)
    if car==0 then rect(c-1,d-1,3,3,0xffed91,1) end
  end
end

local function weaponLine(x,y,u,v,col,width)
  local function clip(n) return math.max(0,math.min(600,n)) end
  line(sx(clip(x)),sy(clip(y)),sx(clip(u)),sy(clip(v)),col,width)
end
local function weaponDot(x,y,r,col)
  rect(sx(x)-r,sy(y)-r,2*r,2*r,col,r)
end
local function drawLayers(layer)
  if not context then
    context=assert(resources.load(rootDir.."battle_canvas.lua"))(line,rect,text,function(x,y,id)
      image(x,y,"name"..rosterIndex[id])
    end,lv_canvas_draw_polyline and polyline or nil)
    context.trainTrack=drawTrack
    context.trainCar=drawCar
  end
  for _,ability in ipairs(world.abilities) do
    context:reset()
    ability[layer](ability,context)
  end
end
local arenaStyle={bg_opa=255,bg_color=0x131f2f,radius=3,border_width=2,border_color=0x3b5067,border_opa=255}
local badgePixels={}
local function drawChampion()
  if mode~="arena" or champion==0 then return end
  local x=champion==1 and 5 or 265
  local key=streak==1 and "champ" or "streak"
  local y=streak==1 and 98 or 109
  if rawUI then image(x,y,key)
  else
  if badgePixels[key]==nil then
    badgePixels[key]=lv_canvas_blit_rgb565 and file and file.getcontents and
      resources.read("/sd"..imageRoot:sub(3)..key..".rgb") or false
  end
  if type(badgePixels[key])=="string" and #badgePixels[key]==2300 then
    lv_canvas_blit_rgb565(canvas,x,y,50,23,badgePixels[key],{byte_order="little"})
  else image(x,y,key) end
  end
  if streak>1 then text(x,89,50,tostring(streak),0xffda83,f16) end
end
local function drawFight()
  local seconds=floor(tick/100)
  local showClock=state~="result" or resultAge<hitLifetime
  local refreshClock=hudDirty or headerTouched or seconds~=lastClockSecond or not showClock
  if refreshClock then rect(0,0,320,headerHeight,bg) end
  headerTouched=false
  lv_canvas_draw_rect(canvas,61,14,196,196,arenaStyle)
  if world then drawLayers("renderBack");drawLayers("renderOverlay");drawLayers("renderUnderBall") end
  for n,b in ipairs(balls) do
    local x=(n-1)*160
    local col=colors[b.id]
    if hudDirty then
      text(x+8,212,32,"P"..n,muted,f12)
      image(x+32,210,"name"..b.id)
      rect(x+8,231,144,7,0x8295a8)
    end
    local barWidth=floor(142*math.min(b.hp,100)/100)
    if hudDirty or b.barWidth~=barWidth then
      rect(x+9,232,142,5,0x162130)
      rect(x+9,232,barWidth,5,barColors[b.id])
      b.barWidth=barWidth
    end
    if not world and b.id>=7 then extra.draw(b,tick,weaponLine,weaponDot) end
    if b.rail then drawTrack(b.rail,b) end
    if b.trains then for _,train in ipairs(b.trains) do
      drawTrack(train.track); visitCars(train,drawCar)
    end end
    for _,wire in ipairs(b.lines) do
      for i=2,#wire do local p,q=wire[i-1],wire[i]
        line(sx(p.x),sy(p.y),sx(q.x),sy(q.y),col,1)
      end
    end
    if b.anchor then rect(sx(b.anchor.x)-2,sy(b.anchor.y)-2,4,4,col,1) end
    if b.beam then local e=balls[3-n]
      line(sx(b.x),sy(b.y),sx(e.x),sy(e.y),col,3)
      line(sx(b.x),sy(b.y),sx(e.x),sy(e.y),ink,1)
    end
  end
  for n,b in ipairs(balls) do
    local x,y=sx(b.x),sy(b.y)
    local rim=b.immune and 0x6baaff or (b.frozen>tick or b.shockEnd>tick) and 0xffeb80 or ink
    local radius=b.radius or 11
    if not b.hidden then
      rect(x-radius,y-radius,2*radius,2*radius,rim,radius)
      local face=b.tint or colors[b.id]
      if b.hpFace~=face then
        b.hpFace,b.hpInk=face,hpInk(face)
      end
      rect(x-radius+2,y-radius+2,2*radius-4,2*radius-4,face,radius-2)
    end
    if not world and b.id==5 then
      local ux,uy=math.cos(b.facing),math.sin(b.facing)
      for side=-1,1,2 do
        local fx,fy=x+8*ux-side*5*uy,y+8*uy+side*5*ux
        line(fx,fy,fx+5*ux,fy+5*uy,ink,2)
      end
    end
  end
  if world then drawLayers("renderOverBall");drawLayers("renderFront") end
  for _,b in ipairs(balls) do
    if not b.hidden then drawBallHP(sx(b.x),sy(b.y),b.hp,b.hpInk) end
  end
  if state=="result" and resultAge>=hitLifetime then
    rect(43,91,234,65,bg,6)
    local a,b=balls[1].hp,balls[2].hp
    image(47,96,a==b and "draw" or (a>b and "p1win" or "p2win"))
    image(47,124,mode=="arena" and "next" or "result")
  elseif refreshClock or headerTouched then
    -- Preserve overlap information from the arena; exclude the clock's own text.
    local overlap=headerTouched
    drawClock(seconds)
    headerTouched=overlap
  end
  lastClockSecond=seconds
  hudDirty,primeNextFrame=primeNextFrame,false
  drawDamage()
  drawChampion()
end
local function render()
  if beginFrame then beginFrame(canvas) end
  if (state=="fight" or state=="result") and not hudDirty then
    rect(0,headerHeight,320,210-headerHeight,bg)
  else fill(canvas,bg,255) end
  if state=="menu" then
    image(0,0,"menu_"..mode)
  elseif state=="guide" then
    image(0,0,"guide"..guidePage)
  elseif state=="select" then
    image(0,0,"select")
    image(13,58,"card"..left)
    image(172,58,"card"..right)
  else drawFight() end
  if endFrame then endFrame(canvas) elseif lv_obj_invalidate then lv_obj_invalidate(canvas) end
end

local timer=tmr.create()
function game.stop()
  if stopped then return end
  stopped=true
  diagnostics.event("stop");diagnostics.flush();diagnostics.stop()
  if rawUI then rawUI.clear() end
  timer:stop(); timer:unregister()
  if key and key.off then key.off() end
  if lv_clear then lv_clear() end
  BALL_BATTLE_APP=nil
end
game.shutdown=game.stop
local heldDirection
local function action(k)
  if stopped then return end
  if k=="exit" then game.stop(); app.exit(); return end
  local previousState=state
  if state=="menu" then
    if k=="left" or k=="right" then
      local direction=k=="left" and -1 or 1
      menuIndex=math.max(1,math.min(#modes,menuIndex+direction))
      mode=modes[menuIndex]
    elseif k=="ok" then
      if mode=="arena" then round=0; nextRound()
      elseif mode=="free" then state="select"
      else state="guide" end
    else return end
  elseif state=="guide" then
    if k=="back" then state="menu"
    elseif k=="right" then guidePage=guidePage%#labels+1
    elseif k=="left" then guidePage=(guidePage-2)%#labels+1
    else return end
  elseif k=="back" then
    if mode=="arena" or state=="select" then state="menu" else state="select" end
  elseif k=="ok" and mode=="free" and state~="fight" then start(left,right)
  elseif state=="select" and k=="left" then left=left%#labels+1
  elseif state=="select" and k=="right" then right=right%#labels+1
  else return end
  if state~=previousState then heldDirection=nil end
  if state=="menu" or state=="select" then world=nil;pendingRound=nil end
  if state=="menu" and rawUI then rawUI.releaseBrowse() end
  render()
end
local retryMs,failures,repaintNeeded=0,0,false
local function protected(fn)
  local ok,err=xpcall(fn,function(e)
    return debug and debug.traceback and debug.traceback(tostring(e),2) or tostring(e)
  end)
  if not ok then
    failures=failures+1;repaintNeeded=true
    retryMs=math.min(30000,1000*2^math.min(failures-1,5))
    diagnostics.fault(err)
    -- Release dead worlds before the next attempt; never change the pending pairing.
    collectgarbage("collect")
  elseif err~=false then failures=0 end
  return ok
end
local rawAction=action
action=function(k)
  protected(function() rawAction(k) end)
end
if key and key.on then
  key.off()
  local function bind(code,k)
    if code then key.on(code,function(evt)
      if k=="left" or k=="right" then
        local browsing=state=="select" or state=="guide"
        if evt==key.START then
          heldDirection=k
          if browsing then action(k) end
        elseif heldDirection==k then
          if evt==key.LONG_START or (browsing and evt==key.LONG_REPEAT) then
            action(k)
          elseif evt==key.SHORT or evt==key.LONG_END then
            heldDirection=nil
            if not browsing and evt==key.SHORT then action(k) end
          end
        end
      elseif evt==key.SHORT or evt==key.LONG_START then action(k) end
    end) end
  end
  bind(key.LEFT,"left"); bind(key.RIGHT,"right")
  bind(key.UP,"ok"); bind(key.DOWN,"back"); bind(key.HOME,"exit")
end
local last=millis and millis() or 0
local startupRenderPending=not protected(render)
local function updateFrame()
  if app and app.exiting and app.exiting() then game.stop(); return end
  local now=millis and millis() or last+40
  local elapsed=math.max(0,math.min(160,now-last))
  last=now
  diagnostics.heartbeat(elapsed)
  if retryMs>0 then retryMs=retryMs-elapsed;return false end
  if pendingRound then nextRound();render();repaintNeeded=false;return end
  if startupRenderPending or repaintNeeded then render();startupRenderPending=false;repaintNeeded=false end
  if controller and controller.state then
    local ok,p=pcall(controller.state,"ble-main")
    local btn=ok and type(p)=="table" and p.connected~=false and tonumber(p.buttons) or 0
    local edge=btn & (~padLast)
    padLast=btn
    if edge & 32768 ~=0 then action("exit"); return
    elseif edge & (1|16|8192) ~=0 then action("ok")
    elseif edge & (2|32) ~=0 then action("back")
    elseif edge & 4 ~=0 then action("left")
    elseif edge & 8 ~=0 then action("right") end
  end
  if state=="fight" then
    -- After a late frame, reserve time for painting and input. Keep the
    -- remaining fixed steps for the next frame, bounded like elapsed above.
    carry=math.min(160,carry+elapsed)
    local steps=0
    while carry>=10 and state=="fight" do
      if steps>=4 and millis and millis()-now>=20 then break end
      step(); carry=carry-10; steps=steps+1
    end
    render()
  elseif state=="result" then
    if resultAge<hitLifetime then
      resultAge=resultAge+elapsed/10
      render()
    end
    if mode=="arena" then
      pauseMs=pauseMs-elapsed
      if pauseMs<=0 then nextRound(); render() end
    end
  else carry=0 end
end
timer:alarm(40,tmr.ALARM_AUTO,function()
  protected(updateFrame)
end)
diagnostics.event("ready");diagnostics.flush()
