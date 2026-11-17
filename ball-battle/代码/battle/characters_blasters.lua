-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawGun, drawMuzzleFlash, GUN_OFFSET
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local damp = ____vec.damp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local roundRectPath = ____draw.roundRectPath
--- Both guns, parallel to `angle`, centred ±1.5r to the sides of (cx, cy).
function ____exports.drawGunPair(ctx, cx, cy, angle, r, kickL, kickR)
    if kickL == nil then
        kickL = 0
    end
    if kickR == nil then
        kickR = 0
    end
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    for ____, side in ipairs({-1, 1}) do
        local kick = side < 0 and kickL or kickR
        ctx:save()
        ctx:translate(-kick * r * 0.15, side * r * (GUN_OFFSET / BALL_RADIUS))
        drawGun(ctx, r, side)
        ctx:restore()
    end
    ctx:restore()
end
function drawGun(ctx, r, out)
    local lw = math.max(1, r * 0.04)
    ctx.lineJoin = "round"
    ctx.fillStyle = "#e81a0f"
    ctx.strokeStyle = "#6b0d07"
    ctx.lineWidth = lw
    ctx:beginPath()
    ctx:moveTo(-r * 1.5, -r * 0.14)
    ctx:lineTo(-r * 1.22, -r * 0.34)
    ctx:lineTo(-r * 1.22, r * 0.34)
    ctx:lineTo(-r * 1.5, r * 0.14)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#6e6d78"
    ctx.strokeStyle = "#3b3a42"
    local gy0 = out > 0 and r * 0.4 or -r * 0.95
    roundRectPath(
        ctx,
        -r * 1.05,
        gy0,
        r * 0.32,
        r * 0.55,
        r * 0.08
    )
    ctx:fill()
    ctx:stroke()
    local half = r * 0.5
    local cyl = ctx:createLinearGradient(0, -half, 0, half)
    cyl:addColorStop(0, "#a0140b")
    cyl:addColorStop(0.22, "#ff746f")
    cyl:addColorStop(0.45, "#e81a0f")
    cyl:addColorStop(1, "#a0140b")
    ctx.fillStyle = cyl
    ctx.strokeStyle = "#5c0b05"
    roundRectPath(
        ctx,
        -r * 1.15,
        -half,
        r * 2.5,
        half * 2,
        r * 0.12
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#9e2729"
    ctx.strokeStyle = "#4a1012"
    roundRectPath(
        ctx,
        -r * 1.27,
        -r * 0.6,
        r * 0.95,
        r * 1.2,
        r * 0.12
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#5b5a63"
    ctx:fillRect(-r * 1.1, -r * 0.2, r * 0.6, r * 0.4)
    ctx.fillStyle = "rgba(255,116,111,0.45)"
    ctx:fillRect(-r * 1.2, -r * 0.52, r * 0.8, r * 0.1)
    local mh = r * 0.55
    local ring = ctx:createLinearGradient(0, -mh, 0, mh)
    ring:addColorStop(0, "#2c2a2d")
    ring:addColorStop(0.3, "#7a777c")
    ring:addColorStop(1, "#2c2a2d")
    ctx.fillStyle = ring
    ctx.strokeStyle = "#1c1b1d"
    roundRectPath(
        ctx,
        r * 1.32,
        -mh,
        r * 0.28,
        mh * 2,
        r * 0.06
    )
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = "rgba(28,27,29,0.8)"
    ctx:beginPath()
    for ____, x in ipairs({1.4, 1.48}) do
        ctx:moveTo(r * x, -mh)
        ctx:lineTo(r * x, mh)
    end
    ctx:stroke()
    ctx.fillStyle = "#49464a"
    ctx:fillRect(r * 1.53, -mh * 0.85, r * 0.04, mh * 1.7)
end
--- A red magazine (≈0.8r × 1r) with a grey base plate.
function ____exports.drawMagazine(ctx, x, y, angle, r)
    local w = r * 0.8
    local h = r
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.fillStyle = "rgba(0,0,0,0.35)"
    roundRectPath(
        ctx,
        -w / 2 + 2,
        -h / 2 + 3,
        w,
        h,
        r * 0.08
    )
    ctx:fill()
    ctx.fillStyle = "#d4231a"
    ctx.strokeStyle = "#5c0b05"
    ctx.lineWidth = math.max(1, r * 0.04)
    roundRectPath(
        ctx,
        -w / 2,
        -h / 2,
        w,
        h,
        r * 0.08
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#6e6d78"
    ctx:fillRect(-w / 2, h / 2 - h * 0.22, w, h * 0.22)
    ctx.fillStyle = "rgba(255,116,111,0.6)"
    ctx:fillRect(-w / 2 + w * 0.14, -h / 2 + h * 0.1, w * 0.14, h * 0.55)
    ctx.fillStyle = "#fbbf24"
    ctx:fillRect(-w * 0.15, -h / 2 - h * 0.08, w * 0.3, h * 0.1)
    ctx:restore()
end
--- Tiny red teardrop pointing along `angle`, with a short trail.
function ____exports.drawBullet(ctx, x, y, angle, r)
    local c = dm.cos(angle)
    local s = dm.sin(angle)
    ctx:save()
    ctx.strokeStyle = "rgba(248,113,113,0.4)"
    ctx.lineWidth = r * 0.9
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(x - c * r * 2, y - s * r * 2)
    ctx:lineTo(x - c * r * 5, y - s * r * 5)
    ctx:stroke()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.fillStyle = "#ef2b1f"
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        r,
        -math.pi / 2,
        math.pi / 2
    )
    ctx:lineTo(-r * 2.4, 0)
    ctx:closePath()
    ctx:fill()
    ctx.fillStyle = "#fecaca"
    ctx:beginPath()
    ctx:arc(
        r * 0.2,
        -r * 0.2,
        r * 0.38,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function drawMuzzleFlash(ctx, x, y, angle, size, alpha)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.globalAlpha = ctx.globalAlpha * alpha
    ctx.fillStyle = "#fde047"
    ctx:beginPath()
    ctx:moveTo(-size * 0.2, -size * 0.45)
    ctx:lineTo(size * 1.2, 0)
    ctx:lineTo(-size * 0.2, size * 0.45)
    ctx:closePath()
    ctx:fill()
    ctx.fillStyle = "#ffffff"
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        size * 0.3,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
local FIRST_BURST = 0.2
--- Length of one burst (s).
____exports.BURST_TIME = 2.2
--- Reload pause between bursts (s).
____exports.RELOAD_TIME = 4.3
--- Each gun fires this often during a burst (s).
____exports.FIRE_INTERVAL = 0.13
____exports.BULLET_DAMAGE = 2
local BULLET_SPEED = 600
local SPREAD = 6 * math.pi / 180
--- Collision reach added to the enemy's radius.
local BULLET_HIT_SLACK = 4
local BULLET_RADIUS = math.max(3, BALL_RADIUS * 0.1)
--- Gun-pair turn smoothing rate (1/s).
local AIM_RATE = 6
GUN_OFFSET = BALL_RADIUS * 1.5
--- Muzzles are this far ahead of the ball centre along the aim.
local MUZZLE_AHEAD = BALL_RADIUS * 1.6
local MAGAZINES = 3
local MAG_RANGE = BALL_RADIUS * 2.5
--- Magazines vanish this long before the next burst (s).
local MAG_VANISH = 0.3
local FLASH_TIME = 0.04
--- 蒙犽（战甲） BLASTERS — a twin-gun battle suit. Both guns track the enemy
-- with a little lag and hose it with short bursts of small bullets, then go
-- quiet while the suit swaps magazines.
____exports.BlastersAbility = __TS__Class()
local BlastersAbility = ____exports.BlastersAbility
BlastersAbility.name = "BlastersAbility"
__TS__ClassExtends(BlastersAbility, Ability)
function BlastersAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.firing = false
    self.phaseTimer = FIRST_BURST
    self.gunTimers = {0, 0}
    self.sinceShot = {math.huge, math.huge}
    self.bullets = {}
    self.magazines = {}
    local e = world:opponentOf(owner)
    self.aim = dm.atan2(e.pos.y - owner.pos.y, e.pos.x - owner.pos.x)
end
function BlastersAbility.prototype.update(self, dt)
    local o = self.owner
    local e = self.enemy
    if e.alive then
        self.aim = self.aim + angleDiff(
            self.aim,
            dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
        ) * damp(AIM_RATE, dt)
    end
    local ____self_sinceShot_0, ____1_1 = self.sinceShot, 1
    ____self_sinceShot_0[____1_1] = ____self_sinceShot_0[____1_1] + dt
    local ____self_sinceShot_2, ____2_3 = self.sinceShot, 2
    ____self_sinceShot_2[____2_3] = ____self_sinceShot_2[____2_3] + dt
    if self.world.combatActive and not o.disarmed then
        self:cycle(dt)
    end
    self:updateBullets(dt)
end
function BlastersAbility.prototype.cycle(self, dt)
    self.phaseTimer = self.phaseTimer - dt
    if self.firing then
        do
            local i = 0
            while i < 2 do
                local ____self_gunTimers_4, ____temp_5 = self.gunTimers, i + 1
                ____self_gunTimers_4[____temp_5] = ____self_gunTimers_4[____temp_5] - dt
                while self.gunTimers[i + 1] <= 0 do
                    local ____self_gunTimers_6, ____temp_7 = self.gunTimers, i + 1
                    ____self_gunTimers_6[____temp_7] = ____self_gunTimers_6[____temp_7] + ____exports.FIRE_INTERVAL
                    self:shoot(i)
                end
                i = i + 1
            end
        end
        if self.phaseTimer <= 0 then
            self.firing = false
            self.phaseTimer = self.phaseTimer + ____exports.RELOAD_TIME
            self:dropMagazines()
        end
        return
    end
    if self.phaseTimer <= MAG_VANISH then
        self.magazines = {}
    end
    if self.phaseTimer <= 0 then
        self.firing = true
        self.phaseTimer = self.phaseTimer + ____exports.BURST_TIME
        self.gunTimers[1] = 0
        self.gunTimers[2] = ____exports.FIRE_INTERVAL / 2
        self.world:sound("clack", 0.5, 0.7)
    end
end
function BlastersAbility.prototype.gunFrame(self)
    local fx = dm.cos(self.aim)
    local fy = dm.sin(self.aim)
    return {fx = fx, fy = fy, lx = -fy, ly = fx}
end
function BlastersAbility.prototype.shoot(self, gun)
    local o = self.owner.pos
    local side = gun == 0 and -1 or 1
    local ____temp_8 = self:gunFrame()
    local fx = ____temp_8.fx
    local fy = ____temp_8.fy
    local lx = ____temp_8.lx
    local ly = ____temp_8.ly
    local muzzle = {x = o.x + fx * MUZZLE_AHEAD + lx * GUN_OFFSET * side, y = o.y + fy * MUZZLE_AHEAD + ly * GUN_OFFSET * side}
    local a = self.aim + self.world.rng:range(-SPREAD, SPREAD)
    local ____self_bullets_9 = self.bullets
    ____self_bullets_9[#____self_bullets_9 + 1] = {
        pos = muzzle,
        vel = {
            x = dm.cos(a) * BULLET_SPEED,
            y = dm.sin(a) * BULLET_SPEED
        }
    }
    self.sinceShot[gun + 1] = 0
    self.world.effects:burst(muzzle, {
        count = 2,
        color = {"#fde68a", "#ffffff", "#fb923c"},
        shape = "spark",
        direction = self.aim,
        spread = 0.5,
        speed = {100, 240},
        size = {1.2, 2.4},
        life = {0.06, 0.14}
    })
    if gun == 0 then
        self.world:sound("clack", 0.35, 1.6)
    end
end
function BlastersAbility.prototype.dropMagazines(self)
    local fx = self.world.effects
    local o = self.owner.pos
    local s = self.world.size
    local m = BALL_RADIUS * 0.6
    self.magazines = {}
    do
        local i = 0
        while i < MAGAZINES do
            local a = i / MAGAZINES * math.pi * 2 + fx:random() * 1.6
            local d = BALL_RADIUS * 1.35 + fx:random() * (MAG_RANGE - BALL_RADIUS * 1.35)
            local ____self_magazines_10 = self.magazines
            ____self_magazines_10[#____self_magazines_10 + 1] = {
                pos = {
                    x = clamp(
                        o.x + dm.cos(a) * d,
                        m,
                        s - m
                    ),
                    y = clamp(
                        o.y + dm.sin(a) * d,
                        m,
                        s - m
                    )
                },
                angle = fx:random() * math.pi * 2
            }
            i = i + 1
        end
    end
    self.world:sound("place", 0.4, 0.7)
end
function BlastersAbility.prototype.updateBullets(self, dt)
    local s = self.world.size
    local e = self.enemy
    local reach = e.radius + BULLET_HIT_SLACK
    local kept = {}
    for ____, b in ipairs(self.bullets) do
        do
            local ____b_pos_11, ____x_12 = b.pos, "x"
            ____b_pos_11[____x_12] = ____b_pos_11[____x_12] + b.vel.x * dt
            local ____b_pos_13, ____y_14 = b.pos, "y"
            ____b_pos_13[____y_14] = ____b_pos_13[____y_14] + b.vel.y * dt
            if e.alive and self.world.combatActive and distSq(b.pos, e.pos) < reach * reach then
                self.world:damage(e, ____exports.BULLET_DAMAGE, {kind = "bullet", source = self.owner, at = b.pos})
                goto __continue21
            end
            if b.pos.x < 0 or b.pos.x > s or b.pos.y < 0 or b.pos.y > s then
                goto __continue21
            end
            kept[#kept + 1] = b
        end
        ::__continue21::
    end
    self.bullets = kept
end
function BlastersAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.magazines == 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, m in ipairs(self.magazines) do
        ____exports.drawMagazine(
            ctx,
            m.pos.x,
            m.pos.y,
            m.angle,
            BALL_RADIUS
        )
    end
    ctx:restore()
end
function BlastersAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    ____exports.drawGunPair(
        ctx,
        o.pos.x,
        o.pos.y,
        self.aim,
        o.radius,
        self:kick(0),
        self:kick(1)
    )
end
function BlastersAbility.prototype.kick(self, gun)
    local t = self.sinceShot[gun + 1]
    return t < ____exports.FIRE_INTERVAL and 1 - t / ____exports.FIRE_INTERVAL or 0
end
function BlastersAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, b in ipairs(self.bullets) do
        ____exports.drawBullet(
            ctx,
            b.pos.x,
            b.pos.y,
            dm.atan2(b.vel.y, b.vel.x),
            BULLET_RADIUS
        )
    end
    if self.owner.alive then
        local o = self.owner.pos
        local ____temp_15 = self:gunFrame()
        local fx = ____temp_15.fx
        local fy = ____temp_15.fy
        local lx = ____temp_15.lx
        local ly = ____temp_15.ly
        do
            local i = 0
            while i < 2 do
                do
                    if self.sinceShot[i + 1] >= FLASH_TIME then
                        goto __continue37
                    end
                    local side = i == 0 and -1 or 1
                    local x = o.x + fx * (MUZZLE_AHEAD + 4) + lx * GUN_OFFSET * side
                    local y = o.y + fy * (MUZZLE_AHEAD + 4) + ly * GUN_OFFSET * side
                    drawMuzzleFlash(
                        ctx,
                        x,
                        y,
                        self.aim,
                        BALL_RADIUS * 0.45,
                        1 - self.sinceShot[i + 1] / FLASH_TIME
                    )
                end
                ::__continue37::
                i = i + 1
            end
        end
    end
    ctx:restore()
end
function ____exports.drawBlastersPortrait(ctx, cx, cy, r, color)
    local br = r * 0.82
    local bx = cx - r * 0.35
    local by = cy + r * 0.4
    local a = -0.62
    ____exports.drawMagazine(
        ctx,
        cx - r * 1.6,
        cy + r * 1.75,
        0.5,
        r
    )
    ____exports.drawMagazine(
        ctx,
        cx + r * 1.2,
        cy + r * 1.8,
        -0.3,
        r
    )
    local c = dm.cos(a)
    local s = dm.sin(a)
    for ____, ____value in ipairs({{2.3, -1.5}, {2.75, 1.5}, {2.95, -1.3}}) do
        local ahead = ____value[1]
        local lat = ____value[2]
        ____exports.drawBullet(
            ctx,
            bx + (c * ahead - s * lat) * br,
            by + (s * ahead + c * lat) * br,
            a,
            math.max(3, r * 0.1)
        )
    end
    ____exports.drawGunPair(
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
end
____exports.blastersDef = {
    id = "blasters",
    nameEn = "BLASTERS",
    ruleValues = {burstTime = ____exports.BURST_TIME, fireInterval = ____exports.FIRE_INTERVAL, bulletDamage = ____exports.BULLET_DAMAGE, reloadTime = ____exports.RELOAD_TIME},
    palette = {ball = "#e8352c", text = "#ffffff", accent = "#f0524a"},
    mirrorPalette = {ball = "#c2410c", text = "#ffedd5", accent = "#fb923c"},
    create = function(w, b) return __TS__New(____exports.BlastersAbility, w, b) end,
    drawPortrait = ____exports.drawBlastersPortrait
}
return ____exports
