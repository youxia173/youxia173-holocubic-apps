local Aquarium=dofile("cyber-aquarium/代码/aquarium.lua")
local ai=dofile("cyber-aquarium/代码/jelly-buddies.lua")
local c={}
for k,v in pairs(Aquarium.defaults) do c[k]=v end
c.spongebob,c.patrick=nil,nil
c=Aquarium.saved_config(c)
assert(c.spongebob==0 and c.patrick==0)
c.patrick=2
assert(not Aquarium.valid(c))
c.style,c.patrick,c.spongebob,c.jelly=4,1,1,1
local tank=Aquarium.new(c)
tank.buddy_ai=ai
tank:configure(c)
local seen={}
local jelly
for _,f in ipairs(tank.fish) do if f.id=="jelly" then jelly=f end end
local function advance()
  tank:step(tank.time+1/30,1/30)
  if jelly.net_held then
    local a=jelly.net_owner
    assert(a.mode=="hold" and a.target==jelly)
    local x,y=ai.net(a,tank.time)
    assert(math.abs(x-jelly.x)+math.abs(y-jelly.y)<.01)
    seen[a.name]=true
  end
end
for i=1,900 do advance() end
assert(seen.spongebob and seen.patrick and jelly.net_released)
while not jelly.net_held and tank.time<45 do advance() end
assert(jelly.net_held)
c[jelly.net_owner.name]=0
tank:configure(c)
assert(#tank.buddies==1 and not jelly.net_held and not jelly.net_owner)
c.jelly=0
tank:configure(c)
for i=1,120 do advance() end
assert(not tank.buddies[1].target and tank.buddies[1].mode=="roam")
c.patrick,c.spongebob,c.jelly=1,1,2
tank:configure(c)
for i=1,45 do advance() end
assert(tank.buddies[1].target and tank.buddies[2].target and tank.buddies[1].target~=tank.buddies[2].target)
local a,b=tank.buddies[1].target,tank.buddies[2].target
c.jelly=0
tank:configure(c)
assert(not a.net_owner and not b.net_owner and not tank.buddies[1].target and not tank.buddies[2].target)
c.jelly=2
tank:configure(c)
for i=1,180 do advance() end
assert(tank.buddies[1].target or tank.buddies[2].target)
c.fishing=1
tank:configure(c)
for _,a in ipairs(tank.buddies) do assert(not a.target and a.mode=="roam") end
c.style=1
tank:configure(c)
assert(#tank.buddies==0)
print("PASS jelly companions, shared stock, fair turns, release and removal")
