-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local octagonPath, NOSE_REACH, BODY_RADIUS, NOSE_BASE, NOSE_HALF_WIDTH, BOOSTER_FRONT, BOOSTER_BACK, BOOSTER_OFFSET, BOOSTER_HALF
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local damp = ____vec.damp
local distSq = ____vec.distSq
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
function octagonPath(ctx, R)
    ctx:beginPath()
    do
        local i = 0
        while i < 8 do
            local a = math.pi / 8 + i * math.pi / 4
            local px = dm.cos(a) * R
            local py = dm.sin(a) * R
            if i == 0 then
                ctx:moveTo(px, py)
            else
                ctx:lineTo(px, py)
            end
            i = i + 1
        end
    end
    ctx:closePath()
end
--- The rocket sprite centred on the ball, nose along `angle`. `flame` is the
-- exhaust length in radii (0 = off); `time` drives its flicker; `flash`
-- re-applies the hit flash the opaque body would otherwise hide.
function ____exports.drawRocket(ctx, x, y, angle, r, color, flame, time, flash)
    if flash == nil then
        flash = 0
    end
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.lineJoin = "round"
    if flame > 0 then
        for ____, side in ipairs({-1, 1}) do
            local fy = side * BOOSTER_OFFSET * r
            local flick = 0.8 + 0.2 * dm.sin(time * 70 + side * 2.1) + 0.1 * dm.sin(time * 113 + side)
            local len = flame * r * flick
            local x0 = BOOSTER_BACK * r
            ctx.fillStyle = "rgba(255,122,26,0.9)"
            ctx:beginPath()
            ctx:moveTo(x0, fy - BOOSTER_HALF * r * 0.9)
            ctx:quadraticCurveTo(x0 - len * 0.6, fy - BOOSTER_HALF * r * 0.7, x0 - len, fy)
            ctx:quadraticCurveTo(x0 - len * 0.6, fy + BOOSTER_HALF * r * 0.7, x0, fy + BOOSTER_HALF * r * 0.9)
            ctx:closePath()
            ctx:fill()
            ctx.fillStyle = "rgba(255,230,110,0.95)"
            ctx:beginPath()
            ctx:moveTo(x0, fy - BOOSTER_HALF * r * 0.45)
            ctx:quadraticCurveTo(x0 - len * 0.35, fy - BOOSTER_HALF * r * 0.35, x0 - len * 0.55, fy)
            ctx:quadraticCurveTo(x0 - len * 0.35, fy + BOOSTER_HALF * r * 0.35, x0, fy + BOOSTER_HALF * r * 0.45)
            ctx:closePath()
            ctx:fill()
        end
    end
    for ____, side in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:moveTo(-0.45 * r, side * 0.6 * r)
        ctx:lineTo(-1.45 * r, side * 1.2 * r)
        ctx:lineTo(-1.78 * r, side * 1.12 * r)
        ctx:lineTo(-1.3 * r, side * 0.55 * r)
        ctx:closePath()
        ctx.fillStyle = color
        ctx:fill()
        ctx.fillStyle = "rgba(40,0,0,0.45)"
        ctx:fill()
        ctx.strokeStyle = "rgba(0,0,0,0.55)"
        ctx.lineWidth = 1.2
        ctx:stroke()
    end
    for ____, side in ipairs({-1, 1}) do
        local cy = side * BOOSTER_OFFSET * r
        local h = BOOSTER_HALF * r
        local x0 = BOOSTER_BACK * r
        local x1 = BOOSTER_FRONT * r
        ctx.fillStyle = "#2b2f36"
        ctx:beginPath()
        ctx:moveTo(x0 - 0.08 * r, cy - h * 0.8)
        ctx:lineTo(x0 + 0.06 * r, cy - h)
        ctx:lineTo(x0 + 0.06 * r, cy + h)
        ctx:lineTo(x0 - 0.08 * r, cy + h * 0.8)
        ctx:closePath()
        ctx:fill()
        local grad = ctx:createLinearGradient(0, cy - h, 0, cy + h)
        grad:addColorStop(0, "#7b828d")
        grad:addColorStop(0.35, "#4b515a")
        grad:addColorStop(1, "#2f343b")
        ctx.fillStyle = grad
        ctx:fillRect(x0, cy - h, x1 - x0, h * 2)
        ctx.fillStyle = color
        ctx:fillRect(x0 + 0.18 * r, cy - h, 0.16 * r, h * 2)
        ctx.strokeStyle = "rgba(0,0,0,0.6)"
        ctx.lineWidth = 1
        ctx:strokeRect(x0, cy - h, x1 - x0, h * 2)
    end
    local tip = NOSE_REACH * r
    local base = NOSE_BASE * r
    local hw = NOSE_HALF_WIDTH * r
    local nose = ctx:createLinearGradient(0, -hw, 0, hw)
    nose:addColorStop(0, "#f4f6f8")
    nose:addColorStop(0.45, "#c3c9d1")
    nose:addColorStop(1, "#7d8590")
    ctx.fillStyle = nose
    ctx:beginPath()
    ctx:moveTo(base, -hw)
    ctx:quadraticCurveTo(base + (tip - base) * 0.55, -hw * 0.85, tip, 0)
    ctx:quadraticCurveTo(base + (tip - base) * 0.55, hw * 0.85, base, hw)
    ctx:closePath()
    ctx:fill()
    ctx.strokeStyle = "#5b626c"
    ctx.lineWidth = 1.2
    ctx:stroke()
    local R = BODY_RADIUS * r
    local inner = R * 0.78
    octagonPath(ctx, R)
    ctx.fillStyle = color
    ctx:fill()
    ctx:save()
    ctx:clip()
    octagonPath(ctx, inner)
    ctx.fillStyle = "rgba(0,0,0,0.12)"
    ctx:fill()
    ctx.strokeStyle = "rgba(255,255,255,0.28)"
    ctx.lineWidth = 1.5
    ctx:stroke()
    ctx.strokeStyle = "rgba(0,0,0,0.22)"
    ctx.lineWidth = 1
    ctx:beginPath()
    do
        local i = 0
        while i < 8 do
            local a = math.pi / 8 + i * math.pi / 4
            ctx:moveTo(
                dm.cos(a) * inner,
                dm.sin(a) * inner
            )
            ctx:lineTo(
                dm.cos(a) * R,
                dm.sin(a) * R
            )
            i = i + 1
        end
    end
    ctx:stroke()
    if flash > 0 then
        ctx.fillStyle = ("rgba(255,255,255," .. tostring(math.min(1, flash / 0.12) * 0.75)) .. ")"
        ctx:fillRect(-R, -R, R * 2, R * 2)
    end
    ctx:restore()
    octagonPath(ctx, R)
    ctx.strokeStyle = "rgba(60,0,0,0.75)"
    ctx.lineWidth = 2
    ctx:stroke()
    ctx:restore()
end
local FIRST_CHARGE = 1.5
--- Cooldown measured from the end of a dash (s).
____exports.DASH_COOLDOWN = 3
____exports.CHARGE_TIME = 0.8
____exports.DASH_TIME = 0.45
____exports.DASH_SPEED = 900
--- Max turn rate of the nose while aiming (rad/s).
local AIM_TURN_RATE = 10
--- Smoothing rate of the heading following the velocity while cruising (1/s).
local HEADING_FOLLOW = 12
NOSE_REACH = 2.3
____exports.RAM_DAMAGE = 22
local RAM_KNOCK = 400
local RAM_SHAKE = 8
BODY_RADIUS = 1.08
NOSE_BASE = 0.7
NOSE_HALF_WIDTH = 0.55
BOOSTER_FRONT = -0.6
BOOSTER_BACK = -1.7
BOOSTER_OFFSET = 0.4
BOOSTER_HALF = 0.25
--- 火箭 (ROCKET) — an octagonal rocket that bounces around nose-first. Every
-- few seconds it stops dead, swings its nose onto the enemy, then fires its
-- boosters and rockets forward in a straight line. Spearing the enemy with
-- the nose deals a heavy blow and ends the dash.
____exports.RocketAbility = __TS__Class()
local RocketAbility = ____exports.RocketAbility
RocketAbility.name = "RocketAbility"
__TS__ClassExtends(RocketAbility, Ability)
function RocketAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.phase = "cruise"
    self.cooldown = FIRST_CHARGE
    self.heading = 0
    self.phaseTime = 0
    self.dashDir = {x = 1, y = 0}
    local v = owner.vel
    if v.x ~= 0 or v.y ~= 0 then
        self.heading = dm.atan2(v.y, v.x)
    end
end
function RocketAbility.prototype.prePhysics(self, dt)
    if self.phase == "dash" then
        self:dashStep(dt)
    end
end
function RocketAbility.prototype.update(self, dt)
    local o = self.owner
    if not self.world.combatActive then
        if self.phase ~= "cruise" then
            self:stop(false)
        end
        self:followVelocity(dt)
        return
    end
    repeat
        local ____switch9 = self.phase
        local ____cond9 = ____switch9 == "cruise"
        if ____cond9 then
            do
                self:followVelocity(dt)
                self.cooldown = math.max(0, self.cooldown - dt)
                local e = self.enemy
                if self.cooldown > 0 or o.disarmed or o.rooted or o.attachedTo or not e.alive then
                    return
                end
                self:beginCharge()
                return
            end
        end
        ____cond9 = ____cond9 or ____switch9 == "charge"
        if ____cond9 then
            do
                if o.disarmed or o.rooted then
                    self:stop(true)
                    return
                end
                self.phaseTime = self.phaseTime + dt
                local e = self.enemy
                local want = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
                local turn = AIM_TURN_RATE * dt
                self.heading = self.heading + clamp(
                    angleDiff(self.heading, want),
                    -turn,
                    turn
                )
                if self.phaseTime >= ____exports.CHARGE_TIME then
                    self:beginDash()
                end
                return
            end
        end
        ____cond9 = ____cond9 or ____switch9 == "dash"
        if ____cond9 then
            return
        end
    until true
end
function RocketAbility.prototype.onOwnerDamaged(self, _amount, _opts)
    if self.owner.hp <= 0 and self.phase ~= "cruise" then
        self:stop(false)
    end
end
function RocketAbility.prototype.followVelocity(self, dt)
    local v = self.owner.vel
    if v.x * v.x + v.y * v.y < 1 then
        return
    end
    self.heading = lerpAngle(
        self.heading,
        dm.atan2(v.y, v.x),
        damp(HEADING_FOLLOW, dt)
    )
end
function RocketAbility.prototype.beginCharge(self)
    local o = self.owner
    self.phase = "charge"
    self.phaseTime = 0
    o.pinned = true
    o.vel = {x = 0, y = 0}
    self.world:sound("zap", 0.3, 0.6)
end
function RocketAbility.prototype.beginDash(self)
    local o = self.owner
    self.phase = "dash"
    self.phaseTime = 0
    self.dashDir = {
        x = dm.cos(self.heading),
        y = dm.sin(self.heading)
    }
    o.vel = {x = self.dashDir.x * ____exports.DASH_SPEED, y = self.dashDir.y * ____exports.DASH_SPEED}
    self.world:sound("whoosh", 0.9, 0.7)
    self.world:sound("explosion", 0.25, 1.8)
end
function RocketAbility.prototype.dashStep(self, dt)
    local o = self.owner
    if not self.world.combatActive or o.rooted then
        self:stop(false)
        return
    end
    local d = self.dashDir
    local s = self.world.size
    local r = o.radius
    local nx = o.pos.x + d.x * ____exports.DASH_SPEED * dt
    local ny = o.pos.y + d.y * ____exports.DASH_SPEED * dt
    o.pos.x = clamp(nx, r, s - r)
    o.pos.y = clamp(ny, r, s - r)
    local hitWall = o.pos.x ~= nx or o.pos.y ~= ny
    self.heading = dm.atan2(d.y, d.x)
    self:emitExhaust()
    local e = self.enemy
    if e.alive then
        local tip = {x = o.pos.x + d.x * r * NOSE_REACH, y = o.pos.y + d.y * r * NOSE_REACH}
        local p = closestPointOnSegment(e.pos, o.pos, tip)
        if distSq(p, e.pos) < e.radius * e.radius then
            self.world:damage(e, ____exports.RAM_DAMAGE, {
                kind = "ram",
                source = o,
                at = p,
                knock = {x = d.x * RAM_KNOCK, y = d.y * RAM_KNOCK},
                shake = RAM_SHAKE
            })
            self:stop(true)
            return
        end
    end
    self.phaseTime = self.phaseTime + dt
    if hitWall or self.phaseTime >= ____exports.DASH_TIME then
        self:stop(true)
    end
end
function RocketAbility.prototype.stop(self, restartCooldown)
    local o = self.owner
    local dir = self.phase == "dash" and self.dashDir or ({
        x = dm.cos(self.heading),
        y = dm.sin(self.heading)
    })
    self.phase = "cruise"
    self.phaseTime = 0
    o.pinned = false
    if not o.rooted then
        o.vel = {x = dir.x * o.baseSpeed, y = dir.y * o.baseSpeed}
    end
    if restartCooldown then
        self.cooldown = ____exports.DASH_COOLDOWN
    end
end
function RocketAbility.prototype.emitExhaust(self)
    local o = self.owner
    local r = o.radius
    local c = dm.cos(self.heading)
    local sn = dm.sin(self.heading)
    local back = self.heading + math.pi
    for ____, side in ipairs({-1, 1}) do
        local lx = (BOOSTER_BACK - 0.05) * r
        local ly = side * BOOSTER_OFFSET * r
        local at = {x = o.pos.x + lx * c - ly * sn, y = o.pos.y + lx * sn + ly * c}
        self.world.effects:burst(at, {
            count = 2,
            color = {"#ff7a1a", "#ffb02e", "#ffe066", "#e2401c"},
            speed = {60, 220},
            size = {2, 4},
            life = {0.25, 0.5},
            direction = back,
            spread = 0.35,
            drag = 2.5,
            front = false,
            jitter = 2
        })
    end
    if self.world.effects:random() < 0.25 then
        local lx = BOOSTER_BACK * r
        self.world.effects:burst({x = o.pos.x + lx * c, y = o.pos.y + lx * sn}, {
            count = 1,
            color = {"#6b7280", "#9ca3af"},
            shape = "smoke",
            speed = {20, 60},
            size = {5, 8},
            life = {0.4, 0.7},
            direction = back,
            spread = 0.6,
            endScale = 2,
            front = false
        })
    end
end
function RocketAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local r = o.radius * o.drawScale
    local t = self.world.time
    local flame = 0
    if self.phase == "charge" then
        local u = clamp(self.phaseTime / ____exports.CHARGE_TIME, 0, 1)
        flame = 0.15 + 0.35 * u
        ctx:save()
        ctx.strokeStyle = ("rgba(79,179,255," .. tostring(0.45 + 0.5 * u)) .. ")"
        ctx.lineWidth = 2
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            r * (1.6 - 0.3 * u),
            0,
            math.pi * 2
        )
        ctx:stroke()
        ctx:restore()
    elseif self.phase == "dash" then
        flame = 1.1
    end
    ____exports.drawRocket(
        ctx,
        o.pos.x,
        o.pos.y,
        self.heading,
        r,
        o.color,
        flame,
        t,
        o.flash
    )
end
function ____exports.drawRocketPortrait(ctx, cx, cy, r, color)
    local a = -0.62
    local x = cx - dm.cos(a) * r * 0.2
    local y = cy - dm.sin(a) * r * 0.2
    ____exports.drawRocket(
        ctx,
        x,
        y,
        a,
        r * 0.95,
        color,
        0.7,
        0.3
    )
end
____exports.rocketDef = {
    id = "rocket",
    nameEn = "ROCKET",
    ruleValues = {dashCooldown = ____exports.DASH_COOLDOWN, chargeTime = ____exports.CHARGE_TIME, dashTime = ____exports.DASH_TIME, ramDamage = ____exports.RAM_DAMAGE},
    palette = {ball = "#e73125", text = "#ffffff", accent = "#e73125"},
    mirrorPalette = {ball = "#2563eb", text = "#ffffff", accent = "#3b82f6"},
    create = function(w, b) return __TS__New(____exports.RocketAbility, w, b) end,
    drawPortrait = ____exports.drawRocketPortrait
}
return ____exports
