-- Append to main.lua in a temporary test installation. The live canvas, game
-- RNG and damage rules are used. Each timed frame advances exactly 40 ms.
-- An idle interval between samples lets the device service display/network I/O.
do
  timer:stop()
  local cases = {
    {"cable-laser", 1, 2, 240},
    {"orbit-disco", 22, 38, 976},
    {"archers-hive", 35, 56, 640},
    {"train-train", 6, 6, 1000}
  }
  if FRAME_BENCH_EXTENDED then
    cases[#cases+1] = {"quicksand-cable", 30, 1, 1350}
    cases[#cases+1] = {"glass-cable", 27, 1, 1480}
    cases[#cases+1] = {"cactus-cable", 64, 1, 1510}
  end
  local caseIndex, warmup, samples = 0, 0, 0
  local physics, drawing, total = {}, {}, {}
  local output = {}
  local path = rootDir.."frame-benchmark.tmp"
  local function nextCase()
    caseIndex = caseIndex + 1
    local c = cases[caseIndex]
    if not c then
      timer:stop()
      file.putcontents(path, "PASS\n"..table.concat(output, "\n"))
      return false
    end
    math.randomseed(173)
    mode, round = "arena", 1
    start(c[2], c[3])
    warmup, samples = c[4], 0
    physics, drawing, total = {}, {}, {}
    return true
  end
  local function record()
    table.sort(physics); table.sort(drawing); table.sort(total)
    local p95 = math.ceil(#total * .95)
    local sum, slow = 0, 0
    for _, duration in ipairs(total) do
      sum = sum + duration
      if duration > 40 then slow = slow + 1 end
    end
    output[#output+1] = string.format(
      "%s frames=%d sim95=%d render95=%d total95=%d max=%d mean=%.1f over40=%d",
      cases[caseIndex][1], #total, physics[p95], drawing[p95], total[p95],
      total[#total], sum / #total, slow)
    file.putcontents(path, "RUNNING\n"..table.concat(output, "\n"))
  end
  local function run()
    if caseIndex == 0 and not nextCase() then return end
    if warmup > 0 then
      for i=1,math.min(warmup,16) do
        assert(state == "fight", cases[caseIndex][1].." ended during warmup")
        step()
      end
      warmup = math.max(0, warmup - 16)
      if warmup == 0 then render() end
      return
    end
    local before = millis()
    for i=1,4 do
      assert(state == "fight", cases[caseIndex][1].." ended during sample")
      step()
    end
    local simulated = millis()
    render()
    local painted = millis()
    samples = samples + 1
    physics[samples], drawing[samples] = simulated-before, painted-simulated
    total[samples] = painted-before
    if samples == 40 then
      record()
      nextCase()
    end
  end
  file.putcontents(path, "RUNNING")
  timer:alarm(40,tmr.ALARM_AUTO,function()
    if stopped then return end
    local ok,err = pcall(run)
    if not ok then timer:stop(); file.putcontents(path,"FAIL "..tostring(err)) end
  end)
end
