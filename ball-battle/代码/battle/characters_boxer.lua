-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local easeOut, easeInOut, blendPose, drawCrossedSwords
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local damp = ____vec.damp
local lerp = ____vec.lerp
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function easeOut(u)
    local x = clamp(u, 0, 1)
    return 1 - (1 - x) * (1 - x)
end
function easeInOut(u)
    local x = clamp(u, 0, 1)
    return x * x * (3 - 2 * x)
end
function blendPose(a, b, t)
    return {
        x = lerp(a.x, b.x, t),
        y = lerp(a.y, b.y, t),
        angle = lerpAngle(a.angle, b.angle, t)
    }
end
--- Cartoon boxing glove centred at (x, y), fist pointing along `angle`.
-- `side` mirrors the thumb so the pair reads as left and right.
function ____exports.drawGlove(ctx, x, y, angle, length, side)
    local L = length
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.lineJoin = "round"
    ctx.lineWidth = math.max(1, L * 0.035)
    ctx.strokeStyle = "#6b0a00"
    ctx.fillStyle = "#c81000"
    ctx:beginPath()
    ctx:rect(-L * 0.5, -L * 0.2, L * 0.22, L * 0.4)
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#f5f5f4"
    ctx:beginPath()
    ctx:rect(-L * 0.33, -L * 0.22, L * 0.1, L * 0.44)
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#e01200"
    ctx:beginPath()
    ctx:ellipse(
        -L * 0.02,
        side * L * 0.27,
        L * 0.18,
        L * 0.11,
        side * 0.35,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    local fist = ctx:createLinearGradient(0, -L * 0.33, 0, L * 0.33)
    fist:addColorStop(0, "#ff4a2e")
    fist:addColorStop(0.45, "#fc1400")
    fist:addColorStop(1, "#a80d00")
    ctx.fillStyle = fist
    ctx:beginPath()
    ctx:ellipse(
        L * 0.12,
        0,
        L * 0.38,
        L * 0.32,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = "rgba(107,10,0,0.55)"
    ctx:beginPath()
    ctx:arc(
        L * 0.08,
        0,
        L * 0.28,
        -0.9,
        0.9
    )
    ctx:stroke()
    ctx.fillStyle = "rgba(255,255,255,0.55)"
    ctx:beginPath()
    ctx:ellipse(
        L * 0.2,
        -L * 0.15,
        L * 0.12,
        L * 0.055,
        -0.2,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function drawCrossedSwords(ctx, x, y, size)
    ctx:save()
    ctx:translate(x, y)
    ctx.fillStyle = "#ffffff"
    ctx.strokeStyle = "rgba(30,30,30,0.6)"
    ctx.lineWidth = 1
    ctx.shadowColor = "#ffffff"
    ctx.shadowBlur = 10
    for ____, a in ipairs({math.pi / 4, -math.pi / 4}) do
        ctx:save()
        ctx:rotate(a)
        local h = size
        local w = size * 0.09
        ctx:beginPath()
        ctx:moveTo(-w, h * 0.25)
        ctx:lineTo(-w, -h * 0.5)
        ctx:lineTo(0, -h * 0.62)
        ctx:lineTo(w, -h * 0.5)
        ctx:lineTo(w, h * 0.25)
        ctx:closePath()
        ctx:fill()
        ctx:stroke()
        ctx:fillRect(-w * 3, h * 0.25, w * 6, w * 1.4)
        ctx:strokeRect(-w * 3, h * 0.25, w * 6, w * 1.4)
        ctx:fillRect(-w * 0.8, h * 0.25 + w * 1.4, w * 1.6, h * 0.22)
        ctx:restore()
    end
    ctx:restore()
end
--- Jabs are thrown while the enemy centre is within this distance.
local PUNCH_RANGE = BALL_RADIUS * 5.5
--- Gap between two jabs (gloves alternate, so one may start while the other returns).
____exports.PUNCH_COOLDOWN = 0.2
____exports.JAB_DAMAGE = 3
--- Jab timeline (s): wind up, snap out, come back.
local PULL_TIME = 0.06
local THRUST_TIME = 0.08
local RETURN_TIME = 0.1
--- Glove tip distance from the ball centre at full extension.
local TIP_REACH = BALL_RADIUS * 4.5
--- A jab lands when the glove's path (rim → tip) passes within the enemy radius plus this.
local HIT_SLACK = BALL_RADIUS * 0.3
--- Landed jabs needed to start charging the haymaker.
____exports.COMBO_HITS = 4
____exports.CHARGE_TIME = 0.7
--- The haymaker only connects if the enemy is this close when the charge ends.
local HAYMAKER_RANGE = BALL_RADIUS * 5
____exports.HAYMAKER_DAMAGE = 15
local HAYMAKER_KNOCK = 360
local HAYMAKER_RETURN = 0.18
local GLOVE_REST = BALL_RADIUS * 1.45
local GLOVE_SPREAD = BALL_RADIUS * 1.85
local GLOVE_LENGTH = BALL_RADIUS * 1.2
--- Glove centre sits this far behind its tip.
local TIP_OFFSET = GLOVE_LENGTH * 0.5
local AIM_SMOOTHING = 12
local RING_INNER = BALL_RADIUS * 1.3
local RING_OUTER = BALL_RADIUS * 3
local RINGS = 3
local SPARK_TIME = 0.4
--- 拳皇 BOXER — two boxing gloves held at its sides. At close range it fires
-- rapid alternating jabs; every fifth landed jab it winds up for a moment
-- and throws a heavy haymaker that sends the enemy flying.
____exports.BoxerAbility = __TS__Class()
local BoxerAbility = ____exports.BoxerAbility
BoxerAbility.name = "BoxerAbility"
__TS__ClassExtends(BoxerAbility, Ability)
function BoxerAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.cooldown = 0
    self.nextGlove = 0
    self.punches = {nil, nil}
    self.combo = 0
    self.charge = -1
    self.spark = nil
    local e = self.enemy
    self.aim = dm.atan2(e.pos.y - owner.pos.y, e.pos.x - owner.pos.x)
end
function BoxerAbility.prototype.toEnemy(self)
    local o = self.owner.pos
    local e = self.enemy.pos
    return dm.atan2(e.y - o.y, e.x - o.x)
end
function BoxerAbility.prototype.enemyDistance(self)
    local o = self.owner.pos
    local e = self.enemy.pos
    return dm.hypot(e.x - o.x, e.y - o.y)
end
function BoxerAbility.prototype.update(self, dt)
    local e = self.enemy
    if e.alive then
        self.aim = lerpAngle(
            self.aim,
            self:toEnemy(),
            damp(AIM_SMOOTHING, dt)
        )
    end
    self.cooldown = math.max(0, self.cooldown - dt)
    if self.spark then
        local ____self_spark_0, ____age_1 = self.spark, "age"
        ____self_spark_0[____age_1] = ____self_spark_0[____age_1] + dt
        if self.spark.age >= SPARK_TIME then
            self.spark = nil
        end
    end
    do
        local i = 0
        while i < 2 do
            self:advancePunch(i, dt)
            i = i + 1
        end
    end
    if not self.world.combatActive or not e.alive then
        return
    end
    if self.charge >= 0 then
        self.charge = self.charge + dt
        if self.charge >= ____exports.CHARGE_TIME then
            self:releaseCharge()
        end
        return
    end
    if self.owner.disarmed or self.cooldown > 0 then
        return
    end
    if self:enemyDistance() > PUNCH_RANGE then
        return
    end
    local g = self.nextGlove
    if self.punches[g + 1] then
        return
    end
    self.punches[g + 1] = {
        t = 0,
        dir = self:toEnemy(),
        pull = PULL_TIME,
        thrust = THRUST_TIME,
        ret = RETURN_TIME,
        resolved = false
    }
    self.nextGlove = 1 - g
    self.cooldown = ____exports.PUNCH_COOLDOWN
    self.world:sound("whoosh", 0.18, 1.8)
end
function BoxerAbility.prototype.advancePunch(self, i, dt)
    local p = self.punches[i + 1]
    if not p then
        return
    end
    p.t = p.t + dt
    if p.t < p.pull and self.enemy.alive then
        p.dir = self:toEnemy()
    end
    if not p.resolved and p.t >= p.pull + p.thrust then
        p.resolved = true
        self:resolveJab(p)
    end
    if p.t >= p.pull + p.thrust + p.ret then
        self.punches[i + 1] = nil
    end
end
function BoxerAbility.prototype.resolveJab(self, p)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local o = self.owner.pos
    local nx = dm.cos(p.dir)
    local ny = dm.sin(p.dir)
    local tip = {x = o.x + nx * TIP_REACH, y = o.y + ny * TIP_REACH}
    local rim = {x = o.x + nx * self.owner.radius, y = o.y + ny * self.owner.radius}
    local contact = closestPointOnSegment(e.pos, rim, tip)
    if dm.hypot(contact.x - e.pos.x, contact.y - e.pos.y) > e.radius + HIT_SLACK then
        return
    end
    local dealt = self.world:damage(e, ____exports.JAB_DAMAGE, {kind = "punch", source = self.owner, at = contact})
    if dealt <= 0 or self.charge >= 0 then
        return
    end
    self.combo = self.combo + 1
    if self.combo >= ____exports.COMBO_HITS then
        self.charge = 0
        self.world:sound("zap", 0.3, 0.5)
    end
end
function BoxerAbility.prototype.releaseCharge(self)
    self.charge = -1
    self.combo = 0
    local e = self.enemy
    if self.owner.disarmed or self:enemyDistance() > HAYMAKER_RANGE then
        return
    end
    local dir = self:toEnemy()
    local g = self.nextGlove
    self.punches[g + 1] = {
        t = 0,
        dir = dir,
        pull = 0,
        thrust = 0,
        ret = HAYMAKER_RETURN,
        resolved = true
    }
    self.nextGlove = 1 - g
    self.cooldown = ____exports.PUNCH_COOLDOWN
    local nx = dm.cos(dir)
    local ny = dm.sin(dir)
    local at = {x = e.pos.x - nx * e.radius, y = e.pos.y - ny * e.radius}
    local dealt = self.world:damage(e, ____exports.HAYMAKER_DAMAGE, {
        kind = "punch",
        source = self.owner,
        at = at,
        knock = {x = nx * HAYMAKER_KNOCK, y = ny * HAYMAKER_KNOCK},
        shake = 7
    })
    if dealt > 0 then
        self.spark = {pos = {x = e.pos.x, y = e.pos.y}, age = 0}
    end
end
function BoxerAbility.prototype.restPose(self, side, dist)
    local a = self.aim + side * (math.pi / 2)
    return {
        x = dm.cos(a) * dist,
        y = dm.sin(a) * dist,
        angle = a
    }
end
function BoxerAbility.prototype.glovePose(self, i)
    local side = i == 0 and -1 or 1
    local charging = self.charge >= 0
    local rest = self:restPose(
        side,
        charging and lerp(
            GLOVE_REST,
            GLOVE_SPREAD,
            clamp(self.charge / 0.15, 0, 1)
        ) or GLOVE_REST
    )
    if charging then
        local j = dm.sin(self.world.time * 70 + i * 2) * 1.5
        rest.x = rest.x + dm.cos(rest.angle) * j
        rest.y = rest.y + dm.sin(rest.angle) * j
    end
    local p = self.punches[i + 1]
    if not p then
        return rest
    end
    local d = p.dir
    local perp = d + side * (math.pi / 2)
    local cocked = {
        x = dm.cos(d) * BALL_RADIUS * 0.7 + dm.cos(perp) * BALL_RADIUS * 0.75,
        y = dm.sin(d) * BALL_RADIUS * 0.7 + dm.sin(perp) * BALL_RADIUS * 0.75,
        angle = d
    }
    local out = {
        x = dm.cos(d) * (TIP_REACH - TIP_OFFSET),
        y = dm.sin(d) * (TIP_REACH - TIP_OFFSET),
        angle = d
    }
    if p.t < p.pull then
        return blendPose(
            rest,
            cocked,
            easeOut(p.t / p.pull)
        )
    end
    if p.t < p.pull + p.thrust then
        return blendPose(
            cocked,
            out,
            easeOut((p.t - p.pull) / p.thrust)
        )
    end
    return blendPose(
        out,
        rest,
        easeInOut((p.t - p.pull - p.thrust) / p.ret)
    )
end
function BoxerAbility.prototype.renderUnderBall(self, ctx)
    if self.charge < 0 then
        return
    end
    local o = self.owner.pos
    ctx:save()
    ctx.lineWidth = 1.5
    do
        local k = 0
        while k < RINGS do
            local u = (self.charge * 2.2 + k / RINGS) % 1
            ctx.strokeStyle = ("rgba(209,213,219," .. tostring(0.75 * (1 - u))) .. ")"
            ctx:beginPath()
            ctx:arc(
                o.x,
                o.y,
                lerp(RING_INNER, RING_OUTER, u),
                0,
                math.pi * 2
            )
            ctx:stroke()
            k = k + 1
        end
    end
    ctx:restore()
end
function BoxerAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade * self.owner.opacity
    if self.owner.alive then
        local o = self.owner.pos
        do
            local i = 0
            while i < 2 do
                local pose = self:glovePose(i)
                ____exports.drawGlove(
                    ctx,
                    o.x + pose.x,
                    o.y + pose.y,
                    pose.angle,
                    GLOVE_LENGTH,
                    i == 0 and -1 or 1
                )
                i = i + 1
            end
        end
    end
    if self.spark then
        local u = self.spark.age / SPARK_TIME
        ctx.globalAlpha = fade * (1 - u)
        drawCrossedSwords(ctx, self.spark.pos.x, self.spark.pos.y - BALL_RADIUS * 0.2, BALL_RADIUS * (1.1 + 0.4 * u))
    end
    ctx:restore()
end
function ____exports.drawBoxerPortrait(ctx, cx, cy, r, color)
    local bx = cx - r * 0.9
    local by = cy + r * 0.6
    local br = r * 0.85
    local k = br / BALL_RADIUS
    local aim = -0.45
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        bx,
        by,
        br,
        0,
        math.pi * 2
    )
    ctx:fill()
    local ga = aim + math.pi / 2
    ____exports.drawGlove(
        ctx,
        bx + dm.cos(ga) * GLOVE_REST * k,
        by + dm.sin(ga) * GLOVE_REST * k,
        ga,
        GLOVE_LENGTH * k,
        1
    )
    local jab = (TIP_REACH - TIP_OFFSET) * k
    ____exports.drawGlove(
        ctx,
        bx + dm.cos(aim) * jab,
        by + dm.sin(aim) * jab,
        aim,
        GLOVE_LENGTH * k,
        -1
    )
    ctx.strokeStyle = "rgba(255,255,255,0.6)"
    ctx.lineWidth = 1.5
    ctx:beginPath()
    for ____, off in ipairs({-0.32, 0, 0.32}) do
        local px = dm.cos(aim + math.pi / 2) * off * br
        local py = dm.sin(aim + math.pi / 2) * off * br
        ctx:moveTo(
            bx + px + dm.cos(aim) * br * 1.2,
            by + py + dm.sin(aim) * br * 1.2
        )
        ctx:lineTo(
            bx + px + dm.cos(aim) * br * 2,
            by + py + dm.sin(aim) * br * 2
        )
    end
    ctx:stroke()
end
____exports.boxerDef = {
    id = "boxer",
    nameEn = "BOXER",
    ruleValues = {
        punchCooldown = ____exports.PUNCH_COOLDOWN,
        jabDamage = ____exports.JAB_DAMAGE,
        comboHits = ____exports.COMBO_HITS,
        chargeTime = ____exports.CHARGE_TIME,
        haymakerDamage = ____exports.HAYMAKER_DAMAGE
    },
    palette = {ball = "#dc1c18", text = "#ffffff", accent = "#d02018"},
    mirrorPalette = {ball = "#7f1d1d", text = "#fee2e2", accent = "#f87171"},
    create = function(w, b) return __TS__New(____exports.BoxerAbility, w, b) end,
    drawPortrait = ____exports.drawBoxerPortrait
}
return ____exports
