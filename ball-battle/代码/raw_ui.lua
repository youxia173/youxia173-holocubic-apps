-- Keep the small combat pack resident. The larger browse pack is loaded lazily.
local root,resources,canvas,imageRoot=...
assert(type(lv_canvas_blit_rgb565)=="function","RGB565 canvas blit unavailable")
assert(zlib and zlib.inflate and zlib.crc32,"RGB565 compression APIs unavailable")
local sizes,packSizes=assert(resources.load(root.."assets/raw/index.lua"))()
local locale=assert(imageRoot:match("/assets/(.*)$"),"invalid image root")
-- Discard metadata for languages that cannot be displayed by this instance.
for key in pairs(sizes) do
  local belongs=locale=="" and not key:find("/",1,true) or locale~="" and key:sub(1,#locale)==locale
  if not belongs then sizes[key]=nil end
end
local packName=locale=="" and "zh" or locale:sub(1,-2)
local packedData,combatData
local function readPack(name)
  local packLength=assert(packSizes[name],"unknown UI language pack")
  local data,err=resources.read(root.."assets/raw/"..name..".pack",packLength)
  assert(data,err or "cannot read UI language pack")
  assert(#data==packLength,"incomplete UI language pack")
  return data
end
local function loadCombat()
  if not combatData then combatData=readPack(packName.."-combat") end
  return combatData
end
local function loadBrowse()
  if not packedData then packedData=readPack(packName) end
  return packedData
end
loadCombat()
local cache={}
local bytes,serial,hits,misses,evictions=0,0,0,0,0
local budget=320*1024
local options={byte_order="little"}
local function evict()
  local key,age
  for name,entry in pairs(cache) do
    if not age or entry.age<age then key,age=name,entry.age end
  end
  if not key then return false end
  bytes=bytes-#cache[key].data
  cache[key]=nil;evictions=evictions+1
  return true
end
local function draw(x,y,name)
  local key=locale..name
  local size=assert(sizes[key],"unknown UI image: "..key)
  local expected=size[1]*size[2]*2
  assert(expected<=budget,"UI image exceeds cache budget: "..key)
  serial=serial+1
  local entry=cache[key]
  if entry then hits=hits+1
  else
    misses=misses+1
    while bytes+expected>budget do assert(evict(),"UI cache accounting error") end
    local pack,offset
    if size[6] then pack,offset=loadCombat(),size[6]
    else pack,offset=loadBrowse(),size[5] end
    local packed=pack:sub(offset+1,offset+size[4])
    assert(#packed==size[4],"incomplete compressed UI image: "..key)
    -- The pack's file was closed before any decompression or canvas work.
    local data,why=zlib.inflate(packed)
    assert(data,why or ("cannot inflate UI image: "..key))
    assert(#data==expected,"incomplete UI image: "..key)
    local crc=zlib.crc32(data)
    local hex=string.format("%04x%04x",(crc>>16)&65535,crc&65535)
    assert(hex==size[3],"UI image checksum mismatch: "..key)
    entry={data=data};cache[key]=entry;bytes=bytes+expected
  end
  entry.age=serial
  local result=lv_canvas_blit_rgb565(canvas,x,y,size[1],size[2],entry.data,options)
  assert(result~=false,"RGB565 canvas blit failed: "..key)
end
local manager={}
function manager.releaseBrowse()
  cache={};bytes=0;packedData=nil
end
function manager.clear()
  manager.releaseBrowse();combatData=nil
end
function manager.stats()
  local count=0;for _ in pairs(cache) do count=count+1 end
  return {bytes=bytes,budget=budget,packed_bytes=(packedData and #packedData or 0)+(combatData and #combatData or 0),
    combat_bytes=combatData and #combatData or 0,browse_bytes=packedData and #packedData or 0,
    entries=count,hits=hits,misses=misses,evictions=evictions}
end
manager.draw=draw
return manager
