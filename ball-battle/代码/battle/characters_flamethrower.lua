-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local hash, drawRigBack, drawRigFront, drawFlameGlow, TANK_CENTER, TANK_HALF_LEN, TANK_HALF_W, BLOCK_START, BLOCK_END, NOZZLE_OFFSET, NOZZLE_TIP, NOZZLE_HALF_W
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local drawChain = ____draw.drawChain
local roundRectPath = ____draw.roundRectPath
function hash(x)
    local h = dm.sin(x * 12.9898) * 43758.5453
    return h - math.floor(h)
end
function drawRigBack(ctx, cx, cy, angle, r)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local tx = TANK_CENTER * r
    local hw = TANK_HALF_W * r
    local hl = TANK_HALF_LEN * r
    for ____, side in ipairs({-1, 1}) do
        local from = {x = tx + hw * 0.9, y = side * hl * 0.5}
        local rimA = math.pi - side * 0.62
        drawChain(
            ctx,
            from,
            {
                x = dm.cos(rimA) * r * 0.92,
                y = dm.sin(rimA) * r * 0.92
            },
            1.5
        )
    end
    ctx.fillStyle = "#e8431a"
    ctx.strokeStyle = "#741900"
    ctx.lineWidth = 2.2
    roundRectPath(
        ctx,
        tx - hw,
        -hl,
        hw * 2,
        hl * 2,
        hw * 0.95
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "rgba(255,170,120,0.45)"
    roundRectPath(
        ctx,
        tx + hw * 0.15,
        -hl + hw * 0.5,
        hw * 0.35,
        hl * 2 - hw,
        hw * 0.17
    )
    ctx:fill()
    ctx.fillStyle = "#c3c8d2"
    ctx.strokeStyle = "#5b606b"
    ctx.lineWidth = 1
    for ____, sy in ipairs({-0.55, 0.55}) do
        ctx:beginPath()
        ctx:rect(tx - hw - 1, sy * hl - r * 0.09, hw * 2 + 2, r * 0.18)
        ctx:fill()
        ctx:stroke()
    end
    ctx:restore()
end
function drawRigFront(ctx, cx, cy, angle, r)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local nw = NOZZLE_HALF_W * r
    for ____, side in ipairs({-1, 1}) do
        local y = side * NOZZLE_OFFSET * r
        local x0 = BLOCK_END * r - 2
        local x1 = NOZZLE_TIP * r
        ctx.fillStyle = "#b9bfca"
        ctx.strokeStyle = "#4b5059"
        ctx.lineWidth = 1.2
        ctx:beginPath()
        ctx:rect(x0, y - nw, x1 - x0, nw * 2)
        ctx:fill()
        ctx:stroke()
        ctx.fillStyle = "rgba(255,255,255,0.45)"
        ctx:fillRect(x0, y - nw * 0.7, x1 - x0, nw * 0.45)
        ctx.fillStyle = "#f7c96d"
        for ____, u in ipairs({0.35, 0.86}) do
            local bx = x0 + (x1 - x0) * u
            ctx:fillRect(bx - r * 0.06, y - nw - 1, r * 0.12, nw * 2 + 2)
        end
        ctx.fillStyle = "#2b2e34"
        ctx:fillRect(x1 - r * 0.05, y - nw - 0.5, r * 0.08, nw * 2 + 1)
    end
    local bh = (NOZZLE_OFFSET + 0.3) * r
    ctx.fillStyle = "#a8adbb"
    ctx.strokeStyle = "#3f434c"
    ctx.lineWidth = 1.5
    roundRectPath(
        ctx,
        BLOCK_START * r,
        -bh,
        (BLOCK_END - BLOCK_START) * r,
        bh * 2,
        3
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#7d8290"
    ctx:fillRect(BLOCK_START * r + 3, -bh * 0.2, (BLOCK_END - BLOCK_START) * r - 6, bh * 0.4)
    ctx:restore()
end
function drawFlameGlow(ctx, cx, cy, angle, r, k, time)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    ctx.globalCompositeOperation = "lighter"
    local flicker = 0.85 + 0.15 * dm.sin(time * 37)
    local blobs = {{3.6, 0.9, 0.22}, {5, 1.25, 0.2}, {6.5, 1.5, 0.16}, {7.8, 1.6, 0.1}}
    for ____, ____value in ipairs(blobs) do
        local x = ____value[1]
        local rad = ____value[2]
        local a = ____value[3]
        local gx = x * r
        local gr = rad * r * flicker
        local g = ctx:createRadialGradient(
            gx,
            0,
            0,
            gx,
            0,
            gr
        )
        g:addColorStop(
            0,
            ("rgba(255,120,30," .. tostring(a * k)) .. ")"
        )
        g:addColorStop(1, "rgba(255,60,0,0)")
        ctx.fillStyle = g
        ctx:beginPath()
        ctx:arc(
            gx,
            0,
            gr,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    for ____, side in ipairs({-1, 1}) do
        local x = NOZZLE_TIP * r + 3
        local y = side * NOZZLE_OFFSET * r
        local gr = r * 0.32 * flicker
        local g = ctx:createRadialGradient(
            x,
            y,
            0,
            x,
            y,
            gr
        )
        g:addColorStop(
            0,
            ("rgba(255,236,150," .. tostring(0.9 * k)) .. ")"
        )
        g:addColorStop(
            0.5,
            ("rgba(255,150,40," .. tostring(0.5 * k)) .. ")"
        )
        g:addColorStop(1, "rgba(255,80,0,0)")
        ctx.fillStyle = g
        ctx:beginPath()
        ctx:arc(
            x,
            y,
            gr,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
--- Max rig turn rate (rad/s).
local TURN_RATE = 12
--- The rig opens fire when the enemy centre is this close.
local FIRE_RANGE = BALL_RADIUS * 10
--- Only fires while the rig points within this angle of the enemy.
local FIRE_ALIGN = 20 * math.pi / 180
--- Flame cone, measured from the ball centre.
local CONE_LENGTH = BALL_RADIUS * 8.5
local CONE_HALF_ANGLE = 12 * math.pi / 180
--- Inside this centre distance the flame hits at the fast rate.
local CLOSE_RANGE = BALL_RADIUS * 6.5
____exports.FIRE_DAMAGE = 1
____exports.FLAME_CLOSE_TICK = 0.25
____exports.FLAME_FAR_TICK = 0.55
____exports.BURN_DAMAGE = 1
____exports.BURN_TICK = 0.5
--- Burn keeps ticking this long after the last flame hit (s).
____exports.BURN_DURATION = 2.5
TANK_CENTER = -1.7
TANK_HALF_LEN = 1.3
TANK_HALF_W = 0.45
BLOCK_START = 0.72
BLOCK_END = 1.3
NOZZLE_OFFSET = 0.5
NOZZLE_TIP = 2.6
NOZZLE_HALF_W = 0.13
local FLAME_SPEED = 520
local FLAME_SPREAD = 0.2
--- Low drag so the fireballs carry roughly to the end of the cone.
local FLAME_DRAG = 1.1
local FLAME_COLORS = {"#ffd54a", "#ffb02e", "#ff8a1a", "#ff6a00"}
local ROAR_INTERVAL = 0.4
local SMALL = 0.000001
--- 纵火犯 (FLAMETHROWER) — carries a fuel tank and twin nozzles that always
-- swing towards the enemy. Within range it sprays a cone of fire: rapid hits
-- up close, slower ones at the tip. Anything that was hit keeps burning for
-- a while after it escapes the flame.
____exports.FlamethrowerAbility = __TS__Class()
local FlamethrowerAbility = ____exports.FlamethrowerAbility
FlamethrowerAbility.name = "FlamethrowerAbility"
__TS__ClassExtends(FlamethrowerAbility, Ability)
function FlamethrowerAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.firing = false
    self.flameGlow = 0
    self.fireCd = 0
    self.burnCd = ____exports.BURN_TICK
    self.lastHit = -math.huge
    self.roarCd = 0
    local e = self.enemy
    self.angle = dm.atan2(e.pos.y - owner.pos.y, e.pos.x - owner.pos.x)
end
function FlamethrowerAbility.prototype.update(self, dt)
    local o = self.owner
    local e = self.enemy
    local now = self.world.time
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local d = dm.hypot(dx, dy)
    local toEnemy = dm.atan2(dy, dx)
    if e.alive then
        local step = TURN_RATE * dt
        self.angle = self.angle + clamp(
            angleDiff(self.angle, toEnemy),
            -step,
            step
        )
    end
    local off = math.abs(angleDiff(self.angle, toEnemy))
    self.firing = e.alive and self.world.combatActive and not o.disarmed and d <= FIRE_RANGE and off <= FIRE_ALIGN
    self.flameGlow = clamp(self.flameGlow + (self.firing and 8 or -6) * dt, 0, 1)
    self.fireCd = self.fireCd - dt
    local beingHit = false
    if self.firing then
        self:emitFlame()
        self:roar(dt)
        local reach = CONE_LENGTH + e.radius
        local widen = d > SMALL and dm.asin(math.min(1, e.radius / d)) or math.pi
        beingHit = d <= reach and off <= CONE_HALF_ANGLE + widen
    else
        self.roarCd = 0
    end
    if beingHit and self.fireCd <= SMALL then
        local interval = d <= CLOSE_RANGE and ____exports.FLAME_CLOSE_TICK or ____exports.FLAME_FAR_TICK
        self.fireCd = (self.fireCd > -dt and self.fireCd or 0) + interval
        local at = d > SMALL and ({x = e.pos.x - dx / d * e.radius, y = e.pos.y - dy / d * e.radius}) or e.pos
        if self.world:damage(e, ____exports.FIRE_DAMAGE, {kind = "fire", source = o, at = at}) > 0 then
            self.lastHit = now
        end
    end
    if beingHit or not self.burning or not e.alive then
        self.burnCd = ____exports.BURN_TICK
    else
        self.burnCd = self.burnCd - dt
        if self.burnCd <= SMALL then
            self.burnCd = self.burnCd + ____exports.BURN_TICK
            self.world:damage(e, ____exports.BURN_DAMAGE, {kind = "burn", source = o, at = e.pos})
        end
    end
end
function FlamethrowerAbility.prototype.emitFlame(self)
    local o = self.owner
    local r = o.radius
    local c = dm.cos(self.angle)
    local s = dm.sin(self.angle)
    for ____, side in ipairs({-1, 1}) do
        local lx = NOZZLE_TIP * r
        local ly = side * NOZZLE_OFFSET * r
        self.world.effects:burst({x = o.pos.x + c * lx - s * ly, y = o.pos.y + s * lx + c * ly}, {
            count = 1,
            color = FLAME_COLORS,
            speed = {FLAME_SPEED - 40, FLAME_SPEED + 40},
            size = {3, 6},
            life = {0.42, 0.55},
            direction = self.angle,
            spread = FLAME_SPREAD,
            drag = FLAME_DRAG,
            endScale = 1.8,
            front = true
        })
    end
end
function FlamethrowerAbility.prototype.roar(self, dt)
    self.roarCd = self.roarCd - dt
    if self.roarCd > 0 then
        return
    end
    self.roarCd = self.roarCd + ROAR_INTERVAL
    self.world:sound(
        "whoosh",
        0.22,
        0.55 + self.world.effects:random() * 0.15
    )
end
function FlamethrowerAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    drawRigBack(
        ctx,
        o.pos.x,
        o.pos.y,
        self.angle,
        o.radius
    )
end
function FlamethrowerAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    drawRigFront(
        ctx,
        o.pos.x,
        o.pos.y,
        self.angle,
        o.radius
    )
end
function FlamethrowerAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local o = self.owner
    local now = self.world.time
    ctx:save()
    if self.flameGlow > 0 and o.alive then
        drawFlameGlow(
            ctx,
            o.pos.x,
            o.pos.y,
            self.angle,
            o.radius,
            self.flameGlow * fade,
            now
        )
    end
    local e = self.enemy
    if e.alive and self.burning then
        local left = 1 - (now - self.lastHit) / ____exports.BURN_DURATION
        local tick = math.floor(now * 14)
        local er = e.radius * e.drawScale
        do
            local i = 0
            while i < 7 do
                local h = hash(tick * 0.37 + i * 7.13)
                local h2 = hash(tick * 0.91 + i * 3.71)
                local a = h * math.pi * 2
                local rr = er * (0.25 + 0.7 * h2)
                local rise = (now * 1.6 + i * 0.29) % 1 * er * 0.35
                ctx.globalAlpha = fade * (0.55 + 0.45 * left) * (0.5 + 0.5 * h2)
                ctx.fillStyle = i % 3 == 0 and "#ffd54a" or "#ff7b1a"
                ctx:beginPath()
                ctx:arc(
                    e.pos.x + dm.cos(a) * rr,
                    e.pos.y + dm.sin(a) * rr - rise,
                    1.3 + h * 1.4,
                    0,
                    math.pi * 2
                )
                ctx:fill()
                i = i + 1
            end
        end
    end
    ctx:restore()
end
__TS__SetDescriptor(
    FlamethrowerAbility.prototype,
    "burning",
    {get = function(self)
        return self.world.time - self.lastHit <= ____exports.BURN_DURATION + SMALL
    end},
    true
)
function ____exports.drawFlamethrowerPortrait(ctx, cx, cy, r, color)
    local s = r * 0.8
    local x = cx - r * 0.35
    local y = cy + r * 0.3
    local a = -0.45
    drawRigBack(
        ctx,
        x,
        y,
        a,
        s
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        s,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawRigFront(
        ctx,
        x,
        y,
        a,
        s
    )
    local c = dm.cos(a)
    local sn = dm.sin(a)
    local balls = {
        {2.9, -0.45, 0.13, "#ffd54a"},
        {2.95, 0.45, 0.13, "#ffd54a"},
        {3.3, -0.3, 0.17, "#ffb02e"},
        {3.35, 0.3, 0.17, "#ffb02e"},
        {3.75, -0.05, 0.24, "#ff8a1a"},
        {3.7, 0.25, 0.2, "#ff6a00"}
    }
    for ____, ____value in ipairs(balls) do
        local lx = ____value[1]
        local ly = ____value[2]
        local rad = ____value[3]
        local col = ____value[4]
        do
            local px = x + (c * lx - sn * ly) * s
            local py = y + (sn * lx + c * ly) * s
            if math.abs(px - cx) > r * 2.5 - rad * s or math.abs(py - cy) > r * 2.5 - rad * s then
                goto __continue43
            end
            ctx.fillStyle = "rgba(255,90,20,0.35)"
            ctx:beginPath()
            ctx:arc(
                px,
                py,
                rad * s * 1.6,
                0,
                math.pi * 2
            )
            ctx:fill()
            ctx.fillStyle = col
            ctx:beginPath()
            ctx:arc(
                px,
                py,
                rad * s,
                0,
                math.pi * 2
            )
            ctx:fill()
        end
        ::__continue43::
    end
end
____exports.flamethrowerDef = {
    id = "flamethrower",
    nameEn = "FLAMETHROWER",
    ruleValues = {
        flameCloseTick = ____exports.FLAME_CLOSE_TICK,
        fireDamage = ____exports.FIRE_DAMAGE,
        flameFarTick = ____exports.FLAME_FAR_TICK,
        burnTick = ____exports.BURN_TICK,
        burnDamage = ____exports.BURN_DAMAGE,
        burnDuration = ____exports.BURN_DURATION
    },
    palette = {ball = "#ff7b1a", text = "#ffffff", accent = "#f77d30"},
    mirrorPalette = {ball = "#b91c1c", text = "#fee2e2", accent = "#ef4444"},
    create = function(w, b) return __TS__New(____exports.FlamethrowerAbility, w, b) end,
    drawPortrait = ____exports.drawFlamethrowerPortrait
}
return ____exports
