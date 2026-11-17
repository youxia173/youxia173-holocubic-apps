-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayForEach = ____lualib.__TS__ArrayForEach
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawDashedRing, DASHES, DASH_FILL
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local dist = ____vec.dist
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function drawDashedRing(ctx, x, y, radius, phase)
    local slot = math.pi * 2 / DASHES
    ctx:beginPath()
    do
        local i = 0
        while i < DASHES do
            local a = phase + i * slot
            ctx:moveTo(
                x + dm.cos(a) * radius,
                y + dm.sin(a) * radius
            )
            ctx:arc(
                x,
                y,
                radius,
                a,
                a + slot * DASH_FILL
            )
            i = i + 1
        end
    end
    ctx:stroke()
end
local FIRST_PULSE = 0.5
____exports.PULSE_INTERVAL = 1.15
____exports.RINGS_PER_PULSE = 5
--- Delay between consecutive rings of one pulse (s).
local RING_GAP = 0.065
local RING_START_RADIUS = BALL_RADIUS * 0.7
--- Ring expansion speed (u/s).
local RING_SPEED = 280
--- Rings vanish at this radius, in ball radii.
____exports.RING_REACH = 5.5
local RING_MAX_RADIUS = BALL_RADIUS * ____exports.RING_REACH
____exports.RING_MAX_DAMAGE = 3
____exports.RING_MIN_DAMAGE = 2
DASHES = 5
DASH_FILL = 0.62
--- 音波 (SONIC BALL) — about once a second it emits a pulse of five sound
-- rings from where it stands. Each ring sweeps outwards and hits the enemy
-- once as it passes over it, harder the closer the enemy is to the source.
____exports.SonicAbility = __TS__Class()
local SonicAbility = ____exports.SonicAbility
SonicAbility.name = "SonicAbility"
__TS__ClassExtends(SonicAbility, Ability)
function SonicAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.timer = FIRST_PULSE
    self.rings = {}
    self.pulses = 0
end
function SonicAbility.prototype.update(self, dt)
    local now = self.world.time
    self.rings = __TS__ArrayFilter(
        self.rings,
        function(____, r) return self:radiusOf(r, now) <= RING_MAX_RADIUS end
    )
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.PULSE_INTERVAL
            self:emitPulse(now)
        end
    end
    if self.world.combatActive then
        self:hitTest(now)
    end
end
function SonicAbility.prototype.radiusOf(self, r, now)
    return RING_START_RADIUS + RING_SPEED * math.max(0, now - r.born)
end
function SonicAbility.prototype.emitPulse(self, now)
    local center = {x = self.owner.pos.x, y = self.owner.pos.y}
    local base = self.pulses * 1.37
    self.pulses = self.pulses + 1
    do
        local i = 0
        while i < ____exports.RINGS_PER_PULSE do
            local ____self_rings_0 = self.rings
            ____self_rings_0[#____self_rings_0 + 1] = {center = center, born = now + i * RING_GAP, hit = false, phase = base + i * 0.47}
            i = i + 1
        end
    end
    self.world:sound("whoosh", 0.18, 1.7)
end
function SonicAbility.prototype.hitTest(self, now)
    local enemy = self.enemy
    if not enemy.alive then
        return
    end
    for ____, r in ipairs(self.rings) do
        do
            if r.hit or now < r.born then
                goto __continue13
            end
            local radius = self:radiusOf(r, now)
            local d = dist(enemy.pos, r.center)
            if math.abs(d - radius) >= enemy.radius then
                goto __continue13
            end
            r.hit = true
            local amount = clamp(
                math.floor(____exports.RING_MAX_DAMAGE * (1 - d / RING_MAX_RADIUS) + 0.5),
                ____exports.RING_MIN_DAMAGE,
                ____exports.RING_MAX_DAMAGE
            )
            self.world:damage(enemy, amount, {kind = "sonic", source = self.owner})
            if not enemy.alive then
                return
            end
        end
        ::__continue13::
    end
end
function SonicAbility.prototype.renderOverlay(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.rings == 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    ctx.strokeStyle = "#c8d0ff"
    ctx.lineCap = "round"
    for ____, r in ipairs(self.rings) do
        do
            if now < r.born then
                goto __continue20
            end
            local radius = self:radiusOf(r, now)
            if radius > RING_MAX_RADIUS then
                goto __continue20
            end
            local u = (radius - RING_START_RADIUS) / (RING_MAX_RADIUS - RING_START_RADIUS)
            ctx.globalAlpha = fade * 0.8 * dm.pow(1 - u, 0.9)
            ctx.lineWidth = 2.2 - u * 0.8
            drawDashedRing(
                ctx,
                r.center.x,
                r.center.y,
                radius,
                r.phase
            )
        end
        ::__continue20::
    end
    ctx:restore()
end
function ____exports.drawSonicPortrait(ctx, cx, cy, r, color)
    ctx:save()
    ctx.strokeStyle = "#c8d0ff"
    ctx.lineCap = "round"
    local radii = {1.3, 1.65, 2, 2.35}
    __TS__ArrayForEach(
        radii,
        function(____, k, i)
            ctx.globalAlpha = 0.85 - i * 0.18
            ctx.lineWidth = 2.6 - i * 0.4
            drawDashedRing(
                ctx,
                cx,
                cy,
                r * k,
                0.3 + i * 0.47
            )
        end
    )
    ctx:restore()
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.sonicDef = {
    id = "sonic",
    nameEn = "SONIC BALL",
    ruleValues = {
        pulseInterval = ____exports.PULSE_INTERVAL,
        ringsPerPulse = ____exports.RINGS_PER_PULSE,
        ringReach = ____exports.RING_REACH,
        ringMinDamage = ____exports.RING_MIN_DAMAGE,
        ringMaxDamage = ____exports.RING_MAX_DAMAGE
    },
    palette = {ball = "#2060f8", text = "#ffffff", accent = "#2f6ff0"},
    mirrorPalette = {ball = "#1e3a8a", text = "#dbeafe", accent = "#60a5fa"},
    create = function(w, b) return __TS__New(____exports.SonicAbility, w, b) end,
    drawPortrait = ____exports.drawSonicPortrait
}
return ____exports
