-- Original neon glass tank. Sprites have baked glow; only stock on screen is loaded.
local sizes={blue_dart={40,16},pink_tetra={36,18},minnow={36,15},tetra={38,18},plume={70,34},x_tail={62,38},large={78,40},jelly={38,44}}
local M={}
function M.new(dir)
  local cache={}
  local function stroke(c,points,halo,light)
    lv_canvas_draw_line(c,points,#points//2,{color=halo,width=3})
    lv_canvas_draw_line(c,points,#points//2,{color=light,width=1})
  end
  local function plant(c,p,bottom,sway)
    local tip=p.x+sway
    for branch=-1,1 do
      local pts={}
      for i=0,8 do
        local t=i/8
        pts[#pts+1]=math.floor(p.x+(tip-p.x)*t+branch*7*t+math.sin(t*6+branch)*2*t)
        pts[#pts+1]=math.floor(bottom-p.height*t*(1-.15*math.abs(branch)))
      end
      stroke(c,pts,0x10463C,0x49FBB5)
      if p.kind~='kelp' then
        for j=4,8,2 do
          local x,y=pts[j*2-1],pts[j*2]
          lv_canvas_draw_line(c,x,y,x+branch*4+2,y-4,0x67EDC7,255,1)
        end
      end
    end
  end
  function M.scene(c,tank)
    lv_canvas_fill_bg(c,0x040A18,255)
    for band=0,15 do
      local shade=15-band
      local tone=((2+shade//3)<<16)|((6+shade//2)<<8)|(15+shade)
      lv_canvas_draw_rect(c,6,8+band*14,308,14,{bg_color=tone,bg_opa=255,border_width=0,radius=0})
    end
    local floorline,surface={},{}
    for x=5,315,5 do
      surface[#surface+1]=x;surface[#surface+1]=math.floor(tank:surface(x))
      floorline[#floorline+1]=x;floorline[#floorline+1]=tank.bottom+math.floor(2*math.sin(x*.09))
    end
    stroke(c,surface,0x123971,0x78B9FF)
    stroke(c,floorline,0x52321E,0xFFC960)
    for i=1,52 do
      local x,y=7+(i*79)%306,tank.bottom+4+(i*17)%8
      lv_canvas_draw_line(c,x,y,x+1,y,0x82623C,255,1)
    end
    for i,p in ipairs(tank.plants) do
      local x=tank:plant_tip(p,i)
      plant(c,p,tank.bottom-1,x-p.x)
    end
    stroke(c,{4,234,4,5,315,5,315,234,4,234},0x192B3E,0x5E8497)
  end
  function M.fish(c,f,now,x,y)
    local key=f.id..'-'..(f.facing>0 and 'r' or 'l')..(math.floor(now*3+f.phase)%2)
    local src=cache[key]
    if not src then
      local handle=assert(lv_img_load_bmp565(dir..'/neon/'..key..'.bmp'))
      src={handle=handle};cache[key]=src
    end
    local size=sizes[f.id]
    lv_canvas_draw_img(c,math.floor(x-size[1]/2),math.floor(y-size[2]/2),src)
  end
  function M.close()
    for k,s in pairs(cache) do lv_img_free_handle(s.handle);cache[k]=nil end
  end
  return M
end
return M
