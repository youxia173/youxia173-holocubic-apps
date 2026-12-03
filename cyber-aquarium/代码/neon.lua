-- Original illuminated glass aquarium for the 320 x 240 RGB565 canvas.
local M = {}
local function line(canvas, points, color, width)
  lv_canvas_draw_line(canvas, points, #points//2, {color=color, width=width})
end

local function plant(canvas, p, bottom, sway)
  local pts, back = {}, {}
  local kelp = p.kind=="kelp"
  local color = kelp and 0x56F6A8 or (p.kind=="pennywort" and 0xFF7FC1 or 0x62E6CE)
  local halo = kelp and 0x20634C or (p.kind=="pennywort" and 0x633552 or 0x24554E)
  for step=0,10 do
    local t=step/10
    local x=p.x+sway*t+math.sin(t*7)*2.4*t
    local y=math.floor(bottom-t*p.height+.5)
    pts[#pts+1]=math.floor(x+.5)
    pts[#pts+1]=y
    back[#back+1]=math.floor(x+4*math.sin(t*math.pi)+.5)
    back[#back+1]=y
  end
  line(canvas,pts,halo,3)
  line(canvas,pts,color,1)
  if kelp then
    line(canvas,back,color,1)
    return
  end
  local stride=p.kind=="feather" and 1 or 3
  for i=3,9,stride do
    local x,y=pts[2*i-1],pts[2*i]
    for side=-1,1,2 do
      local extent=(11-i)*.9+2
      local tx,ty=math.floor(x+extent*side),y-6
      line(canvas,{x,y,x+side*3,y-1,tx,ty},color,1)
      if p.kind=="pennywort" then
        lv_canvas_draw_arc(canvas,tx,ty,2,0,360,halo,255,2)
        lv_canvas_draw_arc(canvas,tx,ty,1,0,360,0xFFC1E5,255,1)
      end
    end
  end
end

function M.new(dir)
  local cache, water = {}, {}
  local renderer={}
  local function art(key)
    if not cache[key] then
      local handle=lv_img_load_bmp565(dir.."/neon/"..key..".bmp")
      assert(handle and handle>0,"Cannot load neon bitmap "..key)
      cache[key]={handle=handle}
    end
    return cache[key]
  end
  function renderer.scene(canvas,tank)
    lv_canvas_draw_img(canvas,0,0,art("glass"))
    for i=0,51 do
      local x=7+i*6
      water[2*i+1]=x
      water[2*i+2]=math.floor(tank:surface(x)+.5)
    end
    line(canvas,water,0x142341,5)
    line(canvas,water,0x294F8B,3)
    line(canvas,water,0x91BCFF,1)
    for i,p in ipairs(tank.plants) do
      local tip=tank:plant_tip(p,i)
      local bed=222+1.5*math.sin(p.x*.062)+.7*math.sin(p.x*.14)
      plant(canvas,p,math.floor(bed+.5),tip-p.x)
    end
  end
  function renderer.crab(canvas,x,bottom,phase)
    local pose=math.floor(phase*4)%2
    lv_canvas_draw_img(canvas,x-17,bottom-14,art("crab"..pose))
  end
  function renderer.fish(canvas,f,now,x,y)
    local rate=f.id=="jelly" and 1.7 or 3.4
    local pose=math.floor(now*rate+f.phase)%2
    local key=f.id..(f.facing>0 and "-r" or "-l")..pose
    lv_canvas_draw_img(canvas,math.floor(x-f.species.half_width),math.floor(y-f.species.half_height),art(key))
  end
  function renderer.close()
    for k,src in pairs(cache) do lv_img_free_handle(src.handle);cache[k]=nil end
  end
  return renderer
end
return M
