-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local GRENADE_HALF_HEIGHT
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
--- An upright pineapple grenade centred on (x, y).
function ____exports.drawGrenade(ctx, x, y, scale, lit)
    local h = GRENADE_HALF_HEIGHT * scale
    local w = h * 0.62
    ctx:save()
    ctx:translate(x, y + h * 0.15)
    ctx.fillStyle = lit and "#ef4444" or "#6b7747"
    ctx:beginPath()
    ctx:ellipse(
        0,
        0,
        w,
        h * 0.78,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = "rgba(30,36,18,0.75)"
    ctx.lineWidth = 1
    ctx:beginPath()
    for ____, gx in ipairs({-w * 0.45, 0, w * 0.45}) do
        ctx:moveTo(gx, -h * 0.7)
        ctx:lineTo(gx, h * 0.7)
    end
    for ____, gy in ipairs({-h * 0.35, 0, h * 0.35}) do
        ctx:moveTo(-w * 0.95, gy)
        ctx:lineTo(w * 0.95, gy)
    end
    ctx:stroke()
    ctx.fillStyle = "#3f3f46"
    ctx:fillRect(-w * 0.45, -h * 1.12, w * 0.9, h * 0.36)
    ctx:fillRect(w * 0.3, -h * 1.05, w * 0.35, h * 0.85)
    ctx.strokeStyle = "#a1a1aa"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    ctx:arc(
        -w * 0.7,
        -h * 0.95,
        h * 0.18,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
local FIRST_WAVE_DELAY = 1.5
____exports.WAVE_INTERVAL = 2.6
____exports.MAX_WAVE = 5
--- Grenades orbit the ball at this distance before being released.
local RING_RADIUS = BALL_RADIUS * 1.55
local RING_HOLD = 0.8
local RING_HOLD_SINGLE = 0.5
local FLOOR_DRAG = 6
--- Grenades are lobbed towards the enemy, landing within this spread of it.
local THROW_SPREAD = BALL_RADIUS * 3.2
local MAX_THROW = 300
--- Rough time for a lobbed grenade to come to rest, added to the aim lead.
local SETTLE_TIME = 0.3
local FUSE_MIN = 0.5
local FUSE_MAX = 1.3
____exports.GRENADE_DAMAGE = 5
--- ≈16% of the arena width, matching the source footage's proportions.
____exports.BLAST_RADIUS = BALL_RADIUS * 2.8
GRENADE_HALF_HEIGHT = 15
--- 手榴弹 — on a fixed timer, summons a ring of grenades, then lobs them to
-- where the enemy is heading; they explode a moment later. Every wave carries one more grenade than the
-- last, so it starts slow and ends with carpet bombing. Blasts never hurt
-- the thrower.
____exports.GrenadeAbility = __TS__Class()
local GrenadeAbility = ____exports.GrenadeAbility
GrenadeAbility.name = "GrenadeAbility"
__TS__ClassExtends(GrenadeAbility, Ability)
function GrenadeAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.waves = {}
    self.loose = {}
    self.blasts = {}
    self.timer = FIRST_WAVE_DELAY
    self.waveCount = 0
end
function GrenadeAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.WAVE_INTERVAL
            self:spawnWave()
        end
    end
    self:updateWaves(dt)
    self:updateLoose(dt)
    for ____, b in ipairs(self.blasts) do
        b.age = b.age + dt
    end
    self.blasts = __TS__ArrayFilter(
        self.blasts,
        function(____, b) return b.age < 0.5 end
    )
end
function GrenadeAbility.prototype.spawnWave(self)
    local n = math.min(____exports.MAX_WAVE, self.waveCount + 1)
    self.waveCount = self.waveCount + 1
    local offset = self.world.rng:range(0, math.pi * 2)
    local grenades = {}
    do
        local i = 0
        while i < n do
            grenades[#grenades + 1] = {pos = {x = 0, y = 0}, vel = {x = 0, y = 0}, angle = offset + i / n * math.pi * 2, fuse = math.huge}
            i = i + 1
        end
    end
    local ____self_waves_0 = self.waves
    ____self_waves_0[#____self_waves_0 + 1] = {grenades = grenades, hold = n == 1 and RING_HOLD_SINGLE or RING_HOLD}
    self:placeRing(grenades)
    self.world:sound("place", 0.4, 0.6)
end
function GrenadeAbility.prototype.placeRing(self, grenades)
    local o = self.owner.pos
    for ____, g in ipairs(grenades) do
        g.pos.x = o.x + dm.cos(g.angle) * RING_RADIUS
        g.pos.y = o.y + dm.sin(g.angle) * RING_RADIUS
    end
end
function GrenadeAbility.prototype.updateWaves(self, dt)
    local rng = self.world.rng
    for ____, w in ipairs(self.waves) do
        do
            w.hold = w.hold - dt
            self:placeRing(w.grenades)
            if w.hold > 0 then
                goto __continue15
            end
            for ____, g in ipairs(w.grenades) do
                g.fuse = rng:range(FUSE_MIN, FUSE_MAX)
                local e = predictPosition(self.enemy, g.fuse + SETTLE_TIME, self.world.size)
                local a = rng:range(0, math.pi * 2)
                local spread = math.sqrt(rng:next()) * THROW_SPREAD
                local dx = e.x + dm.cos(a) * spread - g.pos.x
                local dy = e.y + dm.sin(a) * spread - g.pos.y
                local d = dm.hypot(dx, dy)
                if d > MAX_THROW then
                    dx = dx * (MAX_THROW / d)
                    dy = dy * (MAX_THROW / d)
                end
                g.vel = {x = dx * FLOOR_DRAG, y = dy * FLOOR_DRAG}
                local ____self_loose_1 = self.loose
                ____self_loose_1[#____self_loose_1 + 1] = g
            end
            self.world:sound("throw", 0.4, 0.8)
        end
        ::__continue15::
    end
    self.waves = __TS__ArrayFilter(
        self.waves,
        function(____, w) return w.hold > 0 end
    )
end
function GrenadeAbility.prototype.updateLoose(self, dt)
    local s = self.world.size
    local k = dm.exp(-FLOOR_DRAG * dt)
    local kept = {}
    for ____, g in ipairs(self.loose) do
        local ____g_vel_2, ____x_3 = g.vel, "x"
        ____g_vel_2[____x_3] = ____g_vel_2[____x_3] * k
        local ____g_vel_4, ____y_5 = g.vel, "y"
        ____g_vel_4[____y_5] = ____g_vel_4[____y_5] * k
        g.pos.x = clamp(g.pos.x + g.vel.x * dt, 8, s - 8)
        g.pos.y = clamp(g.pos.y + g.vel.y * dt, 8, s - 8)
        g.fuse = g.fuse - dt
        if g.fuse <= 0 then
            self:explode(g.pos)
        else
            kept[#kept + 1] = g
        end
    end
    self.loose = kept
end
function GrenadeAbility.prototype.explode(self, pos)
    local ____self_blasts_6 = self.blasts
    ____self_blasts_6[#____self_blasts_6 + 1] = {pos = {x = pos.x, y = pos.y}, age = 0}
    local fx = self.world.effects
    fx:burst(pos, {
        count = 16,
        color = {"#f4f4f5", "#d4d4d8", "#a1a1aa"},
        shape = "smoke",
        speed = {40, 220},
        size = {7, 15},
        life = {0.5, 0.9},
        endScale = 2.2,
        drag = 3
    })
    fx:burst(pos, {
        count = 8,
        color = {"#fde68a", "#fb923c"},
        shape = "spark",
        speed = {150, 380},
        size = {2, 3.5},
        life = {0.15, 0.3}
    })
    self.world:addShake(2)
    self.world:sound("explosion", 0.55)
    local e = self.enemy
    if not e.alive then
        return
    end
    if distSq(e.pos, pos) < ____exports.BLAST_RADIUS * ____exports.BLAST_RADIUS then
        self.world:damage(e, ____exports.GRENADE_DAMAGE, {kind = "grenade", source = self.owner, at = e.pos})
    end
end
function GrenadeAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, b in ipairs(self.blasts) do
        local t = b.age / 0.5
        ctx.strokeStyle = ("rgba(255,255,255," .. tostring(0.6 * (1 - t))) .. ")"
        ctx.lineWidth = 3 * (1 - t) + 0.5
        ctx:beginPath()
        ctx:arc(
            b.pos.x,
            b.pos.y,
            ____exports.BLAST_RADIUS * (0.35 + 0.65 * t),
            0,
            math.pi * 2
        )
        ctx:stroke()
    end
    local t = self.world.time
    for ____, w in ipairs(self.waves) do
        for ____, g in ipairs(w.grenades) do
            ____exports.drawGrenade(
                ctx,
                g.pos.x,
                g.pos.y,
                1,
                false
            )
        end
    end
    for ____, g in ipairs(self.loose) do
        local blink = g.fuse < 0.45 and dm.sin(t * 40) > 0
        ____exports.drawGrenade(
            ctx,
            g.pos.x,
            g.pos.y,
            1,
            blink
        )
    end
    ctx:restore()
end
function ____exports.drawGrenadePortrait(ctx, cx, cy, r, color)
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    do
        local i = 0
        while i < 4 do
            local a = -math.pi / 2 + i * math.pi / 2 + 0.4
            ____exports.drawGrenade(
                ctx,
                cx + dm.cos(a) * r * 1.65,
                cy + dm.sin(a) * r * 1.65,
                r / 34,
                i == 0
            )
            i = i + 1
        end
    end
end
____exports.grenadeDef = {
    id = "grenade",
    nameEn = "GRENADE",
    ruleValues = {
        waveInterval = ____exports.WAVE_INTERVAL,
        grenadeDamage = ____exports.GRENADE_DAMAGE,
        blastRadii = __TS__NumberToFixed(____exports.BLAST_RADIUS / BALL_RADIUS, 1),
        maxWave = ____exports.MAX_WAVE
    },
    palette = {ball = "#00993c", text = "#ffffff", accent = "#22a356"},
    mirrorPalette = {ball = "#065f46", text = "#d1fae5", accent = "#10b981"},
    create = function(w, b) return __TS__New(____exports.GrenadeAbility, w, b) end,
    drawPortrait = ____exports.drawGrenadePortrait
}
return ____exports
