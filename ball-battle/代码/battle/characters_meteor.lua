-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local hash, TRAIL_DOTS
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
function hash(n)
    local x = dm.sin(n * 12.9898 + 78.233) * 43758.5453
    return x - math.floor(x)
end
--- A burning rock heading along `angle`, with a glowing leading edge and a
-- streaming trail of sparks behind it.
function ____exports.drawMeteor(ctx, x, y, rr, angle, seed, time, trail)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.globalCompositeOperation = "lighter"
    local streak = ctx:createLinearGradient(0, 0, -trail, 0)
    streak:addColorStop(0, "rgba(255,190,110,0.55)")
    streak:addColorStop(0.4, "rgba(255,124,25,0.25)")
    streak:addColorStop(1, "rgba(255,90,20,0)")
    ctx.fillStyle = streak
    ctx:beginPath()
    ctx:moveTo(rr * 0.2, -rr * 0.85)
    ctx:quadraticCurveTo(-trail * 0.4, -rr * 0.55, -trail, 0)
    ctx:quadraticCurveTo(-trail * 0.4, rr * 0.55, rr * 0.2, rr * 0.85)
    ctx:closePath()
    ctx:fill()
    do
        local i = 0
        while i < TRAIL_DOTS do
            local h1 = hash(seed + i * 3.1)
            local h2 = hash(seed + i * 5.7 + 1.3)
            local u = (i / TRAIL_DOTS + time * (1.6 + h1 * 0.8) + h2) % 1
            local px = -rr * 0.5 - u * trail
            local py = (h2 - 0.5) * rr * 1.5 * (0.35 + u)
            local size = math.max(0.8, rr * 0.26 * (1 - u))
            ctx.globalAlpha = (1 - u) * 0.95
            ctx.fillStyle = u < 0.22 and "#ffffff" or (u < 0.5 and (h1 < 0.5 and "#fff1b8" or "#fde047") or (h1 < 0.5 and "#fb923c" or "#ff7c19"))
            ctx:beginPath()
            ctx:arc(
                px,
                py,
                size,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx.globalAlpha = 1
    local halo = ctx:createRadialGradient(
        rr * 0.35,
        0,
        rr * 0.2,
        rr * 0.2,
        0,
        rr * 1.7
    )
    halo:addColorStop(0, "rgba(255,220,160,0.55)")
    halo:addColorStop(1, "rgba(255,124,25,0)")
    ctx.fillStyle = halo
    ctx:beginPath()
    ctx:arc(
        rr * 0.2,
        0,
        rr * 1.7,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.globalCompositeOperation = "source-over"
    local spin = time * (1 + hash(seed + 9.9) * 2) * (hash(seed + 4.4) < 0.5 and -1 or 1) + seed
    local n = 9
    local function body()
        ctx:beginPath()
        do
            local k = 0
            while k < n do
                local a = k / n * math.pi * 2 + spin
                local rad = rr * (0.82 + 0.18 * hash(seed + k * 1.7))
                local vx = dm.cos(a) * rad
                local vy = dm.sin(a) * rad
                if k == 0 then
                    ctx:moveTo(vx, vy)
                else
                    ctx:lineTo(vx, vy)
                end
                k = k + 1
            end
        end
        ctx:closePath()
    end
    local fill = ctx:createLinearGradient(rr, 0, -rr, 0)
    fill:addColorStop(0, "#6b4535")
    fill:addColorStop(1, "#4a291b")
    ctx.fillStyle = fill
    body()
    ctx:fill()
    ctx:save()
    body()
    ctx:clip()
    ctx.fillStyle = "rgba(38,20,12,0.7)"
    do
        local k = 0
        while k < 3 do
            local a = spin + k * 2.1 + hash(seed + k * 2.3)
            local d = rr * (0.25 + 0.35 * hash(seed + k * 6.1))
            local cr = rr * (0.16 + 0.12 * hash(seed + k * 8.7))
            ctx:beginPath()
            ctx:arc(
                dm.cos(a) * d,
                dm.sin(a) * d,
                cr,
                0,
                math.pi * 2
            )
            ctx:fill()
            k = k + 1
        end
    end
    ctx:restore()
    ctx:save()
    ctx:beginPath()
    ctx:rect(0, -rr * 2, rr * 2, rr * 4)
    ctx:clip()
    local edge = ctx:createLinearGradient(0, 0, rr, 0)
    edge:addColorStop(0, "rgba(255,140,40,0)")
    edge:addColorStop(0.45, "#ff9a3c")
    edge:addColorStop(1, "#fff6d8")
    ctx.strokeStyle = edge
    ctx.lineJoin = "round"
    ctx.shadowColor = "#ff9a3c"
    ctx.shadowBlur = rr * 0.8
    ctx.lineWidth = math.max(1.5, rr * 0.3)
    body()
    ctx:stroke()
    ctx:restore()
    ctx:restore()
end
local FIRST_CAST = 2
____exports.CAST_INTERVAL = 5
--- Each cooldown is CAST_INTERVAL ± this much.
____exports.CAST_JITTER = 1
--- Delay between the cast ring and the first rock leaving the sky.
____exports.LAUNCH_DELAY = 1
____exports.METEORS_PER_VOLLEY = 3
local LAUNCH_STAGGER = 0.15
____exports.METEOR_SPEED = 420
--- Each rock aims where the enemy is heading, offset by up to this much.
local AIM_SPREAD = BALL_RADIUS
local MIN_ROCK_RADIUS = BALL_RADIUS * 0.4
local MAX_ROCK_RADIUS = BALL_RADIUS * 0.9
--- Rocks spawn this far outside the arena edge.
local SPAWN_OFFSET = BALL_RADIUS * 1.5
--- Spread of the individual spawn points along the chosen edge.
local SPAWN_JITTER = BALL_RADIUS * 0.6
--- Blast radius around the impact point (the enemy's radius is added on top).
____exports.BLAST_RADIUS = BALL_RADIUS * 1.5
____exports.MIN_DAMAGE = 3
____exports.MAX_DAMAGE = 11
local DAMAGE_JITTER = 1.5
local KNOCK = 140
local CAST_RING_TIME = 0.5
local IMPACT_RING_TIME = 0.35
--- 星陨 (Meteor Ball) — every few seconds flashes a ring and calls down a
-- volley of five meteors from beyond the arena edge. Each rock flies
-- straight at where the enemy is heading and explodes on arrival;
-- bigger rocks hit harder.
____exports.MeteorAbility = __TS__Class()
local MeteorAbility = ____exports.MeteorAbility
MeteorAbility.name = "MeteorAbility"
__TS__ClassExtends(MeteorAbility, Ability)
function MeteorAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.timer = FIRST_CAST
    self.castTime = -math.huge
    self.volley = nil
    self.rocks = {}
    self.impacts = {}
    self.rockCount = 0
end
function MeteorAbility.prototype.update(self, dt)
    for ____, im in ipairs(self.impacts) do
        im.age = im.age + dt
    end
    self.impacts = __TS__ArrayFilter(
        self.impacts,
        function(____, im) return im.age < IMPACT_RING_TIME end
    )
    self:updateRocks(dt)
    if not self.world.combatActive then
        return
    end
    self:updateVolley(dt)
    if self.owner.disarmed then
        return
    end
    self.timer = self.timer - dt
    if self.timer <= 0 then
        self.timer = self.timer + (____exports.CAST_INTERVAL + self.world.rng:range(-____exports.CAST_JITTER, ____exports.CAST_JITTER))
        self:cast()
    end
end
function MeteorAbility.prototype.cast(self)
    local rng = self.world.rng
    local s = self.world.size
    local edge = rng:int(0, 3)
    local along = rng:range(0.1, 0.9) * s
    local origin = edge == 0 and ({x = along, y = -SPAWN_OFFSET}) or (edge == 1 and ({x = s + SPAWN_OFFSET, y = along}) or (edge == 2 and ({x = along, y = s + SPAWN_OFFSET}) or ({x = -SPAWN_OFFSET, y = along})))
    self.volley = {origin = origin, age = 0, launched = 0}
    self.castTime = self.world.time
    self.world:sound("whoosh", 0.5, 0.6)
end
function MeteorAbility.prototype.updateVolley(self, dt)
    local v = self.volley
    if not v then
        return
    end
    v.age = v.age + dt
    while v.launched < ____exports.METEORS_PER_VOLLEY and v.age >= ____exports.LAUNCH_DELAY + v.launched * LAUNCH_STAGGER do
        self:launch(v.origin)
        v.launched = v.launched + 1
    end
    if v.launched >= ____exports.METEORS_PER_VOLLEY then
        self.volley = nil
    end
end
function MeteorAbility.prototype.launch(self, origin)
    local rng = self.world.rng
    local s = self.world.size
    local onVerticalEdge = origin.x < 0 or origin.x > s
    local j = rng:range(-SPAWN_JITTER, SPAWN_JITTER)
    local from = onVerticalEdge and ({x = origin.x, y = origin.y + j}) or ({x = origin.x + j, y = origin.y})
    local e = self.enemy.pos
    do
        local i = 0
        while i < 2 do
            local t = dm.hypot(e.x - from.x, e.y - from.y) / ____exports.METEOR_SPEED
            e = predictPosition(self.enemy, t, s)
            i = i + 1
        end
    end
    local a = rng:range(0, math.pi * 2)
    local off = math.sqrt(rng:next()) * AIM_SPREAD
    local target = {
        x = e.x + dm.cos(a) * off,
        y = e.y + dm.sin(a) * off
    }
    local dx = target.x - from.x
    local dy = target.y - from.y
    local d = dm.hypot(dx, dy) or 1
    local sizeT = rng:next()
    local ____self_rocks_7 = self.rocks
    local ____target_3 = target
    local ____temp_4 = {x = dx / d, y = dy / d}
    local ____temp_5 = MIN_ROCK_RADIUS + (MAX_ROCK_RADIUS - MIN_ROCK_RADIUS) * sizeT
    local ____sizeT_6 = sizeT
    local ____self_0, ____rockCount_1 = self, "rockCount"
    local ____self_rockCount_2 = ____self_0[____rockCount_1] + 1
    ____self_0[____rockCount_1] = ____self_rockCount_2
    ____self_rocks_7[#____self_rocks_7 + 1] = {
        pos = from,
        target = ____target_3,
        dir = ____temp_4,
        remaining = d,
        radius = ____temp_5,
        sizeT = ____sizeT_6,
        seed = ____self_rockCount_2 * 7.31 + self.owner.team * 101
    }
    self.world:sound("whoosh", 0.3 + 0.2 * sizeT, 0.9 - 0.3 * sizeT)
end
function MeteorAbility.prototype.updateRocks(self, dt)
    local step = ____exports.METEOR_SPEED * dt
    local kept = {}
    for ____, r in ipairs(self.rocks) do
        do
            if step >= r.remaining then
                r.pos = {x = r.target.x, y = r.target.y}
                self:explode(r)
                goto __continue18
            end
            r.remaining = r.remaining - step
            local ____r_pos_8, ____x_9 = r.pos, "x"
            ____r_pos_8[____x_9] = ____r_pos_8[____x_9] + r.dir.x * step
            local ____r_pos_10, ____y_11 = r.pos, "y"
            ____r_pos_10[____y_11] = ____r_pos_10[____y_11] + r.dir.y * step
            kept[#kept + 1] = r
        end
        ::__continue18::
    end
    self.rocks = kept
end
function MeteorAbility.prototype.explode(self, r)
    local at = r.pos
    local fx = self.world.effects
    local ____self_impacts_12 = self.impacts
    ____self_impacts_12[#____self_impacts_12 + 1] = {pos = {x = at.x, y = at.y}, age = 0}
    fx:burst(at, {
        count = 8,
        color = {"#6b4535", "#4a291b", "#a8a29e"},
        shape = "smoke",
        speed = {30, 140},
        size = {5, 10},
        life = {0.4, 0.8},
        endScale = 2
    })
    self.world:addShake(1.5 + 1.5 * r.sizeT)
    local e = self.enemy
    local dealt = 0
    if e.alive then
        local dx = e.pos.x - at.x
        local dy = e.pos.y - at.y
        local d = dm.hypot(dx, dy)
        if d < ____exports.BLAST_RADIUS + e.radius then
            local raw = math.floor(____exports.MIN_DAMAGE + (____exports.MAX_DAMAGE - ____exports.MIN_DAMAGE) * r.sizeT + self.world.rng:range(-DAMAGE_JITTER, DAMAGE_JITTER) + 0.5)
            local dmg = clamp(raw, ____exports.MIN_DAMAGE, ____exports.MAX_DAMAGE)
            local nx = d > 0.001 and dx / d or r.dir.x
            local ny = d > 0.001 and dy / d or r.dir.y
            dealt = self.world:damage(e, dmg, {kind = "meteor", source = self.owner, at = {x = at.x, y = at.y}, knock = {x = nx * KNOCK, y = ny * KNOCK}})
        end
    end
    if dealt == 0 then
        fx:burst(at, {
            count = 22,
            color = {"#ffffff", "#fde047", "#fb923c"},
            speed = {80, 300},
            size = {2, 5},
            life = {0.3, 0.7}
        })
        self.world:sound("explosion", 0.45, 1.15)
    end
end
function MeteorAbility.prototype.renderOverBall(self, ctx)
    local t = (self.world.time - self.castTime) / CAST_RING_TIME
    if t < 0 or t >= 1 then
        return
    end
    local o = self.owner
    ctx:save()
    ctx.strokeStyle = ("rgba(255,140,50," .. tostring(0.9 * (1 - t))) .. ")"
    ctx.lineWidth = 3 * (1 - t) + 1
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        o.radius * (1.1 + 1.2 * t),
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
function MeteorAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local time = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    for ____, im in ipairs(self.impacts) do
        local t = im.age / IMPACT_RING_TIME
        ctx.strokeStyle = ("rgba(255,214,150," .. tostring(0.8 * (1 - t))) .. ")"
        ctx.lineWidth = 3.5 * (1 - t) + 0.5
        ctx:beginPath()
        ctx:arc(
            im.pos.x,
            im.pos.y,
            ____exports.BLAST_RADIUS * (0.3 + 0.7 * t),
            0,
            math.pi * 2
        )
        ctx:stroke()
    end
    for ____, r in ipairs(self.rocks) do
        local trail = BALL_RADIUS * (2 + 2 * r.sizeT)
        ____exports.drawMeteor(
            ctx,
            r.pos.x,
            r.pos.y,
            r.radius,
            dm.atan2(r.dir.y, r.dir.x),
            r.seed,
            time,
            trail
        )
    end
    ctx:restore()
end
TRAIL_DOTS = 16
function ____exports.drawMeteorPortrait(ctx, cx, cy, r, color)
    local heading = math.pi * 0.75
    ____exports.drawMeteor(
        ctx,
        cx + r * 1.55,
        cy - r * 1.35,
        r * 0.42,
        heading,
        3.3,
        0.15,
        r * 1
    )
    ____exports.drawMeteor(
        ctx,
        cx - r * 0.2,
        cy - r * 1.75,
        r * 0.3,
        heading,
        8.1,
        0.55,
        r * 0.75
    )
    ____exports.drawMeteor(
        ctx,
        cx + r * 1.85,
        cy + r * 0.2,
        r * 0.32,
        heading,
        5.6,
        0.35,
        r * 0.6
    )
    ctx:save()
    ctx.strokeStyle = "rgba(255,140,50,0.6)"
    ctx.lineWidth = 2
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.45,
        cy + r * 0.55,
        r * 1.2,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.45,
        cy + r * 0.55,
        r * 0.95,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
____exports.meteorDef = {
    id = "meteor",
    nameEn = "METEOR BALL",
    ruleValues = {
        castInterval = ____exports.CAST_INTERVAL,
        castJitter = ____exports.CAST_JITTER,
        launchDelay = ____exports.LAUNCH_DELAY,
        meteorsPerVolley = ____exports.METEORS_PER_VOLLEY,
        minDamage = ____exports.MIN_DAMAGE,
        maxDamage = ____exports.MAX_DAMAGE,
        blastRadii = __TS__NumberToFixed(____exports.BLAST_RADIUS / BALL_RADIUS, 1)
    },
    palette = {ball = "#ff7c19", text = "#ffffff", accent = "#e87830"},
    mirrorPalette = {ball = "#9a3412", text = "#ffedd5", accent = "#fb923c"},
    create = function(w, b) return __TS__New(____exports.MeteorAbility, w, b) end,
    drawPortrait = ____exports.drawMeteorPortrait
}
return ____exports
