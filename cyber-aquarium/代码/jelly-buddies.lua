-- SPDX-License-Identifier: GPL-3.0-only
local M = {}
local names={"spongebob","patrick"}
local sin,abs=math.sin,math.abs
local function clamp(v,lo,hi) return math.max(lo,math.min(v,hi)) end
local function mix(a,b,t) return a+(b-a)*t end
local function bed(x) return 222+1.5*sin(x*.062)+.7*sin(x*.14) end
local function enter(a,mode,now)
  a.mode,a.started=mode,now
end

-- Each entry locates the mesh in an actual animation frame, relative to the
-- grounded actor. At 30 Hz we sample the same 60 Hz timeline every other tick.
local function frame(a,now)
  local art=a.art
  local tick=math.floor((now-a.started)*60+.5)
  if a.mode=="windup" then return math.min(art.apex,1+tick) end
  if a.mode=="sweep" then return math.min(art.bottom,art.apex+tick) end
  if a.mode=="hold" then return math.min(art.release,a.contact+tick) end
  if a.mode=="recover" then return math.min(art.last,a.finish+tick) end
  if abs(a.vx)>4 then
    local stride=sin(a.stride)
    if abs(stride)>.35 then return art.last+(stride>0 and 1 or 2) end
  end
  return 1
end
M.frame=frame

function M.net(a,now)
  local p=a.art[frame(a,now)]
  return a.x+a.side*p[1],a.y+p[2],a.x+a.side*p[3],a.y+p[4]
end

-- In the artwork the pocket is two units along the rim and thirteen inward.
-- Recover the outward normal even when the sprite is tilted or mirrored.
local function net_axes(a,px,py,rx,ry)
  local x,y=(px-rx)*a.side,py-ry
  local nx,ny=-13*x-2*y,2*x-13*y
  local length=math.sqrt(nx*nx+ny*ny)
  return a.side*nx/length,ny/length
end

local function mouth_gap(a,f,now)
  local px,py,rx,ry=M.net(a,now)
  local nx,ny=net_axes(a,px,py,rx,ry)
  local dx,dy=rx-f.x,ry-f.y
  return dx*nx+dy*ny,dx*ny-dy*nx
end

local function ease(t)
  t=clamp(t,0,1)
  return t*t*(3-2*t)
end

-- Find where the recorded downswing crosses the swimming height. Approach
-- that horizontal position before starting the clip, with a lead for drift.
local function intercept(a,f)
  local art=a.art
  local depth=f.y-a.y
  local prev=art[art.apex]
  for i=art.apex+1,art.bottom do
    local curr=art[i]
    if curr[4]>=depth and prev[4]<depth then
      local t=(depth-prev[4])/(curr[4]-prev[4])
      return mix(prev[3],curr[3],t),(i-art.apex-1+t)/60
    end
    prev=curr
  end
  return prev[3],(art.bottom-art.apex)/60
end

local function release(a,now)
  local f=a.target
  if f then
    if f.net_held then
      f.net_rest=now+2.5
      f.vx,f.vy=0,0
    end
    f.net_owner,f.net_held,f.fold=nil,nil,nil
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
        stride=i,vx=0,art=M.motion[name]}
    end
  end
  tank.buddies=actors
  if #actors==0 then tank.buddy_jellies=nil;return end
  if not tank.buddy_jellies then
    tank.buddy_jellies={}
    for i=1,3 do
      local home=actors[(i-1)%#actors+1].home
      local x=home+(i-2)*34
      tank.buddy_jellies[i]={x=x,y=bed(x)-30-i*2,phase=i*2.23,vx=0,vy=0}
    end
  end
end

local function drift(tank,now,dt)
  for i,f in ipairs(tank.buddy_jellies) do
    if not f.net_held and now>=(f.arrives or 0) then
      local home=tank.buddies[(i-1)%#tank.buddies+1].home
      local x=home+55*sin(now*.24+f.phase)+12*sin(now*.47+i)
      local y=bed(f.x)-31+3*sin(now*.75+f.phase)+2*sin(now*2.7+i)
      local owner=f.net_owner
      if owner and (owner.mode=="windup" or owner.mode=="sweep") then
        -- A curious jelly pulses in place while the buddy plants their feet.
        x,y=owner.waitX,owner.waitY+sin((now-owner.waitAt)*3)*.9
      end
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
      local reach,lead=intercept(a,f)
      local x=clamp(f.x+(a.mode=="approach" and f.vx*math.min(.15,lead) or 0)-a.cast_side*reach,tank.left+19,tank.right-19)
      if a.mode=="approach" and abs(x-a.x)>9 then
        a.side=x>a.x and 1 or -1
      else a.side=a.cast_side end
      walk(a,x,a.name=="spongebob" and 70 or 50,dt)
      if a.mode=="approach" and abs(a.x-x)<4 then
        a.waitX,a.waitY,a.waitAt=f.x,f.y,now
        enter(a,"windup",now)
      elseif a.mode=="windup" then
        if now-a.started>=(a.art.apex-1)/60 then
          enter(a,"sweep",now)
          a.lastGap,a.lastDx=mouth_gap(a,f,now)
        end
      end
    elseif a.mode=="sweep" then
      walk(a,a.x,30,dt)
      local gap,dx=mouth_gap(a,f,now)
      local crossed=a.lastGap<0 and gap>=0
      if crossed and abs(mix(a.lastDx,dx,-a.lastGap/(gap-a.lastGap)))<=5.6 then
        a.contact=frame(a,now)
        if math.random(100)<=tank.config.buddy_catch_pct then
          local _,_,rx,ry=M.net(a,now)
          a.entryX,a.entryY=f.x-rx,f.y-ry
          f.net_held,f.fold=true,0
          enter(a,"hold",now)
        else
          -- Keep this jelly in the shoal. It darts past the rim while the
          -- buddy finishes the same swing, then resumes its normal drift.
          local side=a.side
          if f.x<tank.left+32 then side=1 elseif f.x>tank.right-32 then side=-1 end
          f.vx,f.vy=side*90,-32
          f.net_rest=now+2.5
          a.finish=a.contact
          release(a,now)
          enter(a,"recover",now)
        end
      elseif frame(a,now)>=a.art.bottom then
        a.finish=a.art.bottom
        release(a,now)
        a.ready=now+.45
        enter(a,"recover",now)
      else
        a.lastGap,a.lastDx=gap,dx
      end
    elseif a.mode=="hold" then
      walk(a,a.x,25,dt)
      local px,py,rx,ry=M.net(a,now)
      local index=frame(a,now)
      local tuck=ease((index-a.contact)/8)
      f.fold=tuck
      f.x=mix(rx+a.entryX,px,tuck)
      f.y=mix(ry+a.entryY,py,tuck)
      if index>=a.art.release then
        for i,member in ipairs(tank.buddy_jellies) do
          if member==f then
            local side=tank.next_entry or (a.x<160 and 1 or -1)
            tank.next_entry=-side
            local x=side==1 and tank.left-12 or tank.right+12
            tank.buddy_jellies[i]={x=x,y=bed(x)-32,phase=f.phase+2.4,
              vx=side*22,vy=0,arrives=now+.6,net_rest=now+2.6}
            break
          end
        end
        a.finish=index
        release(a,now)
        enter(a,"recover",now)
      end
    else
      walk(a,a.x-a.side,24,dt)
      if frame(a,now)>=a.art.last then enter(a,"roam",now) end
    end
  end
end

return M
