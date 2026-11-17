-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local WeakSet = ____lualib.WeakSet
local __TS__New = ____lualib.__TS__New
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local ____exports = {}
local drawFireFeather, wingFeatherPath, drawPhoenixBody, drawFlameAura, drawAshes, drawEmberIcon, flamePath
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local cube = ____vec.cube
local damp = ____vec.damp
local lerpAngle = ____vec.lerpAngle
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function drawFireFeather(ctx, x, y, angle, len, time)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    local w = len * 0.22
    ctx.globalCompositeOperation = "lighter"
    local glow = ctx:createRadialGradient(
        -len * 0.35,
        0,
        0,
        -len * 0.35,
        0,
        len * 0.75
    )
    glow:addColorStop(0, "rgba(255,170,60,0.45)")
    glow:addColorStop(1, "rgba(255,90,20,0)")
    ctx.fillStyle = glow
    ctx:beginPath()
    ctx:arc(
        -len * 0.35,
        0,
        len * 0.75,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.globalCompositeOperation = "source-over"
    local flick = 0.12 * dm.sin(time * 31)
    local g = ctx:createLinearGradient(-len, 0, 0, 0)
    g:addColorStop(0, "#d9300c")
    g:addColorStop(0.45, "#ff8a1a")
    g:addColorStop(1, "#ffe9a3")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:moveTo(0, 0)
    ctx:quadraticCurveTo(-len * 0.35, -w * 1.25, -len * 0.82, -w * (0.9 + flick))
    ctx:lineTo(-len * (1.05 + flick * 0.5), -w * 0.35)
    ctx:lineTo(-len * 0.88, 0)
    ctx:lineTo(-len * (1.05 - flick * 0.5), w * 0.35)
    ctx:lineTo(-len * 0.82, w * (0.9 - flick))
    ctx:quadraticCurveTo(-len * 0.35, w * 1.25, 0, 0)
    ctx:closePath()
    ctx:fill()
    ctx.strokeStyle = "rgba(255,248,220,0.9)"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    ctx:moveTo(-len * 0.08, 0)
    ctx:lineTo(-len * 0.95, 0)
    ctx:stroke()
    ctx:restore()
end
function wingFeatherPath(ctx, len, w, wave)
    ctx:beginPath()
    ctx:moveTo(0, -w * 0.5)
    ctx:quadraticCurveTo(len * 0.5, -w * (1.1 + wave), len, wave * w * 1.6)
    ctx:quadraticCurveTo(len * 0.55, w * (0.9 - wave), 0, w * 0.5)
    ctx:closePath()
end
function drawPhoenixBody(ctx, cx, cy, r, look, flap, beat, time, isReborn)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(look)
    local size = isReborn and 1.15 or 1
    local hot = isReborn and ({"#ff6a1a", "#ffc53d", "#fff6d8"}) or ({"#e8330c", "#ff8a1a", "#ffe08a"})
    ctx.globalCompositeOperation = "lighter"
    do
        local i = -1
        while i <= 1 do
            local wob = dm.sin(time * 9 + i * 1.9)
            local len = r * (1.25 + 0.35 * (1 - math.abs(i)) + 0.12 * wob) * size
            local g = ctx:createLinearGradient(-r * 0.6, 0, -r * 0.6 - len, 0)
            g:addColorStop(0, hot[2])
            g:addColorStop(1, "rgba(255,80,10,0)")
            ctx.fillStyle = g
            ctx:beginPath()
            ctx:moveTo(-r * 0.55, i * r * 0.32 - r * 0.2)
            ctx:quadraticCurveTo(-r * 0.6 - len * 0.5, i * r * 0.5 + wob * r * 0.2, -r * 0.6 - len, i * r * 0.62 + wob * r * 0.25)
            ctx:quadraticCurveTo(-r * 0.6 - len * 0.45, i * r * 0.3 + wob * r * 0.1, -r * 0.55, i * r * 0.32 + r * 0.2)
            ctx:closePath()
            ctx:fill()
            i = i + 1
        end
    end
    ctx.globalCompositeOperation = "source-over"
    local flapAngle = 0.28 * dm.sin(flap) + 0.35 * beat
    for ____, side in ipairs({-1, 1}) do
        ctx:save()
        ctx:translate(-r * 0.15, side * r * 0.72)
        do
            local i = 3
            while i >= 0 do
                local base = side * (1.35 + i * 0.32 - flapAngle * (1 - i * 0.18))
                local len = r * (1.25 - i * 0.14) * size * (1 + 0.05 * dm.sin(time * 13 + i * 2.1 + side))
                local wave = 0.18 * dm.sin(time * 11 + i * 1.3 + side * 0.7) * side
                ctx:save()
                ctx:rotate(base)
                local g = ctx:createLinearGradient(0, 0, len, 0)
                g:addColorStop(0, hot[1])
                g:addColorStop(0.55, hot[2])
                g:addColorStop(1, hot[3])
                ctx.fillStyle = g
                wingFeatherPath(ctx, len, r * 0.34 * size, wave)
                ctx:fill()
                ctx.strokeStyle = "rgba(120,20,0,0.35)"
                ctx.lineWidth = 0.8
                ctx:stroke()
                ctx:restore()
                i = i - 1
            end
        end
        ctx:restore()
    end
    ctx.fillStyle = "#ffc53d"
    ctx.strokeStyle = "#9a3412"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    ctx:moveTo(r * 0.9, -r * 0.2)
    ctx:quadraticCurveTo(r * 1.25, -r * 0.12, r * 1.42, r * 0.06)
    ctx:quadraticCurveTo(r * 1.2, r * 0.12, r * 0.9, r * 0.2)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx:restore()
end
function drawFlameAura(ctx, cx, cy, r, time, k)
    ctx:save()
    ctx.globalCompositeOperation = "lighter"
    local a = clamp(k * 1.6, 0, 1)
    local g = ctx:createRadialGradient(
        cx,
        cy,
        r * 0.8,
        cx,
        cy,
        r * 1.9
    )
    g:addColorStop(
        0,
        ("rgba(255,214,102," .. tostring(0.6 * a)) .. ")"
    )
    g:addColorStop(1, "rgba(255,90,20,0)")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 1.9,
        0,
        math.pi * 2
    )
    ctx:fill()
    local n = 12
    ctx.fillStyle = ("rgba(255,170,50," .. tostring(0.75 * a)) .. ")"
    ctx:beginPath()
    do
        local i = 0
        while i < n do
            local ang = i / n * math.pi * 2 + time * 1.5
            local len = r * (1.35 + 0.22 * dm.sin(time * 17 + i * 2.7))
            local half = math.pi / n
            ctx:moveTo(
                cx + dm.cos(ang - half) * r * 0.95,
                cy + dm.sin(ang - half) * r * 0.95
            )
            ctx:quadraticCurveTo(
                cx + dm.cos(ang) * r * 1.1,
                cy + dm.sin(ang) * r * 1.1,
                cx + dm.cos(ang + 0.15) * len,
                cy + dm.sin(ang + 0.15) * len
            )
            ctx:quadraticCurveTo(
                cx + dm.cos(ang + half) * r * 1.1,
                cy + dm.sin(ang + half) * r * 1.1,
                cx + dm.cos(ang + half) * r * 0.95,
                cy + dm.sin(ang + half) * r * 0.95
            )
            i = i + 1
        end
    end
    ctx:fill()
    ctx:restore()
end
function drawAshes(ctx, cx, cy, r, u)
    local a = 1 - u
    ctx:save()
    ctx.fillStyle = ("rgba(43,35,33," .. tostring(0.92 * a)) .. ")"
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = ("rgba(255,170,60," .. tostring(a)) .. ")"
    ctx.lineWidth = 2
    ctx.lineCap = "round"
    ctx:beginPath()
    local cracks = {{0.3, 0.9}, {2.2, 0.8}, {3.9, 0.95}, {5.1, 0.7}}
    for ____, ____value in ipairs(cracks) do
        local ang = ____value[1]
        local len = ____value[2]
        ctx:moveTo(
            cx + dm.cos(ang) * r * 0.15,
            cy + dm.sin(ang) * r * 0.15
        )
        ctx:lineTo(
            cx + dm.cos(ang + 0.35) * r * 0.5 * len,
            cy + dm.sin(ang + 0.35) * r * 0.5 * len
        )
        ctx:lineTo(
            cx + dm.cos(ang - 0.1) * r * 0.95 * len,
            cy + dm.sin(ang - 0.1) * r * 0.95 * len
        )
    end
    ctx:stroke()
    ctx:restore()
end
function drawEmberIcon(ctx, x, y, time)
    local f = 1 + 0.08 * dm.sin(time * 14)
    ctx:save()
    ctx:translate(x, y)
    ctx:scale(f, f)
    ctx.shadowColor = "#ff8a1a"
    ctx.shadowBlur = 8
    ctx.fillStyle = "#ff6a1a"
    flamePath(ctx, 6.5, 9)
    ctx:fill()
    ctx.shadowBlur = 0
    ctx.fillStyle = "#ffe08a"
    ctx:translate(0, 2.5)
    flamePath(ctx, 3.4, 5)
    ctx:fill()
    ctx:restore()
end
function flamePath(ctx, w, h)
    ctx:beginPath()
    ctx:moveTo(0, -h * 1.2)
    ctx:bezierCurveTo(
        w * 0.6,
        -h * 0.4,
        w * 1.1,
        h * 0.1,
        w * 0.75,
        h * 0.6
    )
    ctx:quadraticCurveTo(0, h * 1.25, -w * 0.75, h * 0.6)
    ctx:bezierCurveTo(
        -w * 1.1,
        h * 0.1,
        -w * 0.3,
        -h * 0.2,
        0,
        -h * 1.2
    )
    ctx:closePath()
end
local R = BALL_RADIUS
local FIRST_VOLLEY = 1.4
--- Time between two wing beats that fling feathers (s).
____exports.VOLLEY_INTERVAL = 3.2
--- After rebirth the wings beat faster.
____exports.REBORN_VOLLEY_INTERVAL = 2.2
____exports.FEATHERS = 4
____exports.REBORN_FEATHERS = 6
____exports.FEATHER_DAMAGE = 2
local FEATHER_SPEED = 430
--- Feathers curve towards the enemy for this long after launch, then fly straight (s).
local STEER_TIME = 0.75
--- Maximum turn rate while steering (rad/s).
local TURN_RATE = 4.2
local FEATHER_LIFE = 2.2
--- A feather hits when the enemy centre is within enemy.radius + this.
local FEATHER_HIT_RADIUS = R * 0.28
local FEATHER_LENGTH = R * 0.78
--- Launch spread to each side of the enemy direction (rad): fanned out like opened wings.
local SPREAD_MIN = 0.75
local SPREAD_MAX = 1.55
local TRAIL_SPAN = 0.12
--- HP the phoenix rises again with after its first death.
____exports.REBIRTH_HP = 30
--- Invulnerability right after rising (s). Overtime drain still applies.
____exports.REBIRTH_INVULN = 1.2
--- The rebirth blast hits an enemy whose centre is within this many ball radii.
____exports.BURST_RADIUS_R = 4
local BURST_RADIUS = R * ____exports.BURST_RADIUS_R
____exports.BURST_DAMAGE = 10
local BURST_KNOCK = 680
--- The phoenix smoulders this long before the rebirth blast goes off (s).
local BLAST_DELAY = 0.3
--- Cosmetic: the charred shell glows back to life over this long (s).
local ASH_TIME = BLAST_DELAY + 0.1
--- Cosmetic: duration of the expanding blast ring (s).
local RING_TIME = 0.5
--- Balls that already used their one rebirth (per ball, so a mimic can't rise twice either).
local reborn = __TS__New(WeakSet)
--- 凤凰 PHOENIX — every few seconds its wings of flame beat and fling a fan of
-- burning feathers outwards; they curve round towards the enemy. The first
-- time it would die it bursts into flame instead: it rises again with
-- REBIRTH_HP, briefly invulnerable, and the blast scorches and hurls away an
-- enemy close by. Reborn, it beats its wings faster and throws more feathers.
____exports.PhoenixAbility = __TS__Class()
local PhoenixAbility = ____exports.PhoenixAbility
PhoenixAbility.name = "PhoenixAbility"
__TS__ClassExtends(PhoenixAbility, Ability)
function PhoenixAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.volleyTimer = FIRST_VOLLEY
    self.feathers = {}
    self.rebirthAt = -math.huge
    self.blastIn = -1
    self.blastAt = -math.huge
    self.invulnLeft = 0
    self.flap = 0
    self.beat = 0
    self.look = dm.atan2(owner.vel.y, owner.vel.x)
end
function PhoenixAbility.prototype.update(self, dt)
    local o = self.owner
    if self.invulnLeft > 0 then
        self.invulnLeft = self.invulnLeft - dt
        if self.invulnLeft <= 0 then
            self.invulnLeft = 0
            o.invulnerable = false
        end
    end
    if self.blastIn >= 0 then
        self.blastIn = self.blastIn - dt
        if self.blastIn <= 0 then
            self.blastIn = -1
            self:blast()
        end
    end
    if self.world.combatActive then
        self.volleyTimer = self.volleyTimer - dt
        if self.volleyTimer <= 0 and not o.disarmed and not o.attachedTo and self.enemy.alive then
            self:volley()
        end
    end
    self:updateFeathers(dt)
    local speed = dm.hypot(o.vel.x, o.vel.y)
    if speed > 1 then
        self.look = lerpAngle(
            self.look,
            dm.atan2(o.vel.y, o.vel.x),
            damp(8, dt)
        )
    end
    self.beat = math.max(0, self.beat - dt * 2.2)
    self.flap = self.flap + dt * (5 + 9 * self.beat)
end
function PhoenixAbility.prototype.onOwnerDamaged(self, _amount, opts)
    local o = self.owner
    if o.hp > 0 or reborn:has(o) then
        return
    end
    self:rise(opts)
end
function PhoenixAbility.prototype.volley(self)
    local o = self.owner
    local e = self.enemy
    local isReborn = self.isReborn
    self.volleyTimer = isReborn and ____exports.REBORN_VOLLEY_INTERVAL or ____exports.VOLLEY_INTERVAL
    local count = isReborn and ____exports.REBORN_FEATHERS or ____exports.FEATHERS
    local aim = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
    local perSide = (count) >> 1
    do
        local side = -1
        while side <= 1 do
            do
                local i = 0
                while i < perSide do
                    local u = perSide == 1 and 0.5 or i / (perSide - 1)
                    local angle = aim + side * (SPREAD_MIN + (SPREAD_MAX - SPREAD_MIN) * u)
                    local wing = aim + side * math.pi * 0.5
                    local ____self_feathers_0 = self.feathers
                    ____self_feathers_0[#____self_feathers_0 + 1] = {
                        pos = {
                            x = o.pos.x + dm.cos(wing) * o.radius * 0.9,
                            y = o.pos.y + dm.sin(wing) * o.radius * 0.9
                        },
                        angle = angle,
                        age = 0,
                        trail = {}
                    }
                    i = i + 1
                end
            end
            side = side + 2
        end
    end
    self.beat = 1
    self.world:sound("whoosh", 0.5, isReborn and 1.25 or 1.05)
    self.world.effects:burst(o.pos, {
        count = 10,
        color = {"#ffb02e", "#fde68a", "#ff5a1f"},
        speed = {60, 200},
        size = {1.5, 3.5},
        life = {0.25, 0.5},
        gravity = -80,
        jitter = o.radius * 0.6
    })
end
function PhoenixAbility.prototype.updateFeathers(self, dt)
    if #self.feathers == 0 then
        return
    end
    local e = self.enemy
    local s = self.world.size
    local now = self.world.time
    local kept = {}
    for ____, f in ipairs(self.feathers) do
        do
            f.age = f.age + dt
            if f.age < STEER_TIME and e.alive then
                local want = dm.atan2(e.pos.y - f.pos.y, e.pos.x - f.pos.x)
                local turn = clamp(
                    angleDiff(f.angle, want),
                    -TURN_RATE * dt,
                    TURN_RATE * dt
                )
                f.angle = f.angle + turn
            end
            local ____f_pos_1, ____x_2 = f.pos, "x"
            ____f_pos_1[____x_2] = ____f_pos_1[____x_2] + dm.cos(f.angle) * FEATHER_SPEED * dt
            local ____f_pos_3, ____y_4 = f.pos, "y"
            ____f_pos_3[____y_4] = ____f_pos_3[____y_4] + dm.sin(f.angle) * FEATHER_SPEED * dt
            if not self.world.headless then
                local ____f_trail_5 = f.trail
                ____f_trail_5[#____f_trail_5 + 1] = {x = f.pos.x, y = f.pos.y, t = now}
                while #f.trail > 0 and now - f.trail[1].t > TRAIL_SPAN do
                    table.remove(f.trail, 1)
                end
            end
            if f.pos.x < 0 or f.pos.y < 0 or f.pos.x > s or f.pos.y > s or f.age >= FEATHER_LIFE then
                self.world.effects:burst(
                    {
                        x = clamp(f.pos.x, 0, s),
                        y = clamp(f.pos.y, 0, s)
                    },
                    {
                        count = 5,
                        color = {"#ff8a3d", "#fde68a"},
                        speed = {30, 110},
                        size = {1.2, 2.5},
                        life = {0.2, 0.4},
                        gravity = -60
                    }
                )
                goto __continue20
            end
            local reach = e.radius + FEATHER_HIT_RADIUS
            if e.alive and self.world.combatActive and sq(e.pos.x - f.pos.x) + sq(e.pos.y - f.pos.y) <= reach * reach then
                local k = 60
                self.world:damage(
                    e,
                    ____exports.FEATHER_DAMAGE,
                    {
                        kind = "rebirth",
                        source = self.owner,
                        at = {x = f.pos.x, y = f.pos.y},
                        knock = {
                            x = dm.cos(f.angle) * k,
                            y = dm.sin(f.angle) * k
                        }
                    }
                )
                goto __continue20
            end
            kept[#kept + 1] = f
        end
        ::__continue20::
    end
    self.feathers = kept
end
function PhoenixAbility.prototype.rise(self, opts)
    local o = self.owner
    local w = self.world
    reborn:add(o)
    self.rebirthAt = w.time
    self.blastIn = BLAST_DELAY
    o.hp = 0
    w:heal(o, ____exports.REBIRTH_HP)
    o.poison = {}
    o.slowTimer = 0
    o.disarmTimer = 0
    o.invulnerable = true
    self.invulnLeft = ____exports.REBIRTH_INVULN
    self.beat = 1
    w:addShake(opts.kind == "overtime" and 3 or 5)
    w:sound("death", 0.6, 1.3)
    w.effects:burst(o.pos, {
        count = 14,
        color = {"#3f3f46", "#52525b", "#71717a"},
        shape = "smoke",
        speed = {20, 90},
        size = {8, 15},
        life = {0.5, 0.9},
        endScale = 2,
        drag = 2,
        front = false
    })
    w.effects:burst(o.pos, {
        count = 10,
        color = {"#ff8a1a", "#ffb02e"},
        speed = {20, 80},
        size = {1.5, 3},
        life = {0.3, 0.6},
        gravity = -120,
        jitter = o.radius * 0.7
    })
end
function PhoenixAbility.prototype.blast(self)
    local o = self.owner
    local w = self.world
    self.blastAt = w.time
    self.volleyTimer = math.min(self.volleyTimer, 0.3)
    self.beat = 1
    local e = self.enemy
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local d = dm.hypot(dx, dy)
    if e.alive and w.combatActive and d <= BURST_RADIUS then
        local nx = d > 0.000001 and dx / d or 1
        local ny = d > 0.000001 and dy / d or 0
        w:damage(e, ____exports.BURST_DAMAGE, {
            kind = "rebirth",
            source = o,
            at = {x = e.pos.x - nx * e.radius, y = e.pos.y - ny * e.radius},
            knock = {x = nx * BURST_KNOCK, y = ny * BURST_KNOCK},
            shake = 6
        })
    end
    w:addShake(8)
    w:sound("explosion", 0.9, 0.75)
    w:sound("jackpot", 0.5, 1.2)
    local fx = w.effects
    fx:burst(o.pos, {
        count = 46,
        color = {
            "#ff5a1f",
            "#ff8a3d",
            "#ffb02e",
            "#fde68a",
            "#ffffff"
        },
        speed = {140, 520},
        size = {2.5, 6.5},
        life = {0.4, 0.9},
        drag = 3.2,
        gravity = -90
    })
    fx:burst(o.pos, {
        count = 16,
        color = {"#ffd54a", "#fff1b8", "#ff8a1a"},
        shape = "shard",
        speed = {180, 420},
        size = {2.5, 5},
        life = {0.4, 0.8},
        drag = 2.5
    })
    fx:burst(o.pos, {
        count = 1,
        color = "#fde68a",
        shape = "ring",
        speed = {0, 0},
        size = {R, R},
        life = {0.45, 0.45},
        endScale = ____exports.BURST_RADIUS_R
    })
end
function PhoenixAbility.prototype.renderBack(self, ctx)
    local t = self.world.time - self.blastAt
    if t < 0 or t > RING_TIME then
        return
    end
    local u = t / RING_TIME
    local k = 1 - cube(1 - u)
    local o = self.owner
    local rad = R + (BURST_RADIUS - R) * k
    ctx:save()
    ctx.globalCompositeOperation = "lighter"
    local g = ctx:createRadialGradient(
        o.pos.x,
        o.pos.y,
        rad * 0.35,
        o.pos.x,
        o.pos.y,
        rad
    )
    g:addColorStop(0, "rgba(255,90,20,0)")
    g:addColorStop(
        0.7,
        ("rgba(255,120,30," .. tostring(0.32 * (1 - u))) .. ")"
    )
    g:addColorStop(
        1,
        ("rgba(255,214,120," .. tostring(0.75 * (1 - u))) .. ")"
    )
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        rad,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function PhoenixAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local time = self.world.time
    local isReborn = self.isReborn
    local r = o.radius * o.drawScale
    local invuln = o.invulnerable and self.invulnLeft > 0
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * fade
    if invuln then
        drawFlameAura(
            ctx,
            o.pos.x,
            o.pos.y,
            r,
            time,
            self.invulnLeft / ____exports.REBIRTH_INVULN
        )
    end
    drawPhoenixBody(
        ctx,
        o.pos.x,
        o.pos.y,
        r,
        self.look,
        self.flap,
        self.beat,
        time,
        isReborn
    )
    ctx:restore()
end
function PhoenixAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local r = o.radius * o.drawScale
    local t = self.world.time - self.rebirthAt
    ctx:save()
    if t >= 0 and t < ASH_TIME then
        drawAshes(
            ctx,
            o.pos.x,
            o.pos.y,
            r,
            t / ASH_TIME
        )
    end
    if self.isReborn then
        local pulse = 0.65 + 0.35 * dm.sin(self.world.time * 6)
        ctx.strokeStyle = ("rgba(255,214,102," .. tostring(0.55 + 0.35 * pulse)) .. ")"
        ctx.lineWidth = 2.5
        ctx.shadowColor = "#ffb02e"
        ctx.shadowBlur = 8 + 6 * pulse
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            r - 1.5,
            0,
            math.pi * 2
        )
        ctx:stroke()
    else
        drawEmberIcon(
            ctx,
            o.pos.x - r * 0.78,
            o.pos.y - r - 9 + dm.sin(self.world.time * 4) * 1.5,
            self.world.time
        )
    end
    ctx:restore()
end
function PhoenixAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.feathers == 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    local now = self.world.time
    for ____, f in ipairs(self.feathers) do
        if #f.trail >= 2 then
            ctx.globalCompositeOperation = "lighter"
            ctx.lineCap = "round"
            do
                local i = 1
                while i < #f.trail do
                    local a = f.trail[i]
                    local b = f.trail[i + 1]
                    local k = 1 - (now - b.t) / TRAIL_SPAN
                    ctx.strokeStyle = ("rgba(255,140,40," .. tostring(0.5 * k)) .. ")"
                    ctx.lineWidth = 1 + 4 * k
                    ctx:beginPath()
                    ctx:moveTo(a.x, a.y)
                    ctx:lineTo(b.x, b.y)
                    ctx:stroke()
                    i = i + 1
                end
            end
            ctx.globalCompositeOperation = "source-over"
        end
        local grow = clamp(f.age / 0.12, 0.3, 1)
        drawFireFeather(
            ctx,
            f.pos.x,
            f.pos.y,
            f.angle,
            FEATHER_LENGTH * grow,
            now + f.age
        )
    end
    ctx:restore()
end
__TS__SetDescriptor(
    PhoenixAbility.prototype,
    "isReborn",
    {get = function(self)
        return reborn:has(self.owner)
    end},
    true
)
function ____exports.drawPhoenixPortrait(ctx, cx, cy, r, color)
    local k = 0.82
    local br = r * k
    local x = cx
    local y = cy + r * 0.35
    drawPhoenixBody(
        ctx,
        x,
        y,
        br,
        -math.pi / 2 + 0.35,
        math.pi / 2,
        1,
        0.3,
        false
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        br,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawFireFeather(
        ctx,
        cx + r * 1.85,
        cy - r * 1.05,
        -0.55,
        r * 0.8,
        0.2
    )
    drawFireFeather(
        ctx,
        cx - r * 1.55,
        cy - r * 1.7,
        -1.9,
        r * 0.8,
        0.9
    )
    drawEmberIcon(ctx, x - br * 0.05, y - br * 0.05, 0)
end
____exports.phoenixDef = {
    id = "phoenix",
    nameEn = "PHOENIX",
    ruleValues = {
        volleyInterval = ____exports.VOLLEY_INTERVAL,
        feathers = ____exports.FEATHERS,
        featherDamage = ____exports.FEATHER_DAMAGE,
        rebirthHp = ____exports.REBIRTH_HP,
        rebirthInvuln = ____exports.REBIRTH_INVULN,
        burstRadius = ____exports.BURST_RADIUS_R,
        burstDamage = ____exports.BURST_DAMAGE,
        rebornVolleyInterval = ____exports.REBORN_VOLLEY_INTERVAL,
        rebornFeathers = ____exports.REBORN_FEATHERS
    },
    palette = {ball = "#ff5a1f", text = "#ffffff", accent = "#ff8a3d"},
    mirrorPalette = {ball = "#9a3412", text = "#ffedd5", accent = "#fb923c"},
    create = function(w, b) return __TS__New(____exports.PhoenixAbility, w, b) end,
    drawPortrait = ____exports.drawPhoenixPortrait
}
return ____exports
