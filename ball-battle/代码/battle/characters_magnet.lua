-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayFind = ____lualib.__TS__ArrayFind
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local hash, drawCrackle, BAR_WIDTH, RED, BLUE
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local fromAngle = ____vec.fromAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function hash(n)
    local x = dm.sin(n * 12.9898) * 43758.5453
    return x - math.floor(x)
end
function drawCrackle(ctx, from, to, seed)
    local dx = to.x - from.x
    local dy = to.y - from.y
    local length = dm.hypot(dx, dy) or 1
    local nx = -dy / length
    local ny = dx / length
    local segs = 6
    ctx:save()
    ctx.strokeStyle = "#ffffff"
    ctx.shadowColor = "#93c5fd"
    ctx.shadowBlur = 6
    ctx.lineWidth = 1.2
    ctx.lineJoin = "round"
    ctx:beginPath()
    ctx:moveTo(from.x, from.y)
    do
        local i = 1
        while i < segs do
            local u = i / segs
            local off = (hash(seed + i) - 0.5) * BAR_WIDTH * 1.8
            ctx:lineTo(from.x + dx * u + nx * off, from.y + dy * u + ny * off)
            i = i + 1
        end
    end
    ctx:lineTo(to.x, to.y)
    ctx:stroke()
    ctx:restore()
end
--- A bar magnet with slightly pointed ends: red pole along +angle, blue pole
-- behind. Passing `tint` fills the whole shape in one colour (for flashes).
function ____exports.drawBarMagnet(ctx, x, y, angle, length, width, tint)
    if length <= 0.5 then
        return
    end
    local h = length / 2
    local w = width / 2
    local p = width * 0.35
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    local function half(dir)
        ctx:beginPath()
        ctx:moveTo(0, -w)
        ctx:lineTo(dir * (h - p), -w)
        ctx:lineTo(dir * h, 0)
        ctx:lineTo(dir * (h - p), w)
        ctx:lineTo(0, w)
        ctx:closePath()
    end
    ctx.fillStyle = tint or RED
    half(1)
    ctx:fill()
    ctx.fillStyle = tint or BLUE
    half(-1)
    ctx:fill()
    if not tint then
        ctx.strokeStyle = "rgba(0,0,0,0.45)"
        ctx.lineWidth = 1.2
        ctx:beginPath()
        ctx:moveTo(-h, 0)
        ctx:lineTo(-(h - p), -w)
        ctx:lineTo(h - p, -w)
        ctx:lineTo(h, 0)
        ctx:lineTo(h - p, w)
        ctx:lineTo(-(h - p), w)
        ctx:closePath()
        ctx:moveTo(0, -w)
        ctx:lineTo(0, w)
        ctx:stroke()
        ctx.strokeStyle = "rgba(255,255,255,0.35)"
        ctx.lineWidth = math.max(1, width * 0.12)
        ctx:beginPath()
        ctx:moveTo(-(h - p), -w * 0.45)
        ctx:lineTo(h - p, -w * 0.45)
        ctx:stroke()
    end
    ctx:restore()
end
local R = BALL_RADIUS
local FIRST_SPAWN = 1.5
____exports.SPAWN_INTERVAL = 1.6
--- Bars appear within this distance of the owner.
local SPAWN_SPREAD = R * 3
____exports.MAX_BARS = 8
local BAR_LENGTH = R * 1.6
BAR_WIDTH = R * 0.4
local GROW_TIME = 0.4
--- An unlinked bar seeks the nearest other unlinked bar within this range.
____exports.PAIR_RANGE_R = 6
local PAIR_RANGE = R * ____exports.PAIR_RANGE_R
local SEEK_SPEED = 140
--- Lonely bars creep towards the enemy ball.
local DRIFT_SPEED = 90
local TURN_RATE = 5
--- Two bars whose centres come this close snap together.
local LINK_DISTANCE = R * 1.4
--- Delay between snapping together and exploding (s).
____exports.FUSE_TIME = 0.8
____exports.MAX_DAMAGE = 24
--- Damage lost per ball radius of distance from the blast centre.
____exports.FALLOFF = 2
local BLAST_KNOCK = 200
local BLAST_SHAKE = 4
local SPAWN_FLASH = 0.35
local RING_TIME = 0.3
RED = "#f84438"
BLUE = "#1068f8"
--- Bar-magnet damage at distance `d` (world units) from the blast centre.
function ____exports.blastDamage(d)
    return math.floor(math.max(0, ____exports.MAX_DAMAGE - ____exports.FALLOFF * d / R) + 0.5)
end
--- 磁铁 MAGNET BALL — drops a red/blue bar magnet near itself every few
-- seconds. Bars attract each other: nearby pairs slide together and snap
-- pole to pole, crackle for a moment and then explode, hurting the enemy
-- more the closer it is to the blast. A bar with no partner in range creeps
-- towards the enemy.
____exports.MagnetAbility = __TS__Class()
local MagnetAbility = ____exports.MagnetAbility
MagnetAbility.name = "MagnetAbility"
__TS__ClassExtends(MagnetAbility, Ability)
function MagnetAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.bars = {}
    self.links = {}
    self.blasts = {}
    self.timer = FIRST_SPAWN
    self.sinceSpawn = math.huge
end
function MagnetAbility.prototype.update(self, dt)
    self.sinceSpawn = self.sinceSpawn + dt
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.SPAWN_INTERVAL
            self:spawn()
        end
    end
    for ____, b in ipairs(self.bars) do
        b.age = b.age + dt
    end
    for ____, b in ipairs(self.blasts) do
        b.age = b.age + dt
    end
    self.blasts = __TS__ArrayFilter(
        self.blasts,
        function(____, b) return b.age < RING_TIME end
    )
    self:moveBars(dt)
    self:linkBars()
    self:tickLinks(dt)
end
function MagnetAbility.prototype.spawn(self)
    if #self.bars >= ____exports.MAX_BARS then
        local oldest = __TS__ArrayFind(
            self.bars,
            function(____, b) return not b.linked end
        )
        if oldest then
            self.bars = __TS__ArrayFilter(
                self.bars,
                function(____, b) return b ~= oldest end
            )
            self.world.effects:burst(oldest.pos, {
                count = 6,
                color = "#9ca3af",
                shape = "smoke",
                speed = {10, 50},
                size = {4, 8},
                life = {0.3, 0.5},
                endScale = 1.6,
                front = false
            })
        end
    end
    local rng = self.world.rng
    local s = self.world.size
    local o = self.owner.pos
    local a = rng:range(0, math.pi * 2)
    local d = math.sqrt(rng:next()) * SPAWN_SPREAD
    local m = BAR_LENGTH / 2
    local ____self_bars_0 = self.bars
    ____self_bars_0[#____self_bars_0 + 1] = {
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
        angle = rng:range(0, math.pi * 2),
        age = 0,
        linked = false
    }
    self.sinceSpawn = 0
    self.world:sound("place", 0.4, 1.3)
end
function MagnetAbility.prototype.moveBars(self, dt)
    local free = __TS__ArrayFilter(
        self.bars,
        function(____, b) return not b.linked end
    )
    local e = self.enemy
    local plans = __TS__ArrayMap(
        free,
        function(____, b)
            local best = nil
            local bestD = PAIR_RANGE
            for ____, other in ipairs(free) do
                do
                    if other == b then
                        goto __continue19
                    end
                    local d = dm.hypot(other.pos.x - b.pos.x, other.pos.y - b.pos.y)
                    if d < bestD then
                        bestD = d
                        best = other
                    end
                end
                ::__continue19::
            end
            if best then
                return {bar = b, to = {x = best.pos.x, y = best.pos.y}, speed = SEEK_SPEED, align = true}
            end
            if e.alive then
                return {bar = b, to = {x = e.pos.x, y = e.pos.y}, speed = DRIFT_SPEED, align = false}
            end
            return nil
        end
    )
    local s = self.world.size
    local m = BAR_LENGTH / 2
    for ____, p in ipairs(plans) do
        do
            if not p then
                goto __continue25
            end
            local b = p.bar
            local dx = p.to.x - b.pos.x
            local dy = p.to.y - b.pos.y
            local d = dm.hypot(dx, dy)
            if d < 0.000001 then
                goto __continue25
            end
            local step = math.min(d, p.speed * dt)
            b.pos.x = clamp(b.pos.x + dx / d * step, m, s - m)
            b.pos.y = clamp(b.pos.y + dy / d * step, m, s - m)
            if p.align then
                local axis = dm.atan2(dy, dx)
                local d0 = angleDiff(b.angle, axis)
                local d1 = angleDiff(b.angle, axis + math.pi)
                local turn = math.abs(d0) <= math.abs(d1) and d0 or d1
                b.angle = b.angle + clamp(turn, -TURN_RATE * dt, TURN_RATE * dt)
            end
        end
        ::__continue25::
    end
end
function MagnetAbility.prototype.linkBars(self)
    for ____, a in ipairs(self.bars) do
        do
            if a.linked then
                goto __continue31
            end
            local best = nil
            local bestD = LINK_DISTANCE
            for ____, b in ipairs(self.bars) do
                do
                    if b == a or b.linked then
                        goto __continue33
                    end
                    local d = dm.hypot(b.pos.x - a.pos.x, b.pos.y - a.pos.y)
                    if d <= bestD then
                        bestD = d
                        best = b
                    end
                end
                ::__continue33::
            end
            if best then
                self:link(a, best)
            end
        end
        ::__continue31::
    end
end
function MagnetAbility.prototype.link(self, a, b)
    local mid = {x = (a.pos.x + b.pos.x) / 2, y = (a.pos.y + b.pos.y) / 2}
    local dx = b.pos.x - a.pos.x
    local dy = b.pos.y - a.pos.y
    local axis = dm.hypot(dx, dy) > 0.000001 and dm.atan2(dy, dx) or a.angle
    local function cost(t)
        return math.abs(angleDiff(a.angle, t)) + math.abs(angleDiff(b.angle, t))
    end
    local heading = cost(axis) <= cost(axis + math.pi) and axis or axis + math.pi
    local u = fromAngle(axis, BAR_LENGTH / 2)
    a.pos = {x = mid.x - u.x, y = mid.y - u.y}
    b.pos = {x = mid.x + u.x, y = mid.y + u.y}
    a.angle = heading
    b.angle = heading
    a.linked = true
    b.linked = true
    local ____self_links_1 = self.links
    ____self_links_1[#____self_links_1 + 1] = {
        a = a,
        b = b,
        mid = mid,
        t = 0,
        seed = self.world.effects:random() * 1000
    }
    self.world.effects:burst(mid, {
        count = 8,
        color = {"#ffffff", "#dbeafe"},
        shape = "spark",
        speed = {80, 200},
        size = {1.2, 2.5},
        life = {0.12, 0.25},
        front = false
    })
    self.world:sound("zap", 0.35, 1.4)
end
function MagnetAbility.prototype.tickLinks(self, dt)
    local kept = {}
    for ____, l in ipairs(self.links) do
        do
            l.t = l.t + dt
            if l.t < ____exports.FUSE_TIME then
                kept[#kept + 1] = l
                goto __continue42
            end
            self.bars = __TS__ArrayFilter(
                self.bars,
                function(____, b) return b ~= l.a and b ~= l.b end
            )
            self:explode(l.mid)
        end
        ::__continue42::
    end
    self.links = kept
end
function MagnetAbility.prototype.explode(self, at)
    local fx = self.world.effects
    fx:burst(at, {
        count = 22,
        color = {
            "#ffffff",
            "#ffffff",
            BLUE,
            RED,
            "#93c5fd"
        },
        shape = "spark",
        speed = {140, 340},
        size = {1.5, 3.5},
        life = {0.2, 0.45},
        drag = 4.5
    })
    fx:burst(at, {
        count = 10,
        color = {"#9ca3af", "#6b7280", "#d1d5db"},
        shape = "smoke",
        speed = {20, 90},
        size = {8, 14},
        life = {0.5, 0.9},
        endScale = 2
    })
    local ____self_blasts_2 = self.blasts
    ____self_blasts_2[#____self_blasts_2 + 1] = {pos = {x = at.x, y = at.y}, age = 0}
    self.world:sound("explosion", 0.65, 1.15)
    local e = self.enemy
    if not e.alive then
        return
    end
    local dx = e.pos.x - at.x
    local dy = e.pos.y - at.y
    local d = dm.hypot(dx, dy)
    local dmg = ____exports.blastDamage(d)
    if dmg < 1 then
        return
    end
    local dir = d > 0.000001 and ({x = dx / d, y = dy / d}) or fromAngle(self.world.rng:range(0, math.pi * 2))
    local hit = d > e.radius and ({x = e.pos.x - dir.x * e.radius, y = e.pos.y - dir.y * e.radius}) or ({x = e.pos.x, y = e.pos.y})
    self.world:damage(e, dmg, {
        kind = "magnet",
        source = self.owner,
        at = hit,
        knock = {x = dir.x * BLAST_KNOCK, y = dir.y * BLAST_KNOCK},
        shake = BLAST_SHAKE
    })
end
function MagnetAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local time = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    for ____, b in ipairs(self.bars) do
        local g = clamp(b.age / GROW_TIME, 0, 1)
        local scale = g < 1 and dm.sin(g * math.pi * 0.5) * (1 + 0.15 * dm.sin(g * math.pi)) or 1
        ____exports.drawBarMagnet(
            ctx,
            b.pos.x,
            b.pos.y,
            b.angle,
            BAR_LENGTH * scale,
            BAR_WIDTH * scale
        )
    end
    for ____, l in ipairs(self.links) do
        local u = l.t / ____exports.FUSE_TIME
        local pulse = u * (0.5 + 0.5 * dm.sin(l.t * (18 + 30 * u)))
        if pulse > 0.02 then
            ctx:save()
            ctx.globalAlpha = fade * pulse * 0.6
            ____exports.drawBarMagnet(
                ctx,
                l.a.pos.x,
                l.a.pos.y,
                l.a.angle,
                BAR_LENGTH,
                BAR_WIDTH,
                "#ffffff"
            )
            ____exports.drawBarMagnet(
                ctx,
                l.b.pos.x,
                l.b.pos.y,
                l.b.angle,
                BAR_LENGTH,
                BAR_WIDTH,
                "#ffffff"
            )
            ctx:restore()
        end
        local flick = l.seed + math.floor(time * 20) * 13
        drawCrackle(ctx, l.a.pos, l.b.pos, flick)
        drawCrackle(ctx, l.a.pos, l.b.pos, flick + 7)
    end
    ctx:restore()
end
function MagnetAbility.prototype.renderOverBall(self, ctx)
    if self.sinceSpawn >= SPAWN_FLASH then
        return
    end
    local o = self.owner
    local u = self.sinceSpawn / SPAWN_FLASH
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * (1 - u)
    ctx.strokeStyle = "#ffffff"
    ctx.lineWidth = 2.5
    ctx.lineCap = "round"
    local a0 = self.world.time * 7
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        o.radius * (1.1 + 0.15 * u),
        a0,
        a0 + math.pi * 1.3
    )
    ctx:stroke()
    ctx:restore()
end
function MagnetAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    for ____, b in ipairs(self.blasts) do
        local u = b.age / RING_TIME
        ctx:save()
        ctx.globalAlpha = fade * (1 - u)
        ctx.strokeStyle = "#ffffff"
        ctx.lineWidth = 3.5 * (1 - u) + 0.5
        ctx:beginPath()
        ctx:arc(
            b.pos.x,
            b.pos.y,
            R * (0.5 + 1.8 * math.sqrt(u)),
            0,
            math.pi * 2
        )
        ctx:stroke()
        ctx:restore()
    end
end
function ____exports.drawMagnetPortrait(ctx, cx, cy, r, color)
    local len = r * 1.6
    local wid = r * 0.4
    local ang = -0.5
    local ux = dm.cos(ang) * len * 0.5
    local uy = dm.sin(ang) * len * 0.5
    local mx = cx + r * 1.1
    local my = cy - r * 1.4
    ____exports.drawBarMagnet(
        ctx,
        mx - ux,
        my - uy,
        ang,
        len,
        wid
    )
    ____exports.drawBarMagnet(
        ctx,
        mx + ux,
        my + uy,
        ang,
        len,
        wid
    )
    drawCrackle(ctx, {x = mx - ux, y = my - uy}, {x = mx + ux, y = my + uy}, 4)
    ____exports.drawBarMagnet(
        ctx,
        cx - r * 1.55,
        cy + r * 1.35,
        0.9,
        len,
        wid
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.2,
        cy + r * 0.25,
        r * 0.95,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = "#ffffff"
    ctx.lineWidth = 2.5
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.2,
        cy + r * 0.25,
        r * 1.15,
        2.2,
        2.2 + math.pi * 1.3
    )
    ctx:stroke()
end
____exports.magnetDef = {
    id = "magnet",
    nameEn = "MAGNET BALL",
    ruleValues = {
        spawnInterval = ____exports.SPAWN_INTERVAL,
        maxBars = ____exports.MAX_BARS,
        pairRangeR = ____exports.PAIR_RANGE_R,
        fuseTime = ____exports.FUSE_TIME,
        maxDamage = ____exports.MAX_DAMAGE,
        falloff = ____exports.FALLOFF
    },
    palette = {ball = "#8043c8", text = "#ffffff", accent = "#7c4ddb"},
    mirrorPalette = {ball = "#4c1d95", text = "#ede9fe", accent = "#a78bfa"},
    create = function(w, b) return __TS__New(____exports.MagnetAbility, w, b) end,
    drawPortrait = ____exports.drawMagnetPortrait
}
return ____exports
