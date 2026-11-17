-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawZone, drawPellet, drawRimSpecks, ZONE_FADE, ZONE_POP, CORE_RADIUS, RIM_SPECKS
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local cube = ____vec.cube
local damp = ____vec.damp
local distSq = ____vec.distSq
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
-- Texture positions are fractions of the pit radius. One shared pattern
-- gives the field a visible edge without allocating particles at landing.
local grains = {
    {-0.71, -0.35}, {0.35, -0.61}, {0.75, 0.18}, {-0.22, 0.61},
    {0.42, 0.42}, {-0.33, -0.14}, {0.17, 0.07}, {-0.73, 0.36},
    {0.08, -0.86}, {-0.88, 0.03}, {0.05, 0.82}, {0.61, -0.38}
}
function drawZone(ctx, z, presence)
    local pop = math.min(1, z.age / ZONE_POP)
    local scale = 1 - cube(1 - pop) + dm.sin(pop * math.pi) * 0.06
    local dying = clamp((z.age - ____exports.ZONE_DURATION) / ZONE_FADE, 0, 1)
    ctx.globalAlpha = presence * (1 - dying)
    local r = CORE_RADIUS * scale
    local x, y = z.pos.x, z.pos.y
    ctx:disc(x, y, r, dying > 0.5 and 0x6e582b or 0xa99432)
    ctx:disc(x, y, r * 0.70, dying > 0.5 and 0x755426 or 0xc3a33a)
    for i, grain in ipairs(grains) do
        ctx:disc(x + grain[1]*r, y + grain[2]*r, 2.2*scale,
                 i % 3 == 0 and 0x87702c or 0xe8c45a)
    end
end
function drawPellet(ctx, x, y, size, spin)
    local r = size * 0.5
    ctx.fillStyle = "#d9c21e"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "#f0d030"
    do
        local i = 0
        while i < 4 do
            local a = spin + i * math.pi / 2
            ctx:beginPath()
            ctx:arc(
                x + dm.cos(a) * r * 0.55,
                y + dm.sin(a) * r * 0.55,
                r * 0.5,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx.fillStyle = "#a39a1a"
    ctx:beginPath()
    ctx:arc(
        x + dm.cos(spin + 0.8) * r * 0.3,
        y + dm.sin(spin + 0.8) * r * 0.3,
        r * 0.22,
        0,
        math.pi * 2
    )
    ctx:fill()
end
function drawRimSpecks(ctx, cx, cy, r)
    ctx:save()
    ctx.fillStyle = "#e8891a"
    for ____, ____value in ipairs(RIM_SPECKS) do
        local a = ____value[1]
        local size = ____value[2]
        local rr = r - size - 1.5
        ctx:beginPath()
        ctx:arc(
            cx + dm.cos(a) * rr,
            cy + dm.sin(a) * rr,
            size * (r / BALL_RADIUS),
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
--- Time between throws, also the delay before the first one (s).
____exports.THROW_INTERVAL = 2.5
local PELLET_FLIGHT = 0.45
--- Max random offset added to the predicted landing point.
local AIM_SCATTER = BALL_RADIUS * 1.5
____exports.ZONE_RADIUS = BALL_RADIUS * 2.5
--- Live time of a zone after landing (s).
____exports.ZONE_DURATION = 2.2
ZONE_FADE = 0.3
ZONE_POP = 0.25
____exports.MAX_ZONES = 2
____exports.SLOW_FACTOR = 0.2
--- Status durations re-applied every step while sunk.
local STATUS_REFRESH = 0.1
____exports.SAND_DAMAGE = 2
____exports.SAND_TICK = 0.3
local SINK_SCALE = 0.55
local SINK_RATE = 3
local RISE_RATE = 6
local PELLET_SIZE = BALL_RADIUS * 0.5
local PELLET_ARC = BALL_RADIUS * 0.8
local SMALL = 0.000001
CORE_RADIUS = BALL_RADIUS * 2.3
RIM_SPECKS = {
    {0.4, 2.2},
    {1.5, 1.6},
    {2.7, 2.4},
    {3.6, 1.7},
    {4.9, 2.1},
    {5.7, 1.5}
}
--- 流沙 (QUICKSAND BALL) — every few seconds lobs a clump of sand ahead of
-- where the enemy is going. It bursts into a quicksand pit: a ball caught in
-- it sinks, crawls at a fraction of its speed, can't attack and keeps losing
-- HP until it drags itself out.
____exports.QuicksandAbility = __TS__Class()
local QuicksandAbility = ____exports.QuicksandAbility
QuicksandAbility.name = "QuicksandAbility"
__TS__ClassExtends(QuicksandAbility, Ability)
function QuicksandAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.pellets = {}
    self.zones = {}
    self.timer = ____exports.THROW_INTERVAL
    self.sandCd = 0
end
function QuicksandAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.THROW_INTERVAL
            self:throwPellet()
        end
    end
    for ____, p in ipairs(self.pellets) do
        p.t = p.t + dt
    end
    for ____, p in ipairs(self.pellets) do
        if p.t >= PELLET_FLIGHT then
            self:land(p.to)
        end
    end
    self.pellets = __TS__ArrayFilter(
        self.pellets,
        function(____, p) return p.t < PELLET_FLIGHT end
    )
    for ____, z in ipairs(self.zones) do
        z.age = z.age + dt
    end
    self.zones = __TS__ArrayFilter(
        self.zones,
        function(____, z) return z.age < ____exports.ZONE_DURATION + ZONE_FADE end
    )
    self:sink(dt)
end
function QuicksandAbility.prototype.throwPellet(self)
    local rng = self.world.rng
    local s = self.world.size
    local aim = predictPosition(self.enemy, PELLET_FLIGHT, s)
    local a = rng:range(0, math.pi * 2)
    local off = rng:range(0, AIM_SCATTER)
    local m = BALL_RADIUS
    local to = {
        x = clamp(
            aim.x + dm.cos(a) * off,
            m,
            s - m
        ),
        y = clamp(
            aim.y + dm.sin(a) * off,
            m,
            s - m
        )
    }
    local ____self_pellets_0 = self.pellets
    ____self_pellets_0[#____self_pellets_0 + 1] = {from = {x = self.owner.pos.x, y = self.owner.pos.y}, to = to, t = 0}
    self.world:sound("throw", 0.6, 0.8)
end
function QuicksandAbility.prototype.land(self, at)
    if #self.zones >= ____exports.MAX_ZONES then
        table.remove(self.zones, 1)
    end
    local ____self_zones_1 = self.zones
    ____self_zones_1[#____self_zones_1 + 1] = {
        pos = {x = at.x, y = at.y},
        age = 0
    }
    self.world:sound("place", 0.7, 0.6)
    self.world.effects:burst(at, {
        count = 14,
        color = {"#d9c21e", "#f0d030", "#a39a1a"},
        speed = {60, 200},
        size = {1.5, 3.5},
        life = {0.25, 0.5},
        front = false
    })
end
function QuicksandAbility.prototype.sink(self, dt)
    local e = self.enemy
    self.sandCd = self.sandCd - dt
    local sunk = false
    if e.alive and self.world.combatActive then
        for ____, z in ipairs(self.zones) do
            do
                if z.age >= ____exports.ZONE_DURATION then
                    goto __continue20
                end
                if distSq(e.pos, z.pos) <= ____exports.ZONE_RADIUS * ____exports.ZONE_RADIUS then
                    sunk = true
                    break
                end
            end
            ::__continue20::
        end
    end
    if sunk then
        e:applySlow(____exports.SLOW_FACTOR, STATUS_REFRESH)
        e:applyDisarm(STATUS_REFRESH)
        if self.sandCd <= SMALL then
            self.sandCd = (self.sandCd > -dt and self.sandCd or 0) + ____exports.SAND_TICK
            self.world:damage(e, ____exports.SAND_DAMAGE, {kind = "sand", source = self.owner, at = e.pos})
        end
        e.drawScale = e.drawScale + (SINK_SCALE - e.drawScale) * damp(SINK_RATE, dt)
    elseif e.drawScale ~= 1 then
        e.drawScale = e.drawScale + (1 - e.drawScale) * damp(RISE_RATE, dt)
        if math.abs(1 - e.drawScale) < 0.005 then
            e.drawScale = 1
        end
    end
end
function QuicksandAbility.prototype.onOwnerDamaged(self, _amount, _opts)
    if self.owner.hp <= 0 then
        self.enemy.drawScale = 1
    end
end
function QuicksandAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.zones == 0 then
        return
    end
    ctx:save()
    for ____, z in ipairs(self.zones) do
        drawZone(ctx, z, fade)
    end
    ctx:restore()
end
function QuicksandAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    drawRimSpecks(ctx, o.pos.x, o.pos.y, o.radius * o.drawScale)
end
function QuicksandAbility.prototype.renderFront(self, ctx)
    if self.presence <= 0 or #self.pellets == 0 then
        return
    end
    ctx:save()
    for ____, p in ipairs(self.pellets) do
        local u = p.t / PELLET_FLIGHT
        local x = p.from.x + (p.to.x - p.from.x) * u
        local y = p.from.y + (p.to.y - p.from.y) * u - dm.sin(u * math.pi) * PELLET_ARC
        drawPellet(
            ctx,
            x,
            y,
            PELLET_SIZE * (1 + 0.15 * dm.sin(u * math.pi)),
            u * 6
        )
    end
    ctx:restore()
end
function ____exports.drawQuicksandPortrait(ctx, cx, cy, r, color)
    local k = r / BALL_RADIUS
    local zone = {pos = {x = cx + r * 1.15, y = cy + r * 1.2}, age = ZONE_POP}
    ctx:save()
    ctx:translate(zone.pos.x, zone.pos.y)
    ctx:scale(k * 0.45, k * 0.45)
    ctx:translate(-zone.pos.x, -zone.pos.y)
    drawZone(ctx, zone, 1)
    ctx:restore()
    drawPellet(
        ctx,
        cx + r * 0.9,
        cy - r * 1.55,
        r * 0.5,
        0.6
    )
    local bx = cx - r * 0.55
    local by = cy - r * 0.2
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        bx,
        by,
        r * 0.95,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawRimSpecks(ctx, bx, by, r * 0.95)
end
____exports.quicksandDef = {
    id = "quicksand",
    nameEn = "QUICKSAND BALL",
    ruleValues = {
        throwInterval = ____exports.THROW_INTERVAL,
        zoneDuration = ____exports.ZONE_DURATION,
        maxZones = ____exports.MAX_ZONES,
        slowPercent = math.floor(____exports.SLOW_FACTOR * 100 + 0.5),
        sandTick = ____exports.SAND_TICK,
        sandDamage = ____exports.SAND_DAMAGE
    },
    palette = {ball = "#ffca20", text = "#ffffff", accent = "#f0c020"},
    mirrorPalette = {ball = "#a16207", text = "#fef9c3", accent = "#d97706"},
    create = function(w, b) return __TS__New(____exports.QuicksandAbility, w, b) end,
    drawPortrait = ____exports.drawQuicksandPortrait
}
return ____exports
