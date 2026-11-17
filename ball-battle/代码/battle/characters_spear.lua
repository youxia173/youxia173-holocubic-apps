-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__ArrayFrom = ____lualib.__TS__ArrayFrom
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawMotionTrail, TAIL_AT, TIP_AT, HEAD_LENGTH
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local damp = ____vec.damp
local distSq = ____vec.distSq
local len = ____vec.len
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local BASE_SPEED = ____constants.BASE_SPEED
function drawMotionTrail(ctx, pts, r, color, strength)
    ctx:save()
    ctx.fillStyle = color
    local n = #pts
    do
        local i = 0
        while i < n - 1 do
            local u = (i + 1) / n
            ctx.globalAlpha = 0.22 * u * strength
            ctx:beginPath()
            ctx:arc(
                pts[i + 1].x,
                pts[i + 1].y,
                r * (0.45 + 0.5 * u),
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx:restore()
end
--- The lance centred on (cx, cy), pointing along `angle`, sized for a ball of radius `r`.
function ____exports.drawLance(ctx, cx, cy, angle, r)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local tail = TAIL_AT * r
    local tip = TIP_AT * r
    local headBase = tip - HEAD_LENGTH * r
    local shaftStart = tail + r * 0.2
    local half = r * 0.15
    ctx.fillStyle = "#dedbdd"
    ctx.strokeStyle = "#6b6b70"
    ctx.lineWidth = 1
    ctx:beginPath()
    ctx:moveTo(tail, 0)
    ctx:lineTo(shaftStart + 1, -half * 0.8)
    ctx:lineTo(shaftStart + 1, half * 0.8)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#9f6946"
    ctx:fillRect(shaftStart, -half, headBase - shaftStart, half)
    ctx.fillStyle = "#824c2d"
    ctx:fillRect(shaftStart, 0, headBase - shaftStart, half)
    local gripA = -0.55 * r
    local gripB = 0.35 * r
    ctx.fillStyle = "#6e3f22"
    ctx:fillRect(gripA, -half, gripB - gripA, half * 2)
    ctx:save()
    ctx:beginPath()
    ctx:rect(gripA, -half, gripB - gripA, half * 2)
    ctx:clip()
    ctx.strokeStyle = "#3d2312"
    ctx.lineWidth = 1
    ctx:beginPath()
    local pitch = r * 0.14
    do
        local x = gripA - half * 2
        while x < gripB + half * 2 do
            ctx:moveTo(x, -half)
            ctx:lineTo(x + half * 2, half)
            ctx:moveTo(x + half * 2, -half)
            ctx:lineTo(x, half)
            x = x + pitch
        end
    end
    ctx:stroke()
    ctx:restore()
    ctx.fillStyle = "#f08a24"
    for ____, at in ipairs({-0.95, 1.5, 2.08}) do
        ctx:fillRect(at * r, -half, r * 0.12, half * 2)
    end
    ctx.strokeStyle = "#4a2a14"
    ctx.lineWidth = 1
    ctx:strokeRect(shaftStart, -half, headBase - shaftStart, half * 2)
    local headHalf = r * 0.27
    ctx.fillStyle = "#9a979a"
    ctx:fillRect(headBase - r * 0.06, -half * 1.15, r * 0.1, half * 2.3)
    ctx.fillStyle = "#dedbdd"
    ctx.strokeStyle = "#6b6b70"
    ctx:beginPath()
    ctx:moveTo(headBase, -half * 0.9)
    ctx:lineTo(headBase + r * 0.14, -headHalf)
    ctx:lineTo(tip, 0)
    ctx:lineTo(headBase + r * 0.14, headHalf)
    ctx:lineTo(headBase, half * 0.9)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = "#a8a5a8"
    ctx:beginPath()
    ctx:moveTo(headBase + r * 0.06, 0)
    ctx:lineTo(tip - r * 0.08, 0)
    ctx:stroke()
    ctx:restore()
end
--- Speed multiplier gained per second of fight time.
____exports.SPEED_GROWTH = 0.05
____exports.MAX_GROWTH = 2.5
--- Damage = round(BASE_DAMAGE + DAMAGE_GROWTH × fight seconds).
____exports.BASE_DAMAGE = 9
____exports.DAMAGE_GROWTH = 0.3
--- Minimum gap between two hits on the same target (s).
____exports.SPEAR_COOLDOWN = 0.5
local KNOCK = 200
--- How quickly the lance swings round to follow the velocity (1/s).
local TURN_RATE = 14
TAIL_AT = -1.3
TIP_AT = 2.9
HEAD_LENGTH = 0.6
--- The hit segment starts at the rim, so the shaft inside the ball never stabs.
local HIT_START = 1
local HIT_SLACK = BALL_RADIUS * 0.15
--- Motion trail: kept this long, shown above this speed.
local TRAIL_TIME = 0.16
local TRAIL_MIN_SPEED = 450
--- 长矛 SPEAR — a long lance held along the direction of travel, tip
-- leading. Running the enemy through with the tip stabs and shoves it.
-- The ball keeps accelerating and the stabs keep getting heavier the longer
-- the fight lasts.
____exports.SpearAbility = __TS__Class()
local SpearAbility = ____exports.SpearAbility
SpearAbility.name = "SpearAbility"
__TS__ClassExtends(SpearAbility, Ability)
function SpearAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.cooldown = 0
    self.trail = {}
    self.angle = dm.atan2(owner.vel.y, owner.vel.x)
end
function SpearAbility.prototype.prePhysics(self)
    if not self.world.combatActive then
        return
    end
    self.owner.baseSpeed = BASE_SPEED * math.min(____exports.MAX_GROWTH, 1 + ____exports.SPEED_GROWTH * self.world.fightTime)
end
function SpearAbility.prototype.update(self, dt)
    local o = self.owner
    self.cooldown = math.max(0, self.cooldown - dt)
    if len(o.vel) > 1 then
        self.angle = lerpAngle(
            self.angle,
            dm.atan2(o.vel.y, o.vel.x),
            damp(TURN_RATE, dt)
        )
    end
    self:recordTrail()
    if self.cooldown > 0 or o.disarmed or not self.world.combatActive then
        return
    end
    local e = self.enemy
    if not e.alive then
        return
    end
    local R = o.radius
    local dx = dm.cos(self.angle)
    local dy = dm.sin(self.angle)
    local a = {x = o.pos.x + dx * HIT_START * R, y = o.pos.y + dy * HIT_START * R}
    local b = {x = o.pos.x + dx * TIP_AT * R, y = o.pos.y + dy * TIP_AT * R}
    local at = closestPointOnSegment(e.pos, a, b)
    local reach = e.radius + HIT_SLACK
    if distSq(at, e.pos) > reach * reach then
        return
    end
    self.cooldown = ____exports.SPEAR_COOLDOWN
    local dmg = self.stabDamage
    self.world:damage(
        e,
        dmg,
        {
            kind = "spear",
            source = o,
            at = at,
            knock = {x = dx * KNOCK, y = dy * KNOCK},
            shake = math.min(8, dmg / 2)
        }
    )
end
function SpearAbility.prototype.recordTrail(self)
    if self.world.headless then
        return
    end
    local now = self.world.time
    local ____self_trail_0 = self.trail
    ____self_trail_0[#____self_trail_0 + 1] = {x = self.owner.pos.x, y = self.owner.pos.y, t = now}
    while #self.trail > 0 and now - self.trail[1].t > TRAIL_TIME do
        table.remove(self.trail, 1)
    end
end
function SpearAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    local strength = clamp(
        (len(o.vel) - TRAIL_MIN_SPEED) / 200,
        0,
        1
    )
    if strength <= 0 or #self.trail < 2 then
        return
    end
    drawMotionTrail(
        ctx,
        self.trail,
        o.radius,
        o.color,
        strength
    )
end
function SpearAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    ____exports.drawLance(
        ctx,
        o.pos.x,
        o.pos.y,
        self.angle,
        o.radius
    )
end
__TS__SetDescriptor(
    SpearAbility.prototype,
    "stabDamage",
    {get = function(self)
        return math.floor(____exports.BASE_DAMAGE + ____exports.DAMAGE_GROWTH * self.world.fightTime + 0.5)
    end},
    true
)
function ____exports.drawSpearPortrait(ctx, cx, cy, r, color)
    local br = r * 0.8
    local x = cx - r * 0.75
    local y = cy + r * 0.75
    local angle = -math.pi / 4
    local ghosts = __TS__ArrayFrom(
        {length = 8},
        function(____, _, i)
            local back = (8 - i) * r * 0.13
            return {
                x = x - dm.cos(angle) * back,
                y = y - dm.sin(angle) * back
            }
        end
    )
    ghosts[#ghosts + 1] = {x = x, y = y}
    drawMotionTrail(
        ctx,
        ghosts,
        br,
        color,
        1
    )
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
    ____exports.drawLance(
        ctx,
        x,
        y,
        angle,
        br
    )
end
____exports.spearDef = {
    id = "spear",
    nameEn = "SPEAR",
    ruleValues = {spearCooldown = ____exports.SPEAR_COOLDOWN, baseDamage = ____exports.BASE_DAMAGE, damageGrowth = ____exports.DAMAGE_GROWTH, maxGrowth = ____exports.MAX_GROWTH},
    palette = {ball = "#00a645", text = "#ffffff", accent = "#00a447"},
    mirrorPalette = {ball = "#14532d", text = "#dcfce7", accent = "#4ade80"},
    create = function(w, b) return __TS__New(____exports.SpearAbility, w, b) end,
    drawPortrait = ____exports.drawSpearPortrait
}
return ____exports
