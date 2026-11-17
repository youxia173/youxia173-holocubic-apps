-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawCurse, dollPath, drawStitches, TAU
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function drawCurse(ctx, from, to, alpha, seed, time)
    if alpha <= 0 then
        return
    end
    local dx = to.x - from.x
    local dy = to.y - from.y
    local d = dm.hypot(dx, dy) or 1
    local nx = -dy / d
    local ny = dx / d
    local segs = math.max(
        4,
        math.floor(d / 28 + 0.5)
    )
    local flicker = math.floor(time * 30)
    local function path(amp)
        ctx:beginPath()
        ctx:moveTo(from.x, from.y)
        do
            local i = 1
            while i < segs do
                local u = i / segs
                local off = dm.sin(seed + i * 12.9898 + flicker * 4.1) * amp * dm.sin(math.pi * u)
                ctx:lineTo(from.x + dx * u + nx * off, from.y + dy * u + ny * off)
                i = i + 1
            end
        end
        ctx:lineTo(to.x, to.y)
    end
    ctx:save()
    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    ctx.globalAlpha = ctx.globalAlpha * alpha
    ctx.strokeStyle = "rgba(126,34,206,0.55)"
    ctx.lineWidth = 9
    path(14)
    ctx:stroke()
    ctx.strokeStyle = "#c084fc"
    ctx.lineWidth = 3.5
    path(14)
    ctx:stroke()
    ctx.strokeStyle = "#faf5ff"
    ctx.lineWidth = 1.4
    path(14)
    ctx:stroke()
    ctx:restore()
end
--- A sewing pin with its point at (x, y), shaft running back along `angle` + π.
function ____exports.drawPin(ctx, x, y, angle, length, head)
    local hx = x - dm.cos(angle) * length
    local hy = y - dm.sin(angle) * length
    ctx:save()
    ctx.lineCap = "round"
    ctx.strokeStyle = "#334155"
    ctx.lineWidth = math.max(1.4, length * 0.09)
    ctx:beginPath()
    ctx:moveTo(x, y)
    ctx:lineTo(hx, hy)
    ctx:stroke()
    ctx.strokeStyle = "#e2e8f0"
    ctx.lineWidth = math.max(0.8, length * 0.045)
    ctx:beginPath()
    ctx:moveTo(x, y)
    ctx:lineTo(hx, hy)
    ctx:stroke()
    local hr = math.max(2.2, length * 0.13)
    ctx.fillStyle = head
    ctx.strokeStyle = "rgba(0,0,0,0.5)"
    ctx.lineWidth = 1
    ctx:beginPath()
    ctx:arc(
        hx,
        hy,
        hr,
        0,
        TAU
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "rgba(255,255,255,0.7)"
    ctx:beginPath()
    ctx:arc(
        hx - hr * 0.35,
        hy - hr * 0.35,
        hr * 0.35,
        0,
        TAU
    )
    ctx:fill()
    ctx:restore()
end
function dollPath(ctx, s)
    ctx:beginPath()
    ctx:arc(
        0,
        -s * 0.62,
        s * 0.42,
        0,
        TAU
    )
    ctx:roundRect(
        -s * 0.95,
        -s * 0.3,
        s * 1.9,
        s * 0.34,
        s * 0.17
    )
    ctx:roundRect(
        -s * 0.42,
        -s * 0.3,
        s * 0.84,
        s * 0.85,
        s * 0.2
    )
    ctx:roundRect(
        -s * 0.42,
        s * 0.3,
        s * 0.34,
        s * 0.72,
        s * 0.15
    )
    ctx:roundRect(
        s * 0.08,
        s * 0.3,
        s * 0.34,
        s * 0.72,
        s * 0.15
    )
end
--- A burlap voodoo doll centred at (x, y), `s` = its radius. The heart patch
-- is sewn in the cursed ball's colour; `pins` stick out of it.
function ____exports.drawDoll(ctx, x, y, s, tilt, victimColor, pins)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(tilt)
    ctx.lineJoin = "round"
    dollPath(ctx, s)
    ctx.strokeStyle = "#3b2412"
    ctx.lineWidth = math.max(2, s * 0.16)
    ctx:stroke()
    ctx.fillStyle = "#b8895a"
    ctx:fill()
    ctx:save()
    dollPath(ctx, s)
    ctx:clip()
    ctx.strokeStyle = "rgba(92,58,28,0.28)"
    ctx.lineWidth = 1
    ctx:beginPath()
    do
        local k = -6
        while k <= 6 do
            ctx:moveTo(k * s * 0.2, -s * 1.1)
            ctx:lineTo(k * s * 0.2 + s * 0.3, s * 1.1)
            k = k + 1
        end
    end
    ctx:stroke()
    ctx:restore()
    ctx.strokeStyle = "#2a1708"
    ctx.lineCap = "round"
    ctx.lineWidth = math.max(1.2, s * 0.08)
    local eye = s * 0.11
    for ____, ex in ipairs({-s * 0.17, s * 0.17}) do
        local ey = -s * 0.7
        ctx:beginPath()
        ctx:moveTo(ex - eye, ey - eye)
        ctx:lineTo(ex + eye, ey + eye)
        ctx:moveTo(ex + eye, ey - eye)
        ctx:lineTo(ex - eye, ey + eye)
        ctx:stroke()
    end
    ctx.lineWidth = math.max(1, s * 0.05)
    ctx:beginPath()
    ctx:moveTo(-s * 0.2, -s * 0.46)
    ctx:lineTo(s * 0.2, -s * 0.46)
    do
        local i = 0
        while i < 5 do
            local mx = -s * 0.18 + i * s * 0.09
            ctx:moveTo(mx, -s * 0.51)
            ctx:lineTo(mx, -s * 0.41)
            i = i + 1
        end
    end
    ctx:stroke()
    local hs = s * 0.26
    local hy = s * 0.02
    ctx.fillStyle = victimColor
    ctx:beginPath()
    ctx:moveTo(0, hy + hs * 0.9)
    ctx:bezierCurveTo(
        -hs * 1.4,
        hy,
        -hs * 0.8,
        hy - hs * 1.05,
        0,
        hy - hs * 0.35
    )
    ctx:bezierCurveTo(
        hs * 0.8,
        hy - hs * 1.05,
        hs * 1.4,
        hy,
        0,
        hy + hs * 0.9
    )
    ctx:fill()
    ctx.strokeStyle = "#fef3c7"
    ctx.lineWidth = math.max(0.8, s * 0.04)
    ctx:setLineDash({s * 0.08, s * 0.07})
    ctx:stroke()
    ctx:setLineDash({})
    for ____, p in ipairs(pins) do
        ____exports.drawPin(
            ctx,
            p.x * s,
            p.y * s,
            p.angle + math.pi,
            s * 0.75,
            p.color
        )
    end
    ctx:restore()
end
function drawStitches(ctx, x, y, r)
    ctx:save()
    ctx.strokeStyle = "rgba(254,243,199,0.75)"
    ctx.lineCap = "round"
    ctx.lineWidth = math.max(1, r * 0.05)
    local a0 = math.pi * 0.62
    local a1 = math.pi * 1.38
    local rr = r * 0.78
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        rr,
        a0,
        a1
    )
    ctx:stroke()
    local n = 7
    ctx:beginPath()
    do
        local i = 0
        while i < n do
            local a = a0 + (a1 - a0) * (i + 0.5) / n
            local cx = x + dm.cos(a) * rr
            local cy = y + dm.sin(a) * rr
            local tx = dm.cos(a) * r * 0.1
            local ty = dm.sin(a) * r * 0.1
            local px = -dm.sin(a) * r * 0.07
            local py = dm.cos(a) * r * 0.07
            ctx:moveTo(cx - tx - px, cy - ty - py)
            ctx:lineTo(cx + tx + px, cy + ty + py)
            ctx:moveTo(cx - tx + px, cy - ty + py)
            ctx:lineTo(cx + tx - px, cy + ty - py)
            i = i + 1
        end
    end
    ctx:stroke()
    local bx = x + r * 0.5
    local by = y + r * 0.52
    ctx.fillStyle = "#3b2412"
    ctx:beginPath()
    ctx:arc(
        bx,
        by,
        r * 0.13,
        0,
        TAU
    )
    ctx:fill()
    ctx.fillStyle = "rgba(254,243,199,0.8)"
    ctx:beginPath()
    ctx:arc(
        bx - r * 0.04,
        by,
        r * 0.025,
        0,
        TAU
    )
    ctx:arc(
        bx + r * 0.04,
        by,
        r * 0.025,
        0,
        TAU
    )
    ctx:fill()
    ctx:restore()
end
local R = BALL_RADIUS
TAU = math.pi * 2
local FIRST_DOLL = 1
--- Time before a new doll is placed after the enemy breaks one (s).
____exports.DOLL_RESPAWN = 2.5
--- Flight time of a doll tossed onto the field (s).
local TOSS_TIME = 0.6
local TOSS_HEIGHT = R * 2.2
--- Hit radius of the doll (touching it breaks it).
local DOLL_RADIUS = R * 0.8
--- Drawn size of the doll relative to its hit radius.
local DOLL_DRAW = 1.3
--- A new doll lands at least this far from the enemy (when there is room).
local MIN_ENEMY_DISTANCE = R * 7
local PLACE_MARGIN = R * 1.8
local PLACE_TRIES = 16
--- Time between pin stabs (s).
____exports.STAB_INTERVAL = 1.35
--- The first stab comes this long after a doll lands (s).
local FIRST_STAB = 0.8
--- The pin is raised over the doll this long before it drives in (s).
local STAB_WINDUP = 0.35
--- Damage of the first pin in a doll; every further pin in the same doll hurts more.
____exports.STAB_DAMAGE = 3
____exports.STAB_GROWTH = 1
____exports.STAB_MAX = 7
local CURSE_SHOW = 0.35
local MAX_DRAWN_PINS = 9
local BREAK_SHOW = 0.3
local PIN_HEADS = {
    "#ef4444",
    "#facc15",
    "#f8fafc",
    "#a855f7",
    "#22c55e"
}
--- 巫毒娃娃 VOODOO — tosses a voodoo doll onto the field, away from the enemy.
-- Every so often the owner drives a pin into the doll and the enemy takes the
-- damage wherever it is (a curse arc flashes from the doll to the enemy);
-- every pin in the same doll hurts more. The enemy breaks the doll by
-- touching it; a new one is tossed out after a short cooldown.
____exports.VoodooAbility = __TS__Class()
local VoodooAbility = ____exports.VoodooAbility
VoodooAbility.name = "VoodooAbility"
__TS__ClassExtends(VoodooAbility, Ability)
function VoodooAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.doll = nil
    self.placeTimer = FIRST_DOLL
    self.stabTimer = FIRST_STAB
    self.curses = {}
    self.breaks = {}
    self.sinceStab = math.huge
end
function VoodooAbility.prototype.stabDamage(self, stabs)
    return math.min(____exports.STAB_MAX, ____exports.STAB_DAMAGE + ____exports.STAB_GROWTH * stabs)
end
function VoodooAbility.prototype.update(self, dt)
    self.sinceStab = self.sinceStab + dt
    for ____, c in ipairs(self.curses) do
        c.age = c.age + dt
    end
    self.curses = __TS__ArrayFilter(
        self.curses,
        function(____, c) return c.age < CURSE_SHOW end
    )
    for ____, b in ipairs(self.breaks) do
        b.age = b.age + dt
    end
    self.breaks = __TS__ArrayFilter(
        self.breaks,
        function(____, b) return b.age < BREAK_SHOW end
    )
    local armed = self.world.combatActive and not self.owner.disarmed and self.enemy.alive
    local doll = self.doll
    if not doll then
        if self.world.combatActive then
            self.placeTimer = math.max(0, self.placeTimer - dt)
        end
        if self.placeTimer <= 0 and armed then
            self:toss()
        end
        return
    end
    doll.age = doll.age + dt
    if not self.landed then
        return
    end
    if self:checkTouch(doll) then
        return
    end
    if not armed then
        self.stabTimer = math.max(self.stabTimer, STAB_WINDUP)
        return
    end
    local before = self.stabTimer
    self.stabTimer = self.stabTimer - dt
    if before > STAB_WINDUP and self.stabTimer <= STAB_WINDUP then
        self.world:sound("whoosh", 0.25, 1.8)
    end
    if self.stabTimer <= 0 then
        self.stabTimer = self.stabTimer + ____exports.STAB_INTERVAL
        self:stab(doll)
    end
end
function VoodooAbility.prototype.toss(self)
    local s = self.world.size
    local rng = self.world.rng
    local e = self.enemy.pos
    local best = nil
    local bestD = -1
    do
        local i = 0
        while i < PLACE_TRIES do
            local p = {
                x = rng:range(PLACE_MARGIN, s - PLACE_MARGIN),
                y = rng:range(PLACE_MARGIN, s - PLACE_MARGIN)
            }
            local d = distSq(p, e)
            if d > bestD then
                best = p
                bestD = d
            end
            if d >= sq(MIN_ENEMY_DISTANCE) then
                break
            end
            i = i + 1
        end
    end
    local o = self.owner.pos
    self.doll = {
        from = {x = o.x, y = o.y},
        pos = best,
        age = 0,
        stabs = 0,
        pins = {},
        phase = self.world.effects:random() * TAU
    }
    self.stabTimer = FIRST_STAB
    self.world:sound("throw", 0.5, 0.8)
end
function VoodooAbility.prototype.checkTouch(self, doll)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return false
    end
    if distSq(e.pos, doll.pos) >= sq(e.radius + DOLL_RADIUS) then
        return false
    end
    self.doll = nil
    self.placeTimer = ____exports.DOLL_RESPAWN
    local ____self_breaks_0 = self.breaks
    ____self_breaks_0[#____self_breaks_0 + 1] = {pos = {x = doll.pos.x, y = doll.pos.y}, age = 0}
    local fx = self.world.effects
    fx:burst(doll.pos, {
        count = 14,
        color = {"#f5f5f4", "#e7e5e4", "#fafaf9"},
        shape = "smoke",
        speed = {40, 180},
        size = {5, 10},
        life = {0.4, 0.9},
        endScale = 1.6,
        drag = 3
    })
    fx:burst(doll.pos, {
        count = 10,
        color = {"#b08150", "#8b5a2b", "#d6a76a"},
        shape = "shard",
        speed = {120, 320},
        size = {3, 6},
        life = {0.35, 0.7}
    })
    fx:burst(doll.pos, {
        count = 8,
        color = {"#e5e7eb", "#a855f7", "#ef4444"},
        shape = "spark",
        speed = {120, 300},
        size = {1.5, 3},
        life = {0.2, 0.4}
    })
    fx:burst(doll.pos, {
        count = 1,
        color = "#c084fc",
        shape = "ring",
        speed = {0, 0},
        size = {DOLL_RADIUS, DOLL_RADIUS},
        life = {0.35, 0.35},
        endScale = 3
    })
    self.world:sound("clack", 0.8, 0.6)
    self.world:sound("web", 0.6, 0.6)
    return true
end
function VoodooAbility.prototype.stab(self, doll)
    local e = self.enemy
    local dmg = self:stabDamage(doll.stabs)
    doll.stabs = doll.stabs + 1
    local fx = self.world.effects
    local px = (fx:random() - 0.5) * 1.1
    local py = -0.9 + fx:random() * 1.6
    local ____doll_pins_1 = doll.pins
    ____doll_pins_1[#____doll_pins_1 + 1] = {
        x = px,
        y = py,
        angle = -math.pi / 2 + (fx:random() - 0.5) * 1.3,
        color = PIN_HEADS[doll.stabs % #PIN_HEADS + 1]
    }
    if #doll.pins > MAX_DRAWN_PINS then
        table.remove(doll.pins, 1)
    end
    self.sinceStab = 0
    local ____self_curses_2 = self.curses
    ____self_curses_2[#____self_curses_2 + 1] = {
        from = {x = doll.pos.x, y = doll.pos.y},
        age = 0,
        seed = fx:random() * 1000
    }
    local at = {x = doll.pos.x + px * DOLL_RADIUS, y = doll.pos.y + py * DOLL_RADIUS}
    fx:burst(at, {
        count = 6,
        color = {"#a855f7", "#7c3aed", "#f0abfc"},
        shape = "spark",
        speed = {60, 180},
        size = {1.5, 3},
        life = {0.15, 0.35}
    })
    fx:burst(doll.pos, {
        count = 4,
        color = {"#581c87", "#7c3aed"},
        shape = "smoke",
        speed = {10, 60},
        size = {6, 10},
        life = {0.4, 0.8},
        endScale = 1.8,
        front = false
    })
    self.world:sound("spike", 0.5, 1.5)
    self.world:damage(e, dmg, {kind = "voodoo", source = self.owner, at = e.pos, shake = dmg >= 6 and 3 or 1.5})
end
function VoodooAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local doll = self.doll
    local now = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    if doll and self.landed and self.enemy.alive then
        local e = self.enemy.pos
        ctx.strokeStyle = "rgba(192,132,252,0.45)"
        ctx.lineWidth = 1.5
        ctx:setLineDash({3, 7})
        ctx.lineDashOffset = -now * 30
        ctx:beginPath()
        ctx:moveTo(doll.pos.x, doll.pos.y)
        ctx:lineTo(e.x, e.y)
        ctx:stroke()
        ctx:setLineDash({})
    end
    if doll then
        local u = clamp(doll.age / TOSS_TIME, 0, 1)
        local gx = doll.from.x + (doll.pos.x - doll.from.x) * u
        local gy = doll.from.y + (doll.pos.y - doll.from.y) * u
        local lift = dm.sin(math.pi * u) * TOSS_HEIGHT
        ctx.fillStyle = "rgba(0,0,0,0.45)"
        ctx:beginPath()
        ctx:ellipse(
            gx,
            gy + DOLL_RADIUS * 1.3,
            DOLL_RADIUS * (1.1 - 0.3 * (lift / TOSS_HEIGHT)),
            DOLL_RADIUS * 0.25,
            0,
            0,
            TAU
        )
        ctx:fill()
        if u >= 1 then
            local windup = self:windupLevel()
            local pulse = 0.75 + 0.25 * dm.sin(now * 4 + doll.phase)
            local ar = DOLL_RADIUS * (1.9 + 0.4 * windup)
            local g = ctx:createRadialGradient(
                gx,
                gy,
                DOLL_RADIUS * 0.3,
                gx,
                gy,
                ar
            )
            g:addColorStop(
                0,
                ("rgba(168,85,247," .. tostring(0.4 * pulse + 0.35 * windup)) .. ")"
            )
            g:addColorStop(1, "rgba(88,28,135,0)")
            ctx.fillStyle = g
            ctx:beginPath()
            ctx:arc(
                gx,
                gy,
                ar,
                0,
                TAU
            )
            ctx:fill()
        end
        local wobble = u >= 1 and dm.sin(now * 2.2 + doll.phase) * 0.06 + self:recoil() * 0.12 or (1 - u) * TAU * 1.5
        ____exports.drawDoll(
            ctx,
            gx,
            gy - lift,
            DOLL_RADIUS * DOLL_DRAW,
            wobble,
            self.enemy.color,
            doll.pins
        )
        if u >= 1 then
            self:drawRaisedPin(ctx, doll)
        end
    end
    ctx:restore()
end
function VoodooAbility.prototype.windupLevel(self)
    if not self.landed or self.owner.disarmed or not self.world.combatActive then
        return 0
    end
    return clamp(1 - self.stabTimer / STAB_WINDUP, 0, 1)
end
function VoodooAbility.prototype.recoil(self)
    return clamp(1 - self.sinceStab / 0.2, 0, 1)
end
function VoodooAbility.prototype.drawRaisedPin(self, ctx, doll)
    local w = self:windupLevel()
    if w <= 0 then
        return
    end
    local rise = dm.sin(math.min(1, w * 1.4) * math.pi * 0.5)
    local x = doll.pos.x + DOLL_RADIUS * 0.15
    local tipY = doll.pos.y - DOLL_RADIUS * (0.8 + 1.2 * rise)
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * clamp(w * 3, 0, 1)
    ____exports.drawPin(
        ctx,
        x,
        tipY,
        math.pi / 2 - 0.15,
        DOLL_RADIUS * 1.5,
        "#ef4444"
    )
    ctx:restore()
end
function VoodooAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    drawStitches(ctx, o.pos.x, o.pos.y, o.radius)
end
function VoodooAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local o = self.owner
    ctx:save()
    ctx.globalAlpha = fade
    if o.alive then
        local w = self:windupLevel()
        local jab = self:recoil()
        local lift = (w > 0 and dm.sin(math.min(1, w * 1.4) * math.pi * 0.5) or 0) * 0.5 - jab * 0.35
        local tipX = o.pos.x + o.radius * 0.9
        local tipY = o.pos.y - o.radius * (0.55 + lift)
        ____exports.drawPin(
            ctx,
            tipX,
            tipY,
            math.pi / 2 + 0.5,
            o.radius * 1.35,
            "#ef4444"
        )
    end
    local e = self.enemy
    for ____, c in ipairs(self.curses) do
        drawCurse(
            ctx,
            c.from,
            e.pos,
            1 - c.age / CURSE_SHOW,
            c.seed,
            self.world.time
        )
    end
    for ____, b in ipairs(self.breaks) do
        local u = b.age / BREAK_SHOW
        ctx.globalAlpha = fade * (1 - u)
        ctx.strokeStyle = "#e9d5ff"
        ctx.lineWidth = 3
        ctx.lineCap = "round"
        local r = DOLL_RADIUS * (0.8 + 1.2 * u)
        ctx:beginPath()
        ctx:moveTo(b.pos.x - r, b.pos.y - r)
        ctx:lineTo(b.pos.x + r, b.pos.y + r)
        ctx:moveTo(b.pos.x + r, b.pos.y - r)
        ctx:lineTo(b.pos.x - r, b.pos.y + r)
        ctx:stroke()
    end
    ctx:restore()
end
__TS__SetDescriptor(
    VoodooAbility.prototype,
    "landed",
    {get = function(self)
        return self.doll ~= nil and self.doll.age >= TOSS_TIME
    end},
    true
)
function ____exports.drawVoodooPortrait(ctx, cx, cy, r, color)
    local bx = cx - r * 0.75
    local by = cy + r * 0.55
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        bx,
        by,
        r * 0.8,
        0,
        TAU
    )
    ctx:fill()
    drawStitches(ctx, bx, by, r * 0.8)
    local pins = {{x = -0.25, y = -0.7, angle = -math.pi / 2 - 0.5, color = "#ef4444"}, {x = 0.2, y = -0.05, angle = -math.pi / 2 + 0.6, color = "#facc15"}, {x = -0.05, y = 0.45, angle = -0.2, color = "#f8fafc"}}
    local dx = cx + r * 0.85
    local dy = cy - r * 0.35
    local g = ctx:createRadialGradient(
        dx,
        dy,
        r * 0.2,
        dx,
        dy,
        r * 1.5
    )
    g:addColorStop(0, "rgba(168,85,247,0.55)")
    g:addColorStop(1, "rgba(88,28,135,0)")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        dx,
        dy,
        r * 1.5,
        0,
        TAU
    )
    ctx:fill()
    ____exports.drawDoll(
        ctx,
        dx,
        dy,
        r * 0.95,
        0.12,
        "#ef4444",
        pins
    )
end
____exports.voodooDef = {
    id = "voodoo",
    nameEn = "VOODOO",
    ruleValues = {
        stabInterval = ____exports.STAB_INTERVAL,
        stabDamage = ____exports.STAB_DAMAGE,
        stabGrowth = ____exports.STAB_GROWTH,
        stabMax = ____exports.STAB_MAX,
        dollRespawn = ____exports.DOLL_RESPAWN
    },
    palette = {ball = "#8b5a2b", text = "#fef3c7", accent = "#d6a76a"},
    mirrorPalette = {ball = "#5b3716", text = "#fde68a", accent = "#c08a4a"},
    create = function(w, b) return __TS__New(____exports.VoodooAbility, w, b) end,
    drawPortrait = ____exports.drawVoodooPortrait
}
return ____exports
