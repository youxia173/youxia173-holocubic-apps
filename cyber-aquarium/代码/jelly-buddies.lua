-- SPDX-License-Identifier: GPL-3.0-only
local M = {}
local names={"spongebob","patrick"}
local sin,cos,abs=math.sin,math.cos,math.abs
local function clamp(v,lo,hi) return math.max(lo,math.min(v,hi)) end
local function ease(t)
  t=clamp(t,0,1)
  return t*t*(3-2*t)
end
local function mix(a,b,t) return a+(b-a)*t end
local function bed(x) return 222+1.5*sin(x*.062)+.7*sin(x*.14) end
local function enter(a,mode,now)
  a.mode,a.started=mode,now
end

-- A rigid dip net pivots in the character's hand. All offsets are in
-- pixels along the bamboo and along the outward normal of the hoop.
M.hoopCenter=45
M.pocketDepth=6
local raised=1.42
local function pole_angle(a,now)
  local t=now-a.started
  local carry=.89+.07*sin(a.stride)
  if a.mode=="windup" then return mix(carry,raised,ease(t/(a.windup*.85))) end
  if a.mode=="sweep" then return mix(raised,a.aim-.20,ease(t/a.swing)) end
  if a.mode=="hold" then
    return a.contact-.12*ease(t/.13)+.50*ease((t-.13)/.43)-.32*ease((t-.89)/.39)
  end
  if a.mode=="recover" then return mix(a.finish,carry,ease(t/.38)) end
  return carry
end

function M.net(a,now)
  local theta=pole_angle(a,now)
  local c,s=cos(theta),sin(theta)
  local ux,uy=a.side*c,-s
  local vx,vy=a.side*s,c
  local hx,hy=a.x+a.side*11+3*ux,a.y-2+3*uy
  return hx+M.hoopCenter*ux-M.pocketDepth*vx,hy+M.hoopCenter*uy-M.pocketDepth*vy,
    hx,hy,ux,uy,vx,vy,theta
end

local function target_offset(a,now,f)
  local nx,ny,_,_,ux,uy,vx,vy,theta=M.net(a,now)
  local dx,dy=nx-f.x,ny-f.y
  return dx*vx+dy*vy,dx*ux+dy*uy,nx,ny,theta
end

local radius=M.hoopCenter+3
local diagonal=math.sqrt(radius^2+M.pocketDepth^2)
local pocket_angle=math.atan(M.pocketDepth/radius)
local function release(a,now)
  local f=a.target
  if f then
    if f.net_held then
      f.net_rest=now+2.5
      f.vx,f.vy=a.side*21,10
    end
    f.net_owner,f.net_held=nil,nil
  end
  a.target,a.ready=nil,now+3.5
end

function M.configure(tank,c)
  local actors={}
  for i,name in ipairs(names) do
    local old
    for _,a in ipairs(tank.buddies or {}) do if a.name==name then old=a end end
    if old and (c.style~=4 or c.fishing==1 or c[name]==0) then
      release(old,tank.time)
      enter(old,"roam",tank.time)
    end
    if c.style==4 and c[name]==1 then
      local home=i==1 and 215 or 86
      actors[#actors+1]=old or {name=name,home=home,x=home,y=bed(home)-17,
        side=i==1 and -1 or 1,mode="roam",started=tank.time,ready=tank.time+i*.55,
        stride=i,vx=0,windup=i==1 and .32 or .52,swing=i==1 and .40 or .52}
    end
  end
  tank.buddies=actors
  if #actors==0 then tank.buddy_jellies=nil;return end
  if not tank.buddy_jellies then
    tank.buddy_jellies={}
    for i=1,3 do
      local home=actors[(i-1)%#actors+1].home
      local x=home+(i-2)*34
      tank.buddy_jellies[i]={x=x,y=bed(x)-42-i*2,phase=i*2.23,vx=0,vy=0}
    end
  end
end

local function drift(tank,now,dt)
  for i,f in ipairs(tank.buddy_jellies) do
    if not f.net_held then
      local home=tank.buddies[(i-1)%#tank.buddies+1].home
      local x=home+55*sin(now*.24+f.phase)+12*sin(now*.47+i)
      local y=bed(f.x)-42+5*sin(now*.75+f.phase)+2*sin(now*2.7+i)
      local blend=1-math.exp(-3*dt)
      f.vx=mix(f.vx,clamp((x-f.x)*1.1,-23,23),blend)
      f.vy=mix(f.vy,clamp((y-f.y)*1.4,-14,14),blend)
      f.x,f.y=f.x+f.vx*dt,f.y+f.vy*dt
    end
  end
end

local function acquire(a,tank,now)
  local best,score=nil,math.huge
  for _,f in ipairs(tank.buddy_jellies) do
    if not f.net_owner and now>=(f.net_rest or 0) then
      local d=abs(f.x-a.x)
      if d<score then best,score=f,d end
    end
  end
  if best then
    a.target,best.net_owner=best,a
    a.cast_side=best.x>=a.x and 1 or -1
    if best.x<tank.left+62 then a.cast_side=-1 elseif best.x>tank.right-62 then a.cast_side=1 end
    enter(a,"approach",now)
  end
end

local function walk(a,x,speed,dt)
  local desired=clamp((x-a.x)*5,-speed,speed)
  a.vx=mix(a.vx,desired,1-math.exp(-9*dt))
  a.x=a.x+a.vx*dt
  a.stride=a.stride+abs(a.vx)*dt*(a.name=="spongebob" and .30 or .22)
  a.y=bed(a.x)-17
end

function M.pose(a,now)
  local t=now-a.started
  if a.mode=="windup" then return 3 end
  if a.mode=="sweep" then return t<a.swing*.38 and 3 or 4 end
  if a.mode=="hold" then
    if t<.18 or t>1.05 then return 4 end
    return 5
  end
  if a.mode=="recover" and t<.19 then return 3 end
  if abs(a.vx)<4 or abs(sin(a.stride))<.36 then return 0 end
  return sin(a.stride)>0 and 1 or 2
end

function M.step(tank,now,dt)
  drift(tank,now,dt)
  for _,a in ipairs(tank.buddies) do
    if a.mode=="roam" and now>=a.ready and tank.config.fishing==0 then acquire(a,tank,now) end
    local f=a.target
    if a.mode=="roam" then
      local x=a.home+22*sin(now*.46+a.home)
      if abs(x-a.x)>5 then a.side=x>a.x and 1 or -1 end
      walk(a,x,22,dt)
    elseif a.mode=="approach" or a.mode=="windup" then
      local lead=a.swing*.68
      local depth=a.y-2-f.y-f.vy*lead
      local aim=math.asin(clamp(depth/diagonal,.15,.90))-pocket_angle
      local reach=11+radius*cos(aim)-M.pocketDepth*sin(aim)
      local x=clamp(f.x+f.vx*lead-a.cast_side*reach,tank.left+19,tank.right-19)
      if a.mode=="approach" and abs(x-a.x)>9 then
        a.side=x>a.x and 1 or -1
      else a.side=a.cast_side end
      walk(a,x,a.name=="spongebob" and 70 or 50,dt)
      if a.mode=="approach" and abs(a.x-x)<4 then
        enter(a,"windup",now)
      elseif a.mode=="windup" then
        a.aim=aim
        if now-a.started>=a.windup then
          enter(a,"sweep",now)
          a.lastGap,a.lastDx=target_offset(a,now,f)
        end
      end
    elseif a.mode=="sweep" then
      walk(a,a.x,30,dt)
      -- Test passage through the rotating opening in the pole's frame.
      local gap,dx,nx,ny,theta=target_offset(a,now,f)
      local crossed=a.lastGap<0 and gap>=0
      if crossed and theta<.90 and abs(mix(a.lastDx,dx,-a.lastGap/(gap-a.lastGap)))<=8 then
        a.contact=theta
        f.x,f.y,f.net_held=nx,ny,true
        enter(a,"hold",now)
      elseif now-a.started>=a.swing then
        a.finish=theta
        release(a,now)
        a.ready=now+.45
        enter(a,"recover",now)
      else
        a.lastGap,a.lastDx=gap,dx
      end
    elseif a.mode=="hold" then
      walk(a,a.x,25,dt)
      f.x,f.y=M.net(a,now)
      if now-a.started>=1.28 then
        a.finish=pole_angle(a,now)
        release(a,now)
        enter(a,"recover",now)
      end
    else
      walk(a,a.x-a.side,24,dt)
      if now-a.started>=.38 then enter(a,"roam",now) end
    end
  end
end

return M
