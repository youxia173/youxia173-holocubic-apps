local Aquarium=dofile("cyber-aquarium/代码/aquarium.lua")
local ai=dofile("cyber-aquarium/代码/jelly-buddies.lua")
local function config()
  local c={}
  for k,v in pairs(Aquarium.defaults) do c[k]=v end
  return c
end

local legacy=config()
legacy.spongebob,legacy.patrick=nil,nil
legacy=Aquarium.saved_config(legacy)
assert(legacy.spongebob==0 and legacy.patrick==0)
legacy.patrick=2
assert(not Aquarium.valid(legacy))

local function check(rate,sponge,patrick,regular)
  local c=config()
  c.style,c.spongebob,c.patrick,c.jelly=4,sponge,patrick,regular
  c.neon_fps=rate
  local tank=Aquarium.new(c)
  tank.buddy_ai=ai
  tank:configure(c)
  local shoal=tank.buddy_jellies
  assert(#shoal==3)
  local catches,releases={},{}
  local sweeps={}
  local function advance()
    tank:step(tank.time+1/rate,1/rate)
    for _,a in ipairs(tank.buddies) do
      assert(math.abs(a.y+17-(222+1.5*math.sin(a.x*.062)+.7*math.sin(a.x*.14)))<.01)
      local nx,ny,hx,hy,ux,uy,vx,vy,theta=ai.net(a,tank.time)
      local rx,ry=nx+ai.pocketDepth*vx-hx,ny+ai.pocketDepth*vy-hy
      assert(math.abs(rx*ux+ry*uy-ai.hoopCenter)<.001 and math.abs(rx*vx+ry*vy)<.001,
        "rim must stay on the pole at a fixed distance from the hand")
      assert(math.abs(hx-a.x)<=15 and math.abs(hy-a.y)<=6,"grip must stay within arm's reach")
      if a.mode=="sweep" then
        local prev=sweeps[a]
        if prev then
          assert(theta<=prev.angle and ny>=prev.y-.15,"pole must rotate downwards")
        else
          assert(ny<a.target.y-12,"raised net must clear the bell before the swing")
        end
        sweeps[a]={x=prev and prev.x or nx,y=ny,angle=theta}
      else
        if a.mode=="hold" and sweeps[a] then
          assert(ny>sweeps[a].y and vy>.6,"contact must occur from above")
          assert((nx-sweeps[a].x)*a.side>14,"net must sweep forward in an arc")
        end
        sweeps[a]=nil
      end
      if a.mode=="recover" then releases[a.name]=true end
    end
    for _,f in ipairs(shoal) do
      assert(f.y>tank.bottom-69 and f.y<tank.bottom-18)
      if f.net_held then
        local a=f.net_owner
        assert(a.mode=="hold" and a.target==f)
        local x,y=ai.net(a,tank.time)
        assert(math.abs(x-f.x)+math.abs(y-f.y)<.01)
        catches[a.name]=(catches[a.name] or 0)+1
      end
    end
    local count=0
    for _,fish in ipairs(tank.fish) do
      if fish.id=="jelly" then count=count+1 end
      assert(not fish.net_owner)
    end
    assert(count==regular)
  end
  for i=1,18*rate do advance() end
  for _,a in ipairs(tank.buddies) do
    assert(catches[a.name] and releases[a.name],a.name.." must catch and release from the bed")
  end
  local held
  for i=1,10*rate do
    advance()
    for _,f in ipairs(shoal) do if f.net_held then held=f end end
    if held then break end
  end
  assert(held)
  c[held.net_owner.name]=0
  tank:configure(c)
  assert(not held.net_owner and not held.net_held)
  if #tank.buddies>0 then
    assert(tank.buddy_jellies==shoal)
    c.fishing=1
    tank:configure(c)
    for i=1,rate*3 do advance() end
    for _,f in ipairs(shoal) do assert(not f.net_owner) end
  end
  c.patrick,c.spongebob=0,0
  tank:configure(c)
  assert(not tank.buddy_jellies and #tank.buddies==0)
  c.patrick,c.fishing=1,0
  tank:configure(c)
  assert(#tank.buddy_jellies==3 and tank.buddy_jellies~=shoal)
  c.style=1
  tank:configure(c)
  assert(not tank.buddy_jellies and #tank.buddies==0)
end
for _,rate in ipairs({30,60}) do
  check(rate,1,0,0)
  check(rate,0,1,0)
  check(rate,1,1,2)
end
print("PASS grounded catches, reachable companions' shoal, release and independent stock at 30/60 FPS")
