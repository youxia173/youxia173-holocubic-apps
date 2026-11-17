-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayReverse = ____lualib.__TS__ArrayReverse
local __TS__ArraySplice = ____lualib.__TS__ArraySplice
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawTailNub
local dm = require("core.dmath")
local ____vec = require("core.vec")
local damp = ____vec.damp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
function drawTailNub(ctx, last, tip)
    local dx = last.x - tip.x
    local dy = last.y - tip.y
    local d = dm.hypot(dx, dy)
    if d < 0.5 or last.r < 0.5 then
        return
    end
    local nx = -dy / d
    local ny = dx / d
    local w = last.r * 0.8
    ctx:beginPath()
    ctx:moveTo(last.x + nx * w, last.y + ny * w)
    ctx:quadraticCurveTo(tip.x + dx * 0.25 + nx * w * 0.3, tip.y + dy * 0.25 + ny * w * 0.3, tip.x, tip.y)
    ctx:quadraticCurveTo(tip.x + dx * 0.25 - nx * w * 0.3, tip.y + dy * 0.25 - ny * w * 0.3, last.x - nx * w, last.y - ny * w)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
end
____exports.START_SEGMENTS = 3
--- Fight time between two growth spurts (s).
____exports.GROW_INTERVAL = 5
____exports.MAX_SEGMENTS = 12
____exports.SEGMENT_DAMAGE = 4
--- Minimum gap between two hits from the same segment (s).
____exports.SEGMENT_COOLDOWN = 0.4
--- Body segment radius relative to the head's radius.
local SEGMENT_SCALE = 0.95
--- Radii of the last two segments relative to the head (tail taper).
local TAPER_SCALES = {0.6, 0.35}
--- Path distance between consecutive full-size circles, in head radii.
local SPACING_SCALE = 1.88
--- The tail tip pokes this far (in last-segment radii) past the last circle.
local NUB_REACH = 1.3
--- Minimum head travel before a new path point is recorded.
local TRAIL_STEP = 3
--- Rate at which segment radii ease toward their target size (1/s).
local GROW_RATE = 9
local OUTLINE = "rgba(0,0,0,0.38)"
--- 蟒蛇 — the ball is the head of a snake whose body follows the exact path
-- the head took. The body grows a segment every few seconds; every body
-- segment that touches the enemy bites it. The body doesn't block anything
-- and the head itself has no special contact effect.
____exports.SnakeAbility = __TS__Class()
local SnakeAbility = ____exports.SnakeAbility
SnakeAbility.name = "SnakeAbility"
__TS__ClassExtends(SnakeAbility, Ability)
function SnakeAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.trail = {}
    self.radii = {}
    self.lastBite = {}
    self.growTimer = ____exports.GROW_INTERVAL
    do
        local i = 0
        while i < ____exports.START_SEGMENTS do
            local ____self_radii_0 = self.radii
            ____self_radii_0[#____self_radii_0 + 1] = self:targetRadius(i, ____exports.START_SEGMENTS)
            local ____self_lastBite_1 = self.lastBite
            ____self_lastBite_1[#____self_lastBite_1 + 1] = -math.huge
            i = i + 1
        end
    end
    self:prefillTrail()
end
function SnakeAbility.prototype.targetRadius(self, index, count)
    local fromEnd = count - 1 - index
    local scale = fromEnd < #TAPER_SCALES and TAPER_SCALES[#TAPER_SCALES - 1 - fromEnd + 1] or SEGMENT_SCALE
    return self.owner.radius * scale
end
function SnakeAbility.prototype.prefillTrail(self)
    local o = self.owner
    local s = self.world.size
    local r = o.radius
    local sp = dm.hypot(o.vel.x, o.vel.y)
    local dx = sp > 0.000001 and -o.vel.x / sp or -1
    local dy = sp > 0.000001 and -o.vel.y / sp or 0
    local x = o.pos.x
    local y = o.pos.y
    local pts = {}
    do
        local d = 0
        while d < self.maxTrailLength do
            x = x + dx * TRAIL_STEP
            y = y + dy * TRAIL_STEP
            if x < r then
                x = 2 * r - x
                dx = -dx
            elseif x > s - r then
                x = 2 * (s - r) - x
                dx = -dx
            end
            if y < r then
                y = 2 * r - y
                dy = -dy
            elseif y > s - r then
                y = 2 * (s - r) - y
                dy = -dy
            end
            pts[#pts + 1] = {x = x, y = y}
            d = d + TRAIL_STEP
        end
    end
    __TS__ArrayReverse(pts)
    self.trail = pts
end
function SnakeAbility.prototype.update(self, dt)
    self:recordTrail()
    if self.world.combatActive then
        self.growTimer = self.growTimer - dt
        if self.growTimer <= 0 then
            self.growTimer = self.growTimer + ____exports.GROW_INTERVAL
            self:grow()
        end
    end
    local k = damp(GROW_RATE, dt)
    local n = #self.radii
    do
        local i = 0
        while i < n do
            local ____self_radii_2, ____temp_3 = self.radii, i + 1
            ____self_radii_2[____temp_3] = ____self_radii_2[____temp_3] + (self:targetRadius(i, n) - self.radii[i + 1]) * k
            i = i + 1
        end
    end
    self:bite()
end
function SnakeAbility.prototype.recordTrail(self)
    local p = self.owner.pos
    local last = self.trail[#self.trail]
    if last and distSq(p, last) < TRAIL_STEP * TRAIL_STEP then
        return
    end
    local ____self_trail_4 = self.trail
    ____self_trail_4[#____self_trail_4 + 1] = {x = p.x, y = p.y}
    local max = self.maxTrailLength
    local acc = 0
    do
        local i = #self.trail - 1
        while i > 0 do
            local a = self.trail[i + 1]
            local b = self.trail[i]
            acc = acc + dm.hypot(a.x - b.x, a.y - b.y)
            if acc > max then
                __TS__ArraySplice(self.trail, 0, i - 1)
                return
            end
            i = i - 1
        end
    end
end
function SnakeAbility.prototype.grow(self)
    if #self.radii >= ____exports.MAX_SEGMENTS then
        return
    end
    local ____self_radii_5 = self.radii
    ____self_radii_5[#____self_radii_5 + 1] = 0
    local ____self_lastBite_6 = self.lastBite
    ____self_lastBite_6[#____self_lastBite_6 + 1] = -math.huge
    local tail = self:body()
    local ____end = tail[#tail]
    self.world.effects:burst(____end, {
        count = 6,
        color = {self.owner.color, "#ffffff"},
        speed = {30, 110},
        size = {2, 3.5},
        life = {0.25, 0.5},
        front = false
    })
    self.world:sound("place", 0.3, 1.4)
end
function SnakeAbility.prototype.bite(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive or self.owner.disarmed then
        return
    end
    local now = self.world.time
    local segs = self:body()
    do
        local i = 0
        while i < #segs do
            do
                if now - self.lastBite[i + 1] < ____exports.SEGMENT_COOLDOWN then
                    goto __continue28
                end
                local s = segs[i + 1]
                local dx = e.pos.x - s.x
                local dy = e.pos.y - s.y
                local reach = s.r + e.radius
                local d2 = dx * dx + dy * dy
                if d2 >= reach * reach then
                    goto __continue28
                end
                self.lastBite[i + 1] = now
                local d = math.sqrt(d2) or 1
                local at = {x = s.x + dx / d * s.r, y = s.y + dy / d * s.r}
                self.world:damage(e, ____exports.SEGMENT_DAMAGE, {kind = "snake", source = self.owner, at = at})
                if not e.alive then
                    return
                end
            end
            ::__continue28::
            i = i + 1
        end
    end
end
function SnakeAbility.prototype.spacing(self, a, b)
    local full = self.owner.radius * SPACING_SCALE
    return math.min(full, (a + b) * SPACING_SCALE / (2 * SEGMENT_SCALE))
end
function SnakeAbility.prototype.layout(self)
    local dists = {}
    local prev = self.owner.radius
    local d = 0
    for ____, r in ipairs(self.radii) do
        d = d + self:spacing(prev, r)
        dists[#dists + 1] = d
        prev = r
    end
    dists[#dists + 1] = d + prev * NUB_REACH
    return dists
end
function SnakeAbility.prototype.sample(self, dists)
    local out = {}
    local k = 0
    local acc = 0
    local px = self.owner.pos.x
    local py = self.owner.pos.y
    do
        local i = #self.trail - 1
        while i >= 0 and k < #dists do
            local q = self.trail[i + 1]
            local seg = dm.hypot(q.x - px, q.y - py)
            while k < #dists and dists[k + 1] <= acc + seg do
                local u = seg > 0 and (dists[k + 1] - acc) / seg or 0
                out[#out + 1] = {x = px + (q.x - px) * u, y = py + (q.y - py) * u}
                k = k + 1
            end
            acc = acc + seg
            px = q.x
            py = q.y
            i = i - 1
        end
    end
    while k < #dists do
        out[#out + 1] = {x = px, y = py}
        k = k + 1
    end
    return out
end
function SnakeAbility.prototype.body(self)
    local pts = self:sample(self:layout())
    return __TS__ArrayMap(
        self.radii,
        function(____, r, i) return {x = pts[i + 1].x, y = pts[i + 1].y, r = r} end
    )
end
function SnakeAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local pts = self:sample(self:layout())
    local n = #self.radii
    local segs = __TS__ArrayMap(
        self.radii,
        function(____, r, i) return {x = pts[i + 1].x, y = pts[i + 1].y, r = r} end
    )
    local tip = pts[n + 1]
    local now = self.world.time
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * fade
    ctx.fillStyle = self.owner.color
    ctx.strokeStyle = OUTLINE
    ctx.lineWidth = 2
    if n > 0 then
        drawTailNub(ctx, segs[n], tip)
    end
    do
        local i = n - 1
        while i >= 0 do
            do
                local s = segs[i + 1]
                if s.r < 0.5 then
                    goto __continue48
                end
                ctx.fillStyle = self.owner.color
                ctx:beginPath()
                ctx:arc(
                    s.x,
                    s.y,
                    s.r,
                    0,
                    math.pi * 2
                )
                ctx:fill()
                ctx:stroke()
                local flash = 1 - (now - self.lastBite[i + 1]) / 0.12
                if flash > 0 then
                    ctx.fillStyle = ("rgba(255,255,255," .. tostring(flash * 0.6)) .. ")"
                    ctx:fill()
                end
            end
            ::__continue48::
            i = i - 1
        end
    end
    ctx:restore()
end
__TS__SetDescriptor(
    SnakeAbility.prototype,
    "maxTrailLength",
    {get = function(self)
        return self.owner.radius * (SPACING_SCALE * (____exports.MAX_SEGMENTS + 1) + 2)
    end},
    true
)
function ____exports.drawSnakePortrait(ctx, cx, cy, r, color)
    local ox = cx - r * 0.15
    local oy = cy + r * 0.35
    local ring = r * 1.5
    local headR = r * 0.85
    local radii = {r * 0.78, r * 0.78, r * 0.5, r * 0.3}
    local circles = {}
    local ang = -0.95
    local prev = headR
    for ____, rr in ipairs(radii) do
        ang = ang + (prev + rr) * 0.97 / ring
        circles[#circles + 1] = {
            x = ox + dm.cos(ang) * ring,
            y = oy + dm.sin(ang) * ring,
            r = rr
        }
        prev = rr
    end
    local tipAng = ang + prev * NUB_REACH / ring
    local tip = {
        x = ox + dm.cos(tipAng) * ring,
        y = oy + dm.sin(tipAng) * ring
    }
    ctx:save()
    ctx.fillStyle = color
    ctx.strokeStyle = OUTLINE
    ctx.lineWidth = 1.6
    drawTailNub(ctx, circles[#circles], tip)
    do
        local i = #circles - 1
        while i >= 0 do
            local c = circles[i + 1]
            ctx:beginPath()
            ctx:arc(
                c.x,
                c.y,
                c.r,
                0,
                math.pi * 2
            )
            ctx:fill()
            ctx:stroke()
            i = i - 1
        end
    end
    local hx = ox + dm.cos(-0.95) * ring
    local hy = oy + dm.sin(-0.95) * ring
    local fwd = -0.95 - math.pi / 2
    local tx = hx + dm.cos(fwd) * headR
    local ty = hy + dm.sin(fwd) * headR
    local tl = r * 0.55
    local ex = tx + dm.cos(fwd) * tl
    local ey = ty + dm.sin(fwd) * tl
    ctx.strokeStyle = "#e11d48"
    ctx.lineWidth = r * 0.08
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(tx, ty)
    ctx:lineTo(ex, ey)
    ctx:moveTo(ex, ey)
    ctx:lineTo(
        ex + dm.cos(fwd - 0.5) * tl * 0.35,
        ey + dm.sin(fwd - 0.5) * tl * 0.35
    )
    ctx:moveTo(ex, ey)
    ctx:lineTo(
        ex + dm.cos(fwd + 0.5) * tl * 0.35,
        ey + dm.sin(fwd + 0.5) * tl * 0.35
    )
    ctx:stroke()
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        hx,
        hy,
        headR,
        0,
        math.pi * 2
    )
    ctx:fill()
    for ____, side in ipairs({-1, 1}) do
        local a = fwd + side * 0.55
        local x = hx + dm.cos(a) * headR * 0.55
        local y = hy + dm.sin(a) * headR * 0.55
        ctx.fillStyle = "#ffffff"
        ctx:beginPath()
        ctx:arc(
            x,
            y,
            r * 0.17,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx.fillStyle = "#0a0a0a"
        ctx:beginPath()
        ctx:arc(
            x + dm.cos(fwd) * r * 0.05,
            y + dm.sin(fwd) * r * 0.05,
            r * 0.08,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
____exports.snakeDef = {
    id = "snake",
    nameEn = "SNAKE",
    ruleValues = {
        startSegments = ____exports.START_SEGMENTS,
        growInterval = ____exports.GROW_INTERVAL,
        maxSegments = ____exports.MAX_SEGMENTS,
        segmentDamage = ____exports.SEGMENT_DAMAGE,
        segmentCooldown = ____exports.SEGMENT_COOLDOWN
    },
    palette = {ball = "#00db42", text = "#ffffff", accent = "#00d848"},
    mirrorPalette = {ball = "#0f766e", text = "#ccfbf1", accent = "#2dd4bf"},
    create = function(w, b) return __TS__New(____exports.SnakeAbility, w, b) end,
    drawPortrait = ____exports.drawSnakePortrait
}
return ____exports
