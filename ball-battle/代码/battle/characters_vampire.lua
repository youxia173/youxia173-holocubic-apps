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
local angleDiff = ____vec.angleDiff
local angleOf = ____vec.angleOf
local clamp = ____vec.clamp
local damp = ____vec.damp
local fromAngle = ____vec.fromAngle
local len = ____vec.len
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____draw = require("render.draw")
local drawFangs = ____draw.drawFangs
--- How long one latch lasts (s).
____exports.LATCH_DURATION = 2
____exports.BITE_INTERVAL = 0.42
____exports.BITE_DAMAGE = 3
--- Cooldown after letting go before the vampire can latch again (s).
local LATCH_COOLDOWN = 1
--- Fangs must face the prey within this angle for a contact to become a latch.
local FANG_ARC = 100 * math.pi / 180
--- Knockback strong enough to tear the vampire off its prey.
local DETACH_KNOCK = 150
--- Crawl speed around the prey while latched (rad/s).
local CRAWL_SPEED = 0.9
--- 吸血鬼 — latches onto the enemy with its fangs, rides along with it and
-- drains HP on every bite. Healing is uncapped, so a vampire can climb
-- above its starting HP.
____exports.VampireAbility = __TS__Class()
local VampireAbility = ____exports.VampireAbility
VampireAbility.name = "VampireAbility"
__TS__ClassExtends(VampireAbility, Ability)
function VampireAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.prey = nil
    self.latchTimer = 0
    self.biteTimer = 0
    self.cooldown = 0
    self.latchAngle = 0
    self.crawlDir = 1
    self.biteFlash = 0
    self.facing = angleOf(owner.vel)
end
function VampireAbility.prototype.prePhysics(self, dt)
    self.cooldown = math.max(0, self.cooldown - dt)
    self.biteFlash = math.max(0, self.biteFlash - dt)
    if not self.prey and not self.owner.attachedTo then
        self.facing = lerpAngle(
            self.facing,
            angleOf(self.owner.vel),
            damp(9, dt)
        )
    end
end
function VampireAbility.prototype.update(self, dt)
    local prey = self.prey
    if not prey then
        return
    end
    if not prey.alive or prey.invulnerable or not self.world.combatActive then
        self:release()
        return
    end
    self.latchTimer = self.latchTimer - dt
    self.latchAngle = self.latchAngle + CRAWL_SPEED * self.crawlDir * dt
    self:placeOnPrey(prey, dt)
    self.biteTimer = self.biteTimer - dt
    if self.biteTimer <= 0 then
        self.biteTimer = self.biteTimer + ____exports.BITE_INTERVAL
        self:bite(prey)
    end
    if self.prey and self.latchTimer <= 0 then
        self:release()
    end
end
function VampireAbility.prototype.onBallContact(self, c)
    if self.prey or self.cooldown > 0 or self.owner.disarmed or not self.world.combatActive then
        return
    end
    local target = c.other
    if target.attachedTo == self.owner or target.invulnerable then
        return
    end
    if math.abs(angleDiff(
        self.facing,
        angleOf(c.normal)
    )) > FANG_ARC then
        return
    end
    self:latch(target)
end
function VampireAbility.prototype.onOwnerDamaged(self, _amount, opts)
    if not self.prey or not opts.knock then
        return
    end
    if len(opts.knock) < DETACH_KNOCK then
        return
    end
    self:release()
    local ____self_owner_vel_0, ____x_1 = self.owner.vel, "x"
    ____self_owner_vel_0[____x_1] = ____self_owner_vel_0[____x_1] + opts.knock.x
    local ____self_owner_vel_2, ____y_3 = self.owner.vel, "y"
    ____self_owner_vel_2[____y_3] = ____self_owner_vel_2[____y_3] + opts.knock.y
end
function VampireAbility.prototype.collidesWith(self, other)
    return other ~= self.prey
end
function VampireAbility.prototype.latch(self, target)
    local o = self.owner
    self.prey = target
    o.pinned = true
    o.attachedTo = target
    self.latchAngle = dm.atan2(o.pos.y - target.pos.y, o.pos.x - target.pos.x)
    self.latchTimer = ____exports.LATCH_DURATION
    self.biteTimer = 0.1
    self.crawlDir = self.world.rng:sign()
    self.world:sound("bite", 0.6, 0.8)
end
function VampireAbility.prototype.release(self)
    local prey = self.prey
    local o = self.owner
    self.prey = nil
    o.pinned = false
    o.attachedTo = nil
    self.cooldown = LATCH_COOLDOWN
    local away = fromAngle(self.latchAngle)
    local carry = prey and ({x = prey.vel.x * 0.3, y = prey.vel.y * 0.3}) or ({x = 0, y = 0})
    o.vel = {x = carry.x + away.x * o.baseSpeed * 1.25, y = carry.y + away.y * o.baseSpeed * 1.25}
    local ____o_pos_4, ____x_5 = o.pos, "x"
    ____o_pos_4[____x_5] = ____o_pos_4[____x_5] + away.x * 5
    local ____o_pos_6, ____y_7 = o.pos, "y"
    ____o_pos_6[____y_7] = ____o_pos_6[____y_7] + away.y * 5
    self.facing = angleOf(o.vel)
end
function VampireAbility.prototype.placeOnPrey(self, prey, dt)
    local o = self.owner
    local s = self.world.size
    local r = o.radius
    local reach = prey.radius + r - 4
    local x = prey.pos.x + dm.cos(self.latchAngle) * reach
    local y = prey.pos.y + dm.sin(self.latchAngle) * reach
    if x < r or x > s - r or y < r or y > s - r then
        local toCenter = dm.atan2(s / 2 - prey.pos.y, s / 2 - prey.pos.x)
        self.latchAngle = lerpAngle(
            self.latchAngle,
            toCenter,
            damp(12, dt)
        )
        x = clamp(
            prey.pos.x + dm.cos(self.latchAngle) * reach,
            r,
            s - r
        )
        y = clamp(
            prey.pos.y + dm.sin(self.latchAngle) * reach,
            r,
            s - r
        )
    end
    o.pos.x = x
    o.pos.y = y
    o.vel.x = prey.vel.x
    o.vel.y = prey.vel.y
    self.facing = self.latchAngle + math.pi
end
function VampireAbility.prototype.bite(self, prey)
    local o = self.owner
    local at = {
        x = o.pos.x + dm.cos(self.facing) * o.radius,
        y = o.pos.y + dm.sin(self.facing) * o.radius
    }
    local dealt = self.world:damage(prey, ____exports.BITE_DAMAGE, {kind = "bite", source = o, at = at})
    if dealt > 0 then
        self.world:heal(o, dealt)
        self.world:sound("heal", 0.4)
        self.biteFlash = 0.15
    end
end
function VampireAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local fangLen = self.prey and 7 + self.biteFlash * 30 or 10
    drawFangs(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius,
        self.facing,
        fangLen
    )
    if self.prey then
        local pulse = 0.55 + 0.35 * dm.sin(self.world.time * 18)
        ctx:save()
        ctx.strokeStyle = ("rgba(125,190,255," .. tostring(pulse)) .. ")"
        ctx.lineWidth = 3
        ctx.shadowColor = "#60a5fa"
        ctx.shadowBlur = 10
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            o.radius + 3,
            0,
            math.pi * 2
        )
        ctx:stroke()
        ctx:restore()
    end
end
__TS__SetDescriptor(
    VampireAbility.prototype,
    "latched",
    {get = function(self)
        return self.prey ~= nil
    end},
    true
)
function ____exports.drawVampirePortrait(ctx, cx, cy, r, color)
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
    drawFangs(
        ctx,
        cx,
        cy,
        r,
        -0.4,
        r * 0.3
    )
end
____exports.vampireDef = {
    id = "vampire",
    nameEn = "VAMPIRE",
    ruleValues = {latchDuration = ____exports.LATCH_DURATION, biteInterval = ____exports.BITE_INTERVAL, biteDamage = ____exports.BITE_DAMAGE},
    palette = {ball = "#8e1b1b", text = "#ffffff", accent = "#c62828"},
    mirrorPalette = {ball = "#4a0d1f", text = "#fecdd3", accent = "#e11d48"},
    create = function(w, b) return __TS__New(____exports.VampireAbility, w, b) end,
    drawPortrait = ____exports.drawVampirePortrait
}
return ____exports
