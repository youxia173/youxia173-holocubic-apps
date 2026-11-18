timer:stop()
local bench=tmr.create()
local cases={{'volcano-cable',rosterIndex.volcano,1},{'volcano-volcano',rosterIndex.volcano,rosterIndex.volcano},{'control',1,2}}
local at,warm,n=0,0,0
local sim,draw,total={},{},{}
local output={}
local status='RUNNING'
httpd.dynamic(httpd.GET,'/api/ball-battle/volcano-benchmark',function()return {status='200 OK',type='text/plain',body=status..'\n'..table.concat(output,'\n')}end)
local function nextCase()
 at=at+1
 if not cases[at] then
  status='PASS';bench:stop();resources.write(rootDir..'volcano-benchmark.txt',table.concat(output,'\n'));return
 end
 math.randomseed(173);mode='arena';round=1
 start(cases[at][2],cases[at][3]);warm=200;n=0;sim={};draw={};total={}
end
nextCase()
bench:alarm(40,tmr.ALARM_AUTO,function()
 local ok,err=pcall(function()
  if warm>0 then
   for i=1,math.min(warm,10) do step() end
   warm=math.max(0,warm-10);return
  end
  assert(state=='fight','match ended')
  local t=millis();for i=1,4 do step() end;local p=millis();render();local q=millis()
  n=n+1;sim[n]=p-t;draw[n]=q-p;total[n]=q-t
  if n==90 then
   table.sort(sim);table.sort(draw);table.sort(total)
   local sum,over=0,0;for _,v in ipairs(total) do sum=sum+v;if v>40 then over=over+1 end end
   output[#output+1]=string.format('%s n=%d sim95=%d draw95=%d total95=%d max=%d mean=%.2f over40=%d',cases[at][1],n,sim[86],draw[86],total[86],total[n],sum/n,over)
   nextCase()
  end
 end)
 if not ok then status='FAIL '..tostring(err);bench:stop() end
end)
