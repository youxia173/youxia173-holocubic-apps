-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawSparkBurst, BARREL_LENGTH, BARREL_BASE_WIDTH, BARREL_MOUTH_WIDTH
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local damp = ____vec.damp
local distSq = ____vec.distSq
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
local ____draw = require("render.draw")
local roundRectPath = ____draw.roundRectPath
--- Carriage wheels, rear knob and barrel pointing along `angle`. `recoil`
-- (0..1) pulls the barrel back towards the ball.
function ____exports.drawCannon(ctx, cx, cy, angle, r, recoil)
    if recoil == nil then
        recoil = 0
    end
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    ctx.lineJoin = "round"
    for ____, side in ipairs({-1, 1}) do
        local a = side * (100 * math.pi / 180)
        local wx = dm.cos(a) * r * 1.12
        local wy = dm.sin(a) * r * 1.12
        ctx.fillStyle = "#aa5a2e"
        ctx.strokeStyle = "#5c2c12"
        ctx.lineWidth = math.max(1, r * 0.05)
        roundRectPath(
            ctx,
            wx - r * 0.5,
            wy - r * 0.175,
            r,
            r * 0.35,
            r * 0.08
        )
        ctx:fill()
        ctx:stroke()
        ctx.strokeStyle = "rgba(92,44,18,0.7)"
        ctx:beginPath()
        do
            local i = -2
            while i <= 2 do
                ctx:moveTo(wx + i * r * 0.18, wy - r * 0.175)
                ctx:lineTo(wx + i * r * 0.18, wy + r * 0.175)
                i = i + 1
            end
        end
        ctx:stroke()
    end
    ctx.fillStyle = "#35302f"
    ctx:beginPath()
    ctx:arc(
        -r * 1.08,
        0,
        r * 0.2,
        0,
        math.pi * 2
    )
    ctx:fill()
    local back = -recoil * r * 0.3
    local x0 = r * 0.7 + back
    local x1 = r * BARREL_LENGTH + back
    local flareStart = x0 + (x1 - x0) * 0.72
    local hb = r * BARREL_BASE_WIDTH / 2
    local hm = r * BARREL_MOUTH_WIDTH / 2
    local hn = hb * 1.08
    local function barrelPath()
        ctx:beginPath()
        ctx:moveTo(x0, -hb)
        ctx:lineTo(flareStart, -hn)
        ctx:quadraticCurveTo(x1 - r * 0.12, -hn, x1, -hm)
        ctx:lineTo(x1, hm)
        ctx:quadraticCurveTo(x1 - r * 0.12, hn, flareStart, hn)
        ctx:lineTo(x0, hb)
        ctx:closePath()
    end
    local steel = ctx:createLinearGradient(0, -hm, 0, hm)
    steel:addColorStop(0, "#1f1b1a")
    steel:addColorStop(0.3, "#57504e")
    steel:addColorStop(0.55, "#35302f")
    steel:addColorStop(1, "#1a1716")
    ctx.fillStyle = steel
    barrelPath()
    ctx:fill()
    ctx.strokeStyle = "#141110"
    ctx.lineWidth = math.max(1, r * 0.05)
    ctx:stroke()
    ctx.strokeStyle = "rgba(120,112,108,0.55)"
    ctx.lineWidth = math.max(1, r * 0.07)
    ctx:beginPath()
    for ____, u in ipairs({0.3, 0.6}) do
        local x = x0 + (flareStart - x0) * u + (x1 - x0) * 0.05
        local h = hb + (hn - hb) * u
        ctx:moveTo(x, -h)
        ctx:lineTo(x, h)
    end
    ctx:stroke()
    ctx.fillStyle = "#e08a24"
    ctx.strokeStyle = "#8a4b0c"
    ctx.lineWidth = math.max(1, r * 0.04)
    roundRectPath(
        ctx,
        x1 - r * 0.2,
        -hm,
        r * 0.22,
        hm * 2,
        r * 0.06
    )
    ctx:fill()
    ctx:stroke()
    ctx:restore()
end
--- A glowing orange shell with a pale core and a short tail.
function ____exports.drawShell(ctx, x, y, angle, r)
    ctx:save()
    local tx = x - dm.cos(angle) * r * 4
    local ty = y - dm.sin(angle) * r * 4
    local tail = ctx:createLinearGradient(x, y, tx, ty)
    tail:addColorStop(0, "rgba(251,146,60,0.7)")
    tail:addColorStop(1, "rgba(251,146,60,0)")
    ctx.strokeStyle = tail
    ctx.lineCap = "round"
    ctx.lineWidth = r * 1.3
    ctx:beginPath()
    ctx:moveTo(x, y)
    ctx:lineTo(tx, ty)
    ctx:stroke()
    local glow = ctx:createRadialGradient(
        x,
        y,
        0,
        x,
        y,
        r * 2.2
    )
    glow:addColorStop(0, "rgba(255,200,90,0.9)")
    glow:addColorStop(0.45, "rgba(249,115,22,0.45)")
    glow:addColorStop(1, "rgba(249,115,22,0)")
    ctx.fillStyle = glow
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 2.2,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "#fb923c"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "#fef9c3"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 0.55,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function drawSparkBurst(ctx, x, y, angle, size, alpha)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.globalAlpha = ctx.globalAlpha * alpha
    local rays = 9
    ctx.fillStyle = "#facc15"
    ctx:beginPath()
    do
        local i = 0
        while i < rays * 2 do
            local a = i / (rays * 2) * math.pi * 2
            local fwd = 0.55 + 0.45 * math.max(
                0,
                dm.cos(a)
            )
            local rr = i % 2 == 0 and size * fwd or size * 0.32
            local px = dm.cos(a) * rr
            local py = dm.sin(a) * rr
            if i == 0 then
                ctx:moveTo(px, py)
            else
                ctx:lineTo(px, py)
            end
            i = i + 1
        end
    end
    ctx:closePath()
    ctx:fill()
    ctx.fillStyle = "#ffffff"
    ctx:beginPath()
    ctx:arc(
        size * 0.08,
        0,
        size * 0.3,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
local FIRST_SHOT = 0.5
--- Cooldown at the start of the fight (s).
____exports.COOLDOWN_START = 2.9
--- Cooldown once the ramp has finished (s).
____exports.COOLDOWN_END = 2
--- Fight time over which the cooldown ramps from start to end (s).
____exports.COOLDOWN_RAMP = 10
local COOLDOWN_JITTER = 0.3
--- The barrel swings onto the enemy this long before each shot (s).
____exports.AIM_TIME = 0.5
--- Barrel turn smoothing rate (1/s).
local TURN_RATE = 7
____exports.SHELL_DAMAGE = 9
local SHELL_SPEED = 500
local SHELL_RADIUS = BALL_RADIUS * 0.3
--- Shells leave the muzzle this far from the ball centre.
local MUZZLE_DISTANCE = BALL_RADIUS * 2.7
BARREL_LENGTH = 2.8
BARREL_BASE_WIDTH = 1.1
BARREL_MOUTH_WIDTH = 1.75
local RECOIL_TIME = 0.22
--- 大炮 CANNON — a heavy cannon on a wooden carriage. The barrel trails the
-- ball's heading, swings onto the enemy's path just before each shot (leading a
-- moving target) and fires a glowing shell straight ahead. Cadence speeds up over the first seconds.
____exports.CannonAbility = __TS__Class()
local CannonAbility = ____exports.CannonAbility
CannonAbility.name = "CannonAbility"
__TS__ClassExtends(CannonAbility, Ability)
function CannonAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.timer = FIRST_SHOT
    self.shells = {}
    self.sinceShot = math.huge
    self.angle = dm.atan2(owner.vel.y, owner.vel.x)
end
function CannonAbility.prototype.update(self, dt)
    self.sinceShot = self.sinceShot + dt
    local armed = self.world.combatActive and not self.owner.disarmed
    self:aim(dt, armed)
    if armed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + self:nextCooldown()
            self:fire()
        end
    end
    self:updateShells(dt)
end
function CannonAbility.prototype.aim(self, dt, armed)
    local o = self.owner
    local e = self.enemy
    local target = self.angle
    if armed and self.timer <= ____exports.AIM_TIME and e.alive then
        target = self:leadAngle()
    elseif o.vel.x ~= 0 or o.vel.y ~= 0 then
        target = dm.atan2(o.vel.y, o.vel.x)
    end
    self.angle = self.angle + angleDiff(self.angle, target) * damp(TURN_RATE, dt)
end
function CannonAbility.prototype.leadAngle(self)
    local o = self.owner.pos
    local e = self.enemy
    local p = e.pos
    do
        local i = 0
        while i < 2 do
            local t = math.max(
                0,
                dm.hypot(p.x - o.x, p.y - o.y) - MUZZLE_DISTANCE
            ) / SHELL_SPEED
            p = predictPosition(e, t, self.world.size)
            i = i + 1
        end
    end
    return dm.atan2(p.y - o.y, p.x - o.x)
end
function CannonAbility.prototype.nextCooldown(self)
    local u = clamp(self.world.fightTime / ____exports.COOLDOWN_RAMP, 0, 1)
    local base = ____exports.COOLDOWN_START + (____exports.COOLDOWN_END - ____exports.COOLDOWN_START) * u
    return base + self.world.rng:range(-COOLDOWN_JITTER, COOLDOWN_JITTER)
end
function CannonAbility.prototype.fire(self)
    local o = self.owner.pos
    local dx = dm.cos(self.angle)
    local dy = dm.sin(self.angle)
    local muzzle = {x = o.x + dx * MUZZLE_DISTANCE, y = o.y + dy * MUZZLE_DISTANCE}
    local ____self_shells_0 = self.shells
    ____self_shells_0[#____self_shells_0 + 1] = {pos = muzzle, vel = {x = dx * SHELL_SPEED, y = dy * SHELL_SPEED}}
    self.sinceShot = 0
    local fx = self.world.effects
    fx:burst(muzzle, {
        count = 14,
        color = {"#fffbeb", "#fde68a", "#facc15", "#ffffff"},
        shape = "spark",
        direction = self.angle,
        spread = 0.6,
        speed = {160, 420},
        size = {1.5, 3.5},
        life = {0.12, 0.3}
    })
    fx:burst(muzzle, {
        count = 5,
        color = {"#d6d3d1", "#a8a29e"},
        shape = "smoke",
        direction = self.angle,
        spread = 0.8,
        speed = {30, 110},
        size = {5, 9},
        life = {0.35, 0.7},
        endScale = 2
    })
    self.world:sound("explosion", 0.45)
    self.world:addShake(2)
end
function CannonAbility.prototype.updateShells(self, dt)
    local s = self.world.size
    local e = self.enemy
    local fx = self.world.effects
    local kept = {}
    for ____, sh in ipairs(self.shells) do
        do
            local ____sh_pos_1, ____x_2 = sh.pos, "x"
            ____sh_pos_1[____x_2] = ____sh_pos_1[____x_2] + sh.vel.x * dt
            local ____sh_pos_3, ____y_4 = sh.pos, "y"
            ____sh_pos_3[____y_4] = ____sh_pos_3[____y_4] + sh.vel.y * dt
            local reach = e.radius + SHELL_RADIUS
            if e.alive and self.world.combatActive and distSq(sh.pos, e.pos) < reach * reach then
                self.world:damage(e, ____exports.SHELL_DAMAGE, {kind = "shell", source = self.owner, at = sh.pos, shake = 5})
                goto __continue15
            end
            local p = sh.pos
            if p.x < SHELL_RADIUS or p.x > s - SHELL_RADIUS or p.y < SHELL_RADIUS or p.y > s - SHELL_RADIUS then
                fx:burst(
                    {
                        x = clamp(p.x, 0, s),
                        y = clamp(p.y, 0, s)
                    },
                    {
                        count = 8,
                        color = {"#fde68a", "#fb923c", "#ffffff"},
                        shape = "spark",
                        speed = {80, 240},
                        size = {1.5, 3},
                        life = {0.12, 0.3}
                    }
                )
                goto __continue15
            end
            if fx:random() < 0.45 then
                local a = dm.atan2(-sh.vel.y, -sh.vel.x)
                fx:burst(p, {
                    count = 1,
                    color = {"#fde68a", "#fb923c", "#fbbf24"},
                    shape = "spark",
                    direction = a,
                    spread = 0.5,
                    speed = {40, 120},
                    size = {1.2, 2.4},
                    life = {0.1, 0.25},
                    front = false
                })
            end
            kept[#kept + 1] = sh
        end
        ::__continue15::
    end
    self.shells = kept
end
function CannonAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner.pos
    local recoil = self.sinceShot < RECOIL_TIME and sq(1 - self.sinceShot / RECOIL_TIME) or 0
    ____exports.drawCannon(
        ctx,
        o.x,
        o.y,
        self.angle,
        self.owner.radius,
        recoil
    )
end
function CannonAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    if self.owner.alive and self.sinceShot < 0.09 then
        local o = self.owner.pos
        local u = 1 - self.sinceShot / 0.09
        local mx = o.x + dm.cos(self.angle) * MUZZLE_DISTANCE
        local my = o.y + dm.sin(self.angle) * MUZZLE_DISTANCE
        drawSparkBurst(
            ctx,
            mx,
            my,
            self.angle,
            BALL_RADIUS * (0.6 + 0.5 * u),
            u
        )
    end
    for ____, sh in ipairs(self.shells) do
        ____exports.drawShell(
            ctx,
            sh.pos.x,
            sh.pos.y,
            dm.atan2(sh.vel.y, sh.vel.x),
            SHELL_RADIUS
        )
    end
    ctx:restore()
end
function ____exports.drawCannonPortrait(ctx, cx, cy, r, color)
    local br = r * 0.8
    local bx = cx - r * 0.85
    local by = cy + r * 0.75
    local a = -0.62
    ____exports.drawShell(
        ctx,
        cx + r * 1.75,
        cy - r * 1.45,
        a,
        r * 0.3
    )
    ____exports.drawCannon(
        ctx,
        bx,
        by,
        a,
        br
    )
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
    local mx = bx + dm.cos(a) * br * 2.75
    local my = by + dm.sin(a) * br * 2.75
    drawSparkBurst(
        ctx,
        mx,
        my,
        a,
        br * 0.7,
        0.9
    )
end
____exports.cannonDef = {
    id = "cannon",
    nameEn = "CANNON",
    ruleValues = {
        shellDamage = ____exports.SHELL_DAMAGE,
        cooldownStart = ____exports.COOLDOWN_START,
        cooldownRamp = ____exports.COOLDOWN_RAMP,
        cooldownEnd = ____exports.COOLDOWN_END,
        aimTime = ____exports.AIM_TIME
    },
    palette = {ball = "#fdbd26", text = "#ffffff", accent = "#ebc134"},
    mirrorPalette = {ball = "#a16207", text = "#fef9c3", accent = "#facc15"},
    create = function(w, b) return __TS__New(____exports.CannonAbility, w, b) end,
    drawPortrait = ____exports.drawCannonPortrait
}
return ____exports
