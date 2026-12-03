-- Six-pixel spans share rasterized rows. Only small rectangles along the
-- surface are uploaded, including when the tank is tilted.
return function()
  local floor,ceil=math.floor,math.ceil
  local palette={}
  for q=0,14 do
    local d=q/4
    local core=math.exp(-1.9*d*d)
    local glow=math.exp(-.43*d*d)
    local r=floor(139*core+21*glow+.5)
    local g=floor(143*core+68*glow+.5)
    local b=floor(78*core+177*glow+.5)
    palette[q]=string.pack("<I2",(r//8)*2048+(g//4)*32+b//8)
  end
  local spans={}
  local black=string.rep("\0",12)
  local function span(frac,slope)
    local key=slope*4+frac
    local tile=spans[key]
    if tile then return tile end
    tile={lo=floor(math.min(frac,frac+slope)/4)-3,hi=ceil(math.max(frac,frac+slope)/4)+3}
    for y=tile.lo,tile.hi do
      local pixels={}
      for x=0,5 do
        local d=math.abs(y*4-frac-slope*x/6)
        pixels[x+1]=palette[floor(d+.5)] or "\0\0"
      end
      tile[y]=table.concat(pixels)
    end
    spans[key]=tile
    return tile
  end
  local tiles,bases,parts,rows,points={},{},{},{},{}
  return function(canvas,heights)
    if not lv_canvas_blit_rgb565 then
      for i,y in ipairs(heights) do points[2*i-1],points[2*i]=7+(i-1)*6,floor(y+.5) end
      for _,d in ipairs({{color=0x193567,width=5},{color=0x426FBE,width=3},{color=0xA0D3FF,width=1}}) do
        lv_canvas_draw_line(canvas,points,#heights,d)
      end
      return
    end
    for start=1,#heights-1,9 do
      local count=math.min(9,#heights-start)
      local lo,hi=240,0
      local a=floor(heights[start]*4+.5)
      for j=1,count do
        local b=floor(heights[start+j]*4+.5)
        local tile=span(a%4,b-a)
        local base=a//4
        bases[j],tiles[j]=base,tile
        lo,hi=math.min(lo,base+tile.lo),math.max(hi,base+tile.hi)
        a=b
      end
      lo=math.max(5,lo)
      for y=lo,hi do
        for j=1,count do parts[j]=tiles[j][y-bases[j]] or black end
        rows[y-lo+1]=table.concat(parts,"",1,count)
      end
      local h=hi-lo+1
      lv_canvas_blit_rgb565(canvas,7+(start-1)*6,lo,count*6,h,table.concat(rows,"",1,h))
    end
  end
end
