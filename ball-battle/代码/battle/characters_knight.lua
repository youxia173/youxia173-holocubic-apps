-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArraySplice = ____lualib.__TS__ArraySplice
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__MathSign = ____lualib.__TS__MathSign
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawSwingTrail, POMMEL_AT, GUARD_AT, GUARD_DEPTH, GUARD_HALF_WIDTH, BLADE_TIP, BLADE_HALF_WIDTH, BLADE_POINT, HIT_START, TRAIL_TIME, TRAIL_MAX_SPAN, FAN_HALF_ARC, FAN_INNER, FAN_OUTER
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local damp = ____vec.damp
local distSq = ____vec.distSq
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
function drawSwingTrail(ctx, cx, cy, r, trail, now)
    local n = #trail
    if n < 2 then
        return
    end
    local pts = {{u = trail[n].angle, age = now - trail[n].t}}
    local sign = 0
    do
        local i = n - 2
        while i >= 0 do
            local step = angleDiff(trail[i + 1].angle, trail[i + 1 + 1].angle)
            local s = __TS__MathSign(step)
            if s ~= 0 and sign ~= 0 and s ~= sign then
                break
            end
            if s ~= 0 then
                sign = s
            end
            local prev = pts[#pts]
            local u = prev.u - step
            local age = now - trail[i + 1].t
            if math.abs(u - pts[1].u) > TRAIL_MAX_SPAN then
                local ____end = pts[1].u - sign * TRAIL_MAX_SPAN
                local k = math.abs(step) > 1e-9 and (prev.u - ____end) / step or 0
                pts[#pts + 1] = {u = ____end, age = prev.age + (age - prev.age) * k}
                break
            end
            pts[#pts + 1] = {u = u, age = age}
            i = i - 1
        end
    end
    if #pts < 2 or sign == 0 then
        return
    end
    local lo = math.huge
    local hi = -math.huge
    for ____, p in ipairs(pts) do
        lo = math.min(lo, p.u)
        hi = math.max(hi, p.u)
    end
    if hi - lo < 0.001 then
        return
    end
    local inner = HIT_START * r
    local outer = BLADE_TIP * r
    local g = ctx:createConicGradient(lo, cx, cy)
    local stops = __TS__ArraySort(
        __TS__ArrayMap(
            pts,
            function(____, p) return {
                at = (p.u - lo) / (math.pi * 2),
                a = 0.42 * clamp(1 - p.age / TRAIL_TIME, 0, 1)
            } end
        ),
        function(____, a, b) return a.at - b.at end
    )
    for ____, s in ipairs(stops) do
        g:addColorStop(
            s.at,
            ("rgba(146,104,38," .. __TS__NumberToFixed(s.a, 3)) .. ")"
        )
    end
    ctx:save()
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        outer,
        lo,
        hi
    )
    ctx:arc(
        cx,
        cy,
        inner,
        hi,
        lo,
        true
    )
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
--- The long sword pivoting at (cx, cy), blade pointing along `angle`, sized for a ball of radius `r`.
function ____exports.drawSword(ctx, cx, cy, angle, r)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local outline = "#26262c"
    local line = math.max(1, r * 0.045)
    local function gold(y0, y1)
        local g = ctx:createLinearGradient(0, y0, 0, y1)
        g:addColorStop(0, "#c99f5c")
        g:addColorStop(0.5, "#d4a017")
        g:addColorStop(1, "#c99f5c")
        return g
    end
    local gripA = (POMMEL_AT + 0.1) * r
    local gripB = GUARD_AT * r
    local gripHalf = r * 0.11
    ctx.fillStyle = "#6b3a1e"
    ctx:fillRect(gripA, -gripHalf, gripB - gripA, gripHalf * 2)
    ctx.strokeStyle = "#3d2010"
    ctx.lineWidth = line
    ctx:beginPath()
    do
        local x = gripA + r * 0.1
        while x < gripB do
            ctx:moveTo(x, -gripHalf)
            ctx:lineTo(x + r * 0.07, gripHalf)
            x = x + r * 0.15
        end
    end
    ctx:stroke()
    ctx:strokeRect(gripA, -gripHalf, gripB - gripA, gripHalf * 2)
    ctx.fillStyle = gold(-r * 0.17, r * 0.17)
    ctx.strokeStyle = "#7a5a1c"
    ctx:beginPath()
    ctx:arc(
        POMMEL_AT * r,
        0,
        r * 0.17,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    local base = (GUARD_AT + GUARD_DEPTH) * r
    local tip = BLADE_TIP * r
    local half = BLADE_HALF_WIDTH * r
    local shoulder = tip - BLADE_POINT * r
    ctx.fillStyle = "#f6f1f6"
    ctx.strokeStyle = outline
    ctx.lineWidth = line * 1.2
    ctx.lineJoin = "miter"
    ctx:beginPath()
    ctx:moveTo(base, -half)
    ctx:lineTo(shoulder, -half)
    ctx:lineTo(tip, 0)
    ctx:lineTo(shoulder, half)
    ctx:lineTo(base, half)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = "#cbc3cf"
    ctx.lineWidth = r * 0.07
    ctx:beginPath()
    ctx:moveTo(base + r * 0.15, 0)
    ctx:lineTo(shoulder - r * 0.1, 0)
    ctx:stroke()
    local gw = GUARD_HALF_WIDTH * r
    ctx.fillStyle = gold(-gw, gw)
    ctx.strokeStyle = "#7a5a1c"
    ctx.lineWidth = line
    ctx:beginPath()
    ctx:moveTo(GUARD_AT * r, -gw + r * 0.06)
    ctx:quadraticCurveTo(GUARD_AT * r, -gw, base, -gw - r * 0.04)
    ctx:lineTo(base, gw + r * 0.04)
    ctx:quadraticCurveTo(GUARD_AT * r, gw, GUARD_AT * r, gw - r * 0.06)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx:restore()
end
--- The dark shield fan; `flash` 0..1 tints it gold right after a block.
function ____exports.drawShieldFan(ctx, cx, cy, angle, r, flash)
    local a0 = angle - FAN_HALF_ARC
    local a1 = angle + FAN_HALF_ARC
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        FAN_OUTER * r,
        a0,
        a1
    )
    ctx:arc(
        cx,
        cy,
        FAN_INNER * r,
        a1,
        a0,
        true
    )
    ctx:closePath()
    ctx.fillStyle = "rgba(30,32,35,0.7)"
    ctx:fill()
    if flash > 0 then
        ctx.fillStyle = ("rgba(222,184,110," .. __TS__NumberToFixed(0.8 * flash, 3)) .. ")"
        ctx:fill()
    end
    ctx.strokeStyle = flash > 0 and ("rgba(254,240,138," .. __TS__NumberToFixed(0.5 + 0.5 * flash, 3)) .. ")" or "rgba(150,154,164,0.6)"
    ctx.lineWidth = 1.5
    ctx.lineJoin = "round"
    ctx:stroke()
    ctx:restore()
end
--- An upright blue heater shield with a silver rim and white cross, `h` tall, centred on (x, y).
function ____exports.drawHeaterShield(ctx, x, y, h)
    local w = h * 0.84
    ctx:save()
    ctx:translate(x, y)
    local function path()
        ctx:beginPath()
        ctx:moveTo(-w / 2, -h / 2)
        ctx:lineTo(w / 2, -h / 2)
        ctx:lineTo(w / 2, -h * 0.06)
        ctx:quadraticCurveTo(w / 2, h * 0.3, 0, h / 2)
        ctx:quadraticCurveTo(-w / 2, h * 0.3, -w / 2, -h * 0.06)
        ctx:closePath()
    end
    local blue = ctx:createLinearGradient(-w / 2, -h / 2, w / 2, h / 2)
    blue:addColorStop(0, "#3b82f6")
    blue:addColorStop(1, "#1e40af")
    path()
    ctx.fillStyle = blue
    ctx:fill()
    ctx.fillStyle = "#ffffff"
    local bar = h * 0.075
    ctx:fillRect(-bar, -h * 0.38, bar * 2, h * 0.7)
    ctx:fillRect(-w * 0.34, -h * 0.17 - bar, w * 0.68, bar * 2)
    path()
    ctx.lineJoin = "round"
    ctx.strokeStyle = "#d1d5db"
    ctx.lineWidth = math.max(1.5, h * 0.09)
    ctx:stroke()
    ctx.strokeStyle = "#374151"
    ctx.lineWidth = math.max(0.6, h * 0.02)
    ctx:stroke()
    ctx:restore()
end
--- Sword stances last a random duration in [MODE_MIN, MODE_MAX] seconds.
____exports.MODE_MIN = 2
____exports.MODE_MAX = 8
--- Shield stances are shorter: [SHIELD_MIN, SHIELD_MAX] seconds.
____exports.SHIELD_MIN = 1.5
____exports.SHIELD_MAX = 3
____exports.SWORD_DAMAGE = 6
--- Half-width of the swing either side of the enemy direction.
____exports.SWING_AMPLITUDE_DEG = 80
local SWING_AMPLITUDE = ____exports.SWING_AMPLITUDE_DEG * math.pi / 180
--- One full back-and-forth swing (s).
____exports.SWING_PERIOD = 0.8
--- Minimum gap between two hits on the same target: one swing half-cycle (s).
____exports.SWORD_COOLDOWN = 0.4
--- No strike can land this soon after drawing the sword (s).
local SWORD_READY_DELAY = 0.5
local KNOCK = 260
POMMEL_AT = 0.25
GUARD_AT = 1
GUARD_DEPTH = 0.22
GUARD_HALF_WIDTH = 0.6
BLADE_TIP = 3.8
BLADE_HALF_WIDTH = 0.225
BLADE_POINT = 0.55
HIT_START = 1
local HIT_SLACK = 0.2
TRAIL_TIME = 0.3
TRAIL_MAX_SPAN = 85 * math.pi / 180
--- Shield fan: an annular sector facing the enemy.
____exports.FAN_ARC_DEG = 62
FAN_HALF_ARC = ____exports.FAN_ARC_DEG * math.pi / 360
FAN_INNER = 2.1
FAN_OUTER = 3.7
--- How quickly the fan swings round to face the enemy (1/s) — a slight lag.
local FAN_FOLLOW_RATE = 9
local FAN_FLASH_TIME = 0.18
--- Shield icon: distance from the centre and height, as multiples of the ball radius.
local SHIELD_ICON_AT = 1.4
local SHIELD_ICON_HEIGHT = 1.1
--- Mode visuals grow in over this long after a switch (s).
local APPEAR_TIME = 0.15
--- 骑士 KNIGHT BALL — alternates between two stances every few seconds.
-- Sword: a long sword swings back and forth across the enemy direction,
-- every cut deals a heavy 10 and knocks the enemy away. Shield: the knight
-- becomes fully immune and a shield fan facing the enemy bounces it off.
____exports.KnightAbility = __TS__Class()
local KnightAbility = ____exports.KnightAbility
KnightAbility.name = "KnightAbility"
__TS__ClassExtends(KnightAbility, Ability)
function KnightAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.mode = "sword"
    self.modeTime = 0
    self.appear = 1
    self.swingPhase = 0
    self.cooldown = 0
    self.fanFlash = 0
    self.shielding = false
    self.trail = {}
    self.modeLeft = world.rng:range(____exports.MODE_MIN, ____exports.MODE_MAX)
    local e = world:opponentOf(owner)
    self.bladeAngle = dm.atan2(e.pos.y - owner.pos.y, e.pos.x - owner.pos.x)
    self.fanAngle = self.bladeAngle
end
function KnightAbility.prototype.update(self, dt)
    self.cooldown = math.max(0, self.cooldown - dt)
    self.fanFlash = math.max(0, self.fanFlash - dt)
    self.appear = math.min(1, self.appear + dt / APPEAR_TIME)
    self:pruneTrail()
    if not self.world.combatActive then
        self:releaseShield()
        return
    end
    self.modeTime = self.modeTime + dt
    self.modeLeft = self.modeLeft - dt
    if self.modeLeft <= 0 then
        self:enterMode(self.mode == "sword" and "shield" or "sword")
    end
    if self.mode == "sword" then
        self:updateSword(dt)
    else
        self:updateShield(dt)
    end
end
function KnightAbility.prototype.enterMode(self, mode)
    local o = self.owner
    self.mode = mode
    self.modeTime = 0
    self.modeLeft = mode == "sword" and self.world.rng:range(____exports.MODE_MIN, ____exports.MODE_MAX) or self.world.rng:range(____exports.SHIELD_MIN, ____exports.SHIELD_MAX)
    self.appear = 0
    self.trail = {}
    if mode == "sword" then
        self:releaseShield()
        self.swingPhase = 0
        self.cooldown = 0
        self.bladeAngle = self.enemyAngle
        self.world:sound("whoosh", 0.45, 0.9)
    else
        self.fanAngle = self.enemyAngle
        self.world:sound("place", 0.55, 0.8)
    end
    self.world.effects:burst(o.pos, {
        count = 12,
        color = mode == "sword" and ({"#d4a017", "#f6f1f6", "#c99f5c"}) or ({"#60a5fa", "#e5e7eb", "#ffffff"}),
        shape = "spark",
        speed = {80, 220},
        size = {1.5, 3.2},
        life = {0.2, 0.4},
        jitter = o.radius * 0.5
    })
end
function KnightAbility.prototype.releaseShield(self)
    if not self.shielding then
        return
    end
    self.shielding = false
    self.owner.invulnerable = false
end
function KnightAbility.prototype.updateSword(self, dt)
    local o = self.owner
    local before = math.floor(self.swingPhase * 2)
    self.swingPhase = self.swingPhase + dt / ____exports.SWING_PERIOD
    if math.floor(self.swingPhase * 2) ~= before then
        self.world:sound("whoosh", 0.18, 1.3)
    end
    self.bladeAngle = self.enemyAngle + SWING_AMPLITUDE * dm.sin(2 * math.pi * self.swingPhase)
    if not self.world.headless then
        local ____self_trail_0 = self.trail
        ____self_trail_0[#____self_trail_0 + 1] = {angle = self.bladeAngle, t = self.world.time}
    end
    local e = self.enemy
    if self.modeTime < SWORD_READY_DELAY or self.cooldown > 0 or o.disarmed or not e.alive then
        return
    end
    local R = o.radius
    local dx = dm.cos(self.bladeAngle)
    local dy = dm.sin(self.bladeAngle)
    local a = {x = o.pos.x + dx * HIT_START * R, y = o.pos.y + dy * HIT_START * R}
    local b = {x = o.pos.x + dx * BLADE_TIP * R, y = o.pos.y + dy * BLADE_TIP * R}
    local at = closestPointOnSegment(e.pos, a, b)
    local reach = e.radius + HIT_SLACK * R
    if distSq(at, e.pos) > reach * reach then
        return
    end
    self.cooldown = ____exports.SWORD_COOLDOWN
    local away = self:awayFromOwner(e)
    self.world:damage(e, ____exports.SWORD_DAMAGE, {
        kind = "sword",
        source = o,
        at = at,
        knock = {x = away.x * KNOCK, y = away.y * KNOCK},
        shake = 6
    })
end
function KnightAbility.prototype.updateShield(self, dt)
    local o = self.owner
    o.invulnerable = true
    self.shielding = true
    self.fanAngle = lerpAngle(
        self.fanAngle,
        self.enemyAngle,
        damp(FAN_FOLLOW_RATE, dt)
    )
    local e = self.enemy
    if not e.alive or not e.movable then
        return
    end
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local d = dm.hypot(dx, dy)
    if d < 0.000001 or d >= FAN_INNER * o.radius + e.radius then
        return
    end
    local halfSpan = FAN_HALF_ARC + dm.asin(math.min(1, e.radius / d))
    if math.abs(angleDiff(
        self.fanAngle,
        dm.atan2(dy, dx)
    )) > halfSpan then
        return
    end
    local n = {x = dx / d, y = dy / d}
    local vn = (e.vel.x - o.vel.x) * n.x + (e.vel.y - o.vel.y) * n.y
    if vn >= 0 then
        return
    end
    local ____e_vel_1, ____x_2 = e.vel, "x"
    ____e_vel_1[____x_2] = ____e_vel_1[____x_2] - 2 * vn * n.x
    local ____e_vel_3, ____y_4 = e.vel, "y"
    ____e_vel_3[____y_4] = ____e_vel_3[____y_4] - 2 * vn * n.y
    local r = FAN_INNER * o.radius
    self:flashFan({x = o.pos.x + n.x * r, y = o.pos.y + n.y * r})
end
function KnightAbility.prototype.onBallContact(self, c)
    if self.mode ~= "shield" or not self.world.combatActive then
        return
    end
    if self.fanFlash > FAN_FLASH_TIME * 0.5 then
        return
    end
    self:flashFan(c.point)
end
function KnightAbility.prototype.flashFan(self, at)
    self.fanFlash = FAN_FLASH_TIME
    self.world.effects:burst(at, {
        count = 14,
        color = {"#fef08a", "#fffbeb", "#facc15", "#ffffff"},
        shape = "spark",
        speed = {100, 300},
        size = {1.5, 3.5},
        life = {0.15, 0.35}
    })
    self.world:sound("clack", 0.6, 0.75)
end
function KnightAbility.prototype.awayFromOwner(self, e)
    local dx = e.pos.x - self.owner.pos.x
    local dy = e.pos.y - self.owner.pos.y
    local d = dm.hypot(dx, dy)
    if d > 0.000001 then
        return {x = dx / d, y = dy / d}
    end
    return {
        x = dm.cos(self.bladeAngle),
        y = dm.sin(self.bladeAngle)
    }
end
function KnightAbility.prototype.pruneTrail(self)
    local now = self.world.time
    local i = 0
    while i < #self.trail and now - self.trail[i + 1].t > TRAIL_TIME do
        i = i + 1
    end
    if i > 0 then
        __TS__ArraySplice(self.trail, 0, i)
    end
end
function KnightAbility.prototype.renderUnderBall(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local o = self.owner
    ctx:save()
    ctx.globalAlpha = fade * self.appear
    if self.mode == "sword" then
        drawSwingTrail(
            ctx,
            o.pos.x,
            o.pos.y,
            o.radius,
            self.trail,
            self.world.time
        )
    else
        ____exports.drawShieldFan(
            ctx,
            o.pos.x,
            o.pos.y,
            self.fanAngle,
            o.radius,
            self.fanFlash / FAN_FLASH_TIME
        )
    end
    ctx:restore()
end
function KnightAbility.prototype.renderOverBall(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local o = self.owner
    ctx:save()
    ctx.globalAlpha = fade * self.appear
    if self.mode == "sword" then
        if o.disarmed then
            ctx.globalAlpha = ctx.globalAlpha * 0.55
        end
        ____exports.drawSword(
            ctx,
            o.pos.x,
            o.pos.y,
            self.bladeAngle,
            o.radius * (0.6 + 0.4 * self.appear)
        )
    else
        local at = SHIELD_ICON_AT * o.radius
        local x = o.pos.x + dm.cos(self.fanAngle) * at
        local y = o.pos.y + dm.sin(self.fanAngle) * at
        ____exports.drawHeaterShield(ctx, x, y, SHIELD_ICON_HEIGHT * o.radius * (0.5 + 0.5 * self.appear))
    end
    ctx:restore()
end
__TS__SetDescriptor(
    KnightAbility.prototype,
    "enemyAngle",
    {get = function(self)
        local o = self.owner.pos
        local e = self.enemy.pos
        return dm.atan2(e.y - o.y, e.x - o.x)
    end},
    true
)
function ____exports.drawKnightPortrait(ctx, cx, cy, r, color)
    local br = r * 0.72
    local x = cx - r * 0.85
    local y = cy + r * 0.85
    ctx:save()
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        br,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
    ____exports.drawSword(
        ctx,
        x,
        y,
        -math.pi / 4,
        br
    )
    ____exports.drawHeaterShield(ctx, x - br * 0.95, y + br * 0.25, SHIELD_ICON_HEIGHT * br)
end
____exports.knightDef = {
    id = "knight",
    nameEn = "KNIGHT BALL",
    ruleValues = {
        modeMin = ____exports.MODE_MIN,
        modeMax = ____exports.MODE_MAX,
        shieldMin = ____exports.SHIELD_MIN,
        shieldMax = ____exports.SHIELD_MAX,
        swingAmplitudeDeg = ____exports.SWING_AMPLITUDE_DEG,
        swingPeriod = ____exports.SWING_PERIOD,
        swordDamage = ____exports.SWORD_DAMAGE,
        swordCooldown = ____exports.SWORD_COOLDOWN,
        fanArcDeg = ____exports.FAN_ARC_DEG
    },
    palette = {ball = "#787a85", text = "#ffffff", accent = "#9a9ca8"},
    mirrorPalette = {ball = "#3f4150", text = "#e5e7eb", accent = "#b4b7c4"},
    create = function(w, b) return __TS__New(____exports.KnightAbility, w, b) end,
    drawPortrait = ____exports.drawKnightPortrait
}
return ____exports
