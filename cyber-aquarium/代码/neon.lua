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
  -- Read compressed device pixels directly. PNG decoding through LVGL can stall
  -- a frame on SD access even for an eleven-pixel bubble.
  local sprite_index,poses
  local function read_pack(name)
    local fd=file.open(dir.."/neon/"..name..".pack","r")
    if not fd then return nil end
    local chunks={}
    while true do
      local part=fd:read(4096)
      if not part or #part==0 then break end
      chunks[#chunks+1]=part
    end
    fd:close()
    return table.concat(chunks)
  end
  if zlib and zlib.inflate and lv_canvas_blit_rgb565 and LV_IMG_CF_TRUE_COLOR_CHROMA_KEYED then
    poses=read_pack("sprites")
    if poses then sprite_index=dofile(dir.."/neon/sprite-index.lua") end
  end
  local rewrite={full_rewrite=true,byte_order="little"}
  local function paint_pose(id,pack,i,w,h)
    local first,last=string.unpack("<I4I4",pack,1+(i-1)*4)
    local raw=assert(zlib.inflate(pack:sub(first+1,last)))
    assert(#raw==2*w*h,"incomplete neon pose")
    lv_canvas_blit_rgb565(id,0,0,w,h,raw,rewrite)
  end
  local function sprite(key,w,h)
    if not cache[key] then
      local entry=sprite_index and sprite_index[key]
      if entry then
        local id=lv_canvas_create(lv_scr_act(),entry[2],entry[3],LV_IMG_CF_TRUE_COLOR_CHROMA_KEYED)
        if id and id>0 then
          lv_obj_add_flag(id,LV_OBJ_FLAG_HIDDEN)
          lv_canvas_frame_begin(id)
          paint_pose(id,poses,entry[1],entry[2],entry[3])
          lv_canvas_frame_end(id)
          local handle=assert(lv_snapshot_take(id,LV_IMG_CF_TRUE_COLOR_ALPHA))
          lv_obj_del(id)
          cache[key]={handle=handle}
          return cache[key]
        end
      end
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
  -- Each run holds only visible pixels. Draw directly into the tank so intervening
  -- fish, water and glass remain visible through gaps in the net and body.
  local function draw_runs(canvas,x,y,data,opts)
    local pos=1
    while pos<=#data do
      local dx,dy,width=data:byte(pos,pos+2)
      opts.offset=pos+2
      lv_canvas_blit_rgb565(canvas,x+dx,y+dy,width,1,data,opts)
      pos=pos+3+2*width
    end
  end

  local floor_runs={}
  local floor_options={byte_order="little"}
  local function draw_floor(canvas,key,x,y,zoom)
    if not sprite_index or zoom then
      lv_canvas_draw_img(canvas,x,y,image_dir..key..".png",zoom)
      return
    end
    if not floor_runs[key] then
      local index=sprite_index[key][1]
      local first,last=string.unpack("<I4I4",poses,1+(index-1)*4)
      floor_runs[key]=assert(zlib.inflate(poses:sub(first+1,last)))
    end
    draw_runs(canvas,x,y,floor_runs[key],floor_options)
  end
  function renderer.crab(canvas,index,now)
    local phase=(now*.19+index*.9)%(2*math.pi)
    local stride=math.max(-1,math.min(1,math.sin(phase)*1.45))
    local x=151+(index-1)*30+stride*65
    local pose=math.abs(stride)<1 and math.floor(now*6)%2 or 0
    local bed=222+1.5*math.sin(x*.062)+.7*math.sin(x*.14)
    draw_floor(canvas,"crab"..pose,math.floor(x)-17,math.floor(bed)-15)
  end
  local function pixel(v) return math.floor(v+.5) end
  -- Keep one decoded page and one clipped tile for each active character.
  -- Only a page change reads a PNG from SD. Net tracking uses the same frame.
  local clips={}
  local function alpha_canvas(w,h,preferred)
    local format=preferred or LV_IMG_CF_TRUE_COLOR_ALPHA or LV_IMG_CF_TRUE_COLOR_CHROMA_KEYED
    local id=format and lv_canvas_create(lv_scr_act(),w,h,format)
    if id and id>0 then
      lv_obj_add_flag(id,LV_OBJ_FLAG_HIDDEN)
      return id
    end
  end
  local function close_clip(clip)
    for _,pose in pairs(clip.idle) do lv_snapshot_free(pose.image.handle) end
    if clip.fd then clip.fd:close() end
    if clip.tile then lv_obj_del(clip.tile) end
    if clip.sheet then lv_obj_del(clip.sheet) end
  end
  local function read_exact(fd,n)
    local data=fd:read(n)
    if data and #data==n then return data end
    if not data or #data==0 then return nil end
    local parts={data}
    local left=n-#data
    while left>0 do
      local part=fd:read(left)
      if not part or #part==0 then return nil end
      parts[#parts+1]=part
      left=left-#part
    end
    return table.concat(parts)
  end
  local function read_pose(clip,index,side)
    if not clip.fd then clip.fd=file.open(clip.pack_path,"r") end
    local fd=clip.fd
    if not fd then return nil end
    if not clip.offsets then
      local header=read_exact(fd,4)
      if not header then return nil end
      local bytes=string.unpack("<I4",header)
      if bytes<12 or bytes%8~=4 or bytes>65536 then return nil end
      local offsets=read_exact(fd,bytes-4)
      if not offsets then return nil end
      clip.offsets=header..offsets
      clip.frames_per_side=(bytes//4-1)//2
    end
    if index<0 or index>=clip.frames_per_side then return nil end
    local slot=index+(side=="r" and clip.frames_per_side or 0)
    local first,last=string.unpack("<I4I4",clip.offsets,1+slot*4)
    if last<=first or fd:seek("set",first)~=first then return nil end
    local bytes=read_exact(fd,last-first)
    if bytes then return zlib.inflate(bytes) end
  end
  local function draw_buddy(canvas,tank,a,now)
    local art=a.art
    local clip=clips[a.name]
    if not clip then
      clip={idle={},options={byte_order="little"},pack_path=dir.."/neon/"..a.name..".pack"}
      if not poses then clip.tile=alpha_canvas(art.w,art.h) end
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
    if not poses and not clip.tile then
      lv_canvas_draw_img(canvas,x,y,image_dir.."buddy-frames/"..a.name.."-"..side.."-ready.png")
      return
    end
    local index=tank.buddy_ai.frame(a,now)-1
    if poses then
      local idle=index==0 or index>=art.last
      local key=side..index
      local pose=clip.idle[key] or clip.last
      if not pose or index~=pose.index or side~=pose.side then
        local ok,runs=pcall(read_pose,clip,index,side)
        if ok and type(runs)=="string" and #runs>0 then
          pose={index=index,side=side,runs=runs}
          -- Only the resting and walking poses recur frequently.
          if idle then
            local tile=alpha_canvas(art.w,art.h,LV_IMG_CF_TRUE_COLOR_CHROMA_KEYED)
            if tile then
              lv_canvas_frame_begin(tile)
              lv_canvas_fill_bg(tile,0,255)
              draw_runs(tile,0,0,runs,clip.options)
              lv_canvas_frame_end(tile)
              local handle=lv_snapshot_take(tile,LV_IMG_CF_TRUE_COLOR_ALPHA)
              lv_obj_del(tile)
              if handle and handle>0 then
                pose.image={handle=handle}
                pose.runs=nil
                clip.idle[key]=pose
              end
            end
          end
        elseif clip.fd then
          clip.fd:close()
          clip.fd=nil
        end
      end
      -- Every tick clears the tank. Even when SD is busy, repaint the last
      -- complete pose at its own facing anchor and retry the new frame next tick.
      if pose then
        clip.last=pose
        x=pixel(a.x)-(pose.side=="r" and art.footX or art.w-1-art.footX)
        if pose.image then lv_canvas_draw_img(canvas,x,y,pose.image)
        else draw_runs(canvas,x,y,pose.runs,clip.options) end
      else
        lv_canvas_draw_img(canvas,x,y,image_dir.."buddy-frames/"..a.name.."-"..side.."-ready.png")
      end
      return
    end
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
  local tuckSizes={{12,15},{10,11},{8,8},{6,5}}
  local function draw_little_jelly(canvas,f,now)
    local frame=math.floor(now*3.6+f.phase)%4
    local stage=math.floor((f.fold or 0)*4+.5)
    local size=tuckSizes[stage]
    local w,h,key=15,21,"buddy-jelly"..frame
    if size then w,h,key=size[1],size[2],"buddy-tuck"..stage end
    lv_canvas_draw_img(canvas,pixel(f.x)-w//2,pixel(f.y)-h//2,sprite(key,w,h))
  end
  function renderer.buddies(canvas,tank,now)
    for name,clip in pairs(clips) do
      if tank.config[name]==0 then close_clip(clip);clips[name]=nil end
    end
    if not tank.buddy_jellies then return end
    for _,f in ipairs(tank.buddy_jellies) do
      if now>=(f.arrives or 0) and (f.fold or 0)<.7 then draw_little_jelly(canvas,f,now) end
    end
    for _,a in ipairs(tank.buddies) do
      draw_buddy(canvas,tank,a,now)
      -- Once tucked inside the hoop, keep the pink bell visible through the mesh.
      if a.target and (a.target.fold or 0)>=.7 then draw_little_jelly(canvas,a.target,now) end
    end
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
    local options=scale and {zoom=math.floor(256*scale+.5),pivot={x=math.floor(w),y=math.floor(h)},antialias=true}
    local left,top=math.floor(x-w),math.floor(y-h)
    if f.id=="starfish" or f.id=="snail" then
      draw_floor(canvas,key,left,top,options)
      return
    end
    local src=sprite(key,2*w,2*h)
    if f.id=="large" then
      local t=now+f.phase
      local light=(.5+.5*math.sin(t*2))*lamp_calm
      if f.spark and f.spark>now then light=light+.25 end
      local level=math.max(0,math.min(7,math.floor(light*7+.5)))
      local facing=f.face or f.facing
      local dx=(front and .5 or (facing>=0 and .86 or .14))*(2*w-1)
      local dy=(front and .16 or .25)*(2*h-1)+1
      local zoom=options and options.zoom/256 or 1
      local cx=left+math.floor(w)+(dx-math.floor(w))*zoom
      local cy=top+math.floor(h)+(dy-math.floor(h))*zoom
      local lamp_options=scale and {zoom=options.zoom,pivot={x=16,y=16},antialias=true}
      lv_canvas_draw_img(canvas,math.floor(cx+.5)-16,math.floor(cy+.5)-16,sprite("lure"..level,33,33),lamp_options)
    end
    -- The antenna and facial strokes must stay in front of their halo.
    lv_canvas_draw_img(canvas,left,top,src,options)
  end
  function renderer.close()
    for _,clip in pairs(clips) do close_clip(clip) end
    for k,src in pairs(cache) do
      if type(src)=="table" then
        if src.handle then lv_snapshot_free(src.handle) else lv_obj_del(src.canvas_id) end
      end
      cache[k]=nil
    end
    if glass then lv_img_free_handle(glass.handle);glass=nil end
  end
  return renderer
end
return M
