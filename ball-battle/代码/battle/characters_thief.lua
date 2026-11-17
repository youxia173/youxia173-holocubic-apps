-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__InstanceOf = ____lualib.__TS__InstanceOf
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawMask, GOLD, MASK
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local fromAngle = ____vec.fromAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local BASE_SPEED = ____constants.BASE_SPEED
local ____draw = require("render.draw")
local PIXEL_FONT = ____draw.PIXEL_FONT
local ____registry = require("characters.registry")
local CHARACTERS = ____registry.CHARACTERS
local getCharacter = ____registry.getCharacter
function drawMask(ctx, cx, cy, r, look, time, glint)
    local top = cy - r * 0.78
    local bottom = cy - r * 0.42
    ctx:save()
    local flap = dm.sin(time * 9) * r * 0.08
    ctx.fillStyle = MASK
    ctx.strokeStyle = "rgba(148,163,184,0.5)"
    ctx.lineWidth = 1.2
    for ____, ____value in ipairs({{-0.08, 0.62}, {0.1, 0.5}}) do
        local dy = ____value[1]
        local len = ____value[2]
        ctx:beginPath()
        ctx:moveTo(cx + r * 0.82, (top + bottom) / 2 - r * 0.06)
        ctx:quadraticCurveTo(cx + r * (0.82 + len * 0.6), (top + bottom) / 2 + r * dy + flap, cx + r * (0.82 + len), (top + bottom) / 2 + r * dy * 2.6 + flap * 1.6)
        ctx:lineTo(cx + r * (0.82 + len * 0.95), (top + bottom) / 2 + r * dy * 2.6 + flap * 1.6 + r * 0.12)
        ctx:quadraticCurveTo(cx + r * (0.82 + len * 0.5), (top + bottom) / 2 + r * dy + flap + r * 0.1, cx + r * 0.8, (top + bottom) / 2 + r * 0.08)
        ctx:closePath()
        ctx:fill()
        ctx:stroke()
    end
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r,
        0,
        math.pi * 2
    )
    ctx:clip()
    ctx:beginPath()
    ctx:moveTo(cx - r, top + r * 0.04)
    ctx:quadraticCurveTo(cx, top - r * 0.08, cx + r, top + r * 0.04)
    ctx:lineTo(cx + r, bottom)
    ctx:quadraticCurveTo(cx, bottom + r * 0.1, cx - r, bottom)
    ctx:closePath()
    ctx:fill()
    ctx:restore()
    local ex = r * 0.34
    local ey = (top + bottom) / 2 + r * 0.01
    local px = dm.cos(look) * r * 0.06
    local py = dm.sin(look) * r * 0.04
    ctx:save()
    for ____, side in ipairs({-1, 1}) do
        local x = cx + side * ex
        ctx.fillStyle = "#f8fafc"
        ctx:beginPath()
        ctx:ellipse(
            x,
            ey,
            r * 0.15,
            r * 0.1,
            0,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx.fillStyle = glint > 0 and "#a16207" or "#111827"
        ctx:beginPath()
        ctx:arc(
            x + px,
            ey + py,
            r * 0.07,
            0,
            math.pi * 2
        )
        ctx:fill()
        if glint > 0 then
            ctx.fillStyle = GOLD
            ctx:beginPath()
            ctx:arc(
                x + px - r * 0.02,
                ey + py - r * 0.025,
                r * 0.03,
                0,
                math.pi * 2
            )
            ctx:fill()
        end
    end
    ctx:restore()
end
--- Contact hit dealt by the steal itself.
____exports.STEAL_DAMAGE = 5
--- How long the thief keeps a stolen ability after its last steal (s). Robbing the same character again only extends it.
____exports.LOOT_TIME = 5.5
--- How long a robbed enemy is disarmed (s).
____exports.DISARM_TIME = 2
--- Time between two steals, counted from the previous one (s).
____exports.STEAL_COOLDOWN = 4
--- While a steal is ready, the thief stalks the enemy, turning towards it this fast (°/s).
____exports.STALK_TURN_DEG = 90
local STALK_TURN = ____exports.STALK_TURN_DEG * math.pi / 180
--- Retry delay after bumping into an invulnerable enemy (s).
local BLOCKED_RETRY = 0.5
--- How long the stolen character's name floats above the thief (s).
local NAME_SHOW = 1.1
GOLD = "#facc15"
MASK = "#0b0b14"
local function borrowedCharacterOf(a)
    local ____temp_0
    if a.borrowedCharacter ~= nil then
        ____temp_0 = a.borrowedCharacter
    else
        ____temp_0 = nil
    end
    return ____temp_0
end
--- Characters that wear other characters' abilities: stealing theirs would nest thieves inside thieves.
local function isShapeshifter(id)
    return id == "thief" or id == "mimic"
end
--- 窃贼 — has no weapon of its own. Bumping into the enemy steals its
-- ability: the thief runs a fresh copy of it for a few seconds while the
-- victim is disarmed for the same time. From a thief it snatches the loot
-- it is carrying; from a mimic (or an empty-handed thief) it grabs a random
-- disguise.
____exports.ThiefAbility = __TS__Class()
local ThiefAbility = ____exports.ThiefAbility
ThiefAbility.name = "ThiefAbility"
__TS__ClassExtends(ThiefAbility, Ability)
function ThiefAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.loot = nil
    self.lootDef = nil
    self.lootTimer = 0
    self.cooldown = 0
    self.stoleAt = -math.huge
    self.baseColor = owner.color
    self.baseText = owner.textColor
end
function ThiefAbility.prototype.prePhysics(self, dt)
    local ____opt_1 = self.loot
    if ____opt_1 ~= nil then
        ____opt_1:prePhysics(dt)
    end
    self:stalk(dt)
end
function ThiefAbility.prototype.stalk(self, dt)
    local o = self.owner
    local e = self.enemy
    if not self.ready or not self.world.combatActive or not e.alive or not o.movable or o.attachedTo then
        return
    end
    local speed = dm.hypot(o.vel.x, o.vel.y)
    if speed < 0.001 then
        return
    end
    local heading = dm.atan2(o.vel.y, o.vel.x)
    local turn = clamp(
        angleDiff(
            heading,
            dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
        ),
        -STALK_TURN * dt,
        STALK_TURN * dt
    )
    o.vel = fromAngle(heading + turn, speed)
end
function ThiefAbility.prototype.update(self, dt)
    self.cooldown = math.max(0, self.cooldown - dt)
    if not self.loot then
        return
    end
    self.lootTimer = self.lootTimer - dt
    self.loot:update(dt)
    if self.lootTimer <= 0 then
        self:dropLoot()
    end
end
function ThiefAbility.prototype.onWallBounce(self, e)
    local ____opt_3 = self.loot
    if ____opt_3 ~= nil then
        ____opt_3:onWallBounce(e)
    end
end
function ThiefAbility.prototype.onBallContact(self, c)
    local ____opt_5 = self.loot
    if ____opt_5 ~= nil then
        ____opt_5:onBallContact(c)
    end
    self:trySteal(c)
end
function ThiefAbility.prototype.onOwnerDamaged(self, amount, opts)
    local ____opt_7 = self.loot
    if ____opt_7 ~= nil then
        ____opt_7:onOwnerDamaged(amount, opts)
    end
end
function ThiefAbility.prototype.collidesWith(self, other)
    local ____table_loot_9
    if self.loot then
        ____table_loot_9 = self.loot:collidesWith(other)
    else
        ____table_loot_9 = true
    end
    return ____table_loot_9
end
function ThiefAbility.prototype.trySteal(self, c)
    local o = self.owner
    local e = self.enemy
    if c.other ~= e or not e.alive or not self.world.combatActive or not self.ready then
        return
    end
    if e.invulnerable then
        self.cooldown = BLOCKED_RETRY
        self.world.effects:burst(c.point, {
            count = 8,
            color = {"#bfdbfe", "#ffffff", GOLD},
            shape = "spark",
            speed = {80, 220},
            size = {1.5, 3},
            life = {0.15, 0.3}
        })
        self.world:sound("clack", 0.5, 1.6)
        return
    end
    local def = self:pickLoot(e)
    self.cooldown = ____exports.STEAL_COOLDOWN
    e:applyDisarm(____exports.DISARM_TIME)
    self.world:damage(e, ____exports.STEAL_DAMAGE / self.outgoingDamageScale, {kind = "steal", source = o, at = c.point, shake = 3})
    self:takeLoot(def, e)
end
function ThiefAbility.prototype.pickLoot(self, victim)
    local ability = self.world:abilityOf(victim)
    local def = borrowedCharacterOf(ability)
    if __TS__InstanceOf(ability, ____exports.ThiefAbility) and ability ~= self and ability.loot then
        ability:dropLoot()
    end
    if not def and not isShapeshifter(victim.charId) then
        def = getCharacter(victim.charId)
    end
    if not def or isShapeshifter(def.id) then
        def = self.world.rng:pick(self.pool)
    end
    return def
end
function ThiefAbility.prototype.takeLoot(self, def, victim)
    local o = self.owner
    self.lootTimer = ____exports.LOOT_TIME
    local fx = self.world.effects
    local ____self_loot_12 = self.loot
    if ____self_loot_12 then
        local ____opt_10 = self.lootDef
        ____self_loot_12 = (____opt_10 and ____opt_10.id) == def.id
    end
    if ____self_loot_12 then
        fx:burst(
            victim.pos,
            {
                count = 8,
                color = {GOLD, "#fde68a"},
                shape = "spark",
                speed = {160, 360},
                size = {1.5, 3.5},
                life = {0.2, 0.4},
                direction = dm.atan2(o.pos.y - victim.pos.y, o.pos.x - victim.pos.x),
                spread = 0.5
            }
        )
        self.world:sound("disarm", 0.45, 1.35)
        return
    end
    if self.loot then
        self:dropLoot()
    end
    self.lootDef = def
    self.loot = def.create(self.world, o)
    self.lootTimer = ____exports.LOOT_TIME
    self.stoleAt = self.world.time
    local dx = o.pos.x - victim.pos.x
    local dy = o.pos.y - victim.pos.y
    fx:burst(
        victim.pos,
        {
            count = 14,
            color = {GOLD, "#fde68a", "#ffffff"},
            shape = "spark",
            speed = {180, 420},
            size = {2, 4},
            life = {0.25, 0.5},
            direction = dm.atan2(dy, dx),
            spread = 0.45,
            jitter = victim.radius * 0.4
        }
    )
    fx:burst(o.pos, {
        count = 18,
        color = {def.palette.accent, def.palette.ball, "#ffffff"},
        speed = {70, 230},
        size = {2, 4.5},
        life = {0.3, 0.6}
    })
    fx:burst(o.pos, {
        count = 1,
        color = def.palette.accent,
        shape = "ring",
        speed = {0, 0},
        size = {o.radius, o.radius},
        life = {0.35, 0.35},
        endScale = 2
    })
    self.world:sound("disarm", 0.6, 1.2)
    self.world:sound("jackpot", 0.4, 1.1)
end
function ThiefAbility.prototype.dropLoot(self)
    local o = self.owner
    local e = self.enemy
    o.pinned = false
    o.invulnerable = false
    o.attachedTo = nil
    o.baseSpeed = BASE_SPEED
    o.radius = BALL_RADIUS
    o.mass = 1
    local size = self.world.size
    o.pos.x = clamp(o.pos.x, o.radius, size - o.radius)
    o.pos.y = clamp(o.pos.y, o.radius, size - o.radius)
    o.color = self.baseColor
    o.textColor = self.baseText
    if e.attachedTo == o then
        e.attachedTo = nil
    end
    e.opacity = 1
    e.drawScale = 1
    if e.rooted then
        e:endRoot()
    end
    local def = self.lootDef
    self.loot = nil
    self.lootDef = nil
    self.lootTimer = 0
    if def then
        self.world.effects:burst(o.pos, {
            count = 12,
            color = {def.palette.accent, "#94a3b8"},
            shape = "smoke",
            speed = {30, 120},
            size = {4, 8},
            life = {0.3, 0.6},
            endScale = 1.6
        })
    end
end
function ThiefAbility.prototype.renderBack(self, ctx)
    local ____opt_13 = self.loot
    if ____opt_13 ~= nil then
        ____opt_13:renderBack(ctx)
    end
end
function ThiefAbility.prototype.renderOverlay(self, ctx)
    local ____opt_15 = self.loot
    if ____opt_15 ~= nil then
        ____opt_15:renderOverlay(ctx)
    end
end
function ThiefAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    if self.lootDef then
        local g = ctx:createRadialGradient(
            o.pos.x,
            o.pos.y,
            o.radius * 0.8,
            o.pos.x,
            o.pos.y,
            o.radius * 1.55
        )
        g:addColorStop(0, self.lootDef.palette.accent)
        g:addColorStop(1, "rgba(0,0,0,0)")
        ctx:save()
        ctx.globalAlpha = ctx.globalAlpha * 0.45
        ctx.fillStyle = g
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            o.radius * 1.55,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:restore()
    end
    local ____opt_17 = self.loot
    if ____opt_17 ~= nil then
        ____opt_17:renderUnderBall(ctx)
    end
end
function ThiefAbility.prototype.renderOverBall(self, ctx)
    local ____opt_19 = self.loot
    if ____opt_19 ~= nil then
        ____opt_19:renderOverBall(ctx)
    end
    local o = self.owner
    local e = self.enemy
    local look = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
    drawMask(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius,
        look,
        self.world.time,
        self.ready and 1 or 0
    )
    ctx:save()
    if self.lootDef then
        local r = o.radius + 4.5
        ctx.lineWidth = 4
        ctx.strokeStyle = self.lootDef.palette.ball
        ctx.globalAlpha = 0.9
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            r,
            0,
            math.pi * 2
        )
        ctx:stroke()
        ctx.lineWidth = 2.5
        ctx.strokeStyle = self.lootDef.palette.accent
        ctx.globalAlpha = 1
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            r,
            -math.pi / 2,
            -math.pi / 2 + clamp(self.lootTimer / ____exports.LOOT_TIME, 0, 1) * math.pi * 2
        )
        ctx:stroke()
    elseif self.cooldown > 0 then
        ctx.lineWidth = 2
        ctx.strokeStyle = GOLD
        ctx.globalAlpha = 0.35
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            o.radius + 3.5,
            -math.pi / 2,
            -math.pi / 2 + (1 - self.cooldown / ____exports.STEAL_COOLDOWN) * math.pi * 2
        )
        ctx:stroke()
    end
    ctx:restore()
end
function ThiefAbility.prototype.renderFront(self, ctx)
    local ____opt_21 = self.loot
    if ____opt_21 ~= nil then
        ____opt_21:renderFront(ctx)
    end
    local def = self.lootDef
    local age = self.world.time - self.stoleAt
    if not def or age >= NAME_SHOW or self.presence <= 0 then
        return
    end
    local o = self.owner
    local k = age / NAME_SHOW
    ctx:save()
    ctx.globalAlpha = self.presence * (k < 0.7 and 1 or 1 - (k - 0.7) / 0.3)
    ctx.font = "700 15px " .. PIXEL_FONT
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    local y = o.pos.y - o.radius - 18 - k * 14
    ctx.lineWidth = 4
    ctx.strokeStyle = "rgba(0,0,0,0.75)"
    ctx:fighterName(def.id, o.pos.x, y)
    ctx:restore()
end
__TS__SetDescriptor(
    ThiefAbility.prototype,
    "borrowedCharacter",
    {get = function(self)
        return self.lootDef
    end},
    true
)
__TS__SetDescriptor(
    ThiefAbility.prototype,
    "pool",
    {get = function(self)
        return __TS__ArrayFilter(
            CHARACTERS,
            function(____, c) return not isShapeshifter(c.id) end
        )
    end},
    true
)
__TS__SetDescriptor(
    ThiefAbility.prototype,
    "ready",
    {get = function(self)
        return self.cooldown <= 0 and not self.owner.disarmed
    end},
    true
)
__TS__SetDescriptor(
    ThiefAbility.prototype,
    "outgoingDamageScale",
    {get = function(self)
        return self.loot and self.loot.outgoingDamageScale or 1
    end},
    true
)
function ____exports.drawThiefPortrait(ctx, cx, cy, r, color)
    local sx = cx + r * 1.05
    local sy = cy + r * 0.85
    ctx.fillStyle = "#92643a"
    ctx:beginPath()
    ctx:moveTo(sx - r * 0.2, sy - r * 0.55)
    ctx:quadraticCurveTo(sx - r * 0.95, sy - r * 0.1, sx - r * 0.6, sy + r * 0.55)
    ctx:quadraticCurveTo(sx, sy + r * 0.85, sx + r * 0.6, sy + r * 0.55)
    ctx:quadraticCurveTo(sx + r * 0.95, sy - r * 0.1, sx + r * 0.2, sy - r * 0.55)
    ctx:closePath()
    ctx:fill()
    ctx.fillStyle = "#6b4423"
    ctx:fillRect(sx - r * 0.28, sy - r * 0.62, r * 0.56, r * 0.14)
    ctx.fillStyle = GOLD
    ctx.font = (("700 " .. tostring(math.floor(r * 0.6 + 0.5))) .. "px ") .. PIXEL_FONT
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx:fillText("$", sx, sy + r * 0.15)
    for ____, ____value in ipairs({{-1.55, 1.25}, {-1.25, 1.5}, {1.75, -0.35}}) do
        local dx = ____value[1]
        local dy = ____value[2]
        ctx.fillStyle = GOLD
        ctx:beginPath()
        ctx:ellipse(
            cx + dx * r,
            cy + dy * r,
            r * 0.2,
            r * 0.13,
            0,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx.strokeStyle = "#a16207"
        ctx.lineWidth = 1.5
        ctx:stroke()
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.2,
        cy - r * 0.1,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawMask(
        ctx,
        cx - r * 0.2,
        cy - r * 0.1,
        r,
        math.pi * 0.85,
        0.3,
        1
    )
end
____exports.thiefDef = {
    id = "thief",
    nameEn = "THIEF",
    ruleValues = {
        stalkTurnDeg = ____exports.STALK_TURN_DEG,
        stealDamage = ____exports.STEAL_DAMAGE,
        disarmTime = ____exports.DISARM_TIME,
        lootTime = ____exports.LOOT_TIME,
        stealCooldown = ____exports.STEAL_COOLDOWN
    },
    palette = {ball = "#3b3b58", text = "#fde68a", accent = "#facc15"},
    mirrorPalette = {ball = "#1f1f2e", text = "#fef3c7", accent = "#eab308"},
    create = function(w, b) return __TS__New(____exports.ThiefAbility, w, b) end,
    drawPortrait = ____exports.drawThiefPortrait
}
return ____exports
