-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local wallDir, angleOfWall, easeInOut, inWallFrame, drawFloorGlow, drawWarningChevrons, drawFallStreaks, drawImpact, IMPACT_LIFE, GLOW_DEPTH, INDIGO, PALE
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local BASE_SPEED = ____constants.BASE_SPEED
function wallDir(wall)
    repeat
        local ____switch3 = wall
        local ____cond3 = ____switch3 == "left"
        if ____cond3 then
            return {x = -1, y = 0}
        end
        ____cond3 = ____cond3 or ____switch3 == "right"
        if ____cond3 then
            return {x = 1, y = 0}
        end
        ____cond3 = ____cond3 or ____switch3 == "top"
        if ____cond3 then
            return {x = 0, y = -1}
        end
        ____cond3 = ____cond3 or ____switch3 == "bottom"
        if ____cond3 then
            return {x = 0, y = 1}
        end
    until true
end
function angleOfWall(wall)
    local d = wallDir(wall)
    return dm.atan2(d.y, d.x)
end
function easeInOut(u)
    local x = clamp(u, 0, 1)
    return x * x * (3 - 2 * x)
end
function inWallFrame(ctx, wall, size, draw)
    ctx:save()
    repeat
        local ____switch57 = wall
        local ____cond57 = ____switch57 == "top"
        if ____cond57 then
            break
        end
        ____cond57 = ____cond57 or ____switch57 == "bottom"
        if ____cond57 then
            ctx:translate(size, size)
            ctx:rotate(math.pi)
            break
        end
        ____cond57 = ____cond57 or ____switch57 == "left"
        if ____cond57 then
            ctx:translate(0, size)
            ctx:rotate(-math.pi / 2)
            break
        end
        ____cond57 = ____cond57 or ____switch57 == "right"
        if ____cond57 then
            ctx:translate(size, 0)
            ctx:rotate(math.pi / 2)
            break
        end
    until true
    draw()
    ctx:restore()
end
function drawFloorGlow(ctx, wall, size, alpha, flash)
    if alpha <= 0.01 then
        return
    end
    inWallFrame(
        ctx,
        wall,
        size,
        function()
            ctx.globalAlpha = alpha
            local depth = GLOW_DEPTH * (1 + flash * 0.8)
            local g = ctx:createLinearGradient(0, 0, 0, depth)
            g:addColorStop(
                0,
                ((("rgba(" .. INDIGO) .. ",") .. tostring(0.5 + 0.3 * flash)) .. ")"
            )
            g:addColorStop(0.45, ("rgba(" .. INDIGO) .. ",0.12)")
            g:addColorStop(1, ("rgba(" .. INDIGO) .. ",0)")
            ctx.fillStyle = g
            ctx:fillRect(0, 0, size, depth)
            ctx.strokeStyle = ((("rgba(" .. PALE) .. ",") .. tostring(0.75 + 0.25 * flash)) .. ")"
            ctx.shadowColor = ("rgb(" .. INDIGO) .. ")"
            ctx.shadowBlur = 12
            ctx.lineWidth = 5
            ctx:beginPath()
            ctx:moveTo(0, 1.5)
            ctx:lineTo(size, 1.5)
            ctx:stroke()
        end
    )
end
function drawWarningChevrons(ctx, wall, size, alpha)
    if alpha <= 0.01 then
        return
    end
    inWallFrame(
        ctx,
        wall,
        size,
        function()
            ctx.globalAlpha = alpha
            ctx.strokeStyle = ("rgb(" .. PALE) .. ")"
            ctx.lineWidth = 4
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            do
                local i = 1
                while i <= 3 do
                    local x = size * i / 4
                    do
                        local k = 0
                        while k < 2 do
                            local y = 26 + k * 13
                            ctx:beginPath()
                            ctx:moveTo(x - 13, y + 9)
                            ctx:lineTo(x, y)
                            ctx:lineTo(x + 13, y + 9)
                            ctx:stroke()
                            k = k + 1
                        end
                    end
                    i = i + 1
                end
            end
        end
    )
end
function drawFallStreaks(ctx, e, g, alpha)
    local r = e.radius
    local px = -g.y
    local py = g.x
    ctx:save()
    ctx.lineCap = "round"
    for ____, off in ipairs({-0.65, -0.2, 0.3, 0.7}) do
        local sx = e.pos.x + px * off * r - g.x * r * 0.6
        local sy = e.pos.y + py * off * r - g.y * r * 0.6
        local L = r * (1.2 + 0.9 * alpha) * (1 - math.abs(off) * 0.35)
        local grad = ctx:createLinearGradient(sx, sy, sx - g.x * L, sy - g.y * L)
        grad:addColorStop(
            0,
            ((("rgba(" .. PALE) .. ",") .. tostring(0.75 * alpha)) .. ")"
        )
        grad:addColorStop(1, ("rgba(" .. INDIGO) .. ",0)")
        ctx.strokeStyle = grad
        ctx.lineWidth = 3.5
        ctx:beginPath()
        ctx:moveTo(sx, sy)
        ctx:lineTo(sx - g.x * L, sy - g.y * L)
        ctx:stroke()
    end
    ctx:restore()
end
function drawImpact(ctx, i, fade)
    local u = i.age / IMPACT_LIFE
    local a = (1 - u) * fade
    local g = wallDir(i.wall)
    ctx:save()
    ctx:translate(i.pos.x, i.pos.y)
    ctx:rotate(dm.atan2(g.y, g.x))
    local p = i.power
    local glowR = BALL_RADIUS * (1.2 + 1.6 * p)
    local glow = ctx:createRadialGradient(
        0,
        0,
        0,
        0,
        0,
        glowR
    )
    glow:addColorStop(
        0,
        ((("rgba(" .. PALE) .. ",") .. tostring(0.7 * a * (1 - u))) .. ")"
    )
    glow:addColorStop(1, ("rgba(" .. INDIGO) .. ",0)")
    ctx.fillStyle = glow
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        glowR,
        math.pi / 2,
        math.pi * 3 / 2
    )
    ctx:fill()
    do
        local k = 0
        while k < 2 do
            do
                local uk = clamp(u * 1.3 - k * 0.25, 0, 1)
                if uk <= 0 then
                    goto __continue73
                end
                local spread = BALL_RADIUS * (1 + 3.2 * p) * (0.3 + 0.7 * math.sqrt(uk))
                ctx.strokeStyle = ((("rgba(" .. (k == 0 and PALE or INDIGO)) .. ",") .. tostring(0.9 * a * (1 - uk * 0.6))) .. ")"
                ctx.lineWidth = (k == 0 and 3 or 2) + 3 * p * (1 - uk)
                ctx:beginPath()
                ctx:ellipse(
                    0,
                    0,
                    spread * 0.3,
                    spread,
                    0,
                    math.pi / 2,
                    math.pi * 3 / 2
                )
                ctx:stroke()
            end
            ::__continue73::
            k = k + 1
        end
    end
    ctx.strokeStyle = ((("rgba(" .. PALE) .. ",") .. tostring(0.9 * a)) .. ")"
    ctx.lineWidth = 2
    ctx.lineJoin = "round"
    local crack = BALL_RADIUS * (0.7 + 1.5 * p)
    ctx:beginPath()
    for ____, ____value in ipairs({
        {-1.25, 1},
        {-0.55, 0.6},
        {0, 0.45},
        {0.6, 0.65},
        {1.3, 0.95}
    }) do
        local ang = ____value[1]
        local len = ____value[2]
        local dir = math.pi + ang
        local L = crack * len
        ctx:moveTo(0, 0)
        ctx:lineTo(
            dm.cos(dir + 0.15) * L * 0.5,
            dm.sin(dir + 0.15) * L * 0.5
        )
        ctx:lineTo(
            dm.cos(dir - 0.1) * L,
            dm.sin(dir - 0.1) * L
        )
    end
    ctx:stroke()
    ctx:restore()
end
--- Acceleration pulling the enemy towards the floor wall (units/s²).
local GRAVITY = 1215
--- Seconds between two tilts of the arena.
____exports.TILT_INTERVAL = 4
--- The next floor wall is announced this long before the tilt.
____exports.WARN_TIME = 1
--- Impacts slower than this (speed into the floor, units/s) are harmless.
local SLAM_SPEED = 470
--- Every this much impact speed above SLAM_SPEED adds one point of damage.
local SPEED_PER_DAMAGE = 30
____exports.MAX_DAMAGE = 14
--- A ball counts as touching a wall when its rim is this close to it.
local CONTACT_EPS = 1
IMPACT_LIFE = 0.7
local ARROW_SPACING = 100
GLOW_DEPTH = BALL_RADIUS * 2.2
INDIGO = "129,140,248"
PALE = "224,231,255"
local WALLS = {"left", "right", "top", "bottom"}
--- Gap between the ball's rim and `wall`.
local function gapTo(b, wall, size)
    repeat
        local ____switch5 = wall
        local ____cond5 = ____switch5 == "left"
        if ____cond5 then
            return b.pos.x - b.radius
        end
        ____cond5 = ____cond5 or ____switch5 == "right"
        if ____cond5 then
            return size - b.radius - b.pos.x
        end
        ____cond5 = ____cond5 or ____switch5 == "top"
        if ____cond5 then
            return b.pos.y - b.radius
        end
        ____cond5 = ____cond5 or ____switch5 == "bottom"
        if ____cond5 then
            return size - b.radius - b.pos.y
        end
    until true
end
--- Harmless impact speed for `b`. A ball that cruises faster than normal (e.g.
-- a sped-up spear) gets the same allowance on top, so only the speed gained
-- by falling counts, not its own running speed.
local function slamThreshold(b)
    return SLAM_SPEED + math.max(0, b.baseSpeed * b.speedFactor - BASE_SPEED)
end
--- Damage of a floor impact at `speed` (0 below the threshold).
local function slamDamage(speed, threshold)
    if speed <= threshold then
        return 0
    end
    return math.min(
        ____exports.MAX_DAMAGE,
        math.floor((speed - threshold) / SPEED_PER_DAMAGE) + 1
    )
end
--- 重力 GRAVITY — no weapon. While it lives the arena has gravity that pulls
-- only the enemy towards one "floor" wall; hitting the floor hard hurts. Every
-- few seconds the arena tilts and another wall becomes the floor, so the enemy
-- falls all the way across and slams into it.
____exports.GravityAbility = __TS__Class()
local GravityAbility = ____exports.GravityAbility
GravityAbility.name = "GravityAbility"
__TS__ClassExtends(GravityAbility, Ability)
function GravityAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.nextFloor = nil
    self.tiltTimer = ____exports.TILT_INTERVAL
    self.prevFall = 0
    self.impacts = {}
    self.sinceTilt = 99
    local e = self.enemy
    local best = "left"
    for ____, w in ipairs(WALLS) do
        if gapTo(e, w, world.size) > gapTo(e, best, world.size) then
            best = w
        end
    end
    self.floor = best
end
function GravityAbility.prototype.affects(self, e)
    return e.alive and self.world.combatActive and e.movable and not e.attachedTo
end
function GravityAbility.prototype.prePhysics(self, dt)
    local e = self.enemy
    local g = wallDir(self.floor)
    if self:affects(e) then
        local ____e_vel_0, ____x_1 = e.vel, "x"
        ____e_vel_0[____x_1] = ____e_vel_0[____x_1] + g.x * GRAVITY * dt
        local ____e_vel_2, ____y_3 = e.vel, "y"
        ____e_vel_2[____y_3] = ____e_vel_2[____y_3] + g.y * GRAVITY * dt
    end
    self.prevFall = e.vel.x * g.x + e.vel.y * g.y
end
function GravityAbility.prototype.update(self, dt)
    self.sinceTilt = self.sinceTilt + dt
    for ____, i in ipairs(self.impacts) do
        i.age = i.age + dt
    end
    self.impacts = __TS__ArrayFilter(
        self.impacts,
        function(____, i) return i.age < IMPACT_LIFE end
    )
    self:detectSlam()
    if not self.world.combatActive or self.owner.disarmed then
        return
    end
    self.tiltTimer = self.tiltTimer - dt
    if self.tiltTimer <= ____exports.WARN_TIME and self.nextFloor == nil then
        self.nextFloor = self:pickNextFloor()
        self.world:sound("whoosh", 0.35, 0.45)
    end
    if self.tiltTimer <= 0 then
        self.tiltTimer = self.tiltTimer + ____exports.TILT_INTERVAL
        self.floor = self.nextFloor or self:pickNextFloor()
        self.nextFloor = nil
        self.sinceTilt = 0
        self.world:sound("whoosh", 0.6, 0.35)
        self.world:addShake(2)
    end
end
function GravityAbility.prototype.pickNextFloor(self)
    local e = self.enemy
    local s = self.world.size
    local options = __TS__ArrayFilter(
        WALLS,
        function(____, w) return w ~= self.floor end
    )
    local weights = __TS__ArrayMap(
        options,
        function(____, w) return math.max(
            BALL_RADIUS,
            gapTo(e, w, s)
        ) end
    )
    local total = 0
    for ____, w in ipairs(weights) do
        total = total + w
    end
    local roll = self.world.rng:range(0, total)
    do
        local i = 0
        while i < #options do
            roll = roll - weights[i + 1]
            if roll < 0 then
                return options[i + 1]
            end
            i = i + 1
        end
    end
    return options[#options]
end
function GravityAbility.prototype.detectSlam(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local g = wallDir(self.floor)
    local fall = e.vel.x * g.x + e.vel.y * g.y
    if self.prevFall <= 0 or fall >= 0 then
        return
    end
    if gapTo(e, self.floor, self.world.size) > CONTACT_EPS then
        return
    end
    local speed = -fall
    local dmg = slamDamage(
        speed,
        slamThreshold(e)
    )
    if dmg <= 0 then
        return
    end
    local at = {x = e.pos.x + g.x * e.radius, y = e.pos.y + g.y * e.radius}
    local dealt = self.world:damage(e, dmg, {kind = "gravityFall", source = self.owner, at = at, shake = 1 + dmg * 0.45})
    if dealt <= 0 then
        return
    end
    local power = clamp(dmg / ____exports.MAX_DAMAGE, 0.15, 1)
    local ____self_impacts_4 = self.impacts
    ____self_impacts_4[#____self_impacts_4 + 1] = {pos = at, wall = self.floor, age = 0, power = power}
    local inward = dm.atan2(-g.y, -g.x)
    local fx = self.world.effects
    fx:burst(
        at,
        {
            count = 6 + math.floor(power * 10 + 0.5),
            color = {"#a5b4fc", "#6366f1", "#e0e7ff"},
            shape = "smoke",
            speed = {60, 200},
            size = {5, 11},
            life = {0.35, 0.8},
            endScale = 2,
            drag = 4,
            direction = inward,
            spread = 1.45,
            front = false
        }
    )
    fx:burst(
        at,
        {
            count = 4 + math.floor(power * 8 + 0.5),
            color = {"#ffffff", "#c7d2fe"},
            shape = "shard",
            speed = {160, 420},
            size = {2, 4.5},
            life = {0.25, 0.55},
            direction = inward,
            spread = 1.1
        }
    )
end
function GravityAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local s = self.world.size
    local warn = self.nextFloor ~= nil and clamp(1 - self.tiltTimer / ____exports.WARN_TIME, 0, 1) or 0
    ctx:save()
    local cur = angleOfWall(self.floor)
    local angle = self.nextFloor and lerpAngle(
        cur,
        angleOfWall(self.nextFloor),
        easeInOut(warn)
    ) or cur
    self:drawArrowField(ctx, angle, fade)
    local flash = clamp(1 - self.sinceTilt / 0.35, 0, 1)
    drawFloorGlow(
        ctx,
        self.floor,
        s,
        fade * (1 - 0.6 * warn),
        flash
    )
    if self.nextFloor then
        local blink = 0.5 + 0.5 * dm.sin(self.world.time * (10 + 22 * warn))
        drawFloorGlow(
            ctx,
            self.nextFloor,
            s,
            fade * warn * (0.35 + 0.65 * blink),
            0
        )
        drawWarningChevrons(
            ctx,
            self.nextFloor,
            s,
            fade * (0.3 + 0.7 * blink) * math.min(1, warn * 3)
        )
    end
    local e = self.enemy
    if e.alive and self:affects(e) then
        local g = wallDir(self.floor)
        local fall = e.vel.x * g.x + e.vel.y * g.y
        local u = clamp(
            (fall - slamThreshold(e) * 0.75) / 320,
            0,
            1
        )
        if u > 0 then
            drawFallStreaks(ctx, e, g, u * fade)
        end
    end
    for ____, i in ipairs(self.impacts) do
        drawImpact(ctx, i, fade)
    end
    ctx:restore()
end
function GravityAbility.prototype.drawArrowField(self, ctx, angle, fade)
    local s = self.world.size
    local cos = dm.cos(angle)
    local sin = dm.sin(angle)
    local scroll = self.world.time * 55 % ARROW_SPACING
    ctx:save()
    ctx.globalAlpha = fade * 0.13
    ctx.strokeStyle = ("rgb(" .. INDIGO) .. ")"
    ctx.lineWidth = 3
    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    local half = ARROW_SPACING * 4
    ctx:translate(s / 2, s / 2)
    ctx:rotate(angle)
    do
        local along = -half
        while along <= half do
            do
                local across = -half
                while across <= half do
                    do
                        local x = along + scroll
                        local y = across + (math.floor(along / ARROW_SPACING + 0.5) & 1 == 0 and 0 or ARROW_SPACING / 2)
                        local wx = s / 2 + x * cos - y * sin
                        local wy = s / 2 + x * sin + y * cos
                        if wx < -20 or wx > s + 20 or wy < -20 or wy > s + 20 then
                            goto __continue48
                        end
                        ctx:beginPath()
                        ctx:moveTo(x - 9, y - 13)
                        ctx:lineTo(x + 5, y)
                        ctx:lineTo(x - 9, y + 13)
                        ctx:stroke()
                    end
                    ::__continue48::
                    across = across + ARROW_SPACING
                end
            end
            along = along + ARROW_SPACING
        end
    end
    ctx:restore()
end
function GravityAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    ctx:save()
    ctx.lineWidth = 1.5
    do
        local k = 0
        while k < 3 do
            local u = 1 - (self.world.time * 0.9 + k / 3) % 1
            ctx.strokeStyle = ((("rgba(" .. INDIGO) .. ",") .. tostring(0.55 * (1 - u))) .. ")"
            ctx:beginPath()
            ctx:arc(
                o.pos.x,
                o.pos.y,
                o.radius * (1.05 + 0.9 * u),
                0,
                math.pi * 2
            )
            ctx:stroke()
            k = k + 1
        end
    end
    ctx:restore()
end
function GravityAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local a = angleOfWall(self.floor)
    local r = o.radius * 0.8
    ctx:save()
    ctx:translate(
        o.pos.x + dm.cos(a) * r,
        o.pos.y + dm.sin(a) * r
    )
    ctx:rotate(a)
    ctx.fillStyle = ("rgba(" .. PALE) .. ",0.9)"
    ctx:beginPath()
    ctx:moveTo(5, 0)
    ctx:lineTo(-4, -6)
    ctx:lineTo(-4, 6)
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
function ____exports.drawGravityPortrait(ctx, cx, cy, r, color)
    local floorY = cy + r * 1.75
    local g = ctx:createLinearGradient(0, floorY, 0, floorY - r * 1.3)
    g:addColorStop(0, ("rgba(" .. INDIGO) .. ",0.55)")
    g:addColorStop(1, ("rgba(" .. INDIGO) .. ",0)")
    ctx.fillStyle = g
    ctx:fillRect(cx - r * 3, floorY - r * 1.3, r * 6, r * 1.3)
    ctx.strokeStyle = ("rgb(" .. PALE) .. ")"
    ctx.shadowColor = ("rgb(" .. INDIGO) .. ")"
    ctx.shadowBlur = 8
    ctx.lineWidth = 3
    ctx:beginPath()
    ctx:moveTo(cx - r * 3, floorY)
    ctx:lineTo(cx + r * 3, floorY)
    ctx:stroke()
    ctx.shadowBlur = 0
    ctx.strokeStyle = ("rgba(" .. INDIGO) .. ",0.65)"
    ctx.lineWidth = 2.5
    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    for ____, ____value in ipairs({{cx + r * 1.35, cy - r * 1.6}, {cx + r * 1.35, cy - r * 1.05}, {cx - r * 2, cy + r * 0.2}}) do
        local x = ____value[1]
        local y = ____value[2]
        ctx:beginPath()
        ctx:moveTo(x - r * 0.28, y - r * 0.18)
        ctx:lineTo(x, y + r * 0.1)
        ctx:lineTo(x + r * 0.28, y - r * 0.18)
        ctx:stroke()
    end
    local ox = cx - r * 0.55
    local oy = cy - r * 0.55
    local ____or = r * 0.85
    ctx.lineWidth = 1.5
    do
        local k = 1
        while k <= 2 do
            ctx.strokeStyle = ((("rgba(" .. INDIGO) .. ",") .. tostring(0.5 / k)) .. ")"
            ctx:beginPath()
            ctx:arc(
                ox,
                oy,
                ____or * (1 + 0.28 * k),
                0,
                math.pi * 2
            )
            ctx:stroke()
            k = k + 1
        end
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        ox,
        oy,
        ____or,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = ("rgba(" .. PALE) .. ",0.9)"
    ctx:beginPath()
    ctx:moveTo(ox, oy + ____or * 0.85)
    ctx:lineTo(ox - ____or * 0.2, oy + ____or * 0.55)
    ctx:lineTo(ox + ____or * 0.2, oy + ____or * 0.55)
    ctx:closePath()
    ctx:fill()
    local vr = r * 0.48
    local vx = cx + r * 1.25
    local vy = floorY - vr
    local streak = {x = 0, y = 1}
    ctx.lineWidth = 2.5
    for ____, off in ipairs({-0.6, 0, 0.6}) do
        local sx = vx + off * vr
        local grad = ctx:createLinearGradient(sx, vy - vr * 0.4, sx, vy - vr * 2.6)
        grad:addColorStop(0, ("rgba(" .. PALE) .. ",0.8)")
        grad:addColorStop(1, ("rgba(" .. INDIGO) .. ",0)")
        ctx.strokeStyle = grad
        ctx:beginPath()
        ctx:moveTo(sx, vy - vr * 0.4 * streak.y)
        ctx:lineTo(sx, vy - vr * 2.6)
        ctx:stroke()
    end
    ctx.fillStyle = "#d4d4d8"
    ctx:beginPath()
    ctx:ellipse(
        vx,
        vy + vr * 0.12,
        vr * 1.12,
        vr * 0.88,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = ("rgba(" .. PALE) .. ",0.9)"
    ctx.lineWidth = 2
    ctx:beginPath()
    ctx:ellipse(
        vx,
        floorY,
        vr * 2,
        vr * 0.45,
        0,
        math.pi,
        math.pi * 2
    )
    ctx:stroke()
end
____exports.gravityDef = {
    id = "gravity",
    nameEn = "GRAVITY",
    ruleValues = {tiltInterval = ____exports.TILT_INTERVAL, warnTime = ____exports.WARN_TIME, maxDamage = ____exports.MAX_DAMAGE},
    palette = {ball = "#4338ca", text = "#ffffff", accent = "#818cf8"},
    mirrorPalette = {ball = "#312e81", text = "#e0e7ff", accent = "#a5b4fc"},
    create = function(w, b) return __TS__New(____exports.GravityAbility, w, b) end,
    drawPortrait = ____exports.drawGravityPortrait
}
return ____exports
