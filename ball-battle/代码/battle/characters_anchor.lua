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
local dot = ____vec.dot
local len = ____vec.len
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____draw = require("render.draw")
local drawChain = ____draw.drawChain
local drawAnchor = ____draw.drawAnchor
local HEAD_RADIUS = 18
--- Drawing scale of the anchor sprite; its eye ring sits 15 units behind the centre at scale 1.
local HEAD_SCALE = 1.45
--- Resting chain length, ball centre to anchor centre.
local ROPE_LENGTH = 95
--- Chain length paid out during a cast.
local CAST_ROPE_LENGTH = 210
local HEAD_MASS = 0.5
--- Fraction of rope tension transferred back into the ball.
local TUG = 0.25
local AIR_DRAG = 0.35
local WALL_RESTITUTION = 0.65
--- A cast is thrown when the enemy comes within this distance.
local CAST_RANGE = 250
local CAST_SPEED = 950
____exports.CAST_COOLDOWN = 1.6
--- How long the line stays paid out before reeling in (s).
local CAST_HOLD = 0.32
local REEL_SPEED = 420
--- Pull applied to an enemy caught by a cast.
local YANK_SPEED = 260
--- Idle flail: periodic sideways whip of the anchor.
local SWING_INTERVAL = 1.2
local SWING_IMPULSE = 560
--- Impact speed (along the contact normal) that converts to 1 damage.
local SPEED_PER_DAMAGE = 140
local MIN_IMPACT = 60
____exports.MAX_DAMAGE = 6
local HIT_COOLDOWN = 0.28
local TRAIL_LENGTH = 12
--- 船锚 — drags a barbed anchor on a chain. When the enemy comes close it casts
-- the anchor out; a snagged enemy gets yanked back in. Otherwise the anchor
-- swings like a flail. Damage scales with impact speed.
____exports.AnchorAbility = __TS__Class()
local AnchorAbility = ____exports.AnchorAbility
AnchorAbility.name = "AnchorAbility"
__TS__ClassExtends(AnchorAbility, Ability)
function AnchorAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.vel = {x = 0, y = 0}
    self.ropeLength = ROPE_LENGTH
    self.casting = false
    self.castAge = 0
    self.castCooldown = 0.6
    self.swingTimer = 0.8
    self.hitCooldown = 0
    self.trail = {}
    local sp = len(owner.vel) or 1
    self.pos = {x = owner.pos.x - owner.vel.x / sp * ROPE_LENGTH, y = owner.pos.y - owner.vel.y / sp * ROPE_LENGTH}
end
function AnchorAbility.prototype.update(self, dt)
    self.hitCooldown = math.max(0, self.hitCooldown - dt)
    self.castCooldown = math.max(0, self.castCooldown - dt)
    self:updateLine(dt)
    local k = dm.exp(-AIR_DRAG * dt)
    local ____self_vel_0, ____x_1 = self.vel, "x"
    ____self_vel_0[____x_1] = ____self_vel_0[____x_1] * k
    local ____self_vel_2, ____y_3 = self.vel, "y"
    ____self_vel_2[____y_3] = ____self_vel_2[____y_3] * k
    local ____self_pos_4, ____x_5 = self.pos, "x"
    ____self_pos_4[____x_5] = ____self_pos_4[____x_5] + self.vel.x * dt
    local ____self_pos_6, ____y_7 = self.pos, "y"
    ____self_pos_6[____y_7] = ____self_pos_6[____y_7] + self.vel.y * dt
    self:collideWalls()
    self:applyRope()
    self:hitEnemy()
    local ____self_trail_8 = self.trail
    ____self_trail_8[#____self_trail_8 + 1] = {x = self.pos.x, y = self.pos.y}
    if #self.trail > TRAIL_LENGTH then
        table.remove(self.trail, 1)
    end
end
function AnchorAbility.prototype.updateLine(self, dt)
    if self.casting then
        self.castAge = self.castAge + dt
        if self.castAge > CAST_HOLD then
            self:reel(dt)
        end
        return
    end
    if self.ropeLength > ROPE_LENGTH then
        self:reel(dt)
        return
    end
    if not self.world.combatActive or self.owner.disarmed then
        return
    end
    local o = self.owner
    local e = self.enemy
    if self.castCooldown <= 0 and e.alive and dm.hypot(e.pos.x - o.pos.x, e.pos.y - o.pos.y) < CAST_RANGE then
        self:cast(e)
        return
    end
    self.swingTimer = self.swingTimer - dt
    if self.swingTimer <= 0 then
        self:swing(e)
    end
end
function AnchorAbility.prototype.cast(self, target)
    local o = self.owner
    local aimX = target.pos.x + target.vel.x * 0.15 - o.pos.x
    local aimY = target.pos.y + target.vel.y * 0.15 - o.pos.y
    local d = dm.hypot(aimX, aimY) or 1
    self.pos.x = o.pos.x + aimX / d * (o.radius + HEAD_RADIUS)
    self.pos.y = o.pos.y + aimY / d * (o.radius + HEAD_RADIUS)
    self.vel.x = aimX / d * CAST_SPEED + o.vel.x * 0.5
    self.vel.y = aimY / d * CAST_SPEED + o.vel.y * 0.5
    self.ropeLength = CAST_ROPE_LENGTH
    self.casting = true
    self.castAge = 0
    self.castCooldown = ____exports.CAST_COOLDOWN
    self.trail = {}
    self.world:sound("whoosh", 0.7, 1.15)
end
function AnchorAbility.prototype.reel(self, dt)
    self.casting = false
    self.ropeLength = math.max(ROPE_LENGTH, self.ropeLength - REEL_SPEED * dt)
end
function AnchorAbility.prototype.swing(self, enemy)
    self.swingTimer = SWING_INTERVAL + self.world.rng:range(-0.25, 0.25)
    local o = self.owner
    local dx = self.pos.x - o.pos.x
    local dy = self.pos.y - o.pos.y
    local d = dm.hypot(dx, dy) or 1
    local tx = -dy / d
    local ty = dx / d
    if (enemy.pos.x - o.pos.x) * tx + (enemy.pos.y - o.pos.y) * ty < 0 then
        tx = -tx
        ty = -ty
    end
    local ____self_vel_9, ____x_10 = self.vel, "x"
    ____self_vel_9[____x_10] = ____self_vel_9[____x_10] + tx * SWING_IMPULSE
    local ____self_vel_11, ____y_12 = self.vel, "y"
    ____self_vel_11[____y_12] = ____self_vel_11[____y_12] + ty * SWING_IMPULSE
    self.world:sound("whoosh", 0.35)
end
function AnchorAbility.prototype.collideWalls(self)
    local s = self.world.size
    local r = HEAD_RADIUS
    local impact = 0
    if self.pos.x < r and self.vel.x < 0 then
        impact = -self.vel.x
        self.vel.x = -self.vel.x * WALL_RESTITUTION
    elseif self.pos.x > s - r and self.vel.x > 0 then
        impact = self.vel.x
        self.vel.x = -self.vel.x * WALL_RESTITUTION
    end
    if self.pos.y < r and self.vel.y < 0 then
        impact = math.max(impact, -self.vel.y)
        self.vel.y = -self.vel.y * WALL_RESTITUTION
    elseif self.pos.y > s - r and self.vel.y > 0 then
        impact = math.max(impact, self.vel.y)
        self.vel.y = -self.vel.y * WALL_RESTITUTION
    end
    self.pos.x = clamp(self.pos.x, r, s - r)
    self.pos.y = clamp(self.pos.y, r, s - r)
    if impact > 250 then
        self.world.effects:burst(self.pos, {
            count = 5,
            color = {"#fde68a", "#ffffff"},
            shape = "spark",
            speed = {100, 260},
            size = {1.5, 3},
            life = {0.15, 0.3}
        })
        self.world:sound(
            "clack",
            clamp(impact / 1200, 0.15, 0.5),
            1.4
        )
    end
end
function AnchorAbility.prototype.applyRope(self)
    local o = self.owner
    local dx = self.pos.x - o.pos.x
    local dy = self.pos.y - o.pos.y
    local d = dm.hypot(dx, dy) or 0.000001
    local nx = dx / d
    local ny = dy / d
    local minD = o.radius + HEAD_RADIUS
    if d > self.ropeLength then
        self.pos.x = o.pos.x + nx * self.ropeLength
        self.pos.y = o.pos.y + ny * self.ropeLength
        local vr = (self.vel.x - o.vel.x) * nx + (self.vel.y - o.vel.y) * ny
        if vr > 0 then
            local ____self_vel_13, ____x_14 = self.vel, "x"
            ____self_vel_13[____x_14] = ____self_vel_13[____x_14] - nx * vr
            local ____self_vel_15, ____y_16 = self.vel, "y"
            ____self_vel_15[____y_16] = ____self_vel_15[____y_16] - ny * vr
            if o.movable then
                local ____o_vel_17, ____x_18 = o.vel, "x"
                ____o_vel_17[____x_18] = ____o_vel_17[____x_18] + nx * vr * HEAD_MASS * TUG
                local ____o_vel_19, ____y_20 = o.vel, "y"
                ____o_vel_19[____y_20] = ____o_vel_19[____y_20] + ny * vr * HEAD_MASS * TUG
            end
        end
    elseif d < minD then
        self.pos.x = o.pos.x + nx * minD
        self.pos.y = o.pos.y + ny * minD
        local vr = (self.vel.x - o.vel.x) * nx + (self.vel.y - o.vel.y) * ny
        if vr < 0 then
            local ____self_vel_21, ____x_22 = self.vel, "x"
            ____self_vel_21[____x_22] = ____self_vel_21[____x_22] - nx * vr
            local ____self_vel_23, ____y_24 = self.vel, "y"
            ____self_vel_23[____y_24] = ____self_vel_23[____y_24] - ny * vr
        end
    end
end
function AnchorAbility.prototype.hitEnemy(self)
    local e = self.enemy
    if not e.alive then
        return
    end
    local dx = e.pos.x - self.pos.x
    local dy = e.pos.y - self.pos.y
    local minD = e.radius + HEAD_RADIUS
    local d2 = dx * dx + dy * dy
    if d2 >= minD * minD then
        return
    end
    local d = math.sqrt(d2) or 0.000001
    local n = {x = dx / d, y = dy / d}
    self.pos.x = e.pos.x - n.x * minD
    self.pos.y = e.pos.y - n.y * minD
    local rel = {x = self.vel.x - e.vel.x, y = self.vel.y - e.vel.y}
    local impact = dot(rel, n)
    if impact <= 0 then
        return
    end
    local ____self_vel_25, ____x_26 = self.vel, "x"
    ____self_vel_25[____x_26] = ____self_vel_25[____x_26] - n.x * impact * 1.5
    local ____self_vel_27, ____y_28 = self.vel, "y"
    ____self_vel_27[____y_28] = ____self_vel_27[____y_28] - n.y * impact * 1.5
    if impact < MIN_IMPACT or self.hitCooldown > 0 then
        return
    end
    self.hitCooldown = HIT_COOLDOWN
    local o = self.owner
    local knock
    if self.casting then
        local tx = o.pos.x - e.pos.x
        local ty = o.pos.y - e.pos.y
        local td = dm.hypot(tx, ty) or 1
        knock = {x = tx / td * YANK_SPEED, y = ty / td * YANK_SPEED}
        self.casting = false
    else
        local k = math.min(520, impact * 0.6)
        knock = {x = n.x * k, y = n.y * k}
    end
    local dmg = clamp(
        math.floor(impact / SPEED_PER_DAMAGE + 0.5),
        1,
        ____exports.MAX_DAMAGE
    )
    self.world:damage(e, dmg, {
        kind = "anchor",
        source = o,
        at = {x = self.pos.x + n.x * HEAD_RADIUS, y = self.pos.y + n.y * HEAD_RADIUS},
        knock = knock,
        shake = dmg >= 4 and 5 or 2
    })
end
function AnchorAbility.prototype.renderUnderBall(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local o = self.owner
    local angle = self.headAngle
    local speed = len(self.vel)
    ctx:save()
    ctx.globalAlpha = fade
    if speed > 280 and #self.trail > 2 then
        ctx:setLineDash({5, 6})
        ctx.strokeStyle = ("rgba(255,255,255," .. tostring(clamp((speed - 280) / 500, 0, 0.7))) .. ")"
        ctx.lineWidth = 2
        ctx:beginPath()
        ctx:moveTo(self.trail[1].x, self.trail[1].y)
        for ____, p in ipairs(self.trail) do
            ctx:lineTo(p.x, p.y)
        end
        ctx:stroke()
        ctx:setLineDash({})
    end
    local ring = {
        x = self.pos.x - dm.cos(angle) * 15 * HEAD_SCALE,
        y = self.pos.y - dm.sin(angle) * 15 * HEAD_SCALE
    }
    local start = {
        x = o.pos.x + dm.cos(angle) * o.radius,
        y = o.pos.y + dm.sin(angle) * o.radius
    }
    local ropeLen = dm.hypot(self.pos.x - o.pos.x, self.pos.y - o.pos.y)
    drawChain(
        ctx,
        start,
        ring,
        clamp((self.ropeLength - ropeLen) * 0.3, 0, 18)
    )
    ctx:restore()
end
function AnchorAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    drawAnchor(
        ctx,
        self.pos.x,
        self.pos.y,
        self.headAngle,
        HEAD_SCALE
    )
    ctx:restore()
end
__TS__SetDescriptor(
    AnchorAbility.prototype,
    "headAngle",
    {get = function(self)
        return dm.atan2(self.pos.y - self.owner.pos.y, self.pos.x - self.owner.pos.x)
    end},
    true
)
function ____exports.drawAnchorPortrait(ctx, cx, cy, r, color)
    local angle = -0.5
    local hx = cx + dm.cos(angle) * r * 2.1
    local hy = cy + dm.sin(angle) * r * 2.1
    drawChain(
        ctx,
        {
            x = cx + dm.cos(angle) * r,
            y = cy + dm.sin(angle) * r
        },
        {
            x = hx - dm.cos(angle) * 15 * (r / 34),
            y = hy - dm.sin(angle) * 15 * (r / 34)
        }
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
    drawAnchor(
        ctx,
        hx,
        hy,
        angle,
        r / 34
    )
end
____exports.anchorDef = {
    id = "anchor",
    nameEn = "ANCHOR",
    ruleValues = {castCooldown = ____exports.CAST_COOLDOWN, maxDamage = ____exports.MAX_DAMAGE},
    palette = {ball = "#f5b326", text = "#ffffff", accent = "#f5b326"},
    mirrorPalette = {ball = "#b45309", text = "#fef3c7", accent = "#d97706"},
    create = function(w, b) return __TS__New(____exports.AnchorAbility, w, b) end,
    drawPortrait = ____exports.drawAnchorPortrait
}
return ____exports
