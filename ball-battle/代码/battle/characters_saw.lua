-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__SparseArrayNew = ____lualib.__TS__SparseArrayNew
local __TS__SparseArrayPush = ____lualib.__TS__SparseArrayPush
local __TS__SparseArraySpread = ____lualib.__TS__SparseArraySpread
local __TS__ArrayForEach = ____lualib.__TS__ArrayForEach
local __TS__ArrayFrom = ____lualib.__TS__ArrayFrom
local ____exports = {}
local drawStreak, drawSpikeRing, mixGrey, drawSpinArc, TOOTH_COUNT, SPIKE_COUNT, SPIKE_REACH
local dm = require("core.dmath")
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
--- A grey circular saw blade (radius incl. teeth), teeth rotated by `spin`.
function ____exports.drawSawBlade(ctx, x, y, r, spin)
    ctx:save()
    local steel = ctx:createLinearGradient(x - r, y - r, x + r, y + r)
    steel:addColorStop(0, "#abb0b5")
    steel:addColorStop(1, "#8f999d")
    ctx:translate(x, y)
    ctx:save()
    ctx:rotate(spin)
    local inner = r * 0.8
    local step = math.pi * 2 / TOOTH_COUNT
    ctx:beginPath()
    do
        local i = 0
        while i < TOOTH_COUNT do
            local a = i * step
            ctx:lineTo(
                dm.cos(a) * inner,
                dm.sin(a) * inner
            )
            ctx:lineTo(
                dm.cos(a + step * 0.85) * r,
                dm.sin(a + step * 0.85) * r
            )
            ctx:lineTo(
                dm.cos(a + step) * inner,
                dm.sin(a + step) * inner
            )
            i = i + 1
        end
    end
    ctx:closePath()
    ctx:restore()
    ctx:translate(-x, -y)
    ctx.fillStyle = steel
    ctx:fill()
    ctx.strokeStyle = "#6b7478"
    ctx.lineWidth = 1
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,255,255,0.35)"
    ctx.lineWidth = math.max(1, r * 0.08)
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 0.55,
        math.pi * 1.05,
        math.pi * 1.45
    )
    ctx:stroke()
    ctx.fillStyle = "#5f686c"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 0.2,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "#3f4649"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 0.08,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function drawStreak(ctx, pts, hx, hy, halfWidth, alpha)
    local ____array_1 = __TS__SparseArrayNew(table.unpack(__TS__ArrayMap(
        pts,
        function(____, p) return {x = p.x, y = p.y} end
    )))
    __TS__SparseArrayPush(____array_1, {x = hx, y = hy})
    local path = {__TS__SparseArraySpread(____array_1)}
    local n = #path
    local left = {}
    local right = {}
    do
        local i = 0
        while i < n do
            local a = path[math.max(0, i - 1) + 1]
            local b = path[math.min(n - 1, i + 1) + 1]
            local dx = b.x - a.x
            local dy = b.y - a.y
            local l = dm.hypot(dx, dy) or 1
            local w = halfWidth * (i / (n - 1))
            left[#left + 1] = {x = path[i + 1].x - dy / l * w, y = path[i + 1].y + dx / l * w}
            right[#right + 1] = {x = path[i + 1].x + dy / l * w, y = path[i + 1].y - dx / l * w}
            i = i + 1
        end
    end
    local tail = path[1]
    local g = ctx:createLinearGradient(tail.x, tail.y, hx, hy)
    g:addColorStop(0, "rgba(255,255,255,0)")
    g:addColorStop(
        1,
        ("rgba(255,255,255," .. tostring(0.75 * alpha)) .. ")"
    )
    ctx.fillStyle = g
    ctx:beginPath()
    __TS__ArrayForEach(
        left,
        function(____, p, i)
            local ____temp_2
            if i == 0 then
                ____temp_2 = ctx:moveTo(p.x, p.y)
            else
                ____temp_2 = ctx:lineTo(p.x, p.y)
            end
            return ____temp_2
        end
    )
    do
        local i = #right - 1
        while i >= 0 do
            ctx:lineTo(right[i + 1].x, right[i + 1].y)
            i = i - 1
        end
    end
    ctx:closePath()
    ctx:fill()
end
function drawSpikeRing(ctx, cx, cy, r, rot, glow)
    local tip = r * (SPIKE_REACH / BALL_RADIUS)
    local base = r * 0.92
    local half = math.pi / SPIKE_COUNT * 0.55
    ctx:save()
    ctx:beginPath()
    do
        local i = 0
        while i < SPIKE_COUNT do
            local a = rot + i / SPIKE_COUNT * math.pi * 2
            ctx:moveTo(
                cx + dm.cos(a - half) * base,
                cy + dm.sin(a - half) * base
            )
            ctx:lineTo(
                cx + dm.cos(a) * tip,
                cy + dm.sin(a) * tip
            )
            ctx:lineTo(
                cx + dm.cos(a + half) * base,
                cy + dm.sin(a + half) * base
            )
            ctx:closePath()
            i = i + 1
        end
    end
    ctx.fillStyle = glow > 0 and mixGrey(glow) or "#c3c9d1"
    ctx:fill()
    ctx.strokeStyle = "#4b5563"
    ctx.lineWidth = 0.8
    ctx:stroke()
    ctx:restore()
end
function mixGrey(t)
    local function c(v)
        return math.floor(v + (255 - v) * t + 0.5)
    end
    return ((((("rgb(" .. tostring(c(195))) .. ",") .. tostring(c(201))) .. ",") .. tostring(c(209))) .. ")"
end
function drawSpinArc(ctx, cx, cy, r, rot)
    ctx:save()
    ctx.strokeStyle = "rgba(255,255,255,0.55)"
    ctx.lineWidth = 1.6
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.82,
        rot,
        rot + 1.9
    )
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,255,255,0.25)"
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.82,
        rot + math.pi,
        rot + math.pi + 1.1
    )
    ctx:stroke()
    ctx:restore()
end
--- Clockwise orbit speed of the blade pair (degrees per second).
____exports.ORBIT_DEG = 220
local ORBIT_SPEED = ____exports.ORBIT_DEG * math.pi / 180
--- Distance from the ball centre to each blade's hub.
local BLADE_ORBIT = BALL_RADIUS * 2.6
--- Blade radius including the teeth.
local BLADE_RADIUS = BALL_RADIUS * 0.9
--- Cosmetic spin of each blade about its own hub (rad/s).
local BLADE_SPIN = 16
____exports.SAW_DAMAGE = 9
--- Minimum gap between two hits of the same blade on the same target (s).
____exports.BLADE_COOLDOWN = 0.35
local BLADE_COUNT = 2
TOOTH_COUNT = 16
--- 铁锯 SAW BALL — two circular saw blades orbit the ball on opposite sides,
-- spinning on their own hubs as they go. Each blade that cuts into the enemy
-- deals a flat 5, at most once per blade every 0.45 s. The body itself does
-- no contact damage.
____exports.SawAbility = __TS__Class()
local SawAbility = ____exports.SawAbility
SawAbility.name = "SawAbility"
__TS__ClassExtends(SawAbility, Ability)
function SawAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.spin = 0
    self.cooldowns = {0, 0}
    self.angle = world.rng:range(0, math.pi * 2)
end
function SawAbility.prototype.bladeAngle(self, i)
    return self.angle + i * math.pi * 2 / BLADE_COUNT
end
function SawAbility.prototype.bladePos(self, i)
    local a = self:bladeAngle(i)
    local o = self.owner.pos
    return {
        x = o.x + dm.cos(a) * BLADE_ORBIT,
        y = o.y + dm.sin(a) * BLADE_ORBIT
    }
end
function SawAbility.prototype.update(self, dt)
    do
        local i = 0
        while i < BLADE_COUNT do
            self.cooldowns[i + 1] = math.max(0, self.cooldowns[i + 1] - dt)
            i = i + 1
        end
    end
    if not self.world.combatActive then
        return
    end
    self.angle = self.angle + ORBIT_SPEED * dt
    self.spin = self.spin + BLADE_SPIN * dt
    if self.owner.disarmed then
        return
    end
    local e = self.enemy
    if not e.alive then
        return
    end
    local reach = e.radius + BLADE_RADIUS
    do
        local i = 0
        while i < BLADE_COUNT do
            do
                if self.cooldowns[i + 1] > 0 then
                    goto __continue12
                end
                local p = self:bladePos(i)
                local dx = e.pos.x - p.x
                local dy = e.pos.y - p.y
                local d2 = dx * dx + dy * dy
                if d2 >= reach * reach then
                    goto __continue12
                end
                self.cooldowns[i + 1] = ____exports.BLADE_COOLDOWN
                local d = math.sqrt(d2) or 1
                local at = {x = e.pos.x - dx / d * e.radius, y = e.pos.y - dy / d * e.radius}
                self.world:damage(e, ____exports.SAW_DAMAGE, {kind = "saw", source = self.owner, at = at, shake = 1.5})
                if not e.alive then
                    return
                end
            end
            ::__continue12::
            i = i + 1
        end
    end
end
function SawAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    do
        local i = 0
        while i < BLADE_COUNT do
            local p = self:bladePos(i)
            ____exports.drawSawBlade(
                ctx,
                p.x,
                p.y,
                BLADE_RADIUS,
                self.spin + i * 0.7
            )
            i = i + 1
        end
    end
    ctx:restore()
end
function ____exports.drawSawPortrait(ctx, cx, cy, r, color)
    local k = 0.65
    local br = r * k
    local a = -0.6
    do
        local i = 0
        while i < 2 do
            local ang = a + i * math.pi
            ____exports.drawSawBlade(
                ctx,
                cx + dm.cos(ang) * br * 2.6,
                cy + dm.sin(ang) * br * 2.6,
                br * 0.9,
                i * 0.5
            )
            i = i + 1
        end
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        br,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.sawDef = {
    id = "saw",
    nameEn = "SAW BALL",
    ruleValues = {sawDamage = ____exports.SAW_DAMAGE, bladeCooldown = ____exports.BLADE_COOLDOWN, orbitDeg = ____exports.ORBIT_DEG},
    palette = {ball = "#2a9646", text = "#ffffff", accent = "#3a8f54"},
    mirrorPalette = {ball = "#166534", text = "#dcfce7", accent = "#22c55e"},
    create = function(w, b) return __TS__New(____exports.SawAbility, w, b) end,
    drawPortrait = ____exports.drawSawPortrait
}
____exports.BODY_DAMAGE = 12
____exports.CHARGED_DAMAGE = 24
--- Seconds after a wall bounce during which body hits are charged.
____exports.CHARGE_WINDOW = 0.65
--- Minimum gap between two body hits on the same target (s).
____exports.CONTACT_COOLDOWN = 0.6
local CONTACT_KNOCK = 180
SPIKE_COUNT = 24
SPIKE_REACH = BALL_RADIUS * 1.2
--- Slow cosmetic rotation of the spike ring (rad/s).
local SPIKE_SPIN = 0.6
--- Spin of the thin arc hugging the ball (rad/s).
local ARC_SPIN = 9
--- How much recent path the speed streak covers (s).
local STREAK_SPAN = 0.16
--- 铁锯 V2 SAW BALL V2 — the blades are gone; the ball itself is ringed with
-- spikes and spins like a saw. Ramming the enemy deals 4, but right after a
-- wall bounce the ball is charged (sparks fly, a white streak trails it) and
-- the next hit within half a second deals double.
____exports.SawV2Ability = __TS__Class()
local SawV2Ability = ____exports.SawV2Ability
SawV2Ability.name = "SawV2Ability"
__TS__ClassExtends(SawV2Ability, Ability)
function SawV2Ability.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.lastBounce = -math.huge
    self.lastHit = -math.huge
    self.spin = 0
    self.streak = {}
end
function SawV2Ability.prototype.onWallBounce(self, e)
    if not self.world.combatActive then
        return
    end
    self.lastBounce = self.world.time
    self.streak = {}
    self.world.effects:burst(
        e.point,
        {
            count = 12,
            color = {"#ffffff", "#ffffff", "#e5e7eb"},
            shape = "spark",
            direction = dm.atan2(e.normal.y, e.normal.x),
            spread = 1.3,
            speed = {180, 420},
            size = {1.5, 3},
            life = {0.12, 0.28},
            drag = 5
        }
    )
    self.world:sound("clack", 0.3, 1.9)
end
function SawV2Ability.prototype.onBallContact(self, c)
    if not self.world.combatActive or self.owner.disarmed then
        return
    end
    local now = self.world.time
    if now - self.lastHit < ____exports.CONTACT_COOLDOWN then
        return
    end
    local charged = self.charged
    local dealt = self.world:damage(c.other, charged and ____exports.CHARGED_DAMAGE or ____exports.BODY_DAMAGE, {
        kind = "saw",
        source = self.owner,
        at = c.point,
        knock = {x = c.normal.x * CONTACT_KNOCK, y = c.normal.y * CONTACT_KNOCK},
        shake = charged and 4 or 2
    })
    if dealt > 0 then
        self.lastHit = now
    end
end
function SawV2Ability.prototype.update(self, dt)
    if self.world.combatActive then
        self.spin = self.spin + dt
    end
    if self.world.headless then
        return
    end
    local now = self.world.time
    if self.charged then
        local o = self.owner.pos
        local ____self_streak_0 = self.streak
        ____self_streak_0[#____self_streak_0 + 1] = {x = o.x, y = o.y, t = now}
    end
    while #self.streak > 0 and now - self.streak[1].t > STREAK_SPAN do
        table.remove(self.streak, 1)
    end
end
function SawV2Ability.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * fade
    local charge = math.max(0, 1 - (self.world.time - self.lastBounce) / ____exports.CHARGE_WINDOW)
    if charge > 0 and #self.streak >= 2 then
        drawStreak(
            ctx,
            self.streak,
            o.pos.x,
            o.pos.y,
            o.radius * 0.9,
            charge
        )
    end
    drawSpikeRing(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        self.spin * SPIKE_SPIN,
        charge
    )
    ctx:restore()
end
function SawV2Ability.prototype.renderOverBall(self, ctx)
    local o = self.owner
    drawSpinArc(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        self.spin * ARC_SPIN
    )
end
__TS__SetDescriptor(
    SawV2Ability.prototype,
    "charged",
    {get = function(self)
        return self.world.time - self.lastBounce <= ____exports.CHARGE_WINDOW
    end},
    true
)
function ____exports.drawSawV2Portrait(ctx, cx, cy, r, color)
    local br = r * 0.85
    local x = cx + r * 0.45
    local y = cy - r * 0.35
    local streak = __TS__ArrayFrom(
        {length = 8},
        function(____, _, i)
            local t = i / 7
            return {x = x - r * 2.2 * (1 - t), y = y + r * 1.7 * (1 - t), t = 0}
        end
    )
    drawStreak(
        ctx,
        streak,
        x,
        y,
        br * 0.9,
        0.8
    )
    ctx:save()
    ctx.strokeStyle = "#ffffff"
    ctx.lineWidth = 1.5
    ctx.lineCap = "round"
    local sx = x + br * 1.25
    local sy = y - br * 1
    ctx:beginPath()
    do
        local i = 0
        while i < 7 do
            local a = math.pi * 0.55 + i / 6 * math.pi * 0.9
            ctx:moveTo(
                sx + dm.cos(a) * r * 0.2,
                sy + dm.sin(a) * r * 0.2
            )
            ctx:lineTo(
                sx + dm.cos(a) * r * (0.5 + i % 2 * 0.2),
                sy + dm.sin(a) * r * (0.5 + i % 2 * 0.2)
            )
            i = i + 1
        end
    end
    ctx:stroke()
    ctx:restore()
    drawSpikeRing(
        ctx,
        x,
        y,
        br,
        0.1,
        0.4
    )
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
    drawSpinArc(
        ctx,
        x,
        y,
        br,
        -0.8
    )
end
____exports.sawV2Def = {
    id = "sawV2",
    nameEn = "SAW BALL V2",
    ruleValues = {bodyDamage = ____exports.BODY_DAMAGE, contactCooldown = ____exports.CONTACT_COOLDOWN, chargeWindow = ____exports.CHARGE_WINDOW, chargedDamage = ____exports.CHARGED_DAMAGE},
    palette = {ball = "#5b6574", text = "#ffffff", accent = "#6b7280"},
    mirrorPalette = {ball = "#334155", text = "#e2e8f0", accent = "#94a3b8"},
    create = function(w, b) return __TS__New(____exports.SawV2Ability, w, b) end,
    drawPortrait = ____exports.drawSawV2Portrait
}
return ____exports
