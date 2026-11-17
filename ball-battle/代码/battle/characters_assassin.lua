-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawSwordTrail, GRIP_START, GUARD_AT, TIP_AT, TRAIL_ARC, TRAIL_RADIUS
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local BASE_SPEED = ____constants.BASE_SPEED
local ____vec = require("core.vec")
local distSq = ____vec.distSq
local sq = ____vec.sq
function drawSwordTrail(ctx, cx, cy, angle, r, strength)
    local steps = 18
    local outer = r * (TRAIL_RADIUS + 0.35)
    local maxThick = r * 0.6
    ctx:save()
    ctx.fillStyle = ("rgba(55,58,66," .. tostring(0.38 * strength)) .. ")"
    ctx:beginPath()
    do
        local i = 0
        while i <= steps do
            local a = angle - TRAIL_ARC + i / steps * TRAIL_ARC
            local px = cx + dm.cos(a) * outer
            local py = cy + dm.sin(a) * outer
            if i == 0 then
                ctx:moveTo(px, py)
            else
                ctx:lineTo(px, py)
            end
            i = i + 1
        end
    end
    do
        local i = steps
        while i >= 0 do
            local u = i / steps
            local a = angle - TRAIL_ARC + u * TRAIL_ARC
            local inner = outer - maxThick * sq(dm.sin(u * math.pi * 0.5))
            ctx:lineTo(
                cx + dm.cos(a) * inner,
                cy + dm.sin(a) * inner
            )
            i = i - 1
        end
    end
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
--- Sword pointing radially outward at `angle` from a ball of radius `r` centred at (cx, cy).
function ____exports.drawSword(ctx, cx, cy, angle, r)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local guard = GUARD_AT * r
    local tip = TIP_AT * r
    local gripHalf = r * 0.12
    ctx.fillStyle = "#6b3e1f"
    ctx:fillRect(GRIP_START * r, -gripHalf, guard - GRIP_START * r, gripHalf * 2)
    ctx.strokeStyle = "#3f2210"
    ctx.lineWidth = 1
    ctx:beginPath()
    do
        local x = GRIP_START * r + 3
        while x < guard - 1 do
            ctx:moveTo(x, -gripHalf)
            ctx:lineTo(x + r * 0.06, gripHalf)
            x = x + r * 0.12
        end
    end
    ctx:stroke()
    local baseHalf = r * 0.225
    local bladeStart = guard + r * 0.06
    local steel = ctx:createLinearGradient(0, -baseHalf, 0, baseHalf)
    steel:addColorStop(0, "#6fb7f0")
    steel:addColorStop(1, "#2f7fd0")
    ctx.fillStyle = steel
    ctx:beginPath()
    ctx:moveTo(bladeStart, -baseHalf)
    ctx:lineTo(tip - r * 0.55, -baseHalf * 0.7)
    ctx:lineTo(tip, 0)
    ctx:lineTo(tip - r * 0.55, baseHalf * 0.7)
    ctx:lineTo(bladeStart, baseHalf)
    ctx:closePath()
    ctx:fill()
    ctx.strokeStyle = "#1d4f8c"
    ctx.lineWidth = 1.2
    ctx:stroke()
    ctx.strokeStyle = "#d9f6ff"
    ctx.lineWidth = math.max(1, r * 0.06)
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(bladeStart + r * 0.12, -baseHalf * 0.35)
    ctx:lineTo(tip - r * 0.45, -baseHalf * 0.15)
    ctx:stroke()
    local guardHalfW = r * 0.45
    local guardDepth = r * 0.16
    ctx.fillStyle = "#e5a93a"
    ctx:beginPath()
    ctx:moveTo(guard - guardDepth / 2, -guardHalfW)
    ctx:lineTo(guard + guardDepth / 2, -guardHalfW * 0.9)
    ctx:lineTo(guard + guardDepth / 2, guardHalfW * 0.9)
    ctx:lineTo(guard - guardDepth / 2, guardHalfW)
    ctx:closePath()
    ctx:fill()
    ctx.strokeStyle = "#9a6a16"
    ctx.lineWidth = 1
    ctx:stroke()
    ctx:restore()
end
--- Base spin rate of the sword (degrees per second, clockwise on screen).
____exports.SPIN_DEG_PER_SEC = 700
local SPIN_SPEED = ____exports.SPIN_DEG_PER_SEC * math.pi / 180
--- Growth multiplier per second of fight time, applied to spin and movement speed.
____exports.GROWTH_RATE = 0.029
____exports.MAX_GROWTH = 2.5
____exports.SWORD_DAMAGE = 5
--- Minimum gap between two hits on the same target (s).
____exports.SWORD_COOLDOWN = 0.25
GRIP_START = 0.9
GUARD_AT = 1.4
TIP_AT = 3.6
--- The hit segment starts at the rim, so the hidden part of the grip never cuts.
local HIT_START = 1
local HIT_SLACK = BALL_RADIUS * 0.2
TRAIL_ARC = 120 * math.pi / 180
TRAIL_RADIUS = 3
--- 刺客 ASSASSIN — a sword pointing straight out of the ball spins clockwise
-- nonstop, slicing anything it sweeps through. Both the spin and the ball's
-- own movement speed keep accelerating as the fight drags on. Disarming or
-- rooting the assassin stops the blade.
____exports.AssassinAbility = __TS__Class()
local AssassinAbility = ____exports.AssassinAbility
AssassinAbility.name = "AssassinAbility"
__TS__ClassExtends(AssassinAbility, Ability)
function AssassinAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.cooldown = 0
    self.growth = 1
    self.angle = world.rng:range(0, math.pi * 2)
end
function AssassinAbility.prototype.prePhysics(self)
    if not self.world.combatActive then
        return
    end
    self.growth = math.min(____exports.MAX_GROWTH, 1 + ____exports.GROWTH_RATE * self.world.fightTime)
    self.owner.baseSpeed = BASE_SPEED * self.growth
end
function AssassinAbility.prototype.update(self, dt)
    self.cooldown = math.max(0, self.cooldown - dt)
    if not self.spinning then
        return
    end
    self.angle = (self.angle + SPIN_SPEED * self.growth * dt) % (math.pi * 2)
    if self.cooldown > 0 then
        return
    end
    local e = self.enemy
    if not e.alive then
        return
    end
    local o = self.owner.pos
    local R = self.owner.radius
    local dx = dm.cos(self.angle)
    local dy = dm.sin(self.angle)
    local a = {x = o.x + dx * HIT_START * R, y = o.y + dy * HIT_START * R}
    local b = {x = o.x + dx * TIP_AT * R, y = o.y + dy * TIP_AT * R}
    local at = closestPointOnSegment(e.pos, a, b)
    local reach = e.radius + HIT_SLACK
    if distSq(at, e.pos) > reach * reach then
        return
    end
    self.cooldown = ____exports.SWORD_COOLDOWN
    self.world:damage(e, ____exports.SWORD_DAMAGE, {kind = "sword", source = self.owner, at = at})
end
function AssassinAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    ctx:save()
    if self.spinning then
        drawSwordTrail(
            ctx,
            o.pos.x,
            o.pos.y,
            self.angle,
            o.radius,
            math.min(1, 0.55 + 0.3 * (self.growth - 1))
        )
    end
    ____exports.drawSword(
        ctx,
        o.pos.x,
        o.pos.y,
        self.angle,
        o.radius
    )
    ctx:restore()
end
__TS__SetDescriptor(
    AssassinAbility.prototype,
    "spinning",
    {get = function(self)
        return self.world.combatActive and not self.owner.disarmed and not self.owner.rooted
    end},
    true
)
function ____exports.drawAssassinPortrait(ctx, cx, cy, r, color)
    local br = r * 0.66
    local x = cx - r * 0.3
    local y = cy + r * 0.55
    local angle = -math.pi / 4
    ctx:save()
    drawSwordTrail(
        ctx,
        x,
        y,
        angle,
        br,
        1
    )
    ____exports.drawSword(
        ctx,
        x,
        y,
        angle,
        br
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
    ctx:restore()
end
____exports.assassinDef = {
    id = "assassin",
    nameEn = "ASSASSIN",
    ruleValues = {swordDamage = ____exports.SWORD_DAMAGE, swordCooldown = ____exports.SWORD_COOLDOWN, spinDegPerSec = ____exports.SPIN_DEG_PER_SEC, maxGrowth = ____exports.MAX_GROWTH},
    palette = {ball = "#ec362c", text = "#ffffff", accent = "#e03833"},
    mirrorPalette = {ball = "#7f1d1d", text = "#fee2e2", accent = "#f87171"},
    create = function(w, b) return __TS__New(____exports.AssassinAbility, w, b) end,
    drawPortrait = ____exports.drawAssassinPortrait
}
return ____exports
