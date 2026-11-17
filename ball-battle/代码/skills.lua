-- Additional fighters. Positions use the same 600-unit arena and 10 ms clock as main.lua.
local damage=...
local M={}
local anchor,angler,thorn,silk,star,bomb,hammer,spider,drill,chess=7,8,9,10,11,12,13,14,15,16
local min,max,abs,sqrt,cos,sin=math.min,math.max,math.abs,math.sqrt,math.cos,math.sin
local function clamp(x,a,b) return min(b,max(a,x)) end
local function direction(dx,dy)
  local d=sqrt(dx*dx+dy*dy)
  if d<0.0001 then return 1,0,0 end
  return dx/d,dy/d,d
end
local function dist2(x,y,b) return (x-b.x)^2+(y-b.y)^2 end
local function segment(ax,ay,bx,by,x,y)
  local dx,dy=bx-ax,by-ay
  local f=clamp(((x-ax)*dx+(y-ay)*dy)/max(0.001,dx*dx+dy*dy),0,1)
  return (x-ax-f*dx)^2+(y-ay-f*dy)^2
end
local function shove(e,ux,uy,power)
  if e.immune then return end
  e.vx,e.vy=e.vx+ux*power,e.vy+uy*power
  e.recover=true
end
local function append(list,item,cap)
  if #list>=cap then table.remove(list,1) end
  list[#list+1]=item
end
local function fly(p,r)
  p.x,p.y=p.x+p.vx*0.01,p.y+p.vy*0.01
  local wall=false
  if p.x<r or p.x>600-r then p.x=clamp(p.x,r,600-r);p.vx=-p.vx;wall=true end
  if p.y<r or p.y>600-r then p.y=clamp(p.y,r,600-r);p.vy=-p.vy;wall=true end
  return wall
end
local function walk(b,x,y,speed)
  local ux,uy,d=direction(x-b.x,y-b.y)
  b.x=clamp(b.x+ux*min(d,speed),34,566)
  b.y=clamp(b.y+uy*min(d,speed),34,566)
  return d<=speed
end
function M.init(b)
  b.objects={}; b.wave=0
  b.ready=({[star]=80,[bomb]=150,[spider]=200,[drill]=130,[chess]=350})[b.id] or 0
end
function M.wall(b,x,y,wall,t)
  if b.id~=thorn and b.id~=silk then return end
  local dx,dy=0,0
  if wall==1 then dx=38 elseif wall==2 then dx=-38 elseif wall==3 then dy=38 else dy=-38 end
  append(b.objects,{x=x,y=y,dx=dx,dy=dy,hit=0,born=t},b.id==thorn and 22 or 24)
end
local function swing(b,e,t,armed)
  local p=b.head
  if not p then p={x=b.x,y=b.y+65,vx=-b.vy,vy=b.vx}; b.head=p end
  local ux,uy,range=direction(e.x-b.x,e.y-b.y)
  if armed and t>=b.ready and range<250 then
    local aimX,aimY=direction(e.x-p.x,e.y-p.y)
    p.vx,p.vy=950*aimX,950*aimY;b.cast=t;b.ready=t+160
  elseif armed and t%120==0 then
    p.vx,p.vy=p.vx-uy*560,p.vy+ux*560
  end
  fly(p,18)
  local nx,ny,d=direction(p.x-b.x,p.y-b.y)
  local rope=b.cast and max(95,210-max(0,t-b.cast-32)*4.2) or 95
  if d>rope then
    p.x,p.y=clamp(b.x+nx*rope,18,582),clamp(b.y+ny*rope,18,582)
    local away=max(0,(p.vx-b.vx)*nx+(p.vy-b.vy)*ny)
    p.vx,p.vy=p.vx-nx*away,p.vy-ny*away
  end
  local speed=sqrt((p.vx-e.vx)^2+(p.vy-e.vy)^2)
  if armed and not e.immune and t>=(b.hit or 0) and speed>=60 and dist2(p.x,p.y,e)<52^2 then
    damage(e,clamp(math.floor(speed/140+0.5),1,6)); b.hit=t+28
    if b.cast and t-b.cast<60 then shove(e,-ux,-uy,260) end
  end
  p.vx,p.vy=p.vx*0.9965,p.vy*0.9965
end
local function fish(b,e,t,armed)
  local h=b.hook
  if not h then
    if not armed or b.held or b.frozen>t or t<b.ready then return end
    local ux,uy=direction(e.x+e.vx*0.18-b.x,e.y+e.vy*0.18-b.y)
    b.hook={x=b.x,y=b.y,vx=ux*520,vy=uy*520,path={{x=b.x,y=b.y}}}
    b.planted=true
    return
  end
  if not h.reel then
    if fly(h,11) then append(h.path,{x=h.x,y=h.y},128) end
    if not e.immune and not e.held and not e.latched and not e.board and dist2(h.x,h.y,e)<45^2 then
      h.reel=true;e.held=b;h.bite=t+13
    end
  else
    local p=h.path[#h.path] or b
    if walk(e,clamp(p.x,34,566),clamp(p.y,34,566),3) then
      if #h.path>0 then table.remove(h.path)
      else
        e.held=nil;b.hook=nil;b.planted=false;b.ready=t+500
        local ux,uy=direction(e.vx,e.vy);shove(e,ux,uy,390)
      end
    end
    h.x,h.y=e.x,e.y
    if t>=h.bite then damage(e,1);h.bite=t+13 end
  end
end
local function traps(b,e,t)
  for _,p in ipairs(b.objects) do
    if t>=p.hit and not e.immune then
      if b.id==silk then
        if segment(p.x,p.y,b.x,b.y,e.x,e.y)<35^2 then
          damage(e,1);e.webSlow=t+35;p.hit=t+70
        end
      elseif t-p.born>=18 and math.abs(e.x-p.x)<75 and math.abs(e.y-p.y)<75
          and segment(p.x,p.y,p.x+p.dx,p.y+p.dy,e.x,e.y)<37^2 then
        damage(e,3);shove(e,p.dx/38,p.dy/38,240);p.hit=t+60
        e.poison=e.poison or {};append(e.poison,{due=t+100,left=3},6)
      end
    end
  end
end
function M.poison(b,t)
  if not b.poison then return end
  for i=#b.poison,1,-1 do
    local p=b.poison[i]
    if t>=p.due then
      damage(b,1);p.left=p.left-1;p.due=t+100
      if p.left==0 then table.remove(b.poison,i) end
    end
  end
end
local function throwStars(b,e,t,armed)
  if armed and t>=b.ready then
    b.wave=min(4,b.wave+1);b.remaining=b.wave;b.throwAt=t;b.ready=t+380
  end
  if armed and (b.remaining or 0)>0 and t>=b.throwAt then
    local ux,uy=direction(b.vx,b.vy)
    append(b.objects,{x=b.x,y=b.y,vx=420*ux,vy=420*uy,expires=t+1200},10)
    b.remaining=b.remaining-1;b.throwAt=t+38
  end
  for i=#b.objects,1,-1 do
    local p=b.objects[i];fly(p,12)
    local hit=not e.immune and dist2(p.x,p.y,e)<46^2
    if hit then damage(e,5) end
    if hit or t>=p.expires then table.remove(b.objects,i) end
  end
end
local function grenades(b,e,t,armed)
  if armed and t>=b.ready then
    b.wave=min(5,b.wave+1);b.ready=t+260
    for i=1,b.wave do
      local release=t+(b.wave==1 and 50 or 80)
      b.objects[#b.objects+1]={x=b.x,y=b.y,a=i*2*math.pi/b.wave,release=release,boom=release+30+math.random(50,130)}
    end
  end
  for i=#b.objects,1,-1 do
    local p=b.objects[i]
    if t<p.release then
      p.x=clamp(b.x+53*cos(p.a+t*0.02),10,590)
      p.y=clamp(b.y+53*sin(p.a+t*0.02),10,590)
    elseif t<p.release+30 then
      if not p.vx then
        local ux,uy,d=direction(e.x+math.random(-90,90)-p.x,e.y+math.random(-90,90)-p.y)
        p.vx,p.vy=ux*min(300,d)/30,uy*min(300,d)/30
      end
      p.x,p.y=clamp(p.x+p.vx,10,590),clamp(p.y+p.vy,10,590)
    elseif t==p.boom and dist2(p.x,p.y,e)<(95+34)^2 then damage(e,5)
    elseif t>p.boom+15 then table.remove(b.objects,i) end
  end
end
local function mallet(b,e,t,armed)
  local a=t*math.pi/72
  local ux,uy=cos(a),sin(a)
  b.hx,b.hy=b.x+102*ux,b.y+102*uy
  local dx,dy=e.x-b.hx,e.y-b.hy
  local side=max(0,abs(dx*uy-dy*ux)-44)
  local depth=max(0,abs(dx*ux+dy*uy)-20)
  if armed and not e.immune and t>=b.ready and side^2+depth^2<34^2 then
    damage(e,10);shove(e,ux,uy,360);e.disarm=t+250;b.ready=t+145
  end
end
local function hunt(b,e,t,armed)
  local web=b.web
  if not web then
    if not armed or t<b.ready then return end
    local ux,uy,d=direction(e.x-b.x,e.y-b.y)
    b.web={x=b.x,y=b.y,vx=ux*min(420,d)/90,vy=uy*min(420,d)/90,land=t+90}
    return
  end
  if web.untilTick then
    if t>=web.untilTick then b.web=nil;b.ready=t+650;return end
    if e.immune then b.web=nil;b.ready=t+650;return end
    e.frozen=max(e.frozen,t+2);e.disarm=max(e.disarm or 0,t+2)
    if dist2(e.x,e.y,b)>52^2 then
      if b.frozen>t then walk(e,b.x,b.y,5.2) elseif not b.held then walk(b,e.x,e.y,5.2) end
    elseif t>=web.nextBite then
      damage(e,1);web.nextBite=t+math.floor(100/min(9,5+t*0.0012))
    end
    web.x,web.y=e.x,e.y
  else
    if t<=web.land then web.x=web.x+web.vx;web.y=web.y+web.vy end
    if not e.immune and dist2(web.x,web.y,e)<82^2 then
      web.untilTick=t+260;web.nextBite=t
    elseif t>web.land+40 then b.web=nil;b.ready=t+300 end
  end
end
local function grind(b,e,t,armed)
  local ux,uy,d=direction(e.x-b.x,e.y-b.y)
  b.aimX,b.aimY=ux,uy
  if not b.episode then
    if not armed or t<b.ready or d>126 or e.immune or e.held or b.held or e.board then return end
    b.episode={ux=ux,uy=uy,left=7,due=t};e.held=b;b.planted=true
  end
  local ep=b.episode
  b.x,b.y=clamp(b.x+ep.ux*1.4,34,566),clamp(b.y+ep.uy*1.4,34,566)
  e.x,e.y=clamp(b.x+ep.ux*112,34,566),clamp(b.y+ep.uy*112,34,566)
  if t>=ep.due then
    damage(e,2);ep.left=ep.left-1;ep.due=t+12
    if ep.left==0 then e.held=nil;b.planted=false;b.episode=nil;b.ready=t+160 end
  end
end
local function boardPath(piece,mirror)
  local path={}
  local dx,dy=0,-240
  for i=1,4 do
    if piece==1 then path[#path+1]={dx,dy}
    elseif piece==2 then path[#path+1]={dx-dy,dy+dx}
    else
      local elbow={dx,dy}
      path[#path+1]=elbow
      path[#path+1]={dx-dy*mirror/2,dy+dx*mirror/2}
      path[#path+1]=elbow
    end
    path[#path+1]={0,0};dx,dy=-dy,dx
  end
  return path
end
local function forecast(x)
  local folded=(x-34)%1064
  return 34+min(folded,1064-folded)
end
local function chessMove(b,e,t,armed)
  local m=b.board
  if not m then
    if not armed or b.held or t<b.ready then return end
    local tx,ty=forecast(e.x+1.4*e.vx)-300,forecast(e.y+1.4*e.vy)-300
    local best=math.huge
    m={fromX=b.x,fromY=b.y,born=t,leg=1}
    for piece=1,3 do
      local path=boardPath(piece,math.random(2)==1 and 1 or -1)
      local x,y=0,0
      for _,p in ipairs(path) do
        local score=segment(x,y,p[1],p[2],tx,ty)
        if score<best then best=score;m.path=path;m.piece=piece end
        x,y=p[1],p[2]
      end
    end
    b.board=m;b.planted=true
  end
  if m.endAt then
    if t>=m.endAt then b.board=nil;b.planted=false;b.ready=t+350 end
    return
  end
  local age=t-m.born
  if age<140 then
    local k=1-(1-min(1,age/70))^3
    b.x,b.y=m.fromX+(300-m.fromX)*k,m.fromY+(300-m.fromY)*k
    return
  end
  b.immune=true
  if m.pause and t<m.pause then return end
  local p=m.path[m.leg]
  local ux,uy=direction(300+p[1]-b.x,300+p[2]-b.y)
  local arrived=walk(b,300+p[1],300+p[2],16)
  if not m.hit and dist2(b.x,b.y,e)<70^2 then damage(e,10);shove(e,ux,uy,520);m.hit=true end
  if arrived then
    m.leg=m.leg+1;m.hit=false
    if m.piece==3 then m.pause=t+10 end
    if m.leg>#m.path then m.endAt=t+95;b.immune=false end
  end
end
local skills={swing,fish,traps,traps,throwStars,grenades,mallet,hunt,grind,chessMove}
function M.update(b,e,t)
  skills[b.id-anchor+1](b,e,t,(b.disarm or 0)<=t)
end
-- Draw in arena units; clip weapon endpoints at the playfield border.
function M.draw(b,t,line,dot)
  local id,col=b.id,b.color
  if b.head then
    local p=b.head
    line(b.x,b.y,p.x,p.y,0xa2adbc,1)
    line(p.x-19,p.y-6,p.x,p.y+12,col,3);line(p.x,p.y+12,p.x+19,p.y-6,col,3)
    line(p.x,p.y+12,p.x,p.y-20,col,3)
  elseif b.hook then
    local x,y=b.x,b.y
    for _,p in ipairs(b.hook.path) do line(x,y,p.x,p.y,0x8aafbd,1);x,y=p.x,p.y end
    local h=b.hook
    line(x,y,h.x,h.y,0x8aafbd,1);line(h.x,h.y-14,h.x,h.y+9,col,2)
    line(h.x,h.y+9,h.x+11,h.y,col,2)
  elseif id==thorn or id==silk then
    for _,p in ipairs(b.objects) do
      if id==silk then line(p.x,p.y,b.x,b.y,0x8997ac,1)
      else line(p.x,p.y,p.x+p.dx,p.y+p.dy,col,3) end
    end
  elseif id==star then
    local ux,uy=cos(t*0.12)*16,sin(t*0.12)*16
    for _,p in ipairs(b.objects) do
      line(p.x-ux,p.y-uy,p.x+ux,p.y+uy,col,2)
      line(p.x-uy,p.y+ux,p.x+uy,p.y-ux,col,2)
    end
  elseif id==bomb then
    for _,p in ipairs(b.objects) do
      if t>=p.boom then
        local r=20+5*(t-p.boom)
        local x,y=p.x+r,p.y
        for i=1,12 do
          local nx,ny=p.x+cos(i*math.pi/6)*r,p.y+sin(i*math.pi/6)*r
          line(x,y,nx,ny,0xffc25c,1);x,y=nx,ny
        end
      else dot(p.x,p.y,4,col);dot(p.x+4,p.y-9,1,0xffffff) end
    end
  elseif b.hx then
    line(b.x,b.y,b.hx,b.hy,0xbaa18b,2)
    local ux,uy=(b.hx-b.x)/102,(b.hy-b.y)/102
    line(b.hx-uy*42,b.hy+ux*42,b.hx+uy*42,b.hy-ux*42,col,7)
  elseif b.web then
    local p=b.web
    line(b.x,b.y,p.x,p.y,col,1)
    for i=0,5 do
      local a=i*math.pi/3
      line(p.x,p.y,p.x+cos(a)*39,p.y+sin(a)*39,col,1)
      line(p.x+cos(a)*30,p.y+sin(a)*30,p.x+cos(a+math.pi/3)*30,p.y+sin(a+math.pi/3)*30,col,1)
    end
  elseif id==drill and b.aimX then
    local ux,uy=b.aimX,b.aimY
    line(b.x-uy*16,b.y+ux*16,b.x+ux*92,b.y+uy*92,col,2)
    line(b.x+uy*16,b.y-ux*16,b.x+ux*92,b.y+uy*92,col,2)
  elseif b.board then
    for i=1,4 do line(i*120,0,i*120,600,0x455267,1);line(0,i*120,600,i*120,0x455267,1) end
  end
end
return M
