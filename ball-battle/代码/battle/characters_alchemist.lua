-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayReduce = ____lualib.__TS__ArrayReduce
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local handPos, easeOutBack, makeBubbles, drawCloud, makeCracks, drawFrozenOverlay
local dm = require("core.dmath")
local ____vec = require("core.vec")
local cube = ____vec.cube
local distSq = ____vec.distSq
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function handPos(o)
    local r = o.radius * o.drawScale
    return {x = o.pos.x + r * 0.78, y = o.pos.y + r * 0.62}
end
function easeOutBack(t)
    local c = 1.6
    return 1 + (c + 1) * cube(t - 1) + c * sq(t - 1)
end
function makeBubbles(rnd)
    local out = {}
    local rim = 16
    do
        local i = 0
        while i < rim do
            local a = i / rim * math.pi * 2 + (rnd() - 0.5) * 0.25
            local d = 0.84 + rnd() * 0.06
            out[#out + 1] = {
                x = dm.cos(a) * d,
                y = dm.sin(a) * d,
                r = 0.11 + rnd() * 0.06,
                phase = rnd() * math.pi * 2
            }
            i = i + 1
        end
    end
    do
        local i = 0
        while i < 22 do
            local a = rnd() * math.pi * 2
            local d = math.sqrt(rnd()) * 0.72
            out[#out + 1] = {
                x = dm.cos(a) * d,
                y = dm.sin(a) * d,
                r = 0.1 + rnd() * 0.12,
                phase = rnd() * math.pi * 2
            }
            i = i + 1
        end
    end
    return out
end
function drawCloud(ctx, cx, cy, radius, bubbles, look, time)
    ctx:save()
    ctx.fillStyle = look.haze
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        radius,
        0,
        math.pi * 2
    )
    ctx:fill()
    local base = ctx.globalAlpha
    ctx.lineWidth = 1.2
    ctx.strokeStyle = look.edge
    for ____, b in ipairs(bubbles) do
        local wobble = dm.sin(time * 2.2 + b.phase)
        local x = cx + (b.x + dm.cos(b.phase) * wobble * 0.025) * radius
        local y = cy + (b.y + dm.sin(b.phase) * wobble * 0.025) * radius
        local r = b.r * radius * (1 + wobble * 0.08)
        ctx.globalAlpha = base * 0.62
        ctx.fillStyle = look.fill
        ctx:beginPath()
        ctx:arc(
            x,
            y,
            r,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx.globalAlpha = base * 0.5
        ctx:stroke()
        ctx.globalAlpha = base * 0.7
        ctx.fillStyle = look.light
        ctx:beginPath()
        ctx:arc(
            x - r * 0.35,
            y - r * 0.35,
            r * 0.25,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
--- A small round-bottomed potion bottle of total height `h`, centred at (x, y).
function ____exports.drawPotionBottle(ctx, x, y, h, liquid, rot)
    local bodyR = h * 0.32
    local neckW = h * 0.24
    local neckH = h * 0.3
    local corkH = h * 0.16
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(rot)
    local bodyY = h * 0.5 - bodyR
    local neckTop = bodyY - bodyR - neckH + bodyR * 0.25
    ctx.fillStyle = "rgba(226,232,240,0.5)"
    ctx.strokeStyle = "#f8fafc"
    ctx.lineWidth = 1.1
    ctx:beginPath()
    ctx:arc(
        0,
        bodyY,
        bodyR,
        0,
        math.pi * 2
    )
    ctx:rect(-neckW / 2, neckTop, neckW, neckH)
    ctx:fill()
    ctx.fillStyle = liquid
    ctx:beginPath()
    ctx:arc(
        0,
        bodyY,
        bodyR * 0.82,
        -0.45,
        math.pi + 0.45
    )
    ctx:closePath()
    ctx:fill()
    ctx:beginPath()
    ctx:arc(
        0,
        bodyY,
        bodyR,
        -math.pi / 2 + 0.38,
        math.pi * 1.5 - 0.38
    )
    ctx:lineTo(-neckW / 2, neckTop)
    ctx:lineTo(neckW / 2, neckTop)
    ctx:closePath()
    ctx:stroke()
    ctx.fillStyle = "#b07a3e"
    ctx:fillRect(-neckW * 0.6, neckTop - corkH, neckW * 1.2, corkH)
    ctx.fillStyle = "rgba(255,255,255,0.75)"
    ctx:beginPath()
    ctx:arc(
        -bodyR * 0.4,
        bodyY - bodyR * 0.3,
        bodyR * 0.18,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
--- Dark purple pointed witch hat for a ball of radius `r`, hat centre at (x, y).
function ____exports.drawWitchHat(ctx, x, y, r)
    local brimY = y + r * 0.38
    ctx:save()
    ctx.fillStyle = "#481967"
    ctx:beginPath()
    ctx:moveTo(x - r * 0.52, brimY)
    ctx:quadraticCurveTo(x - r * 0.2, y - r * 0.2, x + r * 0.08, y - r * 0.95)
    ctx:quadraticCurveTo(x + r * 0.28, y - r * 0.82, x + r * 0.42, y - r * 0.7)
    ctx:quadraticCurveTo(x + r * 0.22, y - r * 0.4, x + r * 0.52, brimY)
    ctx:closePath()
    ctx:fill()
    ctx:beginPath()
    ctx:ellipse(
        x,
        brimY,
        r * 0.85,
        r * 0.16,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = "#2e0f44"
    ctx.lineWidth = 1
    ctx:stroke()
    ctx.fillStyle = "#2e0f44"
    ctx:beginPath()
    ctx:moveTo(x - r * 0.5, brimY - r * 0.02)
    ctx:lineTo(x - r * 0.44, brimY - r * 0.2)
    ctx:lineTo(x + r * 0.44, brimY - r * 0.2)
    ctx:lineTo(x + r * 0.5, brimY - r * 0.02)
    ctx:closePath()
    ctx:fill()
    ctx.strokeStyle = "#e8b931"
    ctx.lineWidth = math.max(1, r * 0.06)
    ctx:strokeRect(x - r * 0.1, brimY - r * 0.19, r * 0.2, r * 0.16)
    ctx:restore()
end
function makeCracks(rnd)
    local origin = {
        x = (rnd() - 0.5) * 0.4,
        y = (rnd() - 0.5) * 0.4
    }
    local cracks = {}
    local count = 5
    do
        local i = 0
        while i < count do
            local heading = i / count * math.pi * 2 + (rnd() - 0.5) * 0.8
            local pts = {origin}
            local x = origin.x
            local y = origin.y
            local segs = 3 + math.floor(rnd() * 2)
            local step = 1.15 / segs
            do
                local k = 0
                while k < segs do
                    local a = heading + (rnd() - 0.5) * 1.1
                    x = x + dm.cos(a) * step
                    y = y + dm.sin(a) * step
                    pts[#pts + 1] = {x = x, y = y}
                    k = k + 1
                end
            end
            cracks[#cracks + 1] = pts
            if rnd() < 0.6 then
                local mid = pts[math.min(2, #pts - 1) + 1]
                local a = heading + (rnd() < 0.5 and -1 or 1) * (0.6 + rnd() * 0.5)
                cracks[#cracks + 1] = {
                    mid,
                    {
                        x = mid.x + dm.cos(a) * 0.35,
                        y = mid.y + dm.sin(a) * 0.35
                    }
                }
            end
            i = i + 1
        end
    end
    return cracks
end
function drawFrozenOverlay(ctx, cx, cy, r, cracks, alpha)
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * alpha
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r,
        0,
        math.pi * 2
    )
    ctx.fillStyle = "rgba(196,239,255,0.4)"
    ctx:fill()
    ctx:clip()
    ctx.strokeStyle = "#ffffff"
    ctx.lineWidth = 1.6
    ctx.lineCap = "round"
    ctx:beginPath()
    for ____, c in ipairs(cracks) do
        ctx:moveTo(cx + c[1].x * r, cy + c[1].y * r)
        do
            local i = 1
            while i < #c do
                ctx:lineTo(cx + c[i + 1].x * r, cy + c[i + 1].y * r)
                i = i + 1
            end
        end
    end
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,255,255,0.7)"
    ctx.lineWidth = 3
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r - 1.5,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
local FIRST_THROW = 2.5
____exports.THROW_INTERVAL = 1.6
--- The next bottle is shown in hand this long before it is thrown (s).
local WINDUP = 0.5
local FLIGHT_TIME = 0.4
--- Throw distance from the alchemist, in ball radii.
local THROW_MIN = 1
local THROW_MAX = 3
--- Random deviation from the direction to the enemy (rad).
local THROW_SCATTER = 0.6
____exports.CLOUD_RADIUS = BALL_RADIUS * 2.7
local CLOUD_GROW = 0.4
____exports.CLOUD_LIFETIME = 4.5
local CLOUD_FADE = 1
____exports.MAX_CLOUDS = 4
____exports.GREEN_DAMAGE = 2
____exports.GREEN_TICK = 0.5
local GREEN_POISON_TICKS = 4
local GREEN_POISON_MAX = 6
____exports.RED_DAMAGE = 2
____exports.RED_TICK = 0.35
____exports.BLUE_DAMAGE = 2
____exports.BLUE_TICK = 0.25
--- Freeze refreshed every step the enemy spends in a frost cloud.
local FREEZE_REFRESH = 0.2
local POTION_WEIGHTS = {{"red", 0.4}, {"green", 0.3}, {"blue", 0.3}}
local LOOKS = {green = {fill = "#3fc04a", light = "#a7f3a0", edge = "#1f7a2a", haze = "rgba(63,192,74,0.16)"}, red = {fill = "#e03030", light = "#ff9a9a", edge = "#8a1414", haze = "rgba(224,48,48,0.16)"}, blue = {fill = "#c4efff", light = "#ffffff", edge = "#6cc4e8", haze = "rgba(196,239,255,0.14)"}}
local TICKS = {green = ____exports.GREEN_TICK, red = ____exports.RED_TICK, blue = ____exports.BLUE_TICK}
--- 药剂师 ALCHEMIST — a witch-hatted ball that lobs a random potion toward
-- the enemy every few seconds. Each bottle shatters into a lingering cloud:
-- green poisons, red burns like acid, blue freezes the enemy solid. Its own
-- clouds never affect it.
____exports.AlchemistAbility = __TS__Class()
local AlchemistAbility = ____exports.AlchemistAbility
AlchemistAbility.name = "AlchemistAbility"
__TS__ClassExtends(AlchemistAbility, Ability)
function AlchemistAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.timer = FIRST_THROW
    self.held = nil
    self.flasks = {}
    self.clouds = {}
    self.nextTick = {green = 0, red = 0, blue = 0}
    self.frozenLook = 0
    self.cracks = makeCracks(function() return world.effects:random() end)
end
function AlchemistAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.held == nil and self.timer <= WINDUP then
            self.held = self:pickPotion()
        end
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.THROW_INTERVAL
            self:throwFlask()
        end
    end
    for ____, f in ipairs(self.flasks) do
        f.t = f.t + dt
    end
    for ____, f in ipairs(self.flasks) do
        if f.t >= FLIGHT_TIME then
            self:shatter(f)
        end
    end
    self.flasks = __TS__ArrayFilter(
        self.flasks,
        function(____, f) return f.t < FLIGHT_TIME end
    )
    for ____, c in ipairs(self.clouds) do
        c.age = c.age + dt
    end
    self.clouds = __TS__ArrayFilter(
        self.clouds,
        function(____, c) return c.age < ____exports.CLOUD_LIFETIME end
    )
    self:affect(dt)
end
function AlchemistAbility.prototype.pickPotion(self)
    local u = self.world.rng:next() * __TS__ArrayReduce(
        POTION_WEIGHTS,
        function(____, s, ____bindingPattern0)
            local w
            w = ____bindingPattern0[2]
            return s + w
        end,
        0
    )
    for ____, ____value in ipairs(POTION_WEIGHTS) do
        local kind = ____value[1]
        local w = ____value[2]
        u = u - w
        if u < 0 then
            return kind
        end
    end
    return POTION_WEIGHTS[#POTION_WEIGHTS][1]
end
function AlchemistAbility.prototype.throwFlask(self)
    local o = self.owner
    local e = self.enemy
    local rng = self.world.rng
    local kind = self.held or self:pickPotion()
    self.held = nil
    local dir = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x) + rng:range(-THROW_SCATTER, THROW_SCATTER)
    local dist = BALL_RADIUS * rng:range(THROW_MIN, THROW_MAX)
    local s = self.world.size
    local m = BALL_RADIUS * 0.5
    local to = {
        x = math.min(
            s - m,
            math.max(
                m,
                o.pos.x + dm.cos(dir) * dist
            )
        ),
        y = math.min(
            s - m,
            math.max(
                m,
                o.pos.y + dm.sin(dir) * dist
            )
        )
    }
    local hand = handPos(o)
    local ____self_flasks_0 = self.flasks
    ____self_flasks_0[#____self_flasks_0 + 1] = {
        kind = kind,
        from = hand,
        to = to,
        t = 0,
        tumble = (to.x >= hand.x and 1 or -1) * 14
    }
    self.world:sound("throw", 0.45)
end
function AlchemistAbility.prototype.shatter(self, f)
    local look = LOOKS[f.kind]
    local fx = self.world.effects
    fx:burst(f.to, {
        count = 8,
        color = {"#e2e8f0", "#ffffff", look.fill},
        shape = "shard",
        speed = {60, 200},
        size = {2, 4},
        life = {0.2, 0.45}
    })
    fx:burst(f.to, {
        count = 6,
        color = {look.fill, look.light},
        shape = "smoke",
        speed = {20, 90},
        size = {6, 12},
        life = {0.3, 0.6},
        endScale = 2
    })
    self.world:sound("clack", 0.35, 2.2)
    if #self.clouds >= ____exports.MAX_CLOUDS then
        table.remove(self.clouds, 1)
    end
    local ____self_clouds_1 = self.clouds
    ____self_clouds_1[#____self_clouds_1 + 1] = {
        kind = f.kind,
        pos = {x = f.to.x, y = f.to.y},
        age = 0,
        bubbles = makeBubbles(function() return fx:random() end)
    }
end
function AlchemistAbility.prototype.affect(self, dt)
    local e = self.enemy
    local active = e.alive and self.world.combatActive
    local inside = {green = false, red = false, blue = false}
    if active then
        for ____, c in ipairs(self.clouds) do
            do
                if c.age < CLOUD_GROW then
                    goto __continue28
                end
                if distSq(e.pos, c.pos) < ____exports.CLOUD_RADIUS * ____exports.CLOUD_RADIUS then
                    inside[c.kind] = true
                end
            end
            ::__continue28::
        end
    end
    local frozen = inside.blue and not e.invulnerable
    self.frozenLook = frozen and math.min(1, self.frozenLook + dt * 8) or math.max(0, self.frozenLook - dt / FREEZE_REFRESH)
    if not active then
        return
    end
    if frozen then
        e:applySlow(0, FREEZE_REFRESH)
    end
    local now = self.world.time
    for ____, kind in ipairs({"green", "red", "blue"}) do
        do
            if not inside[kind] or now < self.nextTick[kind] or not e.alive then
                goto __continue34
            end
            self.nextTick[kind] = now + TICKS[kind]
            local amount = kind == "green" and ____exports.GREEN_DAMAGE or (kind == "red" and ____exports.RED_DAMAGE or ____exports.BLUE_DAMAGE)
            local dealt = self.world:damage(e, amount, {kind = "potion", source = self.owner, at = e.pos})
            if kind == "green" and dealt > 0 and e.alive then
                e:applyPoison(GREEN_POISON_TICKS, self.owner, GREEN_POISON_MAX)
            end
        end
        ::__continue34::
    end
end
function AlchemistAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.clouds == 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    for ____, c in ipairs(self.clouds) do
        do
            local grow = easeOutBack(math.min(1, c.age / CLOUD_GROW))
            local alpha = math.min(1, (____exports.CLOUD_LIFETIME - c.age) / CLOUD_FADE) * fade
            if alpha <= 0 then
                goto __continue40
            end
            ctx.globalAlpha = alpha
            drawCloud(
                ctx,
                c.pos.x,
                c.pos.y,
                ____exports.CLOUD_RADIUS * (0.25 + 0.75 * grow),
                c.bubbles,
                LOOKS[c.kind],
                now
            )
        end
        ::__continue40::
    end
    ctx:restore()
end
function AlchemistAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local r = o.radius * o.drawScale
    ____exports.drawWitchHat(ctx, o.pos.x, o.pos.y - r * 1.1, r)
    if self.held ~= nil then
        local h = handPos(o)
        ____exports.drawPotionBottle(
            ctx,
            h.x,
            h.y,
            r * 0.5,
            LOOKS[self.held].fill,
            0.25
        )
    end
end
function AlchemistAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, f in ipairs(self.flasks) do
        local u = f.t / FLIGHT_TIME
        local x = f.from.x + (f.to.x - f.from.x) * u
        local y = f.from.y + (f.to.y - f.from.y) * u - dm.sin(u * math.pi) * BALL_RADIUS * 1.2
        ____exports.drawPotionBottle(
            ctx,
            x,
            y,
            BALL_RADIUS * 0.5,
            LOOKS[f.kind].fill,
            f.t * f.tumble
        )
    end
    ctx:restore()
    local e = self.enemy
    local v = self.frozenLook * fade
    if v > 0 and e.alive then
        drawFrozenOverlay(
            ctx,
            e.pos.x,
            e.pos.y,
            e.radius * e.drawScale,
            self.cracks,
            v * e.opacity
        )
    end
end
function ____exports.drawAlchemistPortrait(ctx, cx, cy, r, color)
    local seed = 7
    local function rnd()
        local ____dm_sin_3 = dm.sin
        local ____seed_2 = seed
        seed = ____seed_2 + 1
        local h = ____dm_sin_3(____seed_2 * 12.9898) * 43758.5453
        return h - math.floor(h)
    end
    drawCloud(
        ctx,
        cx - r * 1.05,
        cy + r * 1.1,
        r * 1.35,
        makeBubbles(rnd),
        LOOKS.green,
        0
    )
    local br = r * 0.85
    local x = cx + r * 0.25
    local y = cy + r * 0.45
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
    ____exports.drawWitchHat(ctx, x, y - br * 1.1, br)
    ____exports.drawPotionBottle(
        ctx,
        x + br * 0.78,
        y + br * 0.62,
        br * 0.5,
        LOOKS.red.fill,
        0.25
    )
end
____exports.alchemistDef = {
    id = "alchemist",
    nameEn = "ALCHEMIST",
    ruleValues = {
        throwInterval = ____exports.THROW_INTERVAL,
        cloudLifetime = ____exports.CLOUD_LIFETIME,
        maxClouds = ____exports.MAX_CLOUDS,
        greenTick = ____exports.GREEN_TICK,
        greenDamage = ____exports.GREEN_DAMAGE,
        redTick = ____exports.RED_TICK,
        redDamage = ____exports.RED_DAMAGE,
        blueTick = ____exports.BLUE_TICK,
        blueDamage = ____exports.BLUE_DAMAGE
    },
    palette = {ball = "#7434b9", text = "#ffffff", accent = "#8b4fd1"},
    mirrorPalette = {ball = "#4c1d95", text = "#ede9fe", accent = "#a78bfa"},
    create = function(w, b) return __TS__New(____exports.AlchemistAbility, w, b) end,
    drawPortrait = ____exports.drawAlchemistPortrait
}
return ____exports
