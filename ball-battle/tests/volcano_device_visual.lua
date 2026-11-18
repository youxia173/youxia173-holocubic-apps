-- Append only for device verification; never included in the installation.
timer:stop()
local function snap(name)
 local s=assert(lv_snapshot_take(canvas,LV_IMG_CF_TRUE_COLOR))
 local ok,err=pcall(lv_snapshot_save_to_png,s,rootDir..name)
 lv_snapshot_free(s);assert(ok and err,'snapshot failed')
end
local test=tmr.create()
local phase=0
local status='RUNNING'
local moments={0.31,0.5,1,3.85}
local optimized
httpd.dynamic(httpd.GET,'/api/ball-battle/volcano-visual',function()return {status='200 OK',type='text/plain',body=status}end)
test:alarm(80,tmr.ALARM_AUTO,function()
 local ok,err=pcall(function()
  phase=phase+1
  local case=math.floor((phase+1)/2)
  if phase==1 then
   math.randomseed(173);mode='arena';round=1;start(rosterIndex.volcano,rosterIndex.volcano)
   for _,a in ipairs(world.abilities) do a:erupt() end
   render();optimized=context.strokeBatched
  end
  for _,a in ipairs(world.abilities) do a.eruption.t=moments[case] end
  context.strokeBatched=phase%2==1 and optimized or false
  render();render()
  snap('volcano-'..case..(phase%2==1 and '-optimized.png' or '-reference.png'))
  if phase==#moments*2 then
   status='PASS '..#moments..' frame pairs';test:stop();test:unregister()
  end
 end)
 if not ok then status='FAIL '..tostring(err);test:stop() end
end)
