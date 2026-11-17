-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__StringStartsWith = ____lualib.__TS__StringStartsWith
local __TS__StringSplit = ____lualib.__TS__StringSplit
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__ParseInt = ____lualib.__TS__ParseInt
local __TS__NumberIsNaN = ____lualib.__TS__NumberIsNaN
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__Number = ____lualib.__TS__Number
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawSpikes, drawGoo, mixHex, parseHex, SPIKES, SPIKE_REACH
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
function drawSpikes(ctx, x, y, r, rot, color)
    ctx:save()
    ctx.strokeStyle = color
    ctx.lineWidth = math.max(1.2, r * 0.07)
    ctx.lineCap = "round"
    local dotR = math.max(1.5, r * 0.11)
    local reach = r * SPIKE_REACH
    do
        local i = 0
        while i < SPIKES do
            local a = rot + i / SPIKES * math.pi * 2
            local c = dm.cos(a)
            local s = dm.sin(a)
            ctx:beginPath()
            ctx:moveTo(x + c * r * 0.7, y + s * r * 0.7)
            ctx:lineTo(x + c * (reach - dotR * 0.6), y + s * (reach - dotR * 0.6))
            ctx:stroke()
            i = i + 1
        end
    end
    ctx.fillStyle = "#fef08a"
    do
        local i = 0
        while i < SPIKES do
            local a = rot + i / SPIKES * math.pi * 2
            ctx:beginPath()
            ctx:arc(
                x + dm.cos(a) * reach,
                y + dm.sin(a) * reach,
                dotR,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx:restore()
end
function drawGoo(ctx, x, y, r, level, color, t)
    local top = y + r - level * r * 2
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:clip()
    ctx.globalAlpha = ctx.globalAlpha * 0.9
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:moveTo(x - r, y + r)
    do
        local dx = -r
        while dx <= r do
            ctx:lineTo(
                x + dx,
                top + dm.sin(dx * 0.28 + t * 5) * 1.8
            )
            dx = dx + 3
        end
    end
    ctx:lineTo(x + r, y + r)
    ctx:closePath()
    ctx:fill()
    ctx.fillStyle = "rgba(255,255,255,0.35)"
    do
        local i = 0
        while i < 4 do
            local u = (t * 0.8 + i * 0.27) % 1
            local bx = x + (-0.5 + i * 0.33) * r
            local by = y + r - u * level * r * 2
            ctx:beginPath()
            ctx:arc(
                bx,
                by,
                1.2 + (1 - u) * 1.2,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx:restore()
    ctx:save()
    ctx.fillStyle = color
    do
        local i = 0
        while i < 3 do
            local fx = -0.4 + i * 0.4
            local dx = x + fx * r
            local baseY = y + math.sqrt(math.max(
                0,
                r * r - sq(fx * r)
            )) - 2
            local cycle = (t * 0.9 + i * 0.37) % 1
            local len = 3 + 7 * math.min(1, cycle / 0.7)
            ctx:beginPath()
            ctx:moveTo(dx - 2.5, baseY)
            ctx:quadraticCurveTo(dx, baseY + len * 1.4, dx + 2.5, baseY)
            ctx:fill()
            if cycle > 0.7 then
                local fall = (cycle - 0.7) / 0.3
                ctx:save()
                ctx.globalAlpha = ctx.globalAlpha * (1 - fall)
                ctx:beginPath()
                ctx:arc(
                    dx,
                    baseY + len + fall * 16,
                    2,
                    0,
                    math.pi * 2
                )
                ctx:fill()
                ctx:restore()
            end
            i = i + 1
        end
    end
    ctx:restore()
end
function mixHex(a, b, t)
    local pa = parseHex(a)
    local pb = parseHex(b)
    local function ch(i)
        return math.floor(pa[i + 1] + (pb[i + 1] - pa[i + 1]) * t + 0.5)
    end
    return ((((("rgb(" .. tostring(ch(0))) .. ",") .. tostring(ch(1))) .. ",") .. tostring(ch(2))) .. ")"
end
function parseHex(c)
    local h = __TS__StringStartsWith(c, "#") and string.sub(c, 2) or c
    local full = #h == 3 and table.concat(
        __TS__ArrayMap(
            __TS__StringSplit(h, ""),
            function(____, d) return d .. d end
        ),
        ""
    ) or string.sub(h, 1, 6)
    local n = __TS__ParseInt(full, 16)
    if __TS__NumberIsNaN(n) then
        return {51, 221, 34}
    end
    return {(n) >> 16 & 255, (n) >> 8 & 255, n & 255}
end
--- Damage ticks per infection.
____exports.INFECTION_TICKS = 13
____exports.TICK_DAMAGE = 2
--- Seconds between infection ticks.
____exports.TICK_INTERVAL = 0.35
--- Delay from contact to the first tick (s).
____exports.FIRST_TICK = 0.25
--- After an infection runs out, the enemy can't be re-infected for this long (s).
____exports.REINFECT_COOLDOWN = 1
SPIKES = 12
SPIKE_REACH = 1.35
local SPIKE_SPIN = 0.35
--- Goo turns sickly olive/brown this long before the infection ends (s).
local WANING_TIME = 0.7
local GOO_LEVEL = 0.33
local GOO_RISE = 0.25
local GOO_DRAIN = 0.3
local WANING_COLOR = "#7a6420"
--- 病毒 — has no weapon at all. Merely touching the enemy infects it: the
-- infection deals a string of small ticks over a few seconds and can't be
-- stacked or refreshed. Once it runs its course, the enemy is briefly immune
-- before the virus can catch it again. Infection is passive, so it spreads
-- even while the virus is disarmed.
____exports.VirusAbility = __TS__Class()
local VirusAbility = ____exports.VirusAbility
VirusAbility.name = "VirusAbility"
__TS__ClassExtends(VirusAbility, Ability)
function VirusAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.infection = nil
    self.endedAt = -math.huge
end
function VirusAbility.prototype.onBallContact(self, c)
    local target = c.other
    if target ~= self.enemy or not self.world.combatActive or not target.alive or target.invulnerable then
        return
    end
    if self.infection or self.world.time - self.endedAt < ____exports.REINFECT_COOLDOWN then
        return
    end
    self.infection = {target = target, ticksLeft = ____exports.INFECTION_TICKS, timer = ____exports.FIRST_TICK, age = 0}
    self.world.effects:burst(c.point, {
        count = 12,
        color = {self.owner.color, "#fef9c3", "#84cc16"},
        speed = {60, 200},
        size = {2, 4},
        life = {0.25, 0.5}
    })
    self.world:sound("poison", 0.6, 0.8)
end
function VirusAbility.prototype.update(self, dt)
    local inf = self.infection
    if not inf then
        return
    end
    if not inf.target.alive then
        self["end"](self)
        return
    end
    inf.age = inf.age + dt
    inf.timer = inf.timer - dt
    while inf.timer <= 0 and inf.ticksLeft > 0 do
        inf.timer = inf.timer + ____exports.TICK_INTERVAL
        inf.ticksLeft = inf.ticksLeft - 1
        self.world:damage(inf.target, ____exports.TICK_DAMAGE, {kind = "virus", source = self.owner, at = inf.target.pos})
        if not inf.target.alive then
            break
        end
    end
    if inf.ticksLeft <= 0 or not inf.target.alive then
        self["end"](self)
    end
end
VirusAbility.prototype["end"] = function(self)
    self.infection = nil
    self.endedAt = self.world.time
end
function VirusAbility.prototype.remaining(self, inf)
    return inf.timer + (inf.ticksLeft - 1) * ____exports.TICK_INTERVAL
end
function VirusAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    drawSpikes(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        self.world.time * SPIKE_SPIN,
        o.color
    )
end
function VirusAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local inf = self.infection
    local e = self.enemy
    if not e.alive then
        return
    end
    local level
    local waning
    if inf then
        level = GOO_LEVEL * clamp(inf.age / GOO_RISE, 0, 1)
        waning = clamp(
            (WANING_TIME - self:remaining(inf)) / 0.25,
            0,
            1
        )
    else
        local k = (self.world.time - self.endedAt) / GOO_DRAIN
        if k >= 1 then
            return
        end
        level = GOO_LEVEL * (1 - k)
        waning = 1
    end
    if level <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade * e.opacity
    drawGoo(
        ctx,
        e.pos.x,
        e.pos.y,
        e.radius * e.drawScale,
        level,
        mixHex(self.owner.color, WANING_COLOR, waning),
        self.world.time
    )
    ctx:restore()
end
function ____exports.drawVirusPortrait(ctx, cx, cy, r, color)
    drawSpikes(
        ctx,
        cx,
        cy,
        r,
        0.13,
        color
    )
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
local function num(v)
    return __TS__Number(__TS__NumberToFixed(v, 2))
end
____exports.virusDef = {
    id = "virus",
    nameEn = "VIRUS",
    ruleValues = {
        tickInterval = ____exports.TICK_INTERVAL,
        tickDamage = ____exports.TICK_DAMAGE,
        infectionTicks = ____exports.INFECTION_TICKS,
        infectionDuration = num(____exports.INFECTION_TICKS * ____exports.TICK_INTERVAL),
        reinfectCooldown = ____exports.REINFECT_COOLDOWN
    },
    palette = {ball = "#33dd22", text = "#ffffff", accent = "#3ddc2a"},
    mirrorPalette = {ball = "#d946ef", text = "#ffffff", accent = "#e879f9"},
    create = function(w, b) return __TS__New(____exports.VirusAbility, w, b) end,
    drawPortrait = ____exports.drawVirusPortrait
}
return ____exports
