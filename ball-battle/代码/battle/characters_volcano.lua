-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFrom = ____lualib.__TS__ArrayFrom
local __TS__ArrayReduce = ____lualib.__TS__ArrayReduce
local __TS__ArraySome = ____lualib.__TS__ArraySome
local __TS__ArrayEntries = ____lualib.__TS__ArrayEntries
local __TS__Iterator = ____lualib.__TS__Iterator
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local hash, pointAt, grownPoints, touchesGrown, drawLava
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function hash(n)
    local x = dm.sin(n * 12.9898) * 43758.5453
    return x - math.floor(x)
end
function pointAt(b, d)
    local ____b_2 = b
    local pts = ____b_2.pts
    local cum = ____b_2.cum
    do
        local i = 1
        while i < #pts do
            if d <= cum[i + 1] then
                local seg = cum[i + 1] - cum[i]
                local t = seg > 1e-9 and (d - cum[i]) / seg or 0
                return {x = pts[i].x + (pts[i + 1].x - pts[i].x) * t, y = pts[i].y + (pts[i + 1].y - pts[i].y) * t}
            end
            i = i + 1
        end
    end
    return pts[#pts]
end
function grownPoints(b, d)
    if d >= b.length then return b.pts end
    local out = {b.pts[1]}
    do
        local i = 1
        while i < #b.pts do
            if b.cum[i + 1] >= d then
                out[#out + 1] = pointAt(b, d)
                return out
            end
            out[#out + 1] = b.pts[i + 1]
            i = i + 1
        end
    end
    return out
end
-- Exact contact test on the original lava segments. Bounds only reject distant
-- candidates; the final projection and strict distance comparison are unchanged.
function touchesGrown(p, b, d, reach)
    if d <= 0 then return false end
    local pts,cum=b.pts,b.cum
    local bounds=b.bounds
    if not bounds then
        local loX,hiX,loY,hiY=pts[1].x,pts[1].x,pts[1].y,pts[1].y
        for i=2,#pts do
            local q=pts[i]
            loX=math.min(loX,q.x);hiX=math.max(hiX,q.x)
            loY=math.min(loY,q.y);hiY=math.max(hiY,q.y)
        end
        bounds={loX,hiX,loY,hiY};b.bounds=bounds
    end
    local margin=reach+1e-7 -- conservative around floating-point boundaries
    local px,py=p.x,p.y
    if px<bounds[1]-margin or px>bounds[2]+margin or
       py<bounds[3]-margin or py>bounds[4]+margin then return false end
    for i=1,#pts-1 do
        local a,z=pts[i],pts[i+1]
        local ax,ay,bx,by=a.x,a.y,z.x,z.y
        local last=cum[i+1]>=d
        if last then
            local seg=cum[i+1]-cum[i]
            local t=seg>1e-9 and (d-cum[i])/seg or 0
            bx=ax+(bx-ax)*t;by=ay+(by-ay)*t
        end
        if px>=math.min(ax,bx)-margin and px<=math.max(ax,bx)+margin and
           py>=math.min(ay,by)-margin and py<=math.max(ay,by)+margin then
            local dx,dy=bx-ax,by-ay
            local l2=dx*dx+dy*dy
            local qx,qy=ax,ay
            if l2>=1e-9 then
                local t=clamp(((px-ax)*dx+(py-ay)*dy)/l2,0,1)
                qx=ax+dx*t;qy=ay+dy*t
            end
            if dm.hypot(qx-px,qy-py)<reach then return true end
        end
        if last then return false end
    end
    return false
end
function drawLava(ctx, pts, width, flicker, cool)
    if #pts < 2 then
        return
    end
    ctx:save()
    ctx.shadowColor = "#ff4a10"
    ctx.shadowBlur = 16 * flicker * (1 - cool)
    ctx.strokeStyle = cool > 0 and ((((("rgb(" .. tostring(math.floor(255 - 150 * cool + 0.5))) .. ",") .. tostring(math.floor(74 - 50 * cool + 0.5))) .. ",") .. tostring(math.floor(16 + 0.5))) .. ")" or "#ff4a10"
    ctx.lineWidth = width
    ctx:beginPath()
    ctx:moveTo(pts[1].x, pts[1].y)
    for i = 2, #pts do
        ctx:lineTo(pts[i].x, pts[i].y)
    end
    if ctx.strokeBatched then ctx:strokeBatched() else ctx:stroke() end
    ctx.shadowBlur = 0
    ctx.strokeStyle = cool > 0 and ("rgba(255,140,40," .. tostring(1 - cool)) .. ")" or "#ff9a2a"
    ctx.lineWidth = width * 0.45
    if ctx.strokeBatched then ctx:strokeBatched() else ctx:stroke() end
    ctx.strokeStyle = ("rgba(255,214,120," .. tostring(0.7 * flicker * (1 - cool))) .. ")"
    ctx.lineWidth = width * 0.16
    if ctx.strokeBatched then ctx:strokeBatched() else ctx:stroke() end
    ctx:restore()
end
--- Entity time (scaled by the volcano's own speed factor) between eruptions.
____exports.ERUPT_INTERVAL = 8
local FIRST_ERUPTION = 1.7
--- How long the volcano stands still per eruption (s).
____exports.STOP_TIME = 5
--- Delay between stopping and the lava bursting out (s).
local WINDUP = 0.3
____exports.BOLT_COUNT = 7
local MIN_ANGLE_GAP = 0.4
local GROW_TIME = 0.4
local HOLD_TIME = 3
local FADE_TIME = 0.4
--- How long each eruption's lava stays dangerous (growing + holding).
____exports.LAVA_TIME = math.floor((GROW_TIME + HOLD_TIME) * 10 + 0.5) / 10
local SEGMENT_LENGTH = BALL_RADIUS * 0.5
local WOBBLE = BALL_RADIUS * 0.3
local BOLT_WIDTH = BALL_RADIUS * 0.42
--- Extra reach beyond the enemy radius for touching lava (≈ half the bolt).
local TOUCH_MARGIN = BALL_RADIUS * 0.21
____exports.LAVA_DAMAGE = 3
____exports.LAVA_TICK = 0.5
--- Speed multiplier while on lava; re-applied every step.
____exports.LAVA_SLOW = 0.15
local LAVA_SLOW_TIME = 0.2
____exports.BURN_TICKS = 3
____exports.BURN_DAMAGE = 2
____exports.BURN_INTERVAL = 1
--- Visual jitter amplitude while erupting (world units).
local SHAKE = 1.4
--- 火山 — VOLCANO. Every few seconds it plants itself and erupts: jagged lava
-- fissures crack out from its centre to the arena walls. The enemy wading
-- through lava is scorched and bogged down, then keeps burning for a while
-- after getting out.
____exports.VolcanoAbility = __TS__Class()
local VolcanoAbility = ____exports.VolcanoAbility
VolcanoAbility.name = "VolcanoAbility"
__TS__ClassExtends(VolcanoAbility, Ability)
function VolcanoAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.charge = ____exports.ERUPT_INTERVAL - FIRST_ERUPTION
    self.eruption = nil
    self.nextLavaTick = 0
    self.burnTicksLeft = 0
    self.burnTimer = 0
    self.onLava = false
end
function VolcanoAbility.prototype.update(self, dt)
    local o = self.owner
    local active = self.world.combatActive
    if active and not o.disarmed then
        self.charge = self.charge + dt * o.speedFactor
        if not self.eruption and self.charge >= ____exports.ERUPT_INTERVAL then
            self.charge = self.charge - ____exports.ERUPT_INTERVAL
            self:erupt()
        end
    end
    local er = self.eruption
    if er then
        er.t = er.t + dt
        if er.holding then
            if not active or er.t >= ____exports.STOP_TIME then
                self:release(er)
            else
                self:shakeInPlace(er)
            end
        end
        local fadeAt = WINDUP + GROW_TIME + HOLD_TIME
        if not er.crumbled and er.t >= fadeAt then
            self:crumble(er)
        end
        if er.t >= math.max(fadeAt + FADE_TIME, ____exports.STOP_TIME) then
            self.eruption = nil
        end
    end
    self:scorch(dt)
end
function VolcanoAbility.prototype.erupt(self)
    local o = self.owner
    local rng = self.world.rng
    local center = {x = o.pos.x, y = o.pos.y}
    o.pinned = true
    o.vel = {x = 0, y = 0}
    local weights = __TS__ArrayFrom(
        {length = ____exports.BOLT_COUNT},
        function() return -dm.log(1 - rng:next()) end
    )
    local total = __TS__ArrayReduce(
        weights,
        function(____, s, w) return s + w end,
        0
    )
    local spare = math.pi * 2 - MIN_ANGLE_GAP * ____exports.BOLT_COUNT
    local angle = rng:range(0, math.pi * 2)
    local bolts = {}
    for ____, w in ipairs(weights) do
        bolts[#bolts + 1] = self:makeBolt(center, angle)
        angle = angle + (MIN_ANGLE_GAP + spare * (w / total))
    end
    self.eruption = {
        t = 0,
        center = center,
        bolts = bolts,
        holding = true,
        crumbled = false
    }
    self.world:sound("roll", 0.6, 0.6)
end
function VolcanoAbility.prototype.makeBolt(self, c, angle)
    local rng = self.world.rng
    local s = self.world.size
    local dx = dm.cos(angle)
    local dy = dm.sin(angle)
    local tx = dx > 1e-9 and (s - c.x) / dx or (dx < -1e-9 and -c.x / dx or math.huge)
    local ty = dy > 1e-9 and (s - c.y) / dy or (dy < -1e-9 and -c.y / dy or math.huge)
    local reach = math.max(
        0,
        math.min(tx, ty)
    )
    local steps = math.max(
        1,
        math.floor(reach / SEGMENT_LENGTH + 0.5)
    )
    local pts = {{x = c.x, y = c.y}}
    do
        local i = 1
        while i < steps do
            local d = reach * i / steps
            local off = rng:range(-WOBBLE, WOBBLE)
            pts[#pts + 1] = {
                x = clamp(c.x + dx * d - dy * off, 0, s),
                y = clamp(c.y + dy * d + dx * off, 0, s)
            }
            i = i + 1
        end
    end
    pts[#pts + 1] = {x = c.x + dx * reach, y = c.y + dy * reach}
    local cum = {0}
    do
        local i = 1
        while i < #pts do
            cum[#cum + 1] = cum[i] + dm.hypot(pts[i + 1].x - pts[i].x, pts[i + 1].y - pts[i].y)
            i = i + 1
        end
    end
    local length = cum[#cum]
    local embers = {}
    local n = math.max(
        2,
        math.floor(length / (BALL_RADIUS * 2.2) + 0.5)
    )
    do
        local i = 0
        while i < n do
            embers[#embers + 1] = length * ((i + rng:range(0.2, 0.8)) / n)
            i = i + 1
        end
    end
    local bolt={pts=pts,cum=cum,length=length,embers=embers,emberPoints={}}
    for i,d in ipairs(embers) do bolt.emberPoints[i]=pointAt(bolt,d) end
    return bolt
end
function VolcanoAbility.prototype.shakeInPlace(self, er)
    local o = self.owner
    local t = self.world.time
    o.vel = {x = 0, y = 0}
    o.pos = {
        x = er.center.x + dm.sin(t * 71) * SHAKE,
        y = er.center.y + dm.sin(t * 53 + 1.3) * SHAKE
    }
end
function VolcanoAbility.prototype.release(self, er)
    local o = self.owner
    er.holding = false
    o.pinned = false
    o.pos = {x = er.center.x, y = er.center.y}
    local a = self.world.rng:int(0, 3) * (math.pi / 2) + math.pi / 4
    o.vel = {
        x = dm.cos(a) * o.baseSpeed,
        y = dm.sin(a) * o.baseSpeed
    }
end
function VolcanoAbility.prototype.crumble(self, er)
    er.crumbled = true
    if self.world.effects.enabled == false then return end
    for ____, b in ipairs(er.bolts) do
        do
            local d = SEGMENT_LENGTH
            while d < b.length do
                self.world.effects:burst(
                    pointAt(b, d),
                    {
                        count = 2,
                        color = {"#3b0d06", "#5a1a0a", "#2a2522", "#7c2d12"},
                        speed = {10, 60},
                        size = {1.5, 3.5},
                        life = {0.4, 0.9},
                        drag = 2.5,
                        front = false
                    }
                )
                d = d + SEGMENT_LENGTH * 2
            end
        end
    end
end
function VolcanoAbility.prototype.growth(self, er)
    local u = clamp((er.t - WINDUP) / GROW_TIME, 0, 1)
    return 1 - (1 - u) * (1 - u)
end
function VolcanoAbility.prototype.lavaLive(self, er)
    return er.t >= WINDUP and er.t < WINDUP + GROW_TIME + HOLD_TIME
end
function VolcanoAbility.prototype.scorch(self, dt)
    local e = self.enemy
    self.onLava = false
    if not e.alive or not self.world.combatActive then
        return
    end
    local now = self.world.time
    local er = self.eruption
    if er and self:lavaLive(er) then
        local g = self:growth(er)
        local reach = e.radius + TOUCH_MARGIN
        for _,b in ipairs(er.bolts) do
            if touchesGrown(e.pos,b,b.length*g,reach) then
                self.onLava=true
                break
            end
        end
    end
    if self.onLava then
        e:applySlow(____exports.LAVA_SLOW, LAVA_SLOW_TIME)
        if now >= self.nextLavaTick then
            self.nextLavaTick = now + ____exports.LAVA_TICK
            self.world:damage(e, ____exports.LAVA_DAMAGE, {kind = "lava", source = self.owner, at = e.pos})
        end
        self.burnTicksLeft = ____exports.BURN_TICKS
        self.burnTimer = ____exports.BURN_INTERVAL
        return
    end
    if self.burnTicksLeft <= 0 then
        return
    end
    self.burnTimer = self.burnTimer - dt
    if self.burnTimer <= 0 then
        self.burnTimer = self.burnTimer + ____exports.BURN_INTERVAL
        self.burnTicksLeft = self.burnTicksLeft - 1
        self.world:damage(e, ____exports.BURN_DAMAGE, {kind = "burn", source = self.owner, at = e.pos})
    end
end
function VolcanoAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    local er = self.eruption
    if fade <= 0 or not er then
        return
    end
    local g = self:growth(er)
    if g <= 0 then
        return
    end
    local fadeAt = WINDUP + GROW_TIME + HOLD_TIME
    local cool = clamp((er.t - fadeAt) / FADE_TIME, 0, 1)
    if cool >= 1 then
        return
    end
    local time = self.world.time
    ctx:save()
    ctx.globalAlpha = fade * (1 - cool)
    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    for boltIndex, b in ipairs(er.bolts) do
        local i = boltIndex - 1
        if ctx.budget and ctx.budget<=0 then break end
        local pts = grownPoints(b, b.length * g)
        local flicker = 0.85 + 0.15 * dm.sin(time * 9 + i * 2.1)
        drawLava(
            ctx,
            pts,
            BOLT_WIDTH * (1 - cool * 0.4),
            flicker,
            cool
        )
        ctx.fillStyle = cool > 0 and "#9a3412" or "#fde047"
        for emberIndex, d in ipairs(b.embers) do
            if ctx.budget and ctx.budget<=0 then break end
            local j = emberIndex - 1
            do
                if d > b.length * g then
                    goto __continue45
                end
                local p = b.emberPoints[j+1]
                local pulse = 0.5 + 0.5 * dm.sin(time * 7 + j * 1.7 + i)
                ctx:beginPath()
                ctx:arc(
                    p.x,
                    p.y,
                    1.4 + pulse * 1.4,
                    0,
                    math.pi * 2
                )
                ctx:fill()
            end
            ::__continue45::
        end
    end
    ctx:restore()
end
function VolcanoAbility.prototype.renderUnderBall(self, ctx)
    local er = self.eruption
    if not (er and er.holding) then
        return
    end
    local o = self.owner
    local pulse = 0.5 + 0.5 * dm.sin(self.world.time * 10)
    ctx:save()
    ctx.shadowColor = "#ff6a10"
    ctx.shadowBlur = 16 + pulse * 10
    ctx.fillStyle = o.color
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function VolcanoAbility.prototype.renderFront(self, ctx)
    local e = self.enemy
    if self.presence <= 0 or not e.alive or not self.onLava and self.burnTicksLeft <= 0 then
        return
    end
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        e.pos.x,
        e.pos.y,
        e.radius,
        0,
        math.pi * 2
    )
    ctx:clip()
    local frame = math.floor(self.world.time * 10)
    do
        local i = 0
        while i < 10 do
            local h = hash(frame * 13 + i * 7.3)
            local a = h * math.pi * 2
            local r = e.radius * (0.15 + 0.8 * hash(i * 3.1 + 0.5))
            ctx.fillStyle = i % 3 == 0 and "#fb923c" or "#ef4444"
            ctx:beginPath()
            ctx:arc(
                e.pos.x + dm.cos(a) * r,
                e.pos.y + dm.sin(a) * r,
                1.8 + hash(frame + i) * 1.4,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx:restore()
end
function ____exports.drawVolcanoPortrait(ctx, cx, cy, r, color)
    local w = r * 0.42
    local angles = {
        -2.6,
        -1.55,
        -0.55,
        0.35,
        1.2,
        2,
        2.85
    }
    for ____, ____value in __TS__Iterator(__TS__ArrayEntries(angles)) do
        local i = ____value[1]
        local a = ____value[2]
        local pts = {{x = cx, y = cy}}
        local reach = r * 2.35
        local steps = 6
        do
            local k = 1
            while k <= steps do
                local d = reach * k / steps
                local off = k == steps and 0 or (hash(i * 9 + k) - 0.5) * r * 0.6
                pts[#pts + 1] = {
                    x = cx + dm.cos(a) * d - dm.sin(a) * off,
                    y = cy + dm.sin(a) * d + dm.cos(a) * off
                }
                k = k + 1
            end
        end
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        drawLava(
            ctx,
            pts,
            w,
            1,
            0
        )
    end
    ctx:save()
    ctx.shadowColor = "#ff6a10"
    ctx.shadowBlur = 18
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
____exports.volcanoDef = {
    id = "volcano",
    nameEn = "VOLCANO",
    ruleValues = {
        eruptInterval = ____exports.ERUPT_INTERVAL,
        stopTime = ____exports.STOP_TIME,
        boltCount = ____exports.BOLT_COUNT,
        lavaTime = ____exports.LAVA_TIME,
        lavaTick = ____exports.LAVA_TICK,
        lavaDamage = ____exports.LAVA_DAMAGE,
        lavaSlowPercent = math.floor(____exports.LAVA_SLOW * 100 + 0.5),
        burnTicks = ____exports.BURN_TICKS,
        burnInterval = ____exports.BURN_INTERVAL,
        burnDamage = ____exports.BURN_DAMAGE
    },
    palette = {ball = "#f46c18", text = "#ffffff", accent = "#f46c18"},
    mirrorPalette = {ball = "#9a3412", text = "#ffedd5", accent = "#fb923c"},
    create = function(w, b) return __TS__New(____exports.VolcanoAbility, w, b) end,
    drawPortrait = ____exports.drawVolcanoPortrait
}
return ____exports
