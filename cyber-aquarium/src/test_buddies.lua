local Aquarium=dofile("cyber-aquarium/代码/aquarium.lua")
local ai=dofile("cyber-aquarium/代码/jelly-buddies.lua")
ai.motion=dofile("cyber-aquarium/代码/neon/buddy-motion.lua")
for _,art in pairs(ai.motion) do
  local a={art=art,mode="sweep",started=0}
  for i=0,art.bottom-art.apex-1 do
    assert(ai.frame(a,i/60)==art.apex+i,"60 Hz must advance one pose every tick")
    local ms=math.floor(i*1000/60+.5)
    assert(ai.frame(a,ms/1000)==art.apex+i,"millisecond timer must not repeat or skip a pose")
    if i%2==0 then assert(ai.frame(a,(i/2)/30)==art.apex+i,"30 Hz must use the same timeline") end
  end
end

local function config()
  local c={}
  for k,v in pairs(Aquarium.defaults) do c[k]=v end
  return c
end

local legacy=config()
legacy.spongebob,legacy.patrick,legacy.buddy_catch_pct=nil,nil,nil
legacy=Aquarium.saved_config(legacy)
assert(legacy.spongebob==0 and legacy.patrick==0)
assert(legacy.buddy_catch_pct==70)
legacy.patrick=2
assert(not Aquarium.valid(legacy))

local function check(rate,sponge,patrick,regular)
  local c=config()
  c.style,c.spongebob,c.patrick,c.jelly=4,sponge,patrick,regular
  c.neon_fps,c.buddy_catch_pct=rate,100
  local tank=Aquarium.new(c)
  tank.buddy_ai=ai
  tank:configure(c)
  local shoal=tank.buddy_jellies
  assert(#shoal==3)
  local catches,releases={},{}
  local sweeps,heldIndex={},{}
  local function advance()
    tank:step(tank.time+1/rate,1/rate)
    for _,a in ipairs(tank.buddies) do
      assert(math.abs(a.y+17-(222+1.5*math.sin(a.x*.062)+.7*math.sin(a.x*.14)))<.01)
      local index=ai.frame(a,tank.time)
      local nx,ny,rx,ry=ai.net(a,tank.time)
      assert(a.art[index] and math.abs(nx-a.x-a.side*a.art[index][1])<.001)
      assert(math.abs(ny-a.y-a.art[index][2])<.001)
      if a.mode=="sweep" then
        local previous=sweeps[a]
        if previous then
          assert(index>=previous.index,"cast must play forward")
        else
          assert(ry<a.target.y,"start the cast above the jelly")
        end
        sweeps[a]={index=index,meshY=ry,jellyY=a.target.y}
      else
        if a.mode=="hold" and sweeps[a] then
          assert(math.abs(ry-a.target.y)<12,"contact must occur at the mouth")
        end
        sweeps[a]=nil
      end
      if a.mode=="hold" then
        assert(index>=(heldIndex[a] or a.contact),"held animation must run forward")
        heldIndex[a]=index
        a.test_caught=a.target
      elseif heldIndex[a] then
        assert(a.mode=="recover" and a.finish==a.art.release,"keep the jelly until the lift")
        assert(heldIndex[a]>=a.art.release-2,"release must follow the last two sampled frames")
        local replacement
        for _,f in ipairs(shoal) do
          assert(f~=a.test_caught,"captured jelly must leave the shoal")
          if f.arrives and f.arrives>tank.time and (f.x<tank.left or f.x>tank.right) then replacement=f end
        end
        assert(replacement,"new jelly must wait outside the tank edge")
        heldIndex[a]=nil
      end
      if a.mode=="recover" and a.finish==a.art.release then
        assert(a.finish>a.art.bottom+9)
        releases[a.name]=true
      end
    end
    for _,f in ipairs(shoal) do
      if not f.net_held and not f.net_rest then assert(f.y>tank.bottom-69 and f.y<tank.bottom-18) end
      if f.net_held then
        local a=f.net_owner
        assert(a.mode=="hold" and a.target==f)
        local x,y=ai.net(a,tank.time)
        if f.fold==1 then
          assert(math.abs(x-f.x)+math.abs(y-f.y)<.01)
          local index=ai.frame(a,tank.time)
          if index>=a.art.bottom and index<a.art.release-9 then
            catches[a.name]=(catches[a.name] or 0)+1
          end
        elseif f.fold==0 then
          local _,_,rx,ry=ai.net(a,tank.time)
          assert(math.abs(rx-f.x)+math.abs(ry-f.y)<19)
        end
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
  heldIndex[held.net_owner]=nil
  c[held.net_owner.name]=0
  tank:configure(c)
  assert(not held.net_owner and not held.net_held)
  if #tank.buddies>0 then
    assert(tank.buddy_jellies==shoal)
    heldIndex={}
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
local function check_escapes(rate)
  local c=config()
  c.style,c.spongebob,c.patrick,c.buddy_catch_pct=4,1,1,0
  local tank=Aquarium.new(c)
  tank.buddy_ai=ai
  tank:configure(c)
  local original={table.unpack(tank.buddy_jellies)}
  local escaped={}
  for i=1,rate*35 do
    tank:step(tank.time+1/rate,1/rate)
    for j,f in ipairs(tank.buddy_jellies) do
      assert(original[j]==f and not f.net_held,"escaped jelly must remain in tank")
      if f.net_rest and f.net_rest>tank.time then assert(not f.net_owner) end
    end
    for _,a in ipairs(tank.buddies) do
      if a.mode=="recover" and a.finish==a.contact and a.finish<a.art.bottom then
        escaped[a.name]=true
      end
    end
  end
  assert(escaped.spongebob and escaped.patrick)
end
for _,rate in ipairs({30,60}) do
  check_escapes(rate)
  check(rate,1,0,0)
  check(rate,0,1,0)
  check(rate,1,1,2)
end
print("PASS grounded catches, reachable companions' shoal, release and independent stock at 30/60 FPS")
