-- Device stress test; appended temporarily, never included in the package.
timer:stop()
rawUI.clear();collectgarbage("collect")
local testTimer=tmr.create()
local keys={}
local sizes=assert(resources.load(rootDir..'assets/raw/index.lua'))()
for key in pairs(sizes) do keys[#keys+1]=key end
table.sort(keys)
local phase,index='assets',0
local testUI,testLocale
local initialFailures=resources.stats().failures
local function save(event)
 diagnostics.event('stress',event)
 diagnostics.flush()
end
save('BEGIN non-intrusive I/O accounting')
testTimer:alarm(40,tmr.ALARM_AUTO,function()
 local ok,err=pcall(function()
  if phase=='assets' then
   index=index+1
   local key=keys[index]
   if not key then
    testUI=nil;collectgarbage('collect');save('ASSETS PASS '..#keys)
    phase='rounds';index=0;mode='arena';round=1;return
   end
   local locale,name=key:match('^(.-)([^/]+)$')
   if locale~=testLocale then
    testUI=nil;collectgarbage('collect')
    testUI=assert(resources.load(rootDir..'raw_ui.lua'))(rootDir,resources,canvas,'S:/apps/ball_battle/assets/'..locale)
    testLocale=locale
   end
   testUI.draw(0,0,name)
  else
   index=index+1
   start(index%77+1,(index*13+3)%77+1)
   for i=1,8 do step() end
   render();balls[1].hp=0;finishRound();nextRound();render()
   if index>=300 then
    local s=resources.stats()
    assert(s.inflight==0 and s.operations_started==s.operations_completed and s.failures==initialFailures,'unbalanced resources')
    save('PASS assets='..#keys..' rounds='..index..' operations='..s.operations_completed)
    testTimer:stop();testTimer:unregister();state='menu';world=nil;render();return
   end
  end
  local s=resources.stats();assert(s.inflight==0 and s.operations_started==s.operations_completed,'open handle retained')
  if index%50==0 then save(phase..' '..index) end
 end)
 if not ok then
  testTimer:stop();diagnostics.fault('STRESS FAIL '..tostring(err))
 end
end)
