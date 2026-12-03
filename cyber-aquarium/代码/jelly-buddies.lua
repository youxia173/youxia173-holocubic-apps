-- SPDX-License-Identifier: GPL-3.0-only
local M = {}
local names = {"spongebob", "patrick"}
local function clamp(v, lo, hi) return math.max(lo,math.min(v,hi)) end

local function release(actor, now)
  local f=actor.target
  if f then
    if f.net_held then
      f.net_released=now
      f.net_rest=now+2
    end
    f.net_owner,f.net_held=nil,nil
  end
  actor.target,actor.mode,actor.ready=nil,"roam",now+5
end

function M.configure(tank,c)
  local actors={}
  for index,name in ipairs(names) do
    local actor
    for _,old in ipairs(tank.buddies or {}) do
      if old.name==name then actor=old end
    end
    if actor and actor.target then
      local present=false
      for _,f in ipairs(tank.fish) do if f==actor.target then present=true;break end end
      if not present or c.style~=4 or c.fishing==1 or c[name]==0 then release(actor,tank.time) end
    end
    if c.style==4 and c[name]==1 then
      local home=index==1 and 215 or 86
      actors[#actors+1]=actor or {name=name,x=home,y=tank.bottom-18,home=home,
        side=index==1 and -1 or 1,mode="roam",ready=tank.time+index*.45,stride=0}
    end
  end
  tank.buddies=actors
end

local function acquire(actor,tank,now)
  local best,score=nil,math.huge
  for _,f in ipairs(tank.fish) do
    if f.id=="jelly" and not f.entering and not f.net_owner and now>=(f.net_rest or 0) then
      local d=(f.x-actor.x)^2+(f.y-actor.y)^2
      if d<score then best,score=f,d end
    end
  end
  if best then
    actor.target,actor.mode,best.net_owner=best,"approach",actor
    actor.side=best.x>=actor.x and 1 or -1
  end
end

local function move(actor,x,y,speed,dt)
  local dx,dy=x-actor.x,y-actor.y
  local dist=math.sqrt(dx*dx+dy*dy)
  if dist>.01 then
    local step=math.min(dist,speed*dt)
    actor.x,actor.y=actor.x+dx*step/dist,actor.y+dy*step/dist
    actor.stride=actor.stride+step*.12
  end
end

-- Return the center of the mesh. Both the renderer and the catch use this point.
function M.net(actor,now)
  local swing=0
  if actor.mode=="sweep" then swing=clamp((now-actor.started)/.42,0,1)
  elseif actor.mode=="hold" then swing=1-clamp((now-actor.started)/.65,0,1)*.55 end
  return actor.x+actor.side*(18+11*swing),actor.y-25+16*swing
end

function M.step(tank,now,dt)
  local floor=tank.bottom-18
  for _,a in ipairs(tank.buddies) do
    if a.mode=="roam" and now>=a.ready and tank.config.fishing==0 then acquire(a,tank,now) end
    local f=a.target
    if a.mode=="roam" then
      local x=a.home+31*math.sin(now*.42+a.home)
      if math.abs(x-a.x)>2 then a.side=x>a.x and 1 or -1 end
      move(a,x,floor,27,dt)
    elseif a.mode=="hold" then
      f.x,f.y=M.net(a,now)
      if now-a.started>=1.05 then release(a,now) end
    else
      if f.x<tank.left+47 then a.side=-1 elseif f.x>tank.right-47 then a.side=1 end
      local x=clamp(f.x-a.side*29,tank.left+18,tank.right-18)
      local y=clamp(f.y+9,tank:surface(x)+23,floor)
      move(a,x,y,a.name=="spongebob" and 62 or 51,dt)
      if a.mode=="approach" and math.abs(a.x-x)+math.abs(a.y-y)<4 then
        a.mode,a.started="sweep",now
      elseif a.mode=="sweep" and now-a.started>=.42 then
        local nx,ny=M.net(a,now)
        if (f.x-nx)^2+(f.y-ny)^2<13^2 then
          a.mode,a.started,f.net_held="hold",now,true
          f.x,f.y=nx,ny
        else a.mode="approach" end
      end
    end
  end
end

return M
