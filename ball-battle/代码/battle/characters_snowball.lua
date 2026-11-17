-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local orthonormalize, drawSnowRim, drawSnowSurface, MARKS
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local lerp = ____vec.lerp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local BASE_SPEED = ____constants.BASE_SPEED
function orthonormalize(m)
    local ax = m[1]
    local ay = m[2]
    local az = m[3]
    local l = math.sqrt(ax * ax + ay * ay + az * az) or 1
    ax = ax / l
    ay = ay / l
    az = az / l
    local bx = m[4]
    local by = m[5]
    local bz = m[6]
    local d = ax * bx + ay * by + az * bz
    bx = bx - d * ax
    by = by - d * ay
    bz = bz - d * az
    l = math.sqrt(bx * bx + by * by + bz * bz) or 1
    bx = bx / l
    by = by / l
    bz = bz / l
    return {
        ax,
        ay,
        az,
        bx,
        by,
        bz,
        ay * bz - az * by,
        az * bx - ax * bz,
        ax * by - ay * bx
    }
end
function drawSnowRim(ctx, cx, cy, r, m, color)
    ctx:save()
    ctx.fillStyle = color
    ctx.strokeStyle = "rgba(125,170,205,0.55)"
    ctx.lineWidth = math.max(0.8, r * 0.035)
    for ____, p in ipairs(MARKS) do
        do
            if p.kind ~= "clump" then
                goto __continue39
            end
            local z = m[7] * p.x + m[8] * p.y + m[9] * p.z
            if math.abs(z) > 0.32 then
                goto __continue39
            end
            local x = m[1] * p.x + m[2] * p.y + m[3] * p.z
            local y = m[4] * p.x + m[5] * p.y + m[6] * p.z
            local h = math.sqrt(x * x + y * y) or 1
            local bump = r * p.size * 0.75 * (1 - math.abs(z) / 0.32)
            ctx:beginPath()
            ctx:arc(
                cx + x / h * r * 0.97,
                cy + y / h * r * 0.97,
                bump,
                0,
                math.pi * 2
            )
            ctx:fill()
            ctx:stroke()
        end
        ::__continue39::
    end
    ctx:restore()
end
function drawSnowSurface(ctx, cx, cy, r, m)
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r,
        0,
        math.pi * 2
    )
    ctx:clip()
    local shade = ctx:createRadialGradient(
        cx - r * 0.35,
        cy - r * 0.4,
        r * 0.1,
        cx,
        cy,
        r * 1.05
    )
    shade:addColorStop(0, "rgba(255,255,255,0.55)")
    shade:addColorStop(0.6, "rgba(255,255,255,0)")
    shade:addColorStop(1, "rgba(56,120,170,0.38)")
    ctx.fillStyle = shade
    ctx:fillRect(cx - r, cy - r, r * 2, r * 2)
    for ____, p in ipairs(MARKS) do
        do
            local z = m[7] * p.x + m[8] * p.y + m[9] * p.z
            if z <= 0.05 then
                goto __continue44
            end
            local x = m[1] * p.x + m[2] * p.y + m[3] * p.z
            local y = m[4] * p.x + m[5] * p.y + m[6] * p.z
            local px = cx + x * r
            local py = cy + y * r
            local s = r * p.size
            local rot = dm.atan2(y, x)
            local alpha = clamp(z * 2.2, 0, 1)
            if p.kind == "clump" then
                ctx.fillStyle = ("rgba(125,170,215," .. tostring(0.22 * alpha)) .. ")"
                ctx:beginPath()
                ctx:ellipse(
                    px + s * 0.16,
                    py + s * 0.18,
                    s * (0.35 + 0.65 * z),
                    s,
                    rot,
                    0,
                    math.pi * 2
                )
                ctx:fill()
                ctx.fillStyle = ("rgba(255,255,255," .. tostring(alpha)) .. ")"
                ctx:beginPath()
                ctx:ellipse(
                    px - s * 0.06,
                    py - s * 0.08,
                    s * (0.3 + 0.55 * z) * 0.9,
                    s * 0.9,
                    rot,
                    0,
                    math.pi * 2
                )
                ctx:fill()
            else
                ctx.fillStyle = ("rgba(100,140,180," .. tostring(0.55 * alpha)) .. ")"
                ctx:beginPath()
                ctx:ellipse(
                    px,
                    py,
                    s * (0.35 + 0.65 * z),
                    s,
                    rot,
                    0,
                    math.pi * 2
                )
                ctx:fill()
            end
        end
        ::__continue44::
    end
    ctx:restore()
end
--- Size at the start of the fight (× normal ball radius); also the smallest it can shrink to.
____exports.START_SCALE = 0.7
--- Largest size (× normal ball radius).
____exports.MAX_SCALE = 1.8
--- Size gained per unit of distance rolled (× normal radius).
local GROWTH_PER_UNIT = 0.0004
--- Size lost per point of damage taken (× normal radius).
____exports.SHRINK_PER_DAMAGE = 0.03
--- Ram damage at the smallest and at the largest size.
____exports.MIN_RAM_DAMAGE = 4
____exports.MAX_RAM_DAMAGE = 22
--- Minimum gap between two rams on the enemy (s).
____exports.RAM_COOLDOWN = 0.5
--- Retry delay after a ram was blocked (invulnerable target) (s).
local BLOCKED_RETRY = 0.2
local MIN_KNOCK = 120
local MAX_KNOCK = 420
--- Snow track left on the ground (cosmetic).
local TRACK_LIFE = 1.1
local TRACK_SPACING = 0.04
MARKS = (function()
    local n = 46
    local golden = math.pi * (3 - math.sqrt(5))
    local out = {}
    do
        local i = 0
        while i < n do
            local z = 1 - 2 * (i + 0.5) / n
            local rr = math.sqrt(1 - z * z)
            local a = i * golden
            local clump = i % 3 ~= 1
            out[#out + 1] = {
                x = dm.cos(a) * rr,
                y = dm.sin(a) * rr,
                z = z,
                size = clump and 0.16 + i * 7 % 5 * 0.025 or 0.05 + i * 3 % 4 * 0.012,
                kind = clump and "clump" or "speck"
            }
            i = i + 1
        end
    end
    return out
end)()
--- 雪球 SNOWBALL — starts small and gathers snow as it rolls, up to almost
-- twice the normal size. Ramming the enemy hurts more the bigger it is, but
-- every hit it takes knocks snow off and shrinks it again: a race between
-- growing and being whittled down.
____exports.SnowballAbility = __TS__Class()
local SnowballAbility = ____exports.SnowballAbility
SnowballAbility.name = "SnowballAbility"
__TS__ClassExtends(SnowballAbility, Ability)
function SnowballAbility.prototype.____constructor(self, ...)
    local args = {...}
    Ability.prototype.____constructor(self, ...)
    self.scale = ____exports.START_SCALE
    self.nextRam = 0
    self.wasMax = false
    self.rot = {
        1,
        0,
        0,
        0,
        1,
        0,
        0,
        0,
        1
    }
    self.track = {}
    self.trackTimer = 0
    self.orthoCounter = 0
    self:applySize()
end
function SnowballAbility.prototype.applySize(self)
    local o = self.owner
    o.radius = BALL_RADIUS * self.scale
    o.mass = self.scale * self.scale
    local s = self.world.size
    o.pos.x = clamp(o.pos.x, o.radius, s - o.radius)
    o.pos.y = clamp(o.pos.y, o.radius, s - o.radius)
end
function SnowballAbility.prototype.update(self, dt)
    local o = self.owner
    local speed = dm.hypot(o.vel.x, o.vel.y)
    local rolling = self.world.combatActive and o.movable and o.attachedTo == nil
    if rolling and self.scale < ____exports.MAX_SCALE then
        self.scale = math.min(____exports.MAX_SCALE, self.scale + speed * dt * GROWTH_PER_UNIT)
        self:applySize()
        if self.scale >= ____exports.MAX_SCALE and not self.wasMax then
            self:reachedMax()
        end
    end
    if self.scale < ____exports.MAX_SCALE then
        self.wasMax = false
    end
    if rolling then
        self:roll(dt, speed)
    end
end
function SnowballAbility.prototype.reachedMax(self)
    self.wasMax = true
    local o = self.owner
    self.world.effects:burst(o.pos, {
        count = 1,
        color = "#e0f2fe",
        shape = "ring",
        speed = {0, 0},
        size = {o.radius, o.radius},
        life = {0.45, 0.45},
        endScale = 1.6
    })
    self.world.effects:burst(o.pos, {
        count = 14,
        color = {"#ffffff", "#e0f2fe", "#7dd3fc"},
        shape = "spark",
        speed = {100, 260},
        size = {1.5, 3},
        life = {0.25, 0.5},
        jitter = o.radius * 0.6
    })
    self.world:sound("place", 0.5, 0.7)
end
function SnowballAbility.prototype.roll(self, dt, speed)
    if self.world.headless then
        return
    end
    local o = self.owner
    if speed > 0.000001 then
        local angle = speed * dt / o.radius
        local nx = -o.vel.y / speed
        local ny = o.vel.x / speed
        self:rotate(nx, ny, angle)
    end
    self.trackTimer = self.trackTimer - dt
    if self.trackTimer <= 0 then
        self.trackTimer = TRACK_SPACING
        local ____self_track_0 = self.track
        ____self_track_0[#____self_track_0 + 1] = {x = o.pos.x, y = o.pos.y, r = o.radius, t = self.world.time}
    end
    local now = self.world.time
    while #self.track > 0 and now - self.track[1].t > TRACK_LIFE do
        table.remove(self.track, 1)
    end
end
function SnowballAbility.prototype.rotate(self, nx, ny, angle)
    local c = dm.cos(angle)
    local s = dm.sin(angle)
    local t = 1 - c
    local r00 = c + t * nx * nx
    local r01 = t * nx * ny
    local r02 = s * ny
    local r10 = t * nx * ny
    local r11 = c + t * ny * ny
    local r12 = -s * nx
    local r20 = -s * ny
    local r21 = s * nx
    local r22 = c
    local m = self.rot
    local out = {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
    }
    do
        local j = 0
        while j < 3 do
            local a = m[j + 1]
            local b = m[3 + j + 1]
            local d = m[6 + j + 1]
            out[j + 1] = r00 * a + r01 * b + r02 * d
            out[3 + j + 1] = r10 * a + r11 * b + r12 * d
            out[6 + j + 1] = r20 * a + r21 * b + r22 * d
            j = j + 1
        end
    end
    self.rot = out
    local ____self_1, ____orthoCounter_2 = self, "orthoCounter"
    local ____self_orthoCounter_3 = ____self_1[____orthoCounter_2] + 1
    ____self_1[____orthoCounter_2] = ____self_orthoCounter_3
    if ____self_orthoCounter_3 >= 60 then
        self.orthoCounter = 0
        self.rot = orthonormalize(self.rot)
    end
end
function SnowballAbility.prototype.onBallContact(self, c)
    local now = self.world.time
    if c.other ~= self.enemy or not self.world.combatActive or self.owner.disarmed or now < self.nextRam then
        return
    end
    local g = self.growth
    local knock = lerp(MIN_KNOCK, MAX_KNOCK, g)
    local dealt = self.world:damage(
        c.other,
        math.floor(lerp(____exports.MIN_RAM_DAMAGE, ____exports.MAX_RAM_DAMAGE, g) + 0.5),
        {
            kind = "snowRoll",
            source = self.owner,
            at = c.point,
            knock = {x = c.normal.x * knock, y = c.normal.y * knock},
            shake = 1 + 4 * g
        }
    )
    self.nextRam = now + (dealt > 0 and ____exports.RAM_COOLDOWN or BLOCKED_RETRY)
    if dealt <= 0 then
        return
    end
    self.world.effects:burst(
        c.point,
        {
            count = 4 + math.floor(10 * g + 0.5),
            color = {"#ffffff", "#f0f9ff", "#e0f2fe"},
            shape = "smoke",
            speed = {30, 120 + 120 * g},
            size = {4, 7 + 6 * g},
            life = {0.35, 0.8},
            endScale = 2,
            drag = 2.5
        }
    )
end
function SnowballAbility.prototype.onOwnerDamaged(self, amount, opts)
    local before = self.scale
    self.scale = math.max(____exports.START_SCALE, self.scale - amount * ____exports.SHRINK_PER_DAMAGE)
    self:applySize()
    local lost = before - self.scale
    if lost <= 0 then
        return
    end
    local o = self.owner
    local at = opts.at or o.pos
    local dir = self.world.effects:random() * math.pi * 2
    if opts.at then
        dir = dm.atan2(o.pos.y - at.y, o.pos.x - at.x) + math.pi
    end
    local chunks = math.min(
        26,
        3 + math.floor(lost * 90 + 0.5)
    )
    self.world.effects:burst(at, {
        count = chunks,
        color = {"#ffffff", "#f0f9ff", "#dbeafe"},
        speed = {90, 260},
        direction = dir,
        spread = 1.4,
        size = {2.5, 5.5},
        life = {0.4, 0.8},
        gravity = 380,
        drag = 1.6
    })
    self.world.effects:burst(
        at,
        {
            count = math.ceil(chunks / 3),
            color = {"#bae6fd", "#e0f2fe"},
            shape = "shard",
            speed = {120, 300},
            direction = dir,
            spread = 1.2,
            size = {2, 4},
            life = {0.3, 0.6},
            gravity = 300
        }
    )
    self.world.effects:burst(at, {
        count = 3,
        color = "#ffffff",
        shape = "smoke",
        speed = {20, 70},
        size = {6, 10},
        life = {0.4, 0.7},
        endScale = 1.8
    })
end
function SnowballAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.track < 2 then
        return
    end
    local now = self.world.time
    local track = self.track
    ctx:save()
    ctx.lineCap = "butt"
    do
        local i = 1
        while i < #track do
            do
                local p = track[i]
                local q = track[i + 1]
                if math.abs(p.x - q.x) + math.abs(p.y - q.y) > 60 then
                    goto __continue31
                end
                local life = 1 - (now - q.t) / TRACK_LIFE
                if life <= 0 then
                    goto __continue31
                end
                ctx.strokeStyle = ("rgba(226,240,252," .. tostring(0.13 * life * fade)) .. ")"
                ctx.lineWidth = q.r * 0.9
                ctx:beginPath()
                ctx:moveTo(p.x, p.y)
                ctx:lineTo(q.x, q.y)
                ctx:stroke()
            end
            ::__continue31::
            i = i + 1
        end
    end
    ctx:restore()
end
function SnowballAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    drawSnowRim(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        self.rot,
        o.color
    )
end
function SnowballAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    drawSnowSurface(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        self.rot
    )
end
__TS__SetDescriptor(
    SnowballAbility.prototype,
    "growth",
    {get = function(self)
        return (self.scale - ____exports.START_SCALE) / (____exports.MAX_SCALE - ____exports.START_SCALE)
    end},
    true
)
function ____exports.drawSnowballPortrait(ctx, cx, cy, r, color)
    local x = cx + r * 0.35
    local y = cy - r * 0.25
    local br = r * 1.1
    ctx:save()
    ctx.lineCap = "round"
    local steps = 14
    do
        local i = 0
        while i < steps do
            local t0 = i / steps
            local t1 = (i + 1) / steps
            local function px(t)
                return cx - r * 2.3 + (x - (cx - r * 2.3)) * t
            end
            local function py(t)
                return cy + r * 2.1 + (y - (cy + r * 2.1)) * t - dm.sin(t * math.pi) * r * 0.5
            end
            ctx.strokeStyle = ("rgba(240,249,255," .. tostring(0.15 + 0.35 * t1)) .. ")"
            ctx.lineWidth = br * (0.35 + 0.75 * t1)
            ctx:beginPath()
            ctx:moveTo(
                px(t0),
                py(t0)
            )
            ctx:lineTo(
                px(t1),
                py(t1)
            )
            ctx:stroke()
            i = i + 1
        end
    end
    ctx:restore()
    ctx.fillStyle = "#ffffff"
    local bits = {{1.75, -1.25, 0.1}, {2.05, -0.7, 0.07}, {1.5, -1.75, 0.06}}
    for ____, ____value in ipairs(bits) do
        local bx = ____value[1]
        local by = ____value[2]
        local bs = ____value[3]
        ctx:beginPath()
        ctx:arc(
            cx + bx * r,
            cy + by * r,
            bs * r,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    local tilt = orthonormalize({
        0.9,
        -0.3,
        0.3,
        0.35,
        0.9,
        -0.25,
        -0.2,
        0.3,
        0.93
    })
    drawSnowRim(
        ctx,
        x,
        y,
        br,
        tilt,
        color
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
    drawSnowSurface(
        ctx,
        x,
        y,
        br,
        tilt
    )
end
local function pct(v)
    return math.floor(v * 100 + 0.5)
end
____exports.snowballDef = {
    id = "snowball",
    nameEn = "SNOWBALL",
    ruleValues = {
        startSize = pct(____exports.START_SCALE),
        maxSize = pct(____exports.MAX_SCALE),
        growTime = math.floor((____exports.MAX_SCALE - ____exports.START_SCALE) / (GROWTH_PER_UNIT * BASE_SPEED) + 0.5),
        minDamage = ____exports.MIN_RAM_DAMAGE,
        maxDamage = ____exports.MAX_RAM_DAMAGE,
        ramCooldown = ____exports.RAM_COOLDOWN,
        shrinkPerDamage = pct(____exports.SHRINK_PER_DAMAGE)
    },
    palette = {ball = "#e0f2fe", text = "#0c4a6e", accent = "#bae6fd"},
    mirrorPalette = {ball = "#7dd3fc", text = "#082f49", accent = "#38bdf8"},
    create = function(w, b) return __TS__New(____exports.SnowballAbility, w, b) end,
    drawPortrait = ____exports.drawSnowballPortrait
}
return ____exports
