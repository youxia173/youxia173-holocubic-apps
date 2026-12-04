-- Exercise the device renderer with short reads and a temporarily unavailable SD.
local dir="cyber-aquarium/代码"
local missing,broken=false,false
local offsets,frames={},{}
for i=1,7 do
  offsets[i]=string.pack("<I4",28+(i-1)*5)
  if i<7 then frames[i]=string.char(0,0,1,i,0) end
end
local pack=table.concat(offsets)..table.concat(frames)
local draw
local env=setmetatable({
  LV_IMG_CF_TRUE_COLOR_CHROMA_KEYED=1, LV_IMG_CF_TRUE_COLOR_ALPHA=2,
  zlib={inflate=function(data) if broken then error("invalid frame") end;return data end},
  file={open=function(path)
    local data=path:match("sprites.pack$") and "sprites" or pack
    if data==pack and missing then return nil end
    local pos=0
    return {read=function(_,n)
      if (data==pack and missing) or pos==#data then return nil end
      local part=data:sub(pos+1,pos+math.min(n,2))
      pos=pos+#part
      return part
    end,seek=function(_,_,offset) pos=offset;return pos end,close=function() end}
  end},
  dofile=function() return function() end end,
  lv_scr_act=function() return 1 end, lv_canvas_create=function() return 0 end,
  lv_canvas_draw_img=function(_,x,_,img) draw={x,img} end,
  lv_canvas_blit_rgb565=function(_,x,_,_,_,bytes) draw={x,bytes:byte(4)} end,
},{__index=_G})
local renderer=assert(loadfile(dir.."/neon.lua","t",env))().new(dir)
local index=1
local a={name="patrick",art={w=10,footX=2,footY=9,last=3},x=50,y=100,side=1}
local tank={buddies={a},buddy_jellies={},config={patrick=1},buddy_ai={frame=function() return index end}}
local function expect(x,source)
  draw=nil
  renderer.buddies(1,tank,0)
  assert(draw and draw[1]==x and draw[2]==source)
end
missing=true
expect(48,dir.."/neon/buddy-frames/patrick-r-ready.png")
missing=false
expect(48,4)
a.side,index,missing=-1,2,true
expect(48,4)
missing,broken=false,true
expect(48,4)
broken=false
expect(43,2)
renderer.close()
print("PASS buddy remains visible across short reads, missing SD and inflate errors")
