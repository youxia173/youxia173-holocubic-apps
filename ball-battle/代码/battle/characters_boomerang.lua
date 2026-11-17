-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local ARM_SHORT, ARM_LONG, THICKNESS
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
--- Amber V-shaped boomerang spinning about its centroid at (x, y). `scale`
-- multiplies the engine size (arms ≈1.2 ball radii, thickness ≈0.4).
function ____exports.drawBoomerang(ctx, x, y, angle, scale)
    local half = 0.95
    local a1 = ARM_SHORT * scale
    local a2 = ARM_LONG * scale
    local th = THICKNESS * scale
    local tip1 = {
        x = dm.cos(half) * a1,
        y = -dm.sin(half) * a1
    }
    local tip2 = {
        x = dm.cos(half) * a2,
        y = dm.sin(half) * a2
    }
    local shiftX = -(tip1.x + tip2.x) / 3
    local shiftY = -(tip1.y + tip2.y) / 3
    local function path()
        ctx:beginPath()
        ctx:moveTo(tip1.x + shiftX, tip1.y + shiftY)
        ctx:lineTo(shiftX, shiftY)
        ctx:lineTo(tip2.x + shiftX, tip2.y + shiftY)
    end
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    ctx.strokeStyle = "#c85a0a"
    ctx.lineWidth = th + 3 * scale
    path()
    ctx:stroke()
    ctx.strokeStyle = "#ffa726"
    ctx.lineWidth = th
    path()
    ctx:stroke()
    ctx:translate(-th * 0.2, 0)
    ctx.strokeStyle = "#ffd08a"
    ctx.lineWidth = th * 0.28
    path()
    ctx:stroke()
    ctx:restore()
end
local FIRST_THROW = 2.2
--- Idle time after each catch before the next throw (s).
____exports.THROW_COOLDOWN = 1.5
--- Flight time of one out-and-back throw (s).
____exports.FLIGHT_TIME = 1.3
____exports.BOOMERANG_DAMAGE = 10
--- Per-target cooldown so the outbound and the return pass can both hit.
local HIT_COOLDOWN = 0.3
--- Hit reach added to the enemy's radius, measured from the boomerang's centre.
local HIT_REACH = BALL_RADIUS * 0.8
local ORBIT_RADIUS = BALL_RADIUS * 1.4
--- Clockwise orbit speed while idle (rad/s): 1 rev/s.
local ORBIT_SPEED = math.pi * 2
--- Throw reach = distance to the enemy + this, clamped to [MIN_REACH, MAX_REACH].
local REACH_EXTRA = BALL_RADIUS * 2.5
local MIN_REACH = BALL_RADIUS * 4
local MAX_REACH = 450
--- Sideways bulge of the loop as a fraction of the reach.
local LOOP_WIDTH = 0.3
local SPIN_IDLE = math.pi * 2 * 2
local SPIN_THROWN = math.pi * 2 * 4.5
local TRAIL_TIME = 0.18
ARM_SHORT = BALL_RADIUS * 1.2
ARM_LONG = BALL_RADIUS * 1.35
THICKNESS = BALL_RADIUS * 0.4
--- 回旋镖 (Boomerang) — a single boomerang circles its owner. Every few
-- seconds it is hurled towards the enemy along an out-and-back loop that
-- returns to the (moving) owner, slicing through anything on the way; the
-- enemy can be hit both going out and coming back, and by the idle orbit.
____exports.BoomerangAbility = __TS__Class()
local BoomerangAbility = ____exports.BoomerangAbility
BoomerangAbility.name = "BoomerangAbility"
__TS__ClassExtends(BoomerangAbility, Ability)
function BoomerangAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.orbitAngle = -math.pi / 2
    self.spin = 0
    self.idleTimer = FIRST_THROW
    self.flight = nil
    self.hitCooldown = 0
    self.trail = {}
    self.pos = self:orbitPos()
end
function BoomerangAbility.prototype.update(self, dt)
    self.orbitAngle = self.orbitAngle + ORBIT_SPEED * dt
    self.spin = self.spin + (self.flight and SPIN_THROWN or SPIN_IDLE) * dt
    self.hitCooldown = math.max(0, self.hitCooldown - dt)
    if self.flight then
        local ____self_flight_0, ____t_1 = self.flight, "t"
        ____self_flight_0[____t_1] = ____self_flight_0[____t_1] + dt
        if self.flight.t >= ____exports.FLIGHT_TIME then
            self.flight = nil
            self.idleTimer = ____exports.THROW_COOLDOWN
            self.world:sound("whoosh", 0.3, 1.4)
        end
    elseif self.world.combatActive and not self.owner.disarmed then
        self.idleTimer = self.idleTimer - dt
        if self.idleTimer <= 0 and self.enemy.alive then
            self:throw()
        end
    end
    self.pos = self.flight and self:flightPos(self.flight) or self:orbitPos()
    if self.flight then
        local ____self_trail_2 = self.trail
        ____self_trail_2[#____self_trail_2 + 1] = {x = self.pos.x, y = self.pos.y, time = self.world.time}
    end
    self.trail = __TS__ArrayFilter(
        self.trail,
        function(____, p) return self.world.time - p.time < TRAIL_TIME end
    )
    self:collide()
end
function BoomerangAbility.prototype.throw(self)
    local o = self.owner.pos
    local e = self.enemy.pos
    local dx = e.x - o.x
    local dy = e.y - o.y
    local d = dm.hypot(dx, dy)
    local dir = d > 0.000001 and ({x = dx / d, y = dy / d}) or ({x = 1, y = 0})
    self.flight = {
        dir = dir,
        reach = clamp(d + REACH_EXTRA, MIN_REACH, MAX_REACH),
        side = self.world.rng:sign(),
        t = 0
    }
    self.world:sound("throw", 0.7, 0.8)
end
function BoomerangAbility.prototype.orbitPos(self)
    local o = self.owner.pos
    return {
        x = o.x + dm.cos(self.orbitAngle) * ORBIT_RADIUS,
        y = o.y + dm.sin(self.orbitAngle) * ORBIT_RADIUS
    }
end
function BoomerangAbility.prototype.flightPos(self, f)
    local o = self.owner.pos
    local ph = math.pi * f.t / ____exports.FLIGHT_TIME
    local out = f.reach * dm.sin(ph)
    local lateral = LOOP_WIDTH * f.reach * f.side * dm.sin(2 * ph)
    local w = sq(dm.cos(ph))
    local orbit = self:orbitPos()
    return {x = o.x + f.dir.x * out - f.dir.y * lateral + (orbit.x - o.x) * w, y = o.y + f.dir.y * out + f.dir.x * lateral + (orbit.y - o.y) * w}
end
function BoomerangAbility.prototype.collide(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive or self.hitCooldown > 0 then
        return
    end
    if not self.flight and self.owner.disarmed then
        return
    end
    local reach = e.radius + HIT_REACH
    local dx = e.pos.x - self.pos.x
    local dy = e.pos.y - self.pos.y
    if dx * dx + dy * dy >= reach * reach then
        return
    end
    local d = dm.hypot(dx, dy) or 1
    local at = {x = e.pos.x - dx / d * e.radius, y = e.pos.y - dy / d * e.radius}
    self.hitCooldown = HIT_COOLDOWN
    self.world:damage(e, ____exports.BOOMERANG_DAMAGE, {kind = "boomerang", source = self.owner, at = at, shake = 3})
end
function BoomerangAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    local now = self.world.time
    local pts = __TS__ArrayFilter(
        self.trail,
        function(____, p) return now - p.time < TRAIL_TIME end
    )
    if #pts > 1 then
        ctx.lineCap = "round"
        ctx.strokeStyle = "#ff8a1f"
        do
            local i = 1
            while i < #pts do
                local age = (now - pts[i + 1].time) / TRAIL_TIME
                ctx.globalAlpha = fade * 0.28 * (1 - age)
                ctx.lineWidth = THICKNESS * (1.4 - age)
                ctx:beginPath()
                ctx:moveTo(pts[i].x, pts[i].y)
                ctx:lineTo(pts[i + 1].x, pts[i + 1].y)
                ctx:stroke()
                i = i + 1
            end
        end
        ctx.globalAlpha = fade
    end
    ____exports.drawBoomerang(
        ctx,
        self.pos.x,
        self.pos.y,
        self.spin,
        1
    )
    ctx:restore()
end
function ____exports.drawBoomerangPortrait(ctx, cx, cy, r, color)
    local s = r / BALL_RADIUS
    ctx:save()
    ctx.strokeStyle = "rgba(255,138,31,0.35)"
    ctx.lineWidth = 2
    ctx:setLineDash({5, 6})
    ctx:beginPath()
    local reach = r * 2.3
    do
        local i = 0
        while i <= 40 do
            local ph = math.pi * i / 40
            local out = reach * dm.sin(ph)
            local lat = LOOP_WIDTH * reach * dm.sin(2 * ph) * 1.4
            local px = cx + out * dm.cos(-0.5) - lat * dm.sin(-0.5)
            local py = cy + out * dm.sin(-0.5) + lat * dm.cos(-0.5)
            if i == 0 then
                ctx:moveTo(px, py)
            else
                ctx:lineTo(px, py)
            end
            i = i + 1
        end
    end
    ctx:stroke()
    ctx:restore()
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
    ____exports.drawBoomerang(
        ctx,
        cx + r * 1.5,
        cy - r * 1.15,
        0.6,
        s * 0.8
    )
end
____exports.boomerangDef = {
    id = "boomerang",
    nameEn = "BOOMERANG",
    ruleValues = {throwCooldown = ____exports.THROW_COOLDOWN, flightTime = ____exports.FLIGHT_TIME, boomerangDamage = ____exports.BOOMERANG_DAMAGE},
    palette = {ball = "#ff9a1f", text = "#ffffff", accent = "#ff8a1f"},
    mirrorPalette = {ball = "#c2410c", text = "#ffedd5", accent = "#f97316"},
    create = function(w, b) return __TS__New(____exports.BoomerangAbility, w, b) end,
    drawPortrait = ____exports.drawBoomerangPortrait
}
return ____exports
