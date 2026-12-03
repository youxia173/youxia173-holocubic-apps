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
      local nx,ny,_,_,tilt=ai.net(a,tank.time)
      if a.mode=="sweep" then
        local prev=sweeps[a]
        assert(tilt==0,"rim must face down during the strike")
        if prev then
          assert(ny>=prev.y-.03,"strike must descend")
        else
          assert(ny+4<=a.target.y-15 and math.abs(nx-a.target.x)<17,
            "raised rim must clear the target from above")
        end
        sweeps[a]={x=nx,y=ny}
      else
        if a.mode=="hold" and sweeps[a] then
          assert(ny>sweeps[a].y and tilt==0,"contact must occur on the downstroke")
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
