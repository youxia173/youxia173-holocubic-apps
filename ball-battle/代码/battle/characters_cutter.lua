-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawTrail, SPARKLES
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function drawTrail(ctx, pts)
    if #pts < 2 then
        return
    end
    ctx:save()
    ctx.strokeStyle = "rgba(203,213,225,0.3)"
    ctx.lineWidth = 1.5
    ctx.lineCap = "round"
    ctx:setLineDash({5, 6})
    ctx:beginPath()
    ctx:moveTo(pts[1].x, pts[1].y)
    do
        local i = 1
        while i < #pts do
            ctx:lineTo(pts[i + 1].x, pts[i + 1].y)
            i = i + 1
        end
    end
    ctx:stroke()
    ctx:restore()
end
--- Translucent red tint over a zone, a little brighter along its cut edge.
function ____exports.drawZone(ctx, zone, a, b, side, alpha)
    if #zone < 3 or alpha <= 0 then
        return
    end
    local dx = b.x - a.x
    local dy = b.y - a.y
    local l = dm.hypot(dx, dy) or 1
    local nx = -dy / l * side
    local ny = dx / l * side
    local mx = (a.x + b.x) / 2
    local my = (a.y + b.y) / 2
    local reach = BALL_RADIUS * 4
    local g = ctx:createLinearGradient(mx, my, mx + nx * reach, my + ny * reach)
    g:addColorStop(0, "rgba(236,54,41,0.17)")
    g:addColorStop(1, "rgba(236,54,41,0.07)")
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * alpha
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:moveTo(zone[1].x, zone[1].y)
    do
        local i = 1
        while i < #zone do
            ctx:lineTo(zone[i + 1].x, zone[i + 1].y)
            i = i + 1
        end
    end
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
--- Thin bright red cut with a soft glow and tiny white sparkles running along it.
function ____exports.drawCutLine(ctx, a, b, alpha, time, seed)
    if alpha <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * alpha
    ctx.lineCap = "round"
    ctx.shadowColor = "#ef4444"
    ctx.shadowBlur = 8
    ctx.strokeStyle = "rgba(239,68,68,0.35)"
    ctx.lineWidth = 5
    ctx:beginPath()
    ctx:moveTo(a.x, a.y)
    ctx:lineTo(b.x, b.y)
    ctx:stroke()
    ctx.shadowBlur = 0
    ctx.strokeStyle = "#ff3b30"
    ctx.lineWidth = 1.5
    ctx:stroke()
    local len = dm.hypot(b.x - a.x, b.y - a.y)
    if len > 1 then
        local speed = 140 / len
        ctx.fillStyle = "#ffffff"
        ctx.shadowColor = "#fecaca"
        ctx.shadowBlur = 4
        do
            local i = 0
            while i < SPARKLES do
                local raw = seed + i / SPARKLES + time * speed
                local u = raw - math.floor(raw)
                local twinkle = 0.55 + 0.45 * dm.sin(time * 18 + i * 2.3 + seed * 40)
                ctx:beginPath()
                ctx:arc(
                    a.x + (b.x - a.x) * u,
                    a.y + (b.y - a.y) * u,
                    1.1 + 0.6 * twinkle,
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
____exports.MAX_LINES = 3
--- Lifetime of a cut line and its zone (s).
____exports.LINE_LIFE = 4.5
local FADE_OUT = 0.3
--- Duration of the slash animation when a line appears (s).
local SLASH_TIME = 0.12
____exports.CUT_DAMAGE = 3
--- Damage interval inside one zone (s).
____exports.CUT_TICK = 0.4
--- Damage interval while inside two or more zones (s).
____exports.CUT_TICK_STACKED = 0.3
--- Chords shorter than this would only cut off a sliver of a corner; skip them.
local MIN_CHORD = BALL_RADIUS * 2
local TRAIL_POINTS = 48
SPARKLES = 4
--- Cross product of (b - a) and (p - a): the sign tells which side of a→b the point lies on.
local function sideOf(p, a, b)
    return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)
end
--- The square [0,size]² clipped to the half-plane `side · sideOf(p) >= 0` (one Sutherland–Hodgman pass).
local function clipSquare(size, a, b, side)
    local square = {{x = 0, y = 0}, {x = size, y = 0}, {x = size, y = size}, {x = 0, y = size}}
    local out = {}
    do
        local i = 0
        while i < #square do
            local p = square[i + 1]
            local q = square[(i + 1) % #square + 1]
            local dp = side * sideOf(p, a, b)
            local dq = side * sideOf(q, a, b)
            if dp >= 0 then
                out[#out + 1] = p
            end
            if dp >= 0 ~= (dq >= 0) then
                local t = dp / (dp - dq)
                out[#out + 1] = {x = p.x + (q.x - p.x) * t, y = p.y + (q.y - p.y) * t}
            end
            i = i + 1
        end
    end
    return out
end
local function polygonArea(poly)
    local s = 0
    do
        local i = 0
        while i < #poly do
            local p = poly[i + 1]
            local q = poly[(i + 1) % #poly + 1]
            s = s + (p.x * q.y - q.x * p.y)
            i = i + 1
        end
    end
    return math.abs(s) / 2
end
--- 切割者 CUTTER — every flight between two wall bounces slices the arena.
-- The chord joining the two bounce points becomes a cut line for a few
-- seconds, and the smaller piece of the arena it cuts off turns into a
-- danger zone that keeps nicking the enemy while it stays inside.
____exports.CutterAbility = __TS__Class()
local CutterAbility = ____exports.CutterAbility
CutterAbility.name = "CutterAbility"
__TS__ClassExtends(CutterAbility, Ability)
function CutterAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.lines = {}
    self.prevPoint = nil
    self.prevWall = nil
    self.tickTimer = 0
    self.trail = {}
end
function CutterAbility.prototype.onWallBounce(self, e)
    local point = {x = e.point.x, y = e.point.y}
    local prev = self.prevPoint
    local sameWall = self.prevWall == e.wall
    self.prevPoint = point
    self.prevWall = e.wall
    if not prev or sameWall then
        return
    end
    if not self.world.combatActive or self.owner.disarmed or #self.lines >= ____exports.MAX_LINES then
        return
    end
    if dm.hypot(point.x - prev.x, point.y - prev.y) < MIN_CHORD then
        return
    end
    self:addLine(prev, point)
end
function CutterAbility.prototype.addLine(self, a, b)
    local s = self.world.size
    local left = clipSquare(s, a, b, 1)
    local right = clipSquare(s, a, b, -1)
    local leftSmaller = polygonArea(left) <= polygonArea(right)
    local ____self_lines_0 = self.lines
    ____self_lines_0[#____self_lines_0 + 1] = {
        a = a,
        b = b,
        side = leftSmaller and 1 or -1,
        zone = leftSmaller and left or right,
        age = 0,
        seed = self.world.effects:random()
    }
    self.world:sound("whoosh", 0.45, 1.9)
    self.world.effects:burst(b, {
        count = 8,
        color = {"#fecaca", "#ffffff", "#ef4444"},
        shape = "spark",
        speed = {80, 240},
        size = {1.5, 3},
        life = {0.15, 0.35}
    })
end
function CutterAbility.prototype.update(self, dt)
    local o = self.owner.pos
    local ____self_trail_1 = self.trail
    ____self_trail_1[#____self_trail_1 + 1] = {x = o.x, y = o.y}
    if #self.trail > TRAIL_POINTS then
        table.remove(self.trail, 1)
    end
    for ____, l in ipairs(self.lines) do
        l.age = l.age + dt
    end
    self.lines = __TS__ArrayFilter(
        self.lines,
        function(____, l) return l.age < ____exports.LINE_LIFE end
    )
    self.tickTimer = math.max(0, self.tickTimer - dt)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local inside = 0
    for ____, l in ipairs(self.lines) do
        if l.side * sideOf(e.pos, l.a, l.b) > 0 then
            inside = inside + 1
        end
    end
    if inside == 0 then
        return
    end
    local interval = inside >= 2 and ____exports.CUT_TICK_STACKED or ____exports.CUT_TICK
    self.tickTimer = math.min(self.tickTimer, interval)
    if self.tickTimer > 0 then
        return
    end
    self.tickTimer = interval
    self.world:damage(e, ____exports.CUT_DAMAGE, {kind = "cut", source = self.owner, at = e.pos})
end
function CutterAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    drawTrail(ctx, self.trail)
    for ____, l in ipairs(self.lines) do
        local alpha = clamp((____exports.LINE_LIFE - l.age) / FADE_OUT, 0, 1)
        local grow = clamp(l.age / SLASH_TIME, 0, 1)
        ____exports.drawZone(
            ctx,
            l.zone,
            l.a,
            l.b,
            l.side,
            alpha * grow
        )
    end
    for ____, l in ipairs(self.lines) do
        local alpha = clamp((____exports.LINE_LIFE - l.age) / FADE_OUT, 0, 1)
        local grow = clamp(l.age / SLASH_TIME, 0, 1)
        local ____end = {x = l.a.x + (l.b.x - l.a.x) * grow, y = l.a.y + (l.b.y - l.a.y) * grow}
        ____exports.drawCutLine(
            ctx,
            l.a,
            ____end,
            alpha,
            now,
            l.seed
        )
    end
    ctx:restore()
end
function ____exports.drawCutterPortrait(ctx, cx, cy, r, color)
    local e = r * 2.5
    local a = {x = cx - e, y = cy + r * 0.4}
    local b = {x = cx + r * 0.9, y = cy - e}
    ____exports.drawZone(
        ctx,
        {{x = cx - e, y = cy - e}, b, a},
        a,
        b,
        -1,
        1
    )
    ____exports.drawCutLine(
        ctx,
        a,
        b,
        1,
        0,
        0.15
    )
    ctx:save()
    ctx.strokeStyle = "rgba(203,213,225,0.4)"
    ctx.lineWidth = 1.5
    ctx:setLineDash({5, 6})
    ctx:beginPath()
    ctx:moveTo(b.x + r * 0.3, b.y + r * 0.3)
    ctx:lineTo(cx + r * 0.5, cy + r * 0.7)
    ctx:stroke()
    ctx:restore()
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx + r * 0.5,
        cy + r * 0.7,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.cutterDef = {
    id = "cutter",
    nameEn = "CUTTER",
    ruleValues = {
        maxLines = ____exports.MAX_LINES,
        lineLife = ____exports.LINE_LIFE,
        cutTick = ____exports.CUT_TICK,
        cutDamage = ____exports.CUT_DAMAGE,
        cutTickStacked = ____exports.CUT_TICK_STACKED
    },
    palette = {ball = "#ec3629", text = "#ffffff", accent = "#e03830"},
    mirrorPalette = {ball = "#b91c1c", text = "#fee2e2", accent = "#f87171"},
    create = function(w, b) return __TS__New(____exports.CutterAbility, w, b) end,
    drawPortrait = ____exports.drawCutterPortrait
}
return ____exports
