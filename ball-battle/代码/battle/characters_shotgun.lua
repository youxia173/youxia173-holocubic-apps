-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawMuzzleFlash, MUZZLE_DISTANCE
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local distanceToSegment = ____geometry.distanceToSegment
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local roundRectPath = ____draw.roundRectPath
--- Pump-action shotgun lying along `angle`, stock inside the ball, muzzle at 3.3 r.
function ____exports.drawShotgun(ctx, cx, cy, angle, r)
    local k = r / BALL_RADIUS
    local muzzle = MUZZLE_DISTANCE * k
    local edge = "rgba(214,214,206,0.75)"
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    ctx.lineJoin = "round"
    ctx.lineWidth = 1.2 * k
    ctx.strokeStyle = edge
    ctx.fillStyle = "#262624"
    ctx:beginPath()
    ctx:moveTo(r * 0.35, -r * 0.17)
    ctx:lineTo(r * 1.05, -r * 0.13)
    ctx:lineTo(r * 1.05, r * 0.13)
    ctx:lineTo(r * 0.35, r * 0.19)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#202020"
    roundRectPath(
        ctx,
        r * 1.05,
        -r * 0.15,
        r * 0.7,
        r * 0.3,
        2 * k
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#1a1a1a"
    ctx:fillRect(r * 1.75, 0, r * 1.2, r * 0.12)
    ctx:strokeRect(r * 1.75, 0, r * 1.2, r * 0.12)
    ctx.fillStyle = "#202020"
    ctx:fillRect(r * 1.75, -r * 0.12, muzzle - r * 1.75, r * 0.12)
    ctx:strokeRect(r * 1.75, -r * 0.12, muzzle - r * 1.75, r * 0.12)
    ctx.fillStyle = "#2c2c2a"
    roundRectPath(
        ctx,
        r * 2,
        -r * 0.02,
        r * 0.62,
        r * 0.17,
        2 * k
    )
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = "rgba(214,214,206,0.35)"
    ctx:beginPath()
    do
        local x = r * 2.1
        while x < r * 2.58 do
            ctx:moveTo(x, 0)
            ctx:lineTo(x, r * 0.13)
            x = x + r * 0.1
        end
    end
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,255,255,0.35)"
    ctx:beginPath()
    ctx:moveTo(r * 1.1, -r * 0.13)
    ctx:lineTo(muzzle - 1, -r * 0.11)
    ctx:stroke()
    ctx.fillStyle = "#e5e5e5"
    ctx:fillRect(muzzle - r * 0.1, -r * 0.17, r * 0.06, r * 0.05)
    ctx:restore()
end
function drawMuzzleFlash(ctx, x, y, angle, radius, u)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.globalAlpha = ctx.globalAlpha * (0.6 + 0.4 * u)
    ctx.fillStyle = "#ffffff"
    ctx:beginPath()
    ctx:arc(
        radius * 0.8,
        0,
        radius,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:beginPath()
    for ____, a in ipairs({-0.55, 0, 0.55}) do
        ctx:moveTo(
            radius * 0.8 + dm.cos(a + math.pi / 2) * radius * 0.4,
            dm.sin(a + math.pi / 2) * radius * 0.4
        )
        ctx:lineTo(
            radius * 0.8 + dm.cos(a) * radius * 2,
            dm.sin(a) * radius * 2
        )
        ctx:lineTo(
            radius * 0.8 + dm.cos(a - math.pi / 2) * radius * 0.4,
            dm.sin(a - math.pi / 2) * radius * 0.4
        )
    end
    ctx:fill()
    ctx.fillStyle = "#fb923c"
    ctx:beginPath()
    ctx:arc(
        radius * 0.7,
        0,
        radius * 0.6,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "#fde047"
    ctx:beginPath()
    ctx:arc(
        radius * 0.7,
        0,
        radius * 0.32,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
--- Gun turn rate towards the enemy (rad/s) — deliberately sluggish.
____exports.TURN_SPEED = 3
--- The first shot is fired this long into the fight (s).
____exports.FIRST_SHOT = 3.5
--- Interval before the second shot; each shot multiplies it by INTERVAL_DECAY.
____exports.INTERVAL_START = 2
____exports.INTERVAL_DECAY = 0.96
--- The interval never drops below this (s).
____exports.INTERVAL_MIN = 1.2
____exports.PELLETS = 5
____exports.PELLET_DAMAGE = 1
--- Each pellet deviates from the barrel by up to this much (rad).
local SPREAD = 5 * math.pi / 180
local PELLET_SPEED = 1600
--- Collision reach added to the enemy's radius.
local PELLET_HIT_SLACK = 3
local PELLET_DRAW_RADIUS = 2
MUZZLE_DISTANCE = BALL_RADIUS * 3.3
--- Pellets start their travel at the ball rim (they fly through the barrel).
local BREECH_DISTANCE = BALL_RADIUS
local FLASH_TIME = 0.1
--- Cooldown after `shots` shots have been fired: max(MIN, START · DECAY^shots).
function ____exports.shotInterval(shots)
    return math.max(
        ____exports.INTERVAL_MIN,
        ____exports.INTERVAL_START * dm.pow(____exports.INTERVAL_DECAY, shots)
    )
end
--- 霰弹枪 SHOTGUN V2 — a pump-action shotgun that slowly swivels towards the
-- enemy and fires a tight four-pellet spread whenever it is reloaded, aimed
-- or not. Every shot shortens the reload, so the barrage keeps accelerating.
____exports.ShotgunAbility = __TS__Class()
local ShotgunAbility = ____exports.ShotgunAbility
ShotgunAbility.name = "ShotgunAbility"
__TS__ClassExtends(ShotgunAbility, Ability)
function ShotgunAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.timer = ____exports.FIRST_SHOT
    self.shots = 0
    self.pellets = {}
    self.sinceShot = math.huge
    local e = self.enemy
    self.angle = dm.atan2(e.pos.y - owner.pos.y, e.pos.x - owner.pos.x)
end
function ShotgunAbility.prototype.update(self, dt)
    self.sinceShot = self.sinceShot + dt
    self:turn(dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self:fire()
            self.shots = self.shots + 1
            self.timer = self.timer + ____exports.shotInterval(self.shots)
        end
    end
    self:updatePellets(dt)
end
function ShotgunAbility.prototype.turn(self, dt)
    local e = self.enemy
    if not e.alive then
        return
    end
    local o = self.owner.pos
    local want = dm.atan2(e.pos.y - o.y, e.pos.x - o.x)
    local step = ____exports.TURN_SPEED * dt
    self.angle = self.angle + clamp(
        angleDiff(self.angle, want),
        -step,
        step
    )
end
function ShotgunAbility.prototype.fire(self)
    local o = self.owner.pos
    local e = self.enemy
    local rng = self.world.rng
    local hitAtMuzzle = false
    do
        local i = 0
        while i < ____exports.PELLETS do
            do
                local a = self.angle + rng:range(-SPREAD, SPREAD)
                local dx = dm.cos(a)
                local dy = dm.sin(a)
                local breech = {x = o.x + dx * BREECH_DISTANCE, y = o.y + dy * BREECH_DISTANCE}
                local muzzle = {x = o.x + dx * MUZZLE_DISTANCE, y = o.y + dy * MUZZLE_DISTANCE}
                if e.alive and distanceToSegment(e.pos, breech, muzzle) < e.radius + PELLET_HIT_SLACK then
                    self.world:damage(e, ____exports.PELLET_DAMAGE, {kind = "pellet", source = self.owner, at = muzzle})
                    hitAtMuzzle = true
                    goto __continue11
                end
                local ____self_pellets_0 = self.pellets
                ____self_pellets_0[#____self_pellets_0 + 1] = {pos = muzzle, vel = {x = dx * PELLET_SPEED, y = dy * PELLET_SPEED}}
            end
            ::__continue11::
            i = i + 1
        end
    end
    self.sinceShot = 0
    self.world:sound("explosion", 0.35, 1.9)
    if hitAtMuzzle then
        self.world:addShake(1.5)
    end
    local side = self.angle - math.pi / 2
    local receiver = {
        x = o.x + dm.cos(self.angle) * BALL_RADIUS * 1.4,
        y = o.y + dm.sin(self.angle) * BALL_RADIUS * 1.4
    }
    self.world.effects:burst(receiver, {
        count = 1,
        color = "#c2410c",
        shape = "shard",
        direction = side,
        spread = 0.35,
        speed = {140, 190},
        size = {3.5, 4.5},
        life = {0.3, 0.4},
        gravity = 700,
        drag = 1,
        endScale = 1
    })
    local muzzle = {
        x = o.x + dm.cos(self.angle) * MUZZLE_DISTANCE,
        y = o.y + dm.sin(self.angle) * MUZZLE_DISTANCE
    }
    self.world.effects:burst(muzzle, {
        count = 5,
        color = {"#e5e7eb", "#a1a1aa"},
        shape = "smoke",
        direction = self.angle,
        spread = 0.5,
        speed = {30, 110},
        size = {4, 8},
        life = {0.25, 0.5},
        endScale = 2.2
    })
end
function ShotgunAbility.prototype.updatePellets(self, dt)
    local s = self.world.size
    local e = self.enemy
    local kept = {}
    for ____, p in ipairs(self.pellets) do
        do
            local from = {x = p.pos.x, y = p.pos.y}
            local ____p_pos_1, ____x_2 = p.pos, "x"
            ____p_pos_1[____x_2] = ____p_pos_1[____x_2] + p.vel.x * dt
            local ____p_pos_3, ____y_4 = p.pos, "y"
            ____p_pos_3[____y_4] = ____p_pos_3[____y_4] + p.vel.y * dt
            if e.alive and distanceToSegment(e.pos, from, p.pos) < e.radius + PELLET_HIT_SLACK then
                self.world:damage(e, ____exports.PELLET_DAMAGE, {kind = "pellet", source = self.owner, at = {x = p.pos.x, y = p.pos.y}})
                goto __continue15
            end
            if p.pos.x < 0 or p.pos.x > s or p.pos.y < 0 or p.pos.y > s then
                goto __continue15
            end
            kept[#kept + 1] = p
        end
        ::__continue15::
    end
    self.pellets = kept
end
function ShotgunAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner.pos
    ____exports.drawShotgun(
        ctx,
        o.x,
        o.y,
        self.angle,
        self.owner.radius
    )
end
function ShotgunAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    ctx.fillStyle = "#ffffff"
    for ____, p in ipairs(self.pellets) do
        ctx:beginPath()
        ctx:arc(
            p.pos.x,
            p.pos.y,
            PELLET_DRAW_RADIUS,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    if self.sinceShot < FLASH_TIME and self.owner.alive then
        local o = self.owner.pos
        local u = 1 - self.sinceShot / FLASH_TIME
        drawMuzzleFlash(
            ctx,
            o.x + dm.cos(self.angle) * MUZZLE_DISTANCE,
            o.y + dm.sin(self.angle) * MUZZLE_DISTANCE,
            self.angle,
            BALL_RADIUS * 0.35 * (0.7 + 0.3 * u),
            u
        )
    end
    ctx:restore()
end
function ____exports.drawShotgunPortrait(ctx, cx, cy, r, color)
    local bx = cx - r * 1.1
    local by = cy + r * 0.9
    local a = -0.62
    local s = r * 0.72
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        bx,
        by,
        s,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawShotgun(
        ctx,
        bx,
        by,
        a,
        s
    )
    local mx = bx + dm.cos(a) * MUZZLE_DISTANCE * (s / BALL_RADIUS)
    local my = by + dm.sin(a) * MUZZLE_DISTANCE * (s / BALL_RADIUS)
    drawMuzzleFlash(
        ctx,
        mx,
        my,
        a,
        s * 0.35,
        1
    )
    ctx.fillStyle = "#ffffff"
    for ____, ____value in ipairs({{1, -0.06}, {1.3, 0.03}, {1.55, -0.02}, {1.2, 0.08}}) do
        local d = ____value[1]
        local off = ____value[2]
        ctx:beginPath()
        ctx:arc(
            mx + dm.cos(a + off) * s * d,
            my + dm.sin(a + off) * s * d,
            2,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
end
____exports.shotgunDef = {
    id = "shotgun",
    nameEn = "SHOTGUN V2",
    ruleValues = {
        turnDegrees = math.floor(____exports.TURN_SPEED * 180 / math.pi + 0.5),
        firstShot = ____exports.FIRST_SHOT,
        pellets = ____exports.PELLETS,
        pelletDamage = ____exports.PELLET_DAMAGE,
        intervalStart = ____exports.INTERVAL_START,
        intervalShrinkPercent = math.floor((1 - ____exports.INTERVAL_DECAY) * 100 + 0.5),
        intervalMin = ____exports.INTERVAL_MIN
    },
    palette = {ball = "#606058", text = "#ffffff", accent = "#8a8a7a"},
    mirrorPalette = {ball = "#3f3f46", text = "#f4f4f5", accent = "#a1a1aa"},
    create = function(w, b) return __TS__New(____exports.ShotgunAbility, w, b) end,
    drawPortrait = ____exports.drawShotgunPortrait
}
return ____exports
