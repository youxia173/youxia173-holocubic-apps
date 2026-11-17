-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawFins, drawSpikes, drawPufferBody, SPIKE_COUNT
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local cube = ____vec.cube
local damp = ____vec.damp
local lerpAngle = ____vec.lerpAngle
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function drawFins(ctx, cx, cy, size, r, facing, flap, puff)
    local back = facing + math.pi
    local cos = dm.cos(back)
    local sin = dm.sin(back)
    ctx:save()
    ctx.lineJoin = "round"
    ctx.fillStyle = "#e8a93a"
    ctx.strokeStyle = "#8a5a12"
    ctx.lineWidth = math.max(1, size * 0.05)
    local wag = dm.sin(flap * 0.7) * 0.25
    local base = r * 0.82
    local tl = size * (0.75 - 0.15 * puff)
    local tw = size * 0.55
    local ta = back + wag
    local tx = cx + cos * base
    local ty = cy + sin * base
    local ux = dm.cos(ta)
    local uy = dm.sin(ta)
    ctx:beginPath()
    ctx:moveTo(tx - uy * size * 0.12, ty + ux * size * 0.12)
    ctx:lineTo(tx + ux * tl - uy * tw, ty + uy * tl + ux * tw)
    ctx:quadraticCurveTo(tx + ux * tl * 0.7, ty + uy * tl * 0.7, tx + ux * tl + uy * tw, ty + uy * tl - ux * tw)
    ctx:lineTo(tx + uy * size * 0.12, ty - ux * size * 0.12)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    for ____, side in ipairs({-1, 1}) do
        local a = facing + side * (1.75 + dm.sin(flap + side) * 0.18)
        local fx = cx + dm.cos(a) * r * 0.9
        local fy = cy + dm.sin(a) * r * 0.9
        local fa = a + side * 0.6
        local fl = size * 0.42
        ctx:beginPath()
        ctx:ellipse(
            fx + dm.cos(fa) * fl * 0.4,
            fy + dm.sin(fa) * fl * 0.4,
            fl * 0.55,
            fl * 0.28,
            fa,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:stroke()
    end
    ctx:restore()
end
function drawSpikes(ctx, cx, cy, r, rot, len, flash, sharp)
    local tip = r * (1 + len)
    local base = r * 0.93
    local half = math.pi / SPIKE_COUNT * (sharp and 0.42 or 0.55)
    ctx:save()
    ctx:beginPath()
    do
        local i = 0
        while i < SPIKE_COUNT do
            local a = rot + (i + 0.5) / SPIKE_COUNT * math.pi * 2
            ctx:moveTo(
                cx + dm.cos(a - half) * base,
                cy + dm.sin(a - half) * base
            )
            ctx:lineTo(
                cx + dm.cos(a) * tip,
                cy + dm.sin(a) * tip
            )
            ctx:lineTo(
                cx + dm.cos(a + half) * base,
                cy + dm.sin(a + half) * base
            )
            ctx:closePath()
            i = i + 1
        end
    end
    local function c(v)
        return math.floor(v + (255 - v) * flash + 0.5)
    end
    ctx.fillStyle = sharp and ((((("rgb(" .. tostring(c(255))) .. ",") .. tostring(c(243))) .. ",") .. tostring(c(196))) .. ")" or "#c9b98a"
    ctx:fill()
    ctx.strokeStyle = sharp and "#8a5a12" or "#7c6f4f"
    ctx.lineWidth = math.max(0.8, r * 0.025)
    ctx:stroke()
    ctx:restore()
end
function drawPufferBody(ctx, cx, cy, r, facing, puff)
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
    local fx = dm.cos(facing)
    local fy = dm.sin(facing)
    local g = ctx:createLinearGradient(cx - fx * r, cy - fy * r, cx + fx * r, cy + fy * r)
    g:addColorStop(0, "rgba(138,90,18,0.35)")
    g:addColorStop(0.55, "rgba(255,255,255,0)")
    g:addColorStop(1, "rgba(255,250,225,0.45)")
    ctx.fillStyle = g
    ctx:fillRect(cx - r, cy - r, r * 2, r * 2)
    ctx.fillStyle = "rgba(122,79,14,0.55)"
    local spots = {
        {2.6, 0.72, 0.09},
        {3.3, 0.55, 0.075},
        {3.9, 0.74, 0.085},
        {2.2, 0.45, 0.06},
        {4.4, 0.45, 0.065},
        {3, 0.86, 0.06},
        {3.6, 0.88, 0.055}
    }
    for ____, ____value in ipairs(spots) do
        local a = ____value[1]
        local d = ____value[2]
        local s = ____value[3]
        local sa = facing + a
        ctx:beginPath()
        ctx:arc(
            cx + dm.cos(sa) * r * d,
            cy + dm.sin(sa) * r * d,
            r * s * (1 - 0.25 * puff),
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    local hl = ctx:createRadialGradient(
        cx - r * 0.35,
        cy - r * 0.4,
        r * 0.05,
        cx - r * 0.35,
        cy - r * 0.4,
        r * 0.7
    )
    hl:addColorStop(0, "rgba(255,255,255,0.35)")
    hl:addColorStop(1, "rgba(255,255,255,0)")
    ctx.fillStyle = hl
    ctx:fillRect(cx - r, cy - r, r * 2, r * 2)
    ctx:restore()
    local size = r / (1 + 0.45 * puff)
    local er = size * 0.2
    for ____, side in ipairs({-1, 1}) do
        local a = facing + side * (0.62 - 0.12 * puff)
        local ex = cx + dm.cos(a) * r * 0.8
        local ey = cy + dm.sin(a) * r * 0.8
        ctx.fillStyle = "#ffffff"
        ctx.strokeStyle = "#7a4f0e"
        ctx.lineWidth = math.max(1, size * 0.04)
        ctx:beginPath()
        ctx:arc(
            ex,
            ey,
            er,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:stroke()
        ctx.fillStyle = "#111111"
        ctx:beginPath()
        ctx:arc(
            ex + fx * er * 0.3,
            ey + fy * er * 0.3,
            er * (0.55 - 0.15 * math.min(1, puff)),
            0,
            math.pi * 2
        )
        ctx:fill()
        if puff > 0.3 then
            local bx = ex - dm.cos(a) * er * 1.25
            local by = ey - dm.sin(a) * er * 1.25
            local ta = a + side * math.pi / 2
            ctx.strokeStyle = ("rgba(80,50,8," .. tostring(clamp((puff - 0.3) * 2, 0, 1))) .. ")"
            ctx.lineWidth = math.max(1.2, size * 0.07)
            ctx.lineCap = "round"
            ctx:beginPath()
            ctx:moveTo(
                bx - dm.cos(ta) * er + fx * er * 0.4,
                by - dm.sin(ta) * er + fy * er * 0.4
            )
            ctx:lineTo(
                bx + dm.cos(ta) * er * 0.6 - fx * er * 0.2,
                by + dm.sin(ta) * er * 0.6 - fy * er * 0.2
            )
            ctx:stroke()
        end
    end
    local mx = cx + fx * r * 0.95
    local my = cy + fy * r * 0.95
    ctx.fillStyle = "#e8737a"
    ctx.strokeStyle = "#7a2e33"
    ctx.lineWidth = math.max(1, size * 0.04)
    ctx:beginPath()
    ctx:ellipse(
        mx,
        my,
        size * (0.09 + 0.04 * puff),
        size * (0.13 + 0.05 * puff),
        facing,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
end
--- Seconds from the start of one puff to the start of the next (while nothing blocks it).
____exports.PUFF_PERIOD = 4.5
--- First puff after the fight starts (s).
local FIRST_PUFF = 1.6
--- Time to blow up to full size (s).
local INFLATE_TIME = 0.22
--- Time held at full size (s).
____exports.HOLD_TIME = 1.8
--- Time to let the air out again (s).
____exports.DEFLATE_TIME = 1.2
--- Radius multiplier when fully puffed.
____exports.PUFF_SCALE = 2
--- Mass multiplier when fully puffed.
____exports.PUFF_MASS = 3
____exports.SPIKE_DAMAGE = 17
--- Minimum gap between two spike hits on the enemy (s).
____exports.HIT_COOLDOWN = 0.6
--- Retry delay after a hit was blocked (invulnerable target) (s).
local BLOCKED_RETRY = 0.2
local SPIKE_KNOCK = 520
--- Spikes hurt while the puff is at least this far along (0 = normal size, 1 = fully puffed).
local SPIKE_ACTIVE = 0.5
--- Spike tips reach this far beyond the body (× current radius) when fully puffed.
local SPIKE_LENGTH = 0.26
SPIKE_COUNT = 22
--- Overshoot of the inflate "pop" (ease-out-back constant).
local POP_OVERSHOOT = 1.4
local function easeOutBack(u)
    return 1 + (POP_OVERSHOOT + 1) * cube(u - 1) + POP_OVERSHOOT * sq(u - 1)
end
local function smoothstep(u)
    return u * u * (3 - 2 * u)
end
--- 河豚 PUFFERFISH — swims around harmlessly, then every few seconds gulps
-- water and pops up to twice its size, bristling with spikes. While puffed
-- it is heavier and every touch spikes the enemy and flings it away; after
-- a short hold it slowly lets the air out again.
____exports.PufferAbility = __TS__Class()
local PufferAbility = ____exports.PufferAbility
PufferAbility.name = "PufferAbility"
__TS__ClassExtends(PufferAbility, Ability)
function PufferAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.phase = "calm"
    self.timer = FIRST_PUFF
    self.scale = 1
    self.nextHit = 0
    self.facing = 0
    self.flap = 0
    self.lastHitAt = -math.huge
end
function PufferAbility.prototype.prePhysics(self, dt)
    local o = self.owner
    self.timer = self.timer - dt
    repeat
        local ____switch5 = self.phase
        local ____cond5 = ____switch5 == "calm"
        if ____cond5 then
            if not self.world.combatActive then
                self.timer = math.max(self.timer, FIRST_PUFF)
            end
            if self.timer <= 0 and not o.disarmed and not self.held then
                self:startPuff()
            elseif self.timer < 0 then
                self.timer = 0
            end
            break
        end
        ____cond5 = ____cond5 or ____switch5 == "inflate"
        if ____cond5 then
            if self.timer <= 0 then
                self.phase = "hold"
                self.timer = self.timer + ____exports.HOLD_TIME
            end
            break
        end
        ____cond5 = ____cond5 or ____switch5 == "hold"
        if ____cond5 then
            if self.timer <= 0 then
                self.phase = "deflate"
                self.timer = self.timer + ____exports.DEFLATE_TIME
                self.world:sound("whoosh", 0.35, 1.6)
            end
            break
        end
        ____cond5 = ____cond5 or ____switch5 == "deflate"
        if ____cond5 then
            if self.timer <= 0 then
                self.phase = "calm"
                self.timer = self.timer + (____exports.PUFF_PERIOD - INFLATE_TIME - ____exports.HOLD_TIME - ____exports.DEFLATE_TIME)
            end
            break
        end
    until true
    self:applySize()
end
function PufferAbility.prototype.startPuff(self)
    local o = self.owner
    self.phase = "inflate"
    self.timer = INFLATE_TIME
    local e = self.world.effects
    e:burst(o.pos, {
        count = 1,
        color = "#fff7d6",
        shape = "ring",
        speed = {0, 0},
        size = {o.radius, o.radius},
        life = {0.35, 0.35},
        endScale = ____exports.PUFF_SCALE + 0.6
    })
    e:burst(o.pos, {
        count = 14,
        color = {"#e0f2fe", "#ffffff", "#bae6fd"},
        speed = {140, 320},
        size = {1.5, 3.5},
        life = {0.25, 0.5},
        jitter = o.radius * 0.5
    })
    self.world:sound("whoosh", 0.7, 0.55)
    self.world:sound("spike", 0.45, 0.8)
end
function PufferAbility.prototype.applySize(self)
    local o = self.owner
    local s = 1
    if self.phase == "inflate" then
        s = 1 + (____exports.PUFF_SCALE - 1) * easeOutBack(clamp(1 - self.timer / INFLATE_TIME, 0, 1))
    elseif self.phase == "hold" then
        s = ____exports.PUFF_SCALE
    elseif self.phase == "deflate" then
        s = ____exports.PUFF_SCALE - (____exports.PUFF_SCALE - 1) * smoothstep(clamp(1 - self.timer / ____exports.DEFLATE_TIME, 0, 1))
    end
    self.scale = s
    o.radius = BALL_RADIUS * s
    o.mass = 1 + (____exports.PUFF_MASS - 1) * clamp(self.puff, 0, 1)
    local size = self.world.size
    o.pos.x = clamp(o.pos.x, o.radius, size - o.radius)
    o.pos.y = clamp(o.pos.y, o.radius, size - o.radius)
end
function PufferAbility.prototype.update(self, dt)
    local o = self.owner
    if o.vel.x ~= 0 or o.vel.y ~= 0 then
        self.facing = lerpAngle(
            self.facing,
            dm.atan2(o.vel.y, o.vel.x),
            damp(7, dt)
        )
    end
    self.flap = self.flap + dt * (self.phase == "calm" and 14 or 26)
    if self.phase == "deflate" then
        self:bubbles()
    end
    self:spikeEnemy()
end
function PufferAbility.prototype.spikeEnemy(self)
    local o = self.owner
    local e = self.enemy
    local now = self.world.time
    if not self.world.combatActive or not e.alive or o.disarmed or now < self.nextHit then
        return
    end
    if self.puff < SPIKE_ACTIVE then
        return
    end
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local reach = o.radius * (1 + SPIKE_LENGTH * 0.6) + e.radius
    if dx * dx + dy * dy > reach * reach then
        return
    end
    local d = dm.hypot(dx, dy)
    local nx = d > 0.000001 and dx / d or dm.cos(self.facing)
    local ny = d > 0.000001 and dy / d or dm.sin(self.facing)
    local at = {x = o.pos.x + nx * o.radius, y = o.pos.y + ny * o.radius}
    local dealt = self.world:damage(e, ____exports.SPIKE_DAMAGE, {
        kind = "puffer",
        source = o,
        at = at,
        knock = {x = nx * SPIKE_KNOCK, y = ny * SPIKE_KNOCK},
        shake = 3
    })
    self.nextHit = now + (dealt > 0 and ____exports.HIT_COOLDOWN or BLOCKED_RETRY)
    if dealt <= 0 then
        return
    end
    self.lastHitAt = now
    self.world.effects:burst(
        at,
        {
            count = 8,
            color = {"#fff3c4", "#f6d365", "#ffffff"},
            shape = "shard",
            direction = dm.atan2(ny, nx),
            spread = 0.9,
            speed = {160, 380},
            size = {2, 4},
            life = {0.2, 0.45}
        }
    )
end
function PufferAbility.prototype.bubbles(self)
    local fx = self.world.effects
    if not fx.enabled or fx:random() > 0.25 then
        return
    end
    local o = self.owner
    local mouth = {
        x = o.pos.x + dm.cos(self.facing) * o.radius,
        y = o.pos.y + dm.sin(self.facing) * o.radius
    }
    fx:burst(mouth, {
        count = 1,
        color = {"#e0f2fe", "#ffffff"},
        shape = "ring",
        speed = {30, 90},
        direction = self.facing,
        spread = 0.6,
        size = {2, 4.5},
        life = {0.4, 0.7},
        endScale = 1.6,
        front = false
    })
end
function PufferAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local r = o.radius * o.drawScale
    local p = clamp(self.puff, 0, 1.15)
    local armed = not o.disarmed
    local flash = clamp(1 - (self.world.time - self.lastHitAt) / 0.25, 0, 1)
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * fade
    drawFins(
        ctx,
        o.pos.x,
        o.pos.y,
        r / (1 + 0.45 * p),
        r,
        self.facing,
        self.flap,
        p
    )
    local len = armed and 0.06 + (SPIKE_LENGTH - 0.06) * p or 0.06 + 0.04 * p
    drawSpikes(
        ctx,
        o.pos.x,
        o.pos.y,
        r,
        self.facing,
        len,
        armed and flash or 0,
        armed
    )
    ctx:restore()
end
function PufferAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local r = o.radius * o.drawScale
    drawPufferBody(
        ctx,
        o.pos.x,
        o.pos.y,
        r,
        self.facing,
        clamp(self.puff, 0, 1.15)
    )
end
__TS__SetDescriptor(
    PufferAbility.prototype,
    "puff",
    {get = function(self)
        return (self.scale - 1) / (____exports.PUFF_SCALE - 1)
    end},
    true
)
__TS__SetDescriptor(
    PufferAbility.prototype,
    "held",
    {get = function(self)
        local o = self.owner
        return o.pinned or o.attachedTo ~= nil or o.rooted
    end},
    true
)
function ____exports.drawPufferPortrait(ctx, cx, cy, r, color)
    local facing = -0.35
    local br = r * 1.15
    local x = cx - r * 0.1
    local y = cy + r * 0.1
    ctx:save()
    ctx.strokeStyle = "rgba(224,242,254,0.9)"
    ctx.lineWidth = 1.5
    local bubbles = {{1.75, -0.95, 0.12}, {2.1, -1.45, 0.08}, {1.6, -1.75, 0.06}}
    for ____, ____value in ipairs(bubbles) do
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
        ctx:stroke()
    end
    ctx:restore()
    drawFins(
        ctx,
        x,
        y,
        r * 0.8,
        br,
        facing,
        0.6,
        1
    )
    drawSpikes(
        ctx,
        x,
        y,
        br,
        facing,
        SPIKE_LENGTH,
        0,
        true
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
    drawPufferBody(
        ctx,
        x,
        y,
        br,
        facing,
        1
    )
end
____exports.pufferDef = {
    id = "puffer",
    nameEn = "PUFFERFISH",
    ruleValues = {
        puffPeriod = ____exports.PUFF_PERIOD,
        puffScale = ____exports.PUFF_SCALE,
        spikeDamage = ____exports.SPIKE_DAMAGE,
        hitCooldown = ____exports.HIT_COOLDOWN,
        holdTime = ____exports.HOLD_TIME,
        deflateTime = ____exports.DEFLATE_TIME,
        puffMass = ____exports.PUFF_MASS
    },
    palette = {ball = "#f2c94c", text = "#3b2f00", accent = "#f6d365"},
    mirrorPalette = {ball = "#a16207", text = "#fef9c3", accent = "#facc15"},
    create = function(w, b) return __TS__New(____exports.PufferAbility, w, b) end,
    drawPortrait = ____exports.drawPufferPortrait
}
return ____exports
