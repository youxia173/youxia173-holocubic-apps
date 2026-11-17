-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayEvery = ____lualib.__TS__ArrayEvery
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__New = ____lualib.__TS__New
local __TS__ArrayForEach = ____lualib.__TS__ArrayForEach
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local ____exports = {}
local easeOutBack, drawTelegraph, drawFrozenRing, PILLAR_RADIUS, PILLAR_HEIGHT, ICE_MID, ICE_LIGHT, ICE_DARK, ICE_EDGE, ICE_RIM, TOP_PROFILES, HALF_WIDTH
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local cube = ____vec.cube
local distSq = ____vec.distSq
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function easeOutBack(u)
    local c = 1.6
    return 1 + (c + 1) * cube(u - 1) + c * sq(u - 1)
end
function drawTelegraph(ctx, x, y, u, time)
    local dots = 12
    local r = PILLAR_RADIUS * (1.35 - 0.35 * u)
    ctx:save()
    ctx.fillStyle = ("rgba(186,230,253," .. tostring(0.12 + 0.2 * u)) .. ")"
    ctx:beginPath()
    ctx:ellipse(
        x,
        y,
        PILLAR_RADIUS,
        PILLAR_RADIUS * 0.55,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "#ffffff"
    do
        local i = 0
        while i < dots do
            local a = i / dots * math.pi * 2 + time * 2
            ctx:beginPath()
            ctx:arc(
                x + dm.cos(a) * r,
                y + dm.sin(a) * r * 0.6,
                1.6 + 1.2 * u,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx:restore()
end
function drawFrozenRing(ctx, x, y, r, time, alpha)
    local dots = 18
    local rr = r + 6
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * alpha
    ctx.fillStyle = "#ffffff"
    do
        local i = 0
        while i < dots do
            local a = i / dots * math.pi * 2 - time * 0.8
            ctx:beginPath()
            ctx:arc(
                x + dm.cos(a) * rr,
                y + dm.sin(a) * rr,
                1.8,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx:restore()
end
--- Pseudo-3D faceted ice slab standing on (x, y): lit left face, mid front,
-- shaded right face, grooves and a jagged top. `unit` is the ball radius
-- and `rise` (0..1+) scales the height while it grows out of the floor.
function ____exports.drawIcePillar(ctx, x, y, variant, unit, rise)
    local w = HALF_WIDTH[variant] * unit
    local h = PILLAR_HEIGHT / BALL_RADIUS * unit * math.max(0, rise)
    local sag = w * 0.28
    local profile = TOP_PROFILES[variant]
    local sr = math.max(w * 1.2, PILLAR_RADIUS / BALL_RADIUS * unit)
    ctx:save()
    ctx.fillStyle = "rgba(0,10,20,0.55)"
    ctx:beginPath()
    ctx:ellipse(
        x,
        y + sag * 0.4,
        sr,
        sr * 0.4,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    if h < 1 then
        ctx:restore()
        return
    end
    local function bottomY(fx)
        return y + math.sqrt(math.max(0, 1 - fx * fx)) * sag
    end
    local outline = ctx:newPath()
    __TS__ArrayForEach(
        profile,
        function(____, ____bindingPattern0, i)
            local fy
            local fx
            fx = ____bindingPattern0[1]
            fy = ____bindingPattern0[2]
            local px = x + fx * w
            local py = bottomY(fx) - fy * h
            if i == 0 then
                outline:moveTo(px, py)
            else
                outline:lineTo(px, py)
            end
        end
    )
    do
        local i = 8
        while i >= -8 do
            local fx = i / 8
            outline:lineTo(
                x + fx * w,
                bottomY(fx)
            )
            i = i - 1
        end
    end
    outline:closePath()
    ctx:save()
    ctx:clip(outline)
    local top = y - h * 1.1
    local bottom = y + sag + 2
    ctx.fillStyle = ICE_MID
    ctx:fillRect(x - w, top, w * 2, bottom - top)
    ctx.fillStyle = ICE_LIGHT
    ctx:fillRect(x - w, top, w * 0.62, bottom - top)
    ctx.fillStyle = ICE_DARK
    ctx:fillRect(x + w * 0.4, top, w * 0.6, bottom - top)
    local sheen = ctx:createLinearGradient(0, top, 0, y)
    sheen:addColorStop(0, "rgba(255,255,255,0.35)")
    sheen:addColorStop(0.45, "rgba(255,255,255,0)")
    ctx.fillStyle = sheen
    ctx:fillRect(x - w, top, w * 2, y - top)
    ctx.lineWidth = 1
    ctx.strokeStyle = "rgba(13,95,140,0.6)"
    ctx:beginPath()
    for ____, fx in ipairs({-0.38, 0.4}) do
        ctx:moveTo(x + fx * w, top)
        ctx:lineTo(
            x + fx * w,
            bottomY(fx)
        )
    end
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,255,255,0.45)"
    ctx:beginPath()
    for ____, ____value in ipairs({{-0.7, 0.25, 0.75}, {0.05, 0.1, 0.6}, {0.15, 0.45, 0.85}, {0.7, 0.2, 0.55}}) do
        local fx = ____value[1]
        local from = ____value[2]
        local to = ____value[3]
        do
            if variant == 2 and math.abs(fx) > 0.5 then
                goto __continue57
            end
            ctx:moveTo(
                x + fx * w,
                bottomY(fx) - from * h
            )
            ctx:lineTo(
                x + fx * w,
                bottomY(fx) - to * h
            )
        end
        ::__continue57::
    end
    ctx:stroke()
    ctx:restore()
    ctx.lineJoin = "round"
    ctx.strokeStyle = ICE_RIM
    ctx.lineWidth = 2
    ctx:beginPath()
    __TS__ArrayForEach(
        profile,
        function(____, ____bindingPattern0, i)
            local fy
            local fx
            fx = ____bindingPattern0[1]
            fy = ____bindingPattern0[2]
            local px = x + fx * w
            local py = bottomY(fx) - fy * h + 1
            if i == 0 then
                ctx:moveTo(px, py)
            else
                ctx:lineTo(px, py)
            end
        end
    )
    ctx:stroke()
    ctx.strokeStyle = ICE_EDGE
    ctx.lineWidth = 1.3
    ctx:stroke(outline)
    ctx:restore()
end
--- Global chill: damage and interval, at any range.
____exports.CHILL_DAMAGE = 1
____exports.CHILL_TICK = 0.5
local FIRST_WAVE = 5
--- Time between pillar waves (s).
____exports.WAVE_INTERVAL = 8.5
____exports.PILLARS_PER_WAVE = 3
--- Warning before a pillar rises (s).
local TELEGRAPH_TIME = 0.3
--- How long a risen pillar stays (s).
____exports.PILLAR_ACTIVE = 4.7
local RISE_TIME = 0.25
local FADE_TIME = 0.25
PILLAR_RADIUS = BALL_RADIUS * 0.8
--- Pillar centres keep at least this far from the walls.
local WALL_MARGIN = BALL_RADIUS
--- Preferred spacing between pillars of one wave (best effort).
local PILLAR_SPACING = BALL_RADIUS * 2.2
____exports.PILLAR_DAMAGE = 3
--- Repeat hit interval while the enemy stays on a pillar (s).
____exports.PILLAR_TICK = 1
____exports.PILLAR_SLOW = 0.1
local SLOW_REFRESH = 0.15
PILLAR_HEIGHT = BALL_RADIUS * 3
ICE_MID = "#32bef0"
ICE_LIGHT = "#50c8ff"
ICE_DARK = "#1b8fc4"
ICE_EDGE = "#0d5f8c"
ICE_RIM = "#c9f1ff"
--- 冰川 FREEZER — radiates a constant chill that nibbles at the enemy from
-- anywhere in the arena, and periodically raises clusters of tall ice
-- pillars. An enemy that brushes a pillar takes a hard hit, keeps taking it
-- while it stays, and is slowed to a crawl. Pillars never block anyone.
____exports.FreezerAbility = __TS__Class()
local FreezerAbility = ____exports.FreezerAbility
FreezerAbility.name = "FreezerAbility"
__TS__ClassExtends(FreezerAbility, Ability)
function FreezerAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.chillTimer = ____exports.CHILL_TICK
    self.waveTimer = FIRST_WAVE
    self.pillars = {}
    self.frozenLook = 0
end
function FreezerAbility.prototype.update(self, dt)
    local world = self.world
    if world.combatActive and not self.owner.disarmed then
        self:chill(dt)
        self.waveTimer = self.waveTimer - dt
        if self.waveTimer <= 0 then
            self.waveTimer = self.waveTimer + ____exports.WAVE_INTERVAL
            self:raiseWave()
        end
    end
    local kept = {}
    local frozen = false
    for ____, p in ipairs(self.pillars) do
        do
            local wasRising = p.age < TELEGRAPH_TIME
            p.age = p.age + dt
            if p.age >= TELEGRAPH_TIME + ____exports.PILLAR_ACTIVE then
                goto __continue5
            end
            kept[#kept + 1] = p
            if p.age < TELEGRAPH_TIME then
                goto __continue5
            end
            if wasRising then
                self:risen(p)
            end
            if self:pillarContact(p, dt) then
                frozen = true
            end
        end
        ::__continue5::
    end
    self.pillars = kept
    self.frozenLook = frozen and math.min(1, self.frozenLook + dt * 10) or math.max(0, self.frozenLook - dt * 5)
end
function FreezerAbility.prototype.chill(self, dt)
    self.chillTimer = self.chillTimer - dt
    if self.chillTimer > 0 then
        return
    end
    self.chillTimer = self.chillTimer + ____exports.CHILL_TICK
    local e = self.enemy
    if e.alive then
        self.world:damage(e, ____exports.CHILL_DAMAGE, {kind = "ice", source = self.owner, at = e.pos})
    end
end
function FreezerAbility.prototype.raiseWave(self)
    local rng = self.world.rng
    local s = self.world.size
    local placed = {}
    do
        local i = 0
        while i < ____exports.PILLARS_PER_WAVE do
            local at = {x = 0, y = 0}
            do
                local attempt = 0
                while attempt < 8 do
                    at = {
                        x = rng:range(WALL_MARGIN, s - WALL_MARGIN),
                        y = rng:range(WALL_MARGIN, s - WALL_MARGIN)
                    }
                    if __TS__ArrayEvery(
                        placed,
                        function(____, q) return distSq(q, at) >= PILLAR_SPACING * PILLAR_SPACING end
                    ) then
                        break
                    end
                    attempt = attempt + 1
                end
            end
            placed[#placed + 1] = at
            local ____self_pillars_0 = self.pillars
            ____self_pillars_0[#____self_pillars_0 + 1] = {
                pos = at,
                age = 0,
                variant = rng:int(0, 2),
                touching = false,
                tickTimer = 0
            }
            self.world.effects:burst(at, {
                count = 6,
                color = {"#ffffff", "#e0f2fe"},
                shape = "smoke",
                speed = {10, 50},
                size = {4, 8},
                life = {0.25, 0.45},
                endScale = 1.8,
                front = false
            })
            i = i + 1
        end
    end
    self.world:sound("place", 0.45, 1.6)
end
function FreezerAbility.prototype.risen(self, p)
    local fx = self.world.effects
    fx:burst(p.pos, {
        count = 14,
        color = {"#ffffff", "#bae6fd", ICE_LIGHT, ICE_MID},
        shape = "shard",
        speed = {80, 260},
        size = {2, 4.5},
        life = {0.3, 0.6},
        gravity = 220,
        drag = 2.5
    })
    fx:burst(p.pos, {
        count = 8,
        color = {"#e0f2fe", "#ffffff"},
        shape = "smoke",
        speed = {30, 110},
        size = {6, 11},
        life = {0.35, 0.7},
        endScale = 2
    })
    self.world:sound("spike", 0.5, 1.4)
end
function FreezerAbility.prototype.pillarContact(self, p, dt)
    local e = self.enemy
    local reach = e.radius + PILLAR_RADIUS
    local dx = e.pos.x - p.pos.x
    local dy = e.pos.y - p.pos.y
    local over = e.alive and self.world.combatActive and dx * dx + dy * dy < reach * reach
    if not over then
        p.touching = false
        return false
    end
    if not e.invulnerable then
        e:applySlow(____exports.PILLAR_SLOW, SLOW_REFRESH)
    end
    local d = dm.hypot(dx, dy) or 1
    local at = {x = e.pos.x - dx / d * e.radius, y = e.pos.y - dy / d * e.radius}
    if not p.touching then
        p.touching = true
        p.tickTimer = ____exports.PILLAR_TICK
        self.world:damage(e, ____exports.PILLAR_DAMAGE, {kind = "ice", source = self.owner, at = at})
    else
        p.tickTimer = p.tickTimer - dt
        if p.tickTimer <= 0 then
            p.tickTimer = p.tickTimer + ____exports.PILLAR_TICK
            self.world:damage(e, ____exports.PILLAR_DAMAGE, {kind = "ice", source = self.owner, at = at})
        end
    end
    return not e.invulnerable
end
function FreezerAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, p in ipairs(self.pillars) do
        do
            if p.age >= TELEGRAPH_TIME then
                goto __continue30
            end
            drawTelegraph(
                ctx,
                p.pos.x,
                p.pos.y,
                p.age / TELEGRAPH_TIME,
                self.world.time
            )
        end
        ::__continue30::
    end
    ctx:restore()
end
function FreezerAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local e = self.enemy
    local ring = self.frozenLook * fade
    if ring > 0 and e.alive then
        drawFrozenRing(
            ctx,
            e.pos.x,
            e.pos.y,
            e.radius * e.drawScale,
            self.world.time,
            ring * e.opacity
        )
    end
    local risen = __TS__ArraySort(
        __TS__ArrayFilter(
            self.pillars,
            function(____, p) return p.age >= TELEGRAPH_TIME end
        ),
        function(____, a, b) return a.pos.y - b.pos.y end
    )
    for ____, p in ipairs(risen) do
        local t = p.age - TELEGRAPH_TIME
        local rise = easeOutBack(clamp(t / RISE_TIME, 0, 1))
        local alpha = clamp((____exports.PILLAR_ACTIVE - t) / FADE_TIME, 0, 1)
        ctx:save()
        ctx.globalAlpha = fade * alpha
        ____exports.drawIcePillar(
            ctx,
            p.pos.x,
            p.pos.y,
            p.variant,
            BALL_RADIUS,
            rise
        )
        ctx:restore()
    end
end
TOP_PROFILES = {[0] = {
    {-1, 0.9},
    {-0.7, 0.97},
    {-0.35, 1},
    {-0.05, 0.96},
    {0.35, 1},
    {0.7, 0.95},
    {1, 0.88}
}, [1] = {
    {-1, 0.84},
    {-0.55, 1.02},
    {-0.3, 0.9},
    {0, 0.78},
    {0.3, 0.92},
    {0.55, 1},
    {1, 0.82}
}, [2] = {
    {-1, 0.8},
    {-0.45, 0.95},
    {-0.1, 1.06},
    {0.3, 0.96},
    {1, 0.78}
}}
HALF_WIDTH = {[0] = 1, [1] = 1, [2] = 0.5}
function ____exports.drawFreezerPortrait(ctx, cx, cy, r, color)
    ____exports.drawIcePillar(
        ctx,
        cx + r * 1.15,
        cy + r * 0.2,
        0,
        r * 0.75,
        1
    )
    ____exports.drawIcePillar(
        ctx,
        cx - r * 1.55,
        cy + r * 0.55,
        2,
        r * 0.75,
        1
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.2,
        cy + r * 1,
        r * 0.85,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawFrozenRing(
        ctx,
        cx - r * 0.2,
        cy + r * 1,
        r * 0.85,
        0,
        0.9
    )
    ____exports.drawIcePillar(
        ctx,
        cx + r * 1.3,
        cy + r * 2.1,
        1,
        r * 0.6,
        1
    )
end
____exports.freezerDef = {
    id = "freezer",
    nameEn = "FREEZER",
    ruleValues = {
        chillTick = ____exports.CHILL_TICK,
        chillDamage = ____exports.CHILL_DAMAGE,
        waveInterval = ____exports.WAVE_INTERVAL,
        pillarsPerWave = ____exports.PILLARS_PER_WAVE,
        pillarActive = ____exports.PILLAR_ACTIVE,
        pillarDamage = ____exports.PILLAR_DAMAGE,
        pillarTick = __TS__NumberToFixed(____exports.PILLAR_TICK, 1),
        pillarSlowPercent = math.floor(____exports.PILLAR_SLOW * 100 + 0.5)
    },
    palette = {ball = "#50c0f8", text = "#ffffff", accent = "#4db8f5"},
    mirrorPalette = {ball = "#0e6fa0", text = "#e0f2fe", accent = "#7dd3fc"},
    create = function(w, b) return __TS__New(____exports.FreezerAbility, w, b) end,
    drawPortrait = ____exports.drawFreezerPortrait
}
return ____exports
