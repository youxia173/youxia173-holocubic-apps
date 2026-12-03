-- Original illuminated glass aquarium for the 320 x 240 RGB565 canvas.
local M = {}
local swim_rates={snail=1.2,large=2.8,plume=2.6,x_tail=3.2,seahorse=2}
local function line(canvas, points, color, width)
  lv_canvas_draw_line(canvas, points, #points//2, {color=color, width=width})
end

-- Each path continues from a fork in the stem. Tips carry a small white-pink bud.
local coral_branches={
  {0,0,0,8,-2,15,-6,21,-8,29},{-2,15,3,21,5,31},
  {-3,17,-8,21,-13,23,-15,27},{-8,21,-10,27,-11,31},
  {2,20,8,23,12,28},{8,23,14,24,16,26},{-1,12,4,17,8,19,10,22}
}
local function coral(canvas,p,bottom,sway)
  local points={}
  for _,branch in ipairs(coral_branches) do
    for i=1,#branch,2 do
      local t=branch[i+1]/32
      points[i]=math.floor(p.x+branch[i]+sway*t*t+.5)
      points[i+1]=math.floor(bottom-p.height*t+.5)
    end
    local n=#branch
    lv_canvas_draw_line(canvas,points,n//2,{color=0x792958,width=3})
    lv_canvas_draw_line(canvas,points,n//2,{color=0xFF71BB,width=1})
    local tip={points[n-1],points[n],points[n-1]+1,points[n]}
    line(canvas,tip,0xFFA4CB,3)
    line(canvas,tip,0xFFF1FF,1)
  end
end

function M.plant(canvas, p, bottom, sway, draw_leaves)
  if p.kind=="coral" then coral(canvas,p,bottom,sway);return end
  if p.kind=="pennywort" then
    draw_leaves(canvas,p.kind,p.x,bottom,p.height,sway,true)
    return
  end
  local pts, back = {}, {}
  local kelp = p.kind=="kelp"
  local color = kelp and 0x56F6A8 or 0x62E6CE
  local halo = kelp and 0x20634C or 0x24554E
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
  for i=3,9 do
    local x,y=pts[2*i-1],pts[2*i]
    for side=-1,1,2 do
      local extent=(11-i)*.9+2
      local tx,ty=math.floor(x+extent*side),y-6
      line(canvas,{x,y,x+side*3,y-1,tx,ty},color,1)
    end
  end
end

function M.new(dir)
  local cache = {}
  local draw_water=dofile(dir.."/neon-water.lua")()
  local image_dir=dir:gsub("^/sd/","S:/").."/neon/"
  local glass
  local lamp_calm=1
  local draw_leaves=dofile(dir.."/plants.lua")
  local renderer={}
  local function sprite(key,w,h)
    if not cache[key] then
      local path=image_dir..key..".png"
      -- Decode a pose once into an alpha canvas. Later frames composite it
      -- directly on the live tank, including when drawn over another animal.
      local id=LV_IMG_CF_TRUE_COLOR_ALPHA and lv_canvas_create(lv_scr_act(),w,h,LV_IMG_CF_TRUE_COLOR_ALPHA)
      if id and id>0 then
        lv_obj_add_flag(id,LV_OBJ_FLAG_HIDDEN)
        lv_canvas_fill_bg(id,0,0)
        lv_canvas_draw_img(id,0,0,path)
        cache[key]={canvas_id=id}
      else
        cache[key]=path
      end
    end
    return cache[key]
  end
  function renderer.bubble(canvas,b,now)
    local key,size
    if b.stage=="rise" then
      local radius=math.min(6,math.max(0,math.floor((b.r-.75)/.375+.5)))
      local sway=math.sin(now*4.6+b.phase)
      local pose=sway<-.4 and 0 or (sway>.4 and 2 or 1)
      key,size="rise"..radius.."-"..pose,11
    elseif b.stage=="cap" then
      local radius=math.min(4,math.max(2,math.floor(b.r+.5)))
      local pose=math.min(2,math.floor(b.age/.07))
      key,size="cap"..radius.."-"..pose,13
    elseif b.stage=="fade" then
      key,size="fade"..math.min(2,math.floor(b.age*15)),5
    else
      key,size="pop"..math.min(9,math.floor(b.age*10/.52)),29
    end
    lv_canvas_draw_img(canvas,math.floor(b.x+.5)-size//2,math.floor(b.y+.5)-size//2,
      sprite("bubble-"..key,size,size))
  end
  function renderer.scene(canvas,tank)
    lamp_calm=1-math.min(.85,tank.slosh/22)
    -- Clear last frame, then draw the static keyed glass and the alpha sprites.
    lv_canvas_fill_bg(canvas,0x000000,255)
    if not glass then
      local handle=lv_img_load_bmp565(dir.."/neon/glass.bmp")
      assert(handle and handle>0,"Cannot load neon glass")
      glass={handle=handle}
    end
    lv_canvas_draw_img(canvas,0,0,glass)
    draw_water(canvas,tank.neon_water.line)
    for i,p in ipairs(tank.plants) do
      local tip=tank:plant_tip(p,i)
      local bed=222+1.5*math.sin(p.x*.062)+.7*math.sin(p.x*.14)
      M.plant(canvas,p,math.floor(bed+.5),tip-p.x,draw_leaves)
    end
    for _,f in ipairs(tank.floor_stock) do renderer.fish(canvas,f,tank.time,f.x,f.y) end
  end
  function renderer.crab(canvas,index,now)
    local phase=(now*.19+index*.9)%(2*math.pi)
    local stride=math.max(-1,math.min(1,math.sin(phase)*1.45))
    local x=151+(index-1)*30+stride*65
    local pose=math.abs(stride)<1 and math.floor(now*6)%2 or 0
    local bed=222+1.5*math.sin(x*.062)+.7*math.sin(x*.14)
    lv_canvas_draw_img(canvas,math.floor(x)-17,math.floor(bed)-15,sprite("crab"..pose,34,19))
  end
  local function pixel(v) return math.floor(v+.5) end
  -- Keep one decoded page and one clipped tile for each active character.
  -- Only a page change reads a PNG from SD. Net tracking uses the same frame.
  local clips={}
  local function alpha_canvas(w,h)
    local format=LV_IMG_CF_TRUE_COLOR_ALPHA or LV_IMG_CF_TRUE_COLOR_CHROMA_KEYED
    local id=format and lv_canvas_create(lv_scr_act(),w,h,format)
    if id and id>0 then
      lv_obj_add_flag(id,LV_OBJ_FLAG_HIDDEN)
      return id
    end
  end
  local function close_clip(clip)
    if clip.tile then lv_obj_del(clip.tile) end
    if clip.sheet then lv_obj_del(clip.sheet) end
  end
  local function draw_buddy(canvas,tank,a,now)
    local art=a.art
    local clip=clips[a.name]
    if not clip then
      clip={tile=alpha_canvas(art.w,art.h)}
      if clip.tile then
        clip.sheet=alpha_canvas(art.w,art.h*art.perPage)
        clip.tile_src={canvas_id=clip.tile}
        if clip.sheet then clip.sheet_src={canvas_id=clip.sheet} end
      end
      clips[a.name]=clip
    end
    local side=a.side>0 and "r" or "l"
    local x=pixel(a.x)-(a.side>0 and art.footX or art.w-1-art.footX)
    local y=pixel(a.y)+17-art.footY
    if not clip.tile then
      lv_canvas_draw_img(canvas,x,y,image_dir.."buddy-frames/"..a.name.."-"..side.."-ready.png")
      return
    end
    local index=tank.buddy_ai.frame(a,now)-1
    local page=index//art.perPage
    if page~=clip.page or side~=clip.side then
      local path=image_dir.."buddy-frames/"..a.name.."-"..side..page..".png"
      if clip.sheet then
        lv_canvas_fill_bg(clip.sheet,LV_IMG_CF_TRUE_COLOR_ALPHA and 0 or 0x00ff00,0)
        lv_canvas_draw_img(clip.sheet,0,0,path)
      end
      clip.page,clip.side,clip.path,clip.index=page,side,path,nil
    end
    if index~=clip.index then
      lv_canvas_fill_bg(clip.tile,LV_IMG_CF_TRUE_COLOR_ALPHA and 0 or 0x00ff00,0)
      lv_canvas_draw_img(clip.tile,0,-(index%art.perPage)*art.h,clip.sheet_src or clip.path)
      clip.index=index
    end
    lv_canvas_draw_img(canvas,x,y,clip.tile_src)
  end
  function renderer.buddies(canvas,tank,now)
    for name,clip in pairs(clips) do
      if tank.config[name]==0 then close_clip(clip);clips[name]=nil end
    end
    if not tank.buddy_jellies then return end
    for _,f in ipairs(tank.buddy_jellies) do
      local frame=math.floor(now*3.6+f.phase)%4
      lv_canvas_draw_img(canvas,pixel(f.x)-7,pixel(f.y)-10,sprite("buddy-jelly"..frame,15,21))
    end
    for _,a in ipairs(tank.buddies) do draw_buddy(canvas,tank,a,now) end
  end
  function renderer.fish(canvas,f,now,x,y,scale)
    local rate=swim_rates[f.id] or 4.5
    local pose=math.floor(now*rate+f.phase)%2
    if f.id=="jelly" then pose=math.floor((now*.62+f.phase)*8)%8 end
    if f.id=="starfish" then
      local rock=math.sin(now*1.3+f.phase)
      pose=rock<-.4 and 0 or (rock>.4 and 1 or 2)
    end
    local key=f.id..(f.facing>0 and "-r" or "-l")..pose
    local w,h=f.species.half_width,f.species.half_height
    local front=false
    if f.stroke then
      local side=f.face>=0 and "-r" or "-l"
      local view=math.abs(f.face)
      if view<.23 then
        front=true
        key=f.id.."-edge"
        w=math.max(10,math.floor(w/2))/2
      elseif view<.80 then
        local bank=view<.54 and 2 or 1
        key=f.id..side.."-bank"..bank
        w=math.floor(2*w*(bank==2 and .50 or .78)+.5)/2
      else
        key=f.id..side..(math.floor(f.stroke*6+.5)%6)
      end
    end
    if f.id=="snail" and f.tilt and f.tilt~=0 then
      key=key.."-t"..f.tilt
      w,h=18,18
    end
    local src=sprite(key,2*w,2*h)
    local options=scale and {zoom=math.floor(256*scale+.5),pivot={x=math.floor(w),y=math.floor(h)},antialias=true}
    local left,top=math.floor(x-w),math.floor(y-h)
    lv_canvas_draw_img(canvas,left,top,src,options)
    if f.id=="large" then
      local t=now+f.phase
      local light=(.62+.27*math.sin(t*2)+.11*math.sin(t*6.8))*lamp_calm
      if f.spark and f.spark>now then light=light+.25 end
      local level=math.max(0,math.min(7,math.floor(light*7+.5)))
      local facing=f.face or f.facing
      local dx=(front and .5 or (facing>=0 and .86 or .14))*(2*w-1)
      local dy=(front and .16 or .26)*(2*h-1)
      local zoom=options and options.zoom/256 or 1
      local cx=left+math.floor(w)+(dx-math.floor(w))*zoom
      local cy=top+math.floor(h)+(dy-math.floor(h))*zoom
      local lamp_options=scale and {zoom=options.zoom,pivot={x=16,y=16},antialias=true}
      lv_canvas_draw_img(canvas,math.floor(cx+.5)-16,math.floor(cy+.5)-16,sprite("lure"..level,33,33),lamp_options)
    end
  end
  function renderer.close()
    for _,clip in pairs(clips) do close_clip(clip) end
    for k,src in pairs(cache) do
      if type(src)=="table" then lv_obj_del(src.canvas_id) end
      cache[k]=nil
    end
    if glass then lv_img_free_handle(glass.handle);glass=nil end
  end
  return renderer
end
return M
