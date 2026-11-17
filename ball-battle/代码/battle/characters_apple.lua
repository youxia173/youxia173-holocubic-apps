-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local touches, transparent, drawCometTrail, APPLE_RED, APPLE_LIGHT, APPLE_DARK, STEM, LEAF
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function touches(center, reach, p)
    return distSq(center, p) < reach * reach
end
function transparent(color)
    if #color == 7 then
        return color .. "00"
    end
    if #color == 4 then
        return color .. "0"
    end
    return "rgba(255,255,255,0)"
end
function drawCometTrail(ctx, pts, radius, color, alpha)
    local n = #pts
    local left = {}
    local right = {}
    do
        local i = 0
        while i < n do
            do
                local a = pts[math.max(0, i - 1) + 1]
                local b = pts[math.min(n - 1, i + 1) + 1]
                local dx = b.x - a.x
                local dy = b.y - a.y
                local d = dm.hypot(dx, dy)
                if d < 0.001 then
                    goto __continue45
                end
                local w = radius * (0.1 + 0.85 * (i / (n - 1)))
                left[#left + 1] = {x = pts[i + 1].x - dy / d * w, y = pts[i + 1].y + dx / d * w}
                right[#right + 1] = {x = pts[i + 1].x + dy / d * w, y = pts[i + 1].y - dx / d * w}
            end
            ::__continue45::
            i = i + 1
        end
    end
    if #left < 2 then
        return
    end
    local tail = pts[1]
    local head = pts[n]
    local g = ctx:createLinearGradient(tail.x, tail.y, head.x, head.y)
    g:addColorStop(
        0,
        transparent(color)
    )
    g:addColorStop(1, color)
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * alpha
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:moveTo(left[1].x, left[1].y)
    for ____, p in ipairs(left) do
        ctx:lineTo(p.x, p.y)
    end
    do
        local i = #right - 1
        while i >= 0 do
            ctx:lineTo(right[i + 1].x, right[i + 1].y)
            i = i - 1
        end
    end
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
--- Emoji-style red apple centred on (x, y), `size` wide: two lobes with a top
-- dimple, a brown stem and a green leaf. `sx`/`sy` squash it in screen space.
function ____exports.drawApple(ctx, x, y, size, angle, sx, sy)
    local u = size / 2
    ctx:save()
    ctx:translate(x, y)
    ctx:scale(sx, sy)
    ctx:rotate(angle)
    local g = ctx:createRadialGradient(
        -u * 0.35,
        -u * 0.3,
        u * 0.1,
        0,
        u * 0.05,
        u * 1.15
    )
    g:addColorStop(0, APPLE_LIGHT)
    g:addColorStop(0.55, APPLE_RED)
    g:addColorStop(1, APPLE_DARK)
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:ellipse(
        -u * 0.3,
        u * 0.06,
        u * 0.7,
        u * 0.8,
        0,
        0,
        math.pi * 2
    )
    ctx:moveTo(u * 1, u * 0.06)
    ctx:ellipse(
        u * 0.3,
        u * 0.06,
        u * 0.7,
        u * 0.8,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "rgba(255,255,255,0.5)"
    ctx:beginPath()
    ctx:ellipse(
        -u * 0.5,
        -u * 0.25,
        u * 0.12,
        u * 0.24,
        0.5,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = STEM
    ctx.lineWidth = u * 0.15
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(0, -u * 0.5)
    ctx:quadraticCurveTo(-u * 0.02, -u * 0.85, u * 0.14, -u * 1.08)
    ctx:stroke()
    ctx.fillStyle = LEAF
    ctx:beginPath()
    ctx:moveTo(u * 0.06, -u * 0.8)
    ctx:quadraticCurveTo(u * 0.35, -u * 1.25, u * 0.85, -u * 1.08)
    ctx:quadraticCurveTo(u * 0.5, -u * 0.68, u * 0.06, -u * 0.8)
    ctx:fill()
    ctx.strokeStyle = "rgba(20,83,45,0.6)"
    ctx.lineWidth = u * 0.05
    ctx:beginPath()
    ctx:moveTo(u * 0.1, -u * 0.82)
    ctx:lineTo(u * 0.7, -u * 1.03)
    ctx:stroke()
    ctx:restore()
end
local FIRST_THROW = 0.6
____exports.THROW_INTERVAL = 1.1
--- Distance an apple rolls before stopping (≈0.35 arena widths).
____exports.THROW_DISTANCE = 210
--- Exponential deceleration rate of a thrown apple (1/s).
local APPLE_DRAG = 4.5
--- Fraction of the throw distance after which the apple settles on the spot.
local LAND_FRACTION = 0.96
____exports.MAX_APPLES = 10
____exports.APPLE_DAMAGE = 5
____exports.APPLE_HEAL = 2
--- Pickup reach of a floor apple, added to the toucher's radius.
local APPLE_REACH = BALL_RADIUS * 0.55
--- Drawn width of an apple.
local APPLE_SIZE = BALL_RADIUS * 1.15
--- The comet trail shows for this long, centred on each throw (s).
local TRAIL_WINDOW = 0.4
--- Owner positions kept for the comet trail.
local TRAIL_SAMPLES = 24
local SQUASH_TIME = 0.3
APPLE_RED = "#e0261d"
APPLE_LIGHT = "#f4594c"
APPLE_DARK = "#a8150d"
STEM = "#6b3e1f"
LEAF = "#4caf32"
--- 小苹果儿 — tosses an apple in a random direction every 0.8 s. Apples roll
-- to a stop and stay on the floor: the enemy stepping on one takes damage,
-- while the apple ball eating one heals (even past full HP).
____exports.AppleAbility = __TS__Class()
local AppleAbility = ____exports.AppleAbility
AppleAbility.name = "AppleAbility"
__TS__ClassExtends(AppleAbility, Ability)
function AppleAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.flying = {}
    self.floor = {}
    self.timer = FIRST_THROW
    self.lastThrow = -math.huge
    self.trail = {}
end
function AppleAbility.prototype.update(self, dt)
    local o = self.owner
    local ____self_trail_0 = self.trail
    ____self_trail_0[#____self_trail_0 + 1] = {x = o.pos.x, y = o.pos.y}
    if #self.trail > TRAIL_SAMPLES then
        table.remove(self.trail, 1)
    end
    if self.world.combatActive and not o.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.THROW_INTERVAL
            self:toss()
        end
    end
    for ____, a in ipairs(self.flying) do
        a.age = a.age + dt
        a.angle = a.angle + a.spin * dm.exp(-APPLE_DRAG * a.age) * dt
    end
    local landing = __TS__ArrayFilter(
        self.flying,
        function(____, a) return self:progress(a) >= 1 end
    )
    if #landing > 0 then
        self.flying = __TS__ArrayFilter(
            self.flying,
            function(____, a) return self:progress(a) < 1 end
        )
        for ____, a in ipairs(landing) do
            self:land(a)
        end
    end
    self:pickups()
end
function AppleAbility.prototype.progress(self, a)
    return math.min(
        1,
        (1 - dm.exp(-APPLE_DRAG * a.age)) / LAND_FRACTION
    )
end
function AppleAbility.prototype.flyingPos(self, a)
    local d = a.dist * self:progress(a)
    return {x = a.from.x + a.dir.x * d, y = a.from.y + a.dir.y * d}
end
function AppleAbility.prototype.toss(self)
    local o = self.owner
    local s = self.world.size
    local ang = self.world.rng:range(0, math.pi * 2)
    local dir = {
        x = dm.cos(ang),
        y = dm.sin(ang)
    }
    local m = APPLE_REACH
    local from = {
        x = clamp(o.pos.x + dir.x * o.radius * 0.6, m, s - m),
        y = clamp(o.pos.y + dir.y * o.radius * 0.6, m, s - m)
    }
    local dist = ____exports.THROW_DISTANCE
    if dir.x > 0.000001 then
        dist = math.min(dist, (s - m - from.x) / dir.x)
    elseif dir.x < -0.000001 then
        dist = math.min(dist, (m - from.x) / dir.x)
    end
    if dir.y > 0.000001 then
        dist = math.min(dist, (s - m - from.y) / dir.y)
    elseif dir.y < -0.000001 then
        dist = math.min(dist, (m - from.y) / dir.y)
    end
    local fx = self.world.effects
    local ____self_flying_1 = self.flying
    ____self_flying_1[#____self_flying_1 + 1] = {
        from = from,
        dir = dir,
        dist = math.max(0, dist),
        age = 0,
        angle = fx:random() * math.pi * 2,
        spin = (fx:random() < 0.5 and -1 or 1) * (8 + 16 * (dist / ____exports.THROW_DISTANCE))
    }
    self.lastThrow = self.world.time
    self.world:sound("throw", 0.4, 1.25)
end
function AppleAbility.prototype.land(self, a)
    local pos = self:flyingPos(a)
    if #self.floor >= ____exports.MAX_APPLES then
        table.remove(self.floor, 1)
    end
    local ____self_floor_2 = self.floor
    ____self_floor_2[#____self_floor_2 + 1] = {pos = pos, angle = a.angle, landedAt = self.world.time}
    self.world.effects:burst(pos, {
        count = 4,
        color = {"#4ade80", "#22c55e", "#86efac"},
        speed = {30, 90},
        size = {1.5, 2.5},
        life = {0.25, 0.45},
        front = false
    })
end
function AppleAbility.prototype.pickups(self)
    if not self.world.combatActive or #self.floor == 0 then
        return
    end
    local o = self.owner
    local e = self.enemy
    local kept = {}
    for ____, a in ipairs(self.floor) do
        do
            if e.alive and touches(e.pos, e.radius + APPLE_REACH, a.pos) then
                self.world:damage(e, ____exports.APPLE_DAMAGE, {kind = "apple", source = o, at = a.pos})
                self.world.effects:burst(a.pos, {
                    count = 6,
                    color = {"#fff7d6", "#f5e6b8", APPLE_RED},
                    shape = "shard",
                    speed = {60, 180},
                    size = {2, 4},
                    life = {0.3, 0.6}
                })
                goto __continue24
            end
            if o.alive and touches(o.pos, o.radius + APPLE_REACH, a.pos) then
                self.world:heal(o, ____exports.APPLE_HEAL)
                self.world.effects:burst(a.pos, {
                    count = 8,
                    color = {"#fff7d6", APPLE_RED, "#4ade80"},
                    speed = {40, 140},
                    size = {1.5, 3},
                    life = {0.25, 0.5}
                })
                self.world:sound("heal", 0.45, 1.3)
                goto __continue24
            end
            kept[#kept + 1] = a
        end
        ::__continue24::
    end
    self.floor = kept
end
function AppleAbility.prototype.trailStrength(self)
    local half = TRAIL_WINDOW / 2
    local since = self.world.time - self.lastThrow
    local after = since < half and 1 - since / half or 0
    local armed = self.world.combatActive and not self.owner.disarmed
    local before = armed and self.timer < half and 1 - self.timer / half or 0
    return math.max(after, before)
end
function AppleAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.floor == 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * fade
    for ____, a in ipairs(self.floor) do
        local u = (now - a.landedAt) / SQUASH_TIME
        local k = u < 1 and 0.2 * sq(1 - u) * dm.cos(u * math.pi * 2.5) or 0
        ____exports.drawApple(
            ctx,
            a.pos.x,
            a.pos.y,
            APPLE_SIZE,
            a.angle,
            1 + k,
            1 - k
        )
    end
    ctx:restore()
end
function AppleAbility.prototype.renderUnderBall(self, ctx)
    local strength = self:trailStrength()
    if strength <= 0 or #self.trail < 3 then
        return
    end
    drawCometTrail(
        ctx,
        self.trail,
        self.owner.radius,
        self.owner.color,
        strength * 0.4
    )
end
function AppleAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.flying == 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * fade
    for ____, a in ipairs(self.flying) do
        local p = self:flyingPos(a)
        ____exports.drawApple(
            ctx,
            p.x,
            p.y,
            APPLE_SIZE,
            a.angle,
            1,
            1
        )
    end
    ctx:restore()
end
function ____exports.drawApplePortrait(ctx, cx, cy, r, color)
    local size = r * 1.15
    ____exports.drawApple(
        ctx,
        cx + r * 1.55,
        cy - r * 1.35,
        size,
        0.35,
        1,
        1
    )
    ____exports.drawApple(
        ctx,
        cx - r * 1.7,
        cy + r * 1.45,
        size,
        -0.5,
        1.12,
        0.88
    )
    ____exports.drawApple(
        ctx,
        cx + r * 1.5,
        cy + r * 1.55,
        size * 0.85,
        2.4,
        1,
        1
    )
    local trail = {}
    do
        local i = 0
        while i <= 12 do
            local t = i / 12
            trail[#trail + 1] = {
                x = cx - r * 2.1 + t * r * 2,
                y = cy - r * 1.3 + t * r * 1.2 - dm.sin(t * math.pi) * r * 0.3
            }
            i = i + 1
        end
    end
    drawCometTrail(
        ctx,
        trail,
        r * 0.9,
        color,
        0.45
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.1,
        cy - r * 0.1,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.appleDef = {
    id = "apple",
    nameEn = "APPLE BALL",
    ruleValues = {throwInterval = ____exports.THROW_INTERVAL, maxApples = ____exports.MAX_APPLES, appleDamage = ____exports.APPLE_DAMAGE, appleHeal = ____exports.APPLE_HEAL},
    palette = {ball = "#e83328", text = "#ffffff", accent = "#d33636"},
    mirrorPalette = {ball = "#5fae2b", text = "#ffffff", accent = "#84cc16"},
    create = function(w, b) return __TS__New(____exports.AppleAbility, w, b) end,
    drawPortrait = ____exports.drawApplePortrait
}
return ____exports
