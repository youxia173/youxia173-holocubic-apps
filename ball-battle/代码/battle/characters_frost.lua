-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__ArrayForEach = ____lualib.__TS__ArrayForEach
local ____exports = {}
local shardPath, makeCracks, drawFrozenOverlay
local dm = require("core.dmath")
local ____vec = require("core.vec")
local distSq = ____vec.distSq
local len = ____vec.len
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function shardPath(p, s, scale)
    local q = s.pts
    p:moveTo(s.x + q[1] * scale, s.y + q[2] * scale)
    p:lineTo(s.x + q[3] * scale, s.y + q[4] * scale)
    p:lineTo(s.x + q[5] * scale, s.y + q[6] * scale)
    p:closePath()
end
function makeCracks(rnd)
    local origin = {
        x = (rnd() - 0.5) * 0.4,
        y = (rnd() - 0.5) * 0.4
    }
    local count = 5
    local cracks = {}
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
    ctx.fillStyle = "rgba(186,230,253,0.42)"
    ctx:fill()
    ctx:clip()
    ctx.strokeStyle = "#ffffff"
    ctx.lineWidth = 1.6
    ctx.lineJoin = "miter"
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
--- How long the icy trail stays active (s).
____exports.TRAIL_LIFETIME = 3.4
--- Shards darken and fade during their last this-many seconds.
local FADE_TIME = 0.7
____exports.FROST_DAMAGE = 2
____exports.FROST_TICK = 0.5
--- Freeze/disarm duration refreshed every step the enemy spends on the ice.
local FREEZE_REFRESH = 0.15
--- A trail sample is recorded every this many units of travel.
local SAMPLE_SPACING = 8
--- Half-width of the effective band around the path (beyond the enemy radius).
local BAND_HALF_WIDTH = BALL_RADIUS * 1
--- Cosmetic shards: emission and look.
local SHARD_INTERVAL = 0.05
local SHARDS_PER_DROP = 3
local SHARD_SPREAD = BALL_RADIUS * 1.1
local SHARD_MIN = BALL_RADIUS * 0.3
local SHARD_MAX = BALL_RADIUS * 0.6
local SHARD_GROW = 0.12
local SHARD_COLORS = {"#e6f7ff", "#9fdcf5", "#5bb5e0"}
local SHARD_EDGE = "#2f7fb5"
--- 冰霜 FROST BALL — drags a carpet of ice shards behind it. Any enemy on
-- the fresh ice freezes up: it grinds to a halt, can't attack, and takes
-- steady frost damage until it gets off the trail. The ice melts after a
-- few seconds and never affects Frost itself.
____exports.FrostAbility = __TS__Class()
local FrostAbility = ____exports.FrostAbility
FrostAbility.name = "FrostAbility"
__TS__ClassExtends(FrostAbility, Ability)
function FrostAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.samples = {}
    self.shards = {}
    self.shardTimer = 0
    self.iceTime = 0
    self.frozenLook = 0
    self.cracks = makeCracks(function() return world.effects:random() end)
end
function FrostAbility.prototype.update(self, dt)
    local now = self.world.time
    while #self.samples > 0 and now - self.samples[1].born > ____exports.TRAIL_LIFETIME do
        table.remove(self.samples, 1)
    end
    while #self.shards > 0 and now - self.shards[1].born > ____exports.TRAIL_LIFETIME do
        table.remove(self.shards, 1)
    end
    if self.world.combatActive and not self.owner.disarmed then
        self:layTrail(dt)
    end
    self:chill(dt)
end
function FrostAbility.prototype.layTrail(self, dt)
    local o = self.owner
    local now = self.world.time
    local last = self.samples[#self.samples]
    if not last or distSq(o.pos, last) >= SAMPLE_SPACING * SAMPLE_SPACING then
        local ____self_samples_0 = self.samples
        ____self_samples_0[#____self_samples_0 + 1] = {x = o.pos.x, y = o.pos.y, born = now}
    end
    if self.world.headless then
        return
    end
    self.shardTimer = self.shardTimer - dt
    while self.shardTimer <= 0 do
        self.shardTimer = self.shardTimer + SHARD_INTERVAL
        self:dropShards()
    end
end
function FrostAbility.prototype.dropShards(self)
    local o = self.owner
    local function rnd()
        return self.world.effects:random()
    end
    local sp = len(o.vel)
    local heading = sp > 1 and dm.atan2(o.vel.y, o.vel.x) or rnd() * math.pi * 2
    local px = -dm.sin(heading)
    local py = dm.cos(heading)
    local fx = dm.cos(heading)
    local fy = dm.sin(heading)
    local along = sp * SHARD_INTERVAL * 0.5
    do
        local i = 0
        while i < SHARDS_PER_DROP do
            local side = (rnd() * 2 - 1) * SHARD_SPREAD
            local fwd = (rnd() * 2 - 1) * along
            local size = SHARD_MIN + rnd() * (SHARD_MAX - SHARD_MIN)
            local rot = rnd() * math.pi * 2
            local pts = {
                0,
                0,
                0,
                0,
                0,
                0
            }
            do
                local k = 0
                while k < 3 do
                    local a = rot + k / 3 * math.pi * 2 + (rnd() - 0.5) * 0.9
                    local rr = size * (0.4 + rnd() * 0.35)
                    pts[k * 2 + 1] = dm.cos(a) * rr
                    pts[k * 2 + 1 + 1] = dm.sin(a) * rr
                    k = k + 1
                end
            end
            local ____self_shards_1 = self.shards
            ____self_shards_1[#____self_shards_1 + 1] = {
                x = o.pos.x + px * side + fx * fwd,
                y = o.pos.y + py * side + fy * fwd,
                born = self.world.time,
                color = math.floor(rnd() * #SHARD_COLORS),
                pts = pts
            }
            i = i + 1
        end
    end
end
function FrostAbility.prototype.inTrail(self, e)
    local reach = e.radius + BAND_HALF_WIDTH
    local r2 = reach * reach
    for ____, s in ipairs(self.samples) do
        if distSq(e.pos, s) <= r2 then
            return true
        end
    end
    return false
end
function FrostAbility.prototype.chill(self, dt)
    local e = self.enemy
    local onIce = e.alive and self.world.combatActive and self:inTrail(e)
    self.frozenLook = onIce and not e.invulnerable and math.min(1, self.frozenLook + dt * 8) or math.max(0, self.frozenLook - dt / FREEZE_REFRESH)
    if not onIce then
        self.iceTime = 0
        return
    end
    if not e.invulnerable then
        e:applySlow(0, FREEZE_REFRESH)
        e:applyDisarm(FREEZE_REFRESH)
    end
    self.iceTime = self.iceTime + dt
    if self.iceTime >= ____exports.FROST_TICK then
        self.iceTime = self.iceTime - ____exports.FROST_TICK
        self.world:damage(e, ____exports.FROST_DAMAGE, {kind = "frost", source = self.owner, at = e.pos})
    end
end
function FrostAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.shards == 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    ctx.lineJoin = "round"
    ctx.lineWidth = 1
    local fresh = __TS__ArrayMap(
        SHARD_COLORS,
        function() return ctx:newPath() end
    )
    local outline = ctx:newPath()
    local dying = {}
    for ____, s in ipairs(self.shards) do
        do
            local age = now - s.born
            if age > ____exports.TRAIL_LIFETIME - FADE_TIME then
                dying[#dying + 1] = s
                goto __continue29
            end
            local g = math.min(1, age / SHARD_GROW)
            shardPath(fresh[s.color + 1], s, g)
            shardPath(outline, s, g)
        end
        ::__continue29::
    end
    __TS__ArrayForEach(
        fresh,
        function(____, p, i)
            ctx.fillStyle = SHARD_COLORS[i + 1]
            ctx:fill(p)
        end
    )
    ctx.strokeStyle = SHARD_EDGE
    ctx:stroke(outline)
    for ____, s in ipairs(dying) do
        local k = math.max(0, (____exports.TRAIL_LIFETIME - (now - s.born)) / FADE_TIME)
        local p = ctx:newPath()
        shardPath(p, s, 1)
        ctx.fillStyle = ("rgba(92,122,150," .. tostring(0.75 * k)) .. ")"
        ctx:fill(p)
        ctx.strokeStyle = ("rgba(42,72,102," .. tostring(0.8 * k)) .. ")"
        ctx:stroke(p)
    end
    ctx:restore()
end
function FrostAbility.prototype.renderFront(self, ctx)
    local e = self.enemy
    local v = self.frozenLook * self.presence
    if v <= 0 or not e.alive then
        return
    end
    drawFrozenOverlay(
        ctx,
        e.pos.x,
        e.pos.y,
        e.radius * e.drawScale,
        self.cracks,
        v * e.opacity
    )
end
function ____exports.drawFrostPortrait(ctx, cx, cy, r, color)
    local function hash(n)
        local h = dm.sin(n * 12.9898) * 43758.5453
        return h - math.floor(h)
    end
    local k = r / BALL_RADIUS
    ctx:save()
    ctx.lineJoin = "round"
    ctx.lineWidth = 1
    ctx.strokeStyle = SHARD_EDGE
    do
        local i = 0
        while i < 70 do
            local t = i / 70
            local bx = cx + r * (-1.5 + 1.5 * t)
            local by = cy + r * (1.3 - 1.3 * t - 0.5 * dm.sin(t * math.pi))
            local side = (hash(i + 1) * 2 - 1) * SHARD_SPREAD * k * 0.7
            local nx = 0.63
            local ny = 0.78
            local x = bx + nx * side
            local y = by + ny * side
            local size = (SHARD_MIN + hash(i + 50) * (SHARD_MAX - SHARD_MIN)) * k
            local rot = hash(i + 100) * math.pi * 2
            local pts = {
                0,
                0,
                0,
                0,
                0,
                0
            }
            do
                local v = 0
                while v < 3 do
                    local a = rot + v / 3 * math.pi * 2 + (hash(i * 3 + v + 200) - 0.5) * 0.9
                    local rr = size * (0.4 + hash(i * 3 + v + 400) * 0.35)
                    pts[v * 2 + 1] = dm.cos(a) * rr
                    pts[v * 2 + 1 + 1] = dm.sin(a) * rr
                    v = v + 1
                end
            end
            local p = ctx:newPath()
            shardPath(p, {
                x = x,
                y = y,
                born = 0,
                color = 0,
                pts = pts
            }, 1)
            ctx.globalAlpha = t < 0.2 and 0.35 + t * 3 or 1
            ctx.fillStyle = t < 0.2 and "rgb(92,122,150)" or SHARD_COLORS[math.floor(hash(i + 300) * #SHARD_COLORS) + 1]
            ctx:fill(p)
            ctx:stroke(p)
            i = i + 1
        end
    end
    ctx.globalAlpha = 1
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
____exports.frostDef = {
    id = "frost",
    nameEn = "FROST BALL",
    ruleValues = {trailLifetime = ____exports.TRAIL_LIFETIME, frostTick = ____exports.FROST_TICK, frostDamage = ____exports.FROST_DAMAGE},
    palette = {ball = "#50ccfc", text = "#ffffff", accent = "#4fc3f7"},
    mirrorPalette = {ball = "#1e6fa8", text = "#e0f2fe", accent = "#7dd3fc"},
    create = function(w, b) return __TS__New(____exports.FrostAbility, w, b) end,
    drawPortrait = ____exports.drawFrostPortrait
}
return ____exports
