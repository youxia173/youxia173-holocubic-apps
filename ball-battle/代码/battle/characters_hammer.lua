-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local HEAD_DISTANCE, HEAD_HALF_LENGTH, HEAD_HALF_DEPTH
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local circleBoxContact = ____geometry.circleBoxContact
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local roundRectPath = ____draw.roundRectPath
--- Draws the handle from the ball rim and the head, with the arm pointing at `angle`.
function ____exports.drawHammer(ctx, cx, cy, angle, r, flash)
    local k = r / BALL_RADIUS
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local headX = HEAD_DISTANCE * k
    local depth = HEAD_HALF_DEPTH * k
    local half = HEAD_HALF_LENGTH * k
    local gripW = r * 0.36
    ctx.fillStyle = "#9ca3af"
    ctx:fillRect(r * 0.85, -gripW * 0.6, r * 0.3, gripW * 1.2)
    ctx.fillStyle = "#7f1d1d"
    ctx:fillRect(r * 1.15, -gripW / 2, headX - depth - r * 1.15, gripW)
    ctx.strokeStyle = "#fef2f2"
    ctx.lineWidth = 2
    ctx:beginPath()
    do
        local x = r * 1.3
        while x < headX - depth - 2 do
            ctx:moveTo(x, -gripW / 2)
            ctx:lineTo(x + 4 * k, gripW / 2)
            x = x + 7 * k
        end
    end
    ctx:stroke()
    local steel = ctx:createLinearGradient(0, -half, 0, half)
    steel:addColorStop(0, "#f1f5f9")
    steel:addColorStop(0.5, "#94a3b8")
    steel:addColorStop(1, "#e2e8f0")
    ctx.fillStyle = flash and "#ffffff" or steel
    roundRectPath(
        ctx,
        headX - depth,
        -half,
        depth * 2,
        half * 2,
        4 * k
    )
    ctx:fill()
    ctx.strokeStyle = "#334155"
    ctx.lineWidth = 1.5
    ctx:stroke()
    ctx.fillStyle = "#cbd5e1"
    ctx:fillRect(headX - depth, -half, depth * 2, half * 0.22)
    ctx:fillRect(headX - depth, half * 0.78, depth * 2, half * 0.22)
    ctx.fillStyle = "#dc2626"
    ctx:fillRect(headX - depth, -half * 0.28, depth * 2, half * 0.56)
    ctx.fillStyle = "#f8fafc"
    ctx:beginPath()
    ctx:arc(
        headX,
        0,
        depth * 0.32,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
--- Spin rate of the hammer arm (rad/s, clockwise on screen).
local SPIN_SPEED = 250 * math.pi / 180
HEAD_DISTANCE = BALL_RADIUS * 3
HEAD_HALF_LENGTH = BALL_RADIUS * 1.3
HEAD_HALF_DEPTH = BALL_RADIUS * 0.58
____exports.HAMMER_DAMAGE = 10
--- Minimum gap between two hits on the same target (s).
____exports.HIT_COOLDOWN = 1.45
____exports.DISARM_DURATION = 2.5
local KNOCK = 360
--- 锤神 — a war hammer bolted to the ball spins around it nonstop. Every
-- head hit smashes for a flat 10 and disarms the victim, stopping it from
-- starting new attacks for a few seconds.
____exports.HammerAbility = __TS__Class()
local HammerAbility = ____exports.HammerAbility
HammerAbility.name = "HammerAbility"
__TS__ClassExtends(HammerAbility, Ability)
function HammerAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.cooldown = 0
    self.smashFlash = 0
    self.angle = world.rng:range(0, math.pi * 2)
end
function HammerAbility.prototype.headBox(self)
    local o = self.owner.pos
    return {
        center = {
            x = o.x + dm.cos(self.angle) * HEAD_DISTANCE,
            y = o.y + dm.sin(self.angle) * HEAD_DISTANCE
        },
        angle = self.angle + math.pi / 2,
        halfLength = HEAD_HALF_LENGTH,
        halfWidth = HEAD_HALF_DEPTH
    }
end
function HammerAbility.prototype.update(self, dt)
    self.cooldown = math.max(0, self.cooldown - dt)
    self.smashFlash = math.max(0, self.smashFlash - dt)
    if not self.world.combatActive then
        return
    end
    self.angle = self.angle + SPIN_SPEED * dt
    if self.cooldown > 0 or self.owner.disarmed then
        return
    end
    local e = self.enemy
    if not e.alive then
        return
    end
    local contact = circleBoxContact(
        e.pos,
        e.radius,
        self:headBox()
    )
    if not contact then
        return
    end
    self.cooldown = ____exports.HIT_COOLDOWN
    self.smashFlash = 0.15
    local out = {
        x = dm.cos(self.angle),
        y = dm.sin(self.angle)
    }
    local swing = {
        x = -dm.sin(self.angle),
        y = dm.cos(self.angle)
    }
    local dealt = self.world:damage(e, ____exports.HAMMER_DAMAGE, {
        kind = "hammer",
        source = self.owner,
        at = contact,
        knock = {x = (out.x * 0.6 + swing.x * 0.8) * KNOCK, y = (out.y * 0.6 + swing.y * 0.8) * KNOCK},
        shake = 7
    })
    if dealt > 0 and e.alive then
        e:applyDisarm(____exports.DISARM_DURATION)
        self.world:sound("disarm", 0.5)
    end
end
function HammerAbility.prototype.renderUnderBall(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local o = self.owner.pos
    ctx:save()
    ctx.globalAlpha = fade
    if self.world.combatActive then
        ctx.lineCap = "butt"
        ctx.lineWidth = HEAD_HALF_DEPTH * 2
        local steps = 8
        local sweep = 0.7
        do
            local i = 0
            while i < steps do
                local a0 = self.angle - sweep + i / steps * sweep
                ctx.strokeStyle = ("rgba(203,213,225," .. tostring(0.025 + 0.03 * (i / steps))) .. ")"
                ctx:beginPath()
                ctx:arc(
                    o.x,
                    o.y,
                    HEAD_DISTANCE,
                    a0,
                    a0 + sweep / steps + 0.01
                )
                ctx:stroke()
                i = i + 1
            end
        end
    end
    ____exports.drawHammer(
        ctx,
        o.x,
        o.y,
        self.angle,
        BALL_RADIUS,
        self.smashFlash > 0
    )
    ctx:restore()
end
function ____exports.drawHammerPortrait(ctx, cx, cy, r, color)
    ____exports.drawHammer(
        ctx,
        cx - r * 0.6,
        cy + r * 0.5,
        -0.75,
        r * 0.72,
        false
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.6,
        cy + r * 0.5,
        r * 0.85,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.hammerDef = {
    id = "hammer",
    nameEn = "HAMMER",
    ruleValues = {hammerDamage = ____exports.HAMMER_DAMAGE, hitCooldown = ____exports.HIT_COOLDOWN, disarmDuration = ____exports.DISARM_DURATION},
    palette = {ball = "#ed362a", text = "#ffffff", accent = "#e0443a"},
    mirrorPalette = {ball = "#9f1239", text = "#ffe4e6", accent = "#f43f5e"},
    create = function(w, b) return __TS__New(____exports.HammerAbility, w, b) end,
    drawPortrait = ____exports.drawHammerPortrait
}
return ____exports
