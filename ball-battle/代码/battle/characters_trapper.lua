-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawCrossedDaggers, BARBS
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
function ____exports.drawTrapRing(ctx, x, y, r, time)
    ctx:save()
    ctx.fillStyle = "rgba(168,85,247,0.07)"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = "rgba(192,132,252,0.85)"
    ctx.lineWidth = 1.6
    ctx:setLineDash({5, 4})
    ctx.lineDashOffset = -time * 8
    ctx:stroke()
    ctx:setLineDash({})
    ctx.fillStyle = "#c084fc"
    do
        local i = 0
        while i < BARBS do
            local a = i / BARBS * math.pi * 2
            local px = x + dm.cos(a) * r
            local py = y + dm.sin(a) * r
            local tx = -dm.sin(a)
            local ty = dm.cos(a)
            local s = math.max(2, r * 0.07)
            ctx:beginPath()
            ctx:moveTo(px + tx * s * 1.4, py + ty * s * 1.4)
            ctx:lineTo(
                px - tx * s * 0.6 + dm.cos(a) * s * 0.7,
                py - ty * s * 0.6 + dm.sin(a) * s * 0.7
            )
            ctx:lineTo(
                px - tx * s * 0.6 - dm.cos(a) * s * 0.7,
                py - ty * s * 0.6 - dm.sin(a) * s * 0.7
            )
            ctx:closePath()
            ctx:fill()
            i = i + 1
        end
    end
    local k = math.max(2.5, r * 0.08)
    ctx.strokeStyle = "rgba(216,180,254,0.8)"
    ctx.lineWidth = 1
    ctx:beginPath()
    ctx:moveTo(x, y - k)
    ctx:lineTo(x + k * 0.87, y + k * 0.5)
    ctx:lineTo(x - k * 0.87, y + k * 0.5)
    ctx:closePath()
    ctx:stroke()
    ctx:restore()
end
function drawCrossedDaggers(ctx, x, y, alpha)
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * alpha
    ctx.strokeStyle = "#f8fafc"
    ctx.lineWidth = 2
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(x - 6, y - 6)
    ctx:lineTo(x + 6, y + 6)
    ctx:moveTo(x + 6, y - 6)
    ctx:lineTo(x - 6, y + 6)
    ctx:stroke()
    ctx:restore()
end
local FIRST_CAST = 2.4
--- Time between casts (s).
____exports.CAST_INTERVAL = 4.5
____exports.TRAPS_PER_CAST = 3
local FLIGHT_TIME = 0.25
local EXPAND_TIME = 0.15
--- Lifetime after landing (s).
____exports.TRAP_LIFETIME = 3
____exports.TRAP_RADIUS = BALL_RADIUS * 2.05
--- Side of the triangle formed by the three traps.
local CLUSTER_SIDE = BALL_RADIUS * 5.4
local AIM_LEAD = 0.5
____exports.BOUNCE_DAMAGE = 1
--- Guard against double-counting one bounce across consecutive steps (s).
local BOUNCE_GUARD = 0.04
BARBS = 18
--- 陷阱师 — every few seconds throws three barbed cages, one right where the
-- enemy is heading. An enemy that ends up fully inside a cage is trapped:
-- it ricochets off the barbed rim, losing HP on every bounce, until the
-- cages vanish.
____exports.TrapperAbility = __TS__Class()
local TrapperAbility = ____exports.TrapperAbility
TrapperAbility.name = "TrapperAbility"
__TS__ClassExtends(TrapperAbility, Ability)
function TrapperAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.traps = {}
    self.timer = FIRST_CAST
end
function TrapperAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.CAST_INTERVAL
            self:cast()
        end
    end
    local now = self.world.time
    local e = self.enemy
    local kept = {}
    for ____, t in ipairs(self.traps) do
        do
            t.age = t.age + dt
            if t.age >= FLIGHT_TIME + ____exports.TRAP_LIFETIME then
                goto __continue5
            end
            kept[#kept + 1] = t
            if t.age < FLIGHT_TIME + EXPAND_TIME or not e.alive then
                goto __continue5
            end
            self:cage(t, e, now)
        end
        ::__continue5::
    end
    self.traps = kept
end
function TrapperAbility.prototype.cast(self)
    local rng = self.world.rng
    local s = self.world.size
    local margin = ____exports.TRAP_RADIUS * 0.6
    local aim = predictPosition(self.enemy, AIM_LEAD + FLIGHT_TIME, s)
    local rot = rng:range(0, math.pi * 2)
    local corners = {aim}
    for ____, k in ipairs({0, 1}) do
        local a = rot + k * (math.pi / 3)
        corners[#corners + 1] = {
            x = aim.x + dm.cos(a) * CLUSTER_SIDE,
            y = aim.y + dm.sin(a) * CLUSTER_SIDE
        }
    end
    for ____, c in ipairs(corners) do
        local ____self_traps_0 = self.traps
        ____self_traps_0[#____self_traps_0 + 1] = {
            from = {x = self.owner.pos.x, y = self.owner.pos.y},
            at = {
                x = clamp(c.x, margin, s - margin),
                y = clamp(c.y, margin, s - margin)
            },
            age = 0,
            caged = nil,
            lastBounce = -math.huge,
            flashAt = nil
        }
    end
    self.world:sound("throw", 0.5, 1.3)
end
function TrapperAbility.prototype.cage(self, t, e, now)
    local dx = e.pos.x - t.at.x
    local dy = e.pos.y - t.at.y
    local d = dm.hypot(dx, dy)
    local free = ____exports.TRAP_RADIUS - e.radius
    if not t.caged then
        if d > free or e.pinned then
            return
        end
        t.caged = e
        self.world:sound("place", 0.5, 0.6)
    end
    if e.pinned or d <= free then
        return
    end
    local nx = dx / (d or 1)
    local ny = dy / (d or 1)
    e.pos.x = t.at.x + nx * free
    e.pos.y = t.at.y + ny * free
    local vn = e.vel.x * nx + e.vel.y * ny
    if vn <= 0 then
        return
    end
    local ____e_vel_1, ____x_2 = e.vel, "x"
    ____e_vel_1[____x_2] = ____e_vel_1[____x_2] - 2 * vn * nx
    local ____e_vel_3, ____y_4 = e.vel, "y"
    ____e_vel_3[____y_4] = ____e_vel_3[____y_4] - 2 * vn * ny
    if now - t.lastBounce < BOUNCE_GUARD then
        return
    end
    t.lastBounce = now
    local rim = {x = t.at.x + nx * ____exports.TRAP_RADIUS, y = t.at.y + ny * ____exports.TRAP_RADIUS}
    t.flashAt = rim
    self.world:damage(e, ____exports.BOUNCE_DAMAGE, {kind = "trap", source = self.owner, at = rim})
end
function TrapperAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local now = self.world.time
    for ____, t in ipairs(self.traps) do
        ctx:save()
        ctx.globalAlpha = fade
        if t.age < FLIGHT_TIME then
            local u = t.age / FLIGHT_TIME
            local x = t.from.x + (t.at.x - t.from.x) * u
            local y = t.from.y + (t.at.y - t.from.y) * u
            ctx:setLineDash({3, 4})
            ctx.strokeStyle = "rgba(216,180,254,0.6)"
            ctx.lineWidth = 1.2
            ctx:beginPath()
            ctx:moveTo(t.from.x, t.from.y)
            ctx:lineTo(x, y)
            ctx:stroke()
            ctx:setLineDash({})
            ____exports.drawTrapRing(
                ctx,
                x,
                y,
                7,
                now
            )
        else
            local grow = clamp((t.age - FLIGHT_TIME) / EXPAND_TIME, 0, 1)
            ____exports.drawTrapRing(
                ctx,
                t.at.x,
                t.at.y,
                ____exports.TRAP_RADIUS * (0.15 + 0.85 * grow),
                now
            )
            if t.flashAt and now - t.lastBounce < 0.2 then
                drawCrossedDaggers(ctx, t.flashAt.x, t.flashAt.y, 1 - (now - t.lastBounce) / 0.2)
            end
        end
        ctx:restore()
    end
end
function ____exports.drawTrapperPortrait(ctx, cx, cy, r, color)
    ____exports.drawTrapRing(
        ctx,
        cx + r * 1,
        cy - r * 0.9,
        r * 1.2,
        0
    )
    ____exports.drawTrapRing(
        ctx,
        cx - r * 1.5,
        cy - r * 1.4,
        r * 0.8,
        0
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.3,
        cy + r * 0.8,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.trapperDef = {
    id = "trapper",
    nameEn = "TRAPPER",
    ruleValues = {castInterval = ____exports.CAST_INTERVAL, trapsPerCast = ____exports.TRAPS_PER_CAST, bounceDamage = ____exports.BOUNCE_DAMAGE, trapLifetime = ____exports.TRAP_LIFETIME},
    palette = {ball = "#a855f7", text = "#ffffff", accent = "#b26ef7"},
    mirrorPalette = {ball = "#6b21a8", text = "#f3e8ff", accent = "#d946ef"},
    create = function(w, b) return __TS__New(____exports.TrapperAbility, w, b) end,
    drawPortrait = ____exports.drawTrapperPortrait
}
return ____exports
