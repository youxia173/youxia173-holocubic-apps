-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local OUTLINE, STEEL, HIGHLIGHT
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local damp = ____vec.damp
local distSq = ____vec.distSq
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
--- A trident centred on (x, y) with its centre prong pointing along `angle`.
-- `r` is the ball radius the proportions are based on.
function ____exports.drawTrident(ctx, x, y, angle, r)
    local k = r
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    local function skeleton()
        ctx:beginPath()
        ctx:moveTo(-1.62 * k, 0)
        ctx:lineTo(0.95 * k, 0)
        ctx:moveTo(0.98 * k, -0.36 * k)
        ctx:quadraticCurveTo(0.7 * k, 0, 0.98 * k, 0.36 * k)
        ctx:moveTo(0.85 * k, 0)
        ctx:lineTo(1.6 * k, 0)
        for ____, s in ipairs({-1, 1}) do
            ctx:moveTo(0.98 * k, 0.36 * s * k)
            ctx:quadraticCurveTo(1.25 * k, 0.38 * s * k, 1.44 * k, 0.48 * s * k)
        end
    end
    local function heads()
        ctx:beginPath()
        ctx:moveTo(1.85 * k, 0)
        ctx:lineTo(1.55 * k, 0.15 * k)
        ctx:lineTo(1.6 * k, 0)
        ctx:lineTo(1.55 * k, -0.15 * k)
        ctx:closePath()
        for ____, s in ipairs({-1, 1}) do
            ctx:moveTo(1.66 * k, 0.55 * s * k)
            ctx:lineTo(1.42 * k, 0.56 * s * k)
            ctx:lineTo(1.43 * k, 0.4 * s * k)
            ctx:lineTo(1.39 * k, 0.32 * s * k)
            ctx:lineTo(1.5 * k, 0.43 * s * k)
            ctx:closePath()
        end
        ctx:moveTo(-1.85 * k, 0)
        ctx:lineTo(-1.6 * k, 0.09 * k)
        ctx:lineTo(-1.6 * k, -0.09 * k)
        ctx:closePath()
    end
    local w = 0.13 * k
    ctx.strokeStyle = OUTLINE
    ctx.lineWidth = w + 2.4
    skeleton()
    ctx:stroke()
    ctx.fillStyle = STEEL
    heads()
    ctx.lineWidth = 2.4
    ctx:stroke()
    ctx:fill()
    ctx.strokeStyle = STEEL
    ctx.lineWidth = w
    skeleton()
    ctx:stroke()
    ctx.fillStyle = STEEL
    ctx.strokeStyle = OUTLINE
    ctx.lineWidth = 1.2
    ctx:beginPath()
    ctx:rect(0.6 * k, -0.11 * k, 0.14 * k, 0.22 * k)
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = HIGHLIGHT
    ctx.lineWidth = math.max(0.8, w * 0.35)
    ctx:beginPath()
    ctx:moveTo(-1.5 * k, -w * 0.22)
    ctx:lineTo(0.55 * k, -w * 0.22)
    ctx:moveTo(0.9 * k, -w * 0.22)
    ctx:lineTo(1.62 * k, -w * 0.22)
    ctx:moveTo(1.02 * k, -0.38 * k)
    ctx:quadraticCurveTo(1.25 * k, -0.41 * k, 1.42 * k, -0.5 * k)
    ctx:stroke()
    ctx.fillStyle = HIGHLIGHT
    ctx:beginPath()
    ctx:moveTo(1.82 * k, -0.01 * k)
    ctx:lineTo(1.58 * k, -0.11 * k)
    ctx:lineTo(1.62 * k, -0.02 * k)
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
local FIRST_THROW = 0.3
--- Time between throws, measured from the previous throw (s).
____exports.THROW_INTERVAL = 3.3
--- The trident swings round to face the enemy this long before it is thrown (s).
local AIM_TIME = 0.18
____exports.THROW_SPEED = 850
____exports.MAX_RANGE = 420
____exports.RETURN_SPEED = 1600
____exports.TRIDENT_DAMAGE = 14
--- Tip reach added to the enemy's radius.
local HIT_REACH = BALL_RADIUS * 0.5
--- Time spent stuck in the enemy, or hanging in the air after a miss (s).
____exports.STICK_TIME = 0.35
local HIT_SHAKE = 6
--- Total length, butt spike to centre-prong tip.
____exports.TRIDENT_LENGTH = BALL_RADIUS * 3.7
--- Span across the outer prongs.
____exports.HEAD_WIDTH = BALL_RADIUS * 1.1
--- Resting spot relative to the heading: behind the ball and off to its right ("below" when moving right).
local REST_BACK = BALL_RADIUS * 0.85
local REST_SIDE = BALL_RADIUS * 1.35
--- How deep the tip sinks into a struck ball, as a fraction of its radius.
local EMBED_DEPTH = 0.55
--- Rate the resting trident follows the heading (1/s).
local FOLLOW_RATE = 9
local AIM_RATE = 22
--- 三叉戟 — Trident: a steel trident floats beside the ball. Every two seconds
-- it swings towards the enemy and is hurled straight at where the enemy is
-- standing. A hit skewers the target for a moment before the trident flies
-- back to its owner; a dodged throw hangs at the end of its range, then
-- returns.
____exports.TridentAbility = __TS__Class()
local TridentAbility = ____exports.TridentAbility
TridentAbility.name = "TridentAbility"
__TS__ClassExtends(TridentAbility, Ability)
function TridentAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.state = "home"
    self.nextThrowAt = FIRST_THROW
    self.aimTimer = 0
    self.origin = {x = 0, y = 0}
    self.dir = {x = 1, y = 0}
    self.motion = {x = 1, y = 0}
    self.stateTimer = 0
    self.stuckOffset = {x = 0, y = 0}
    self.stuckIn = nil
    self.heading = dm.atan2(owner.vel.y, owner.vel.x)
    self.angle = self.heading
    self.pos = self:restPosition()
end
function TridentAbility.prototype.restPosition(self)
    local o = self.owner.pos
    local c = dm.cos(self.heading)
    local s = dm.sin(self.heading)
    return {x = o.x - c * REST_BACK - s * REST_SIDE, y = o.y - s * REST_BACK + c * REST_SIDE}
end
function TridentAbility.prototype.update(self, dt)
    local v = self.owner.vel
    if v.x * v.x + v.y * v.y > 1 then
        self.heading = lerpAngle(
            self.heading,
            dm.atan2(v.y, v.x),
            damp(FOLLOW_RATE, dt)
        )
    end
    repeat
        local ____switch6 = self.state
        local ____cond6 = ____switch6 == "home"
        if ____cond6 then
            self:updateHome(dt)
            break
        end
        ____cond6 = ____cond6 or ____switch6 == "flying"
        if ____cond6 then
            self:updateFlight(dt)
            break
        end
        ____cond6 = ____cond6 or ____switch6 == "stuck"
        if ____cond6 then
            self:updateStuck(dt)
            break
        end
        ____cond6 = ____cond6 or ____switch6 == "hanging"
        if ____cond6 then
            self.stateTimer = self.stateTimer - dt
            if self.stateTimer <= 0 then
                self:startReturn()
            end
            break
        end
        ____cond6 = ____cond6 or ____switch6 == "returning"
        if ____cond6 then
            self:updateReturn(dt)
            break
        end
    until true
end
function TridentAbility.prototype.updateHome(self, dt)
    self.pos = self:restPosition()
    local e = self.enemy
    local canThrow = self.world.combatActive and not self.owner.disarmed and e.alive
    local aiming = canThrow and self.world.fightTime >= self.nextThrowAt - AIM_TIME
    if aiming then
        self.aimTimer = self.aimTimer + dt
        local aim = dm.atan2(e.pos.y - self.pos.y, e.pos.x - self.pos.x)
        self.angle = lerpAngle(
            self.angle,
            aim,
            damp(AIM_RATE, dt)
        )
        if self.aimTimer >= AIM_TIME and self.world.fightTime >= self.nextThrowAt then
            self:throw()
        end
        return
    end
    self.aimTimer = 0
    self.angle = lerpAngle(
        self.angle,
        self.heading,
        damp(FOLLOW_RATE, dt)
    )
end
function TridentAbility.prototype.throw(self)
    local e = self.enemy.pos
    local dx = e.x - self.pos.x
    local dy = e.y - self.pos.y
    local d = dm.hypot(dx, dy) or 1
    self.dir = {x = dx / d, y = dy / d}
    self.motion = self.dir
    self.angle = dm.atan2(dy, dx)
    self.origin = {x = self.pos.x, y = self.pos.y}
    self.state = "flying"
    self.aimTimer = 0
    self.nextThrowAt = self.world.fightTime + ____exports.THROW_INTERVAL
    self.world:sound("throw", 0.7, 0.75)
end
function TridentAbility.prototype.updateFlight(self, dt)
    local before = self.tip
    local travelled = dm.hypot(self.pos.x - self.origin.x, self.pos.y - self.origin.y)
    local step = math.min(____exports.THROW_SPEED * dt, ____exports.MAX_RANGE - travelled)
    local ____self_pos_0, ____x_1 = self.pos, "x"
    ____self_pos_0[____x_1] = ____self_pos_0[____x_1] + self.dir.x * step
    local ____self_pos_2, ____y_3 = self.pos, "y"
    ____self_pos_2[____y_3] = ____self_pos_2[____y_3] + self.dir.y * step
    local after = self.tip
    local e = self.enemy
    if e.alive and self.world.combatActive then
        local p = closestPointOnSegment(e.pos, before, after)
        local reach = e.radius + HIT_REACH
        if distSq(p, e.pos) < reach * reach then
            local dealt = self.world:damage(e, ____exports.TRIDENT_DAMAGE, {kind = "trident", source = self.owner, at = p, shake = HIT_SHAKE})
            if dealt > 0 then
                self:stick(e)
            else
                self:hang()
            end
            return
        end
    end
    if travelled + step >= ____exports.MAX_RANGE - 0.000001 then
        self:hang()
    end
end
function TridentAbility.prototype.stick(self, e)
    local t = self.tip
    local ox = t.x - e.pos.x
    local oy = t.y - e.pos.y
    local d = dm.hypot(ox, oy) or 1
    local depth = e.radius * EMBED_DEPTH
    local tip = {x = e.pos.x + ox / d * depth, y = e.pos.y + oy / d * depth}
    local h = ____exports.TRIDENT_LENGTH / 2
    self.pos = {
        x = tip.x - dm.cos(self.angle) * h,
        y = tip.y - dm.sin(self.angle) * h
    }
    self.stuckOffset = {x = self.pos.x - e.pos.x, y = self.pos.y - e.pos.y}
    self.stuckIn = e
    self.state = "stuck"
    self.stateTimer = ____exports.STICK_TIME
end
function TridentAbility.prototype.hang(self)
    self.state = "hanging"
    self.stateTimer = ____exports.STICK_TIME
end
function TridentAbility.prototype.updateStuck(self, dt)
    local e = self.stuckIn
    if e then
        self.pos = {x = e.pos.x + self.stuckOffset.x, y = e.pos.y + self.stuckOffset.y}
    end
    self.stateTimer = self.stateTimer - dt
    if self.stateTimer <= 0 then
        self:startReturn()
    end
end
function TridentAbility.prototype.startReturn(self)
    self.state = "returning"
    self.stuckIn = nil
    self.world:sound("whoosh", 0.35, 1.2)
end
function TridentAbility.prototype.updateReturn(self, dt)
    local home = self:restPosition()
    local dx = home.x - self.pos.x
    local dy = home.y - self.pos.y
    local d = dm.hypot(dx, dy)
    local step = ____exports.RETURN_SPEED * dt
    if d <= step then
        self.pos = home
        self.state = "home"
        self.world:sound("clack", 0.25, 1.6)
        return
    end
    self.motion = {x = dx / d, y = dy / d}
    local ____self_pos_4, ____x_5 = self.pos, "x"
    ____self_pos_4[____x_5] = ____self_pos_4[____x_5] + dx / d * step
    local ____self_pos_6, ____y_7 = self.pos, "y"
    ____self_pos_6[____y_7] = ____self_pos_6[____y_7] + dy / d * step
    local away = dm.atan2(-dy, -dx)
    local target = d < BALL_RADIUS * 3 and self.heading or away
    self.angle = lerpAngle(
        self.angle,
        target,
        damp(12, dt)
    )
end
function TridentAbility.prototype.renderUnderBall(self, ctx)
    if self.state ~= "home" then
        return
    end
    ctx:save()
    ctx.globalAlpha = self.presence
    ____exports.drawTrident(
        ctx,
        self.pos.x,
        self.pos.y,
        self.angle,
        BALL_RADIUS
    )
    ctx:restore()
end
function TridentAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or self.state == "home" then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    if self.state == "flying" or self.state == "returning" then
        local m = self.motion
        local n = {x = -m.y, y = m.x}
        local rear = {x = self.pos.x - m.x * ____exports.TRIDENT_LENGTH * 0.5, y = self.pos.y - m.y * ____exports.TRIDENT_LENGTH * 0.5}
        ctx.strokeStyle = "rgba(160,236,240,0.28)"
        ctx.lineWidth = 2
        ctx.lineCap = "round"
        ctx:beginPath()
        for ____, off in ipairs({-0.3, 0, 0.3}) do
            local sx = rear.x + n.x * off * ____exports.HEAD_WIDTH
            local sy = rear.y + n.y * off * ____exports.HEAD_WIDTH
            local len = ____exports.TRIDENT_LENGTH * (off == 0 and 0.8 or 0.5)
            ctx:moveTo(sx, sy)
            ctx:lineTo(sx - m.x * len, sy - m.y * len)
        end
        ctx:stroke()
    end
    ____exports.drawTrident(
        ctx,
        self.pos.x,
        self.pos.y,
        self.angle,
        BALL_RADIUS
    )
    ctx:restore()
end
__TS__SetDescriptor(
    TridentAbility.prototype,
    "tip",
    {get = function(self)
        local h = ____exports.TRIDENT_LENGTH / 2
        return {
            x = self.pos.x + dm.cos(self.angle) * h,
            y = self.pos.y + dm.sin(self.angle) * h
        }
    end},
    true
)
OUTLINE = "#0b3338"
STEEL = "#3f9aa0"
HIGHLIGHT = "#a6e6e8"
function ____exports.drawTridentPortrait(ctx, cx, cy, r, color)
    local bx = cx - r * 0.55
    local by = cy + r * 0.45
    ____exports.drawTrident(
        ctx,
        cx + r * 0.45,
        cy - r * 0.15,
        -0.95,
        r
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        bx,
        by,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.tridentDef = {
    id = "trident",
    nameEn = "TRIDENT",
    ruleValues = {throwInterval = ____exports.THROW_INTERVAL, maxRange = ____exports.MAX_RANGE, tridentDamage = ____exports.TRIDENT_DAMAGE, stickTime = ____exports.STICK_TIME},
    palette = {ball = "#00b8c0", text = "#ffffff", accent = "#1ab5ba"},
    mirrorPalette = {ball = "#0f766e", text = "#ccfbf1", accent = "#2dd4bf"},
    create = function(w, b) return __TS__New(____exports.TridentAbility, w, b) end,
    drawPortrait = ____exports.drawTridentPortrait
}
return ____exports
