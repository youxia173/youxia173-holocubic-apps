-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local damp = ____vec.damp
local distSq = ____vec.distSq
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local roundRectPath = ____draw.roundRectPath
function ____exports.drawDrill(ctx, cx, cy, angle, r, spin)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local blockStart = r * 0.55
    local blockEnd = r * 1.55
    local tip = r * 2.7
    local halfW = r * 0.5
    ctx.fillStyle = "#1e2228"
    roundRectPath(
        ctx,
        blockStart,
        -halfW,
        blockEnd - blockStart,
        halfW * 2,
        2
    )
    ctx:fill()
    ctx.strokeStyle = "#f8fafc"
    ctx.lineWidth = 1.5
    ctx:stroke()
    ctx.fillStyle = "#000"
    ctx:fillRect(blockStart, -halfW, r * 0.14, halfW * 2)
    ctx.fillStyle = "#f8fafc"
    for ____, s in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:moveTo(blockEnd - r * 0.25, s * halfW)
        ctx:lineTo(blockEnd, s * (halfW + r * 0.22))
        ctx:lineTo(blockEnd, s * halfW)
        ctx:closePath()
        ctx:fill()
    end
    local baseHalf = r * 0.45
    ctx.fillStyle = "#4b5563"
    ctx:beginPath()
    ctx:moveTo(blockEnd, -baseHalf)
    ctx:lineTo(tip, 0)
    ctx:lineTo(blockEnd, baseHalf)
    ctx:closePath()
    ctx:fill()
    ctx.strokeStyle = "#f8fafc"
    ctx.lineWidth = 1.2
    ctx:stroke()
    ctx:save()
    ctx:clip()
    ctx.strokeStyle = "rgba(248,250,252,0.85)"
    ctx.lineWidth = 1
    ctx:beginPath()
    local pitch = r * 0.28
    local phase = spin * r * 0.05 % pitch
    do
        local x = blockEnd - pitch + phase
        while x < tip do
            ctx:moveTo(x, -baseHalf)
            ctx:lineTo(x + pitch * 0.9, baseHalf)
            x = x + pitch
        end
    end
    ctx:stroke()
    ctx:restore()
    ctx.strokeStyle = "#f8fafc"
    ctx:beginPath()
    ctx:arc(
        tip - r * 0.08,
        0,
        r * 0.07,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
--- Distance from the ball centre to the drill tip.
local TIP_REACH = BALL_RADIUS * 2.7
--- The bit can't reach anything hugging the ball closer than this (centre distance).
local MIN_RANGE = BALL_RADIUS * 2.2
--- Centre distance at which a drilled enemy is held.
local HOLD_DISTANCE = BALL_RADIUS * 3.3
____exports.DRILL_TICKS = 7
____exports.DRILL_DAMAGE = 2
local TICK_INTERVAL = 0.12
--- Cooldown measured from the start of an episode (s).
____exports.DRILL_COOLDOWN = 1.6
local INITIAL_COOLDOWN = 1.3
--- Both balls creep along the drill axis while grinding.
local DRIFT_SPEED = 140
--- 电钻 — a drill bit that always points at the enemy. When the tip sinks
-- into the enemy it bites in: both balls lock together while the drill
-- grinds a burst of quick hits, then both carry on along their own courses.
____exports.DrillAbility = __TS__Class()
local DrillAbility = ____exports.DrillAbility
DrillAbility.name = "DrillAbility"
__TS__ClassExtends(DrillAbility, Ability)
function DrillAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.angle = 0
    self.cooldown = INITIAL_COOLDOWN
    self.episode = nil
    self.spin = 0
end
function DrillAbility.prototype.update(self, dt)
    local e = self.enemy
    local o = self.owner
    if self.episode then
        self:grind(self.episode, dt)
        return
    end
    if self.world.combatActive then
        local target = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
        self.angle = lerpAngle(
            self.angle,
            target,
            damp(30, dt)
        )
    end
    self.cooldown = math.max(0, self.cooldown - dt)
    if self.cooldown > 0 or o.disarmed or not self.world.combatActive or not e.alive then
        return
    end
    if distSq(e.pos, o.pos) < MIN_RANGE * MIN_RANGE then
        return
    end
    local tip = self.tip
    if distSq(tip, e.pos) >= e.radius * e.radius then
        return
    end
    self:start(e)
end
function DrillAbility.prototype.start(self, target)
    local o = self.owner
    o.pinned = true
    local holding = not target.pinned
    if holding then
        target.attachedTo = o
    end
    self.episode = {
        target = target,
        axis = {
            x = dm.cos(self.angle),
            y = dm.sin(self.angle)
        },
        ticksLeft = ____exports.DRILL_TICKS,
        tickTimer = 0,
        holding = holding,
        resume = {x = target.vel.x, y = target.vel.y},
        ownResume = {x = o.vel.x, y = o.vel.y}
    }
    self.cooldown = ____exports.DRILL_COOLDOWN
end
function DrillAbility.prototype.grind(self, ep, dt)
    local o = self.owner
    local t = ep.target
    self.spin = self.spin + dt * 30
    if not t.alive or not self.world.combatActive then
        self:finish(ep)
        return
    end
    local s = self.world.size
    if not ep.holding or t.pinned then
        o.vel = {x = 0, y = 0}
    else
        local r = o.radius
        o.pos.x = clamp(o.pos.x + ep.axis.x * DRIFT_SPEED * dt, r, s - r)
        o.pos.y = clamp(o.pos.y + ep.axis.y * DRIFT_SPEED * dt, r, s - r)
        o.vel = {x = ep.axis.x * DRIFT_SPEED, y = ep.axis.y * DRIFT_SPEED}
        t.pos.x = clamp(o.pos.x + ep.axis.x * HOLD_DISTANCE, t.radius, s - t.radius)
        t.pos.y = clamp(o.pos.y + ep.axis.y * HOLD_DISTANCE, t.radius, s - t.radius)
        t.vel = {x = o.vel.x, y = o.vel.y}
    end
    self.angle = dm.atan2(t.pos.y - o.pos.y, t.pos.x - o.pos.x)
    ep.tickTimer = ep.tickTimer - dt
    if ep.tickTimer > 0 then
        return
    end
    ep.tickTimer = ep.tickTimer + TICK_INTERVAL
    ep.ticksLeft = ep.ticksLeft - 1
    local last = ep.ticksLeft == 0
    self.world:damage(t, ____exports.DRILL_DAMAGE, {kind = "drill", source = o, at = self.tip, shake = 1.5})
    if last or not t.alive then
        self:finish(ep)
    end
end
function DrillAbility.prototype.finish(self, ep)
    local o = self.owner
    o.pinned = false
    local t = ep.target
    if t.attachedTo == o then
        t.attachedTo = nil
    end
    if ep.holding and t.movable then
        t.vel = {x = ep.resume.x, y = ep.resume.y}
    end
    o.vel = {x = ep.ownResume.x, y = ep.ownResume.y}
    self.episode = nil
end
function DrillAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    ____exports.drawDrill(
        ctx,
        o.pos.x,
        o.pos.y,
        self.angle,
        o.radius,
        self.spin
    )
end
__TS__SetDescriptor(
    DrillAbility.prototype,
    "tip",
    {get = function(self)
        local o = self.owner.pos
        return {
            x = o.x + dm.cos(self.angle) * TIP_REACH,
            y = o.y + dm.sin(self.angle) * TIP_REACH
        }
    end},
    true
)
function ____exports.drawDrillPortrait(ctx, cx, cy, r, color)
    local x = cx - r * 0.9
    local y = cy + r * 0.5
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawDrill(
        ctx,
        x,
        y,
        -0.45,
        r,
        0
    )
end
____exports.drillDef = {
    id = "drill",
    nameEn = "DRILL",
    ruleValues = {drillTicks = ____exports.DRILL_TICKS, drillDamage = ____exports.DRILL_DAMAGE, drillCooldown = ____exports.DRILL_COOLDOWN},
    palette = {ball = "#2c5460", text = "#ffffff", accent = "#4a8798"},
    mirrorPalette = {ball = "#134e4a", text = "#ccfbf1", accent = "#14b8a6"},
    create = function(w, b) return __TS__New(____exports.DrillAbility, w, b) end,
    drawPortrait = ____exports.drawDrillPortrait
}
return ____exports
