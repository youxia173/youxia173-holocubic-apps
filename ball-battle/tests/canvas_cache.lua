-- Append to a temporary main.lua. Compare the retained and full redraw as RGB.
local function saveFrame(name)
  local snapshot=assert(lv_snapshot_take(canvas,fmt))
  local ok,err=lv_snapshot_save_to_png(snapshot,rootDir..name)
  lv_snapshot_free(snapshot)
  assert(ok,err)
end
timer:stop()
local qa=tmr.create()
game.qa=qa
local frame=0
qa:alarm(160,tmr.ALARM_AUTO,function()
  frame=frame+1
  local ok,err=pcall(function()
    if frame==1 then
      mode="arena";round=7;start(1,2)
      balls[1].tint=0xffffff;balls[2].tint=0x131f2f
      balls[2].hp=9;tick=9200
      render()
    elseif frame==2 then
      -- A damage number crosses the header and then vanishes within the same second.
      hitLabels={{born=tick,heavy=false,lane=1,label="-3",x=220,y=0}}
      render()
    elseif frame==3 then
      hitLabels={}
      render()
    elseif frame==4 then
      balls[1].x=balls[1].x+2
      render()
    elseif frame==6 then
      saveFrame("perf-cached.png")
    elseif frame==7 then
      hudDirty=true
      render()
    elseif frame==9 then
      saveFrame("perf-reference.png")
    end
  end)
  if not ok or frame==9 then
    qa:stop();qa:unregister();game.qa=nil
    file.putcontents(rootDir.."perf-visual.tmp",ok and "PASS" or tostring(err))
  end
end)
