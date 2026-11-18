-- Only the current duel's character classes are loaded from SD. The registry
-- supplies lightweight factories so Thief and Mimic can borrow any fighter.
local root, roster, resources = ...
local shared, characters = {}, {}
local registry={CHARACTERS={}}
local byId={}
function registry.getCharacter(id) return assert(byId[id],id) end
local function import(name)
  if name=="characters.registry" then return registry end
  local cache=name:match("^characters%.") and characters or shared
  if not cache[name] then
    local filename=root.."battle/"..name:gsub("%.","_")..".lua"
    cache[name]=assert((resources and resources.load or loadfile)(filename))(import)
  end
  return cache[name]
end
for i,r in ipairs(roster) do
  local def={id=r[2],palette={ball=r[5],text=r[6],accent=r[7]}}
  def.create=function(world,ball)
    return import("characters."..r[3])[r[4]].create(world,ball)
  end
  registry.CHARACTERS[i]=def
  byId[r[2]]=def
end
local function start(a,b,hit)
  characters=setmetatable({},{__mode="v"})
  local fighters={}
  for i,id in ipairs({a,b}) do
    local def=registry.CHARACTERS[id]
    fighters[i]={charId=def.id,color=def.palette.ball,textColor=def.palette.text,createAbility=def.create}
  end
  local world=import("lualib_bundle").__TS__New(import("engine.World").World,
    {seed=math.random(1,1000000000),headless=true,fighters=fighters})
  world.phase="fight"
  world.reportHit=hit
  return world
end
return start
