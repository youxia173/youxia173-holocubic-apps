-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local inward, drawShockwave, drawSumoBody, drawShoveTrail, drawCrack, STOMP_REACH, CRACK_LIFE
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local lerp = ____vec.lerp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function inward(wall)
    repeat
        local ____switch3 = wall
        local ____cond3 = ____switch3 == "left"
        if ____cond3 then
            return {x = 1, y = 0}
        end
        ____cond3 = ____cond3 or ____switch3 == "right"
        if ____cond3 then
            return {x = -1, y = 0}
        end
        ____cond3 = ____cond3 or ____switch3 == "top"
        if ____cond3 then
            return {x = 0, y = 1}
        end
        ____cond3 = ____cond3 or ____switch3 == "bottom"
        if ____cond3 then
            return {x = 0, y = -1}
        end
    until true
end
function drawShockwave(ctx, pos, u, fade)
    local r = lerp(BALL_RADIUS * 1.1, STOMP_REACH, 1 - (1 - u) * (1 - u))
    local a = fade * (1 - u)
    ctx:save()
    ctx.strokeStyle = ("rgba(253,230,138," .. tostring(0.85 * a)) .. ")"
    ctx.lineWidth = 3 + 7 * (1 - u)
    ctx:beginPath()
    ctx:arc(
        pos.x,
        pos.y,
        r,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.strokeStyle = ("rgba(245,158,11," .. tostring(0.6 * a)) .. ")"
    ctx.lineWidth = 2
    ctx:beginPath()
    ctx:arc(
        pos.x,
        pos.y,
        r * 0.78,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.strokeStyle = ("rgba(168,162,158," .. tostring(0.8 * a)) .. ")"
    ctx.lineWidth = 2
    ctx:beginPath()
    do
        local i = 0
        while i < 10 do
            local ang = i / 10 * math.pi * 2 + 0.3
            local r0 = BALL_RADIUS * 1.05
            local r1 = r0 + (r - r0) * (0.35 + 0.15 * (i % 3))
            ctx:moveTo(
                pos.x + dm.cos(ang) * r0,
                pos.y + dm.sin(ang) * r0
            )
            ctx:lineTo(
                pos.x + dm.cos(ang + 0.08) * (r0 + r1) * 0.5,
                pos.y + dm.sin(ang + 0.08) * (r0 + r1) * 0.5
            )
            ctx:lineTo(
                pos.x + dm.cos(ang - 0.04) * r1,
                pos.y + dm.sin(ang - 0.04) * r1
            )
            i = i + 1
        end
    end
    ctx:stroke()
    ctx:restore()
end
function drawSumoBody(ctx, x, y, r, punch)
    ctx:save()
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:clip()
    local top = y + r * (0.42 - 0.04 * punch)
    ctx.fillStyle = "#1e293b"
    ctx:fillRect(x - r, top, r * 2, r * 0.3)
    ctx.fillStyle = "#334155"
    ctx:fillRect(x - r, top, r * 2, r * 0.07)
    ctx.fillStyle = "#1e293b"
    ctx:beginPath()
    ctx:moveTo(x - r * 0.2, top + r * 0.28)
    ctx:lineTo(x + r * 0.2, top + r * 0.28)
    ctx:lineTo(x + r * 0.16, y + r)
    ctx:lineTo(x - r * 0.16, y + r)
    ctx:closePath()
    ctx:fill()
    ctx.strokeStyle = "#f59e0b"
    ctx.lineWidth = math.max(1, r * 0.04)
    ctx:beginPath()
    for ____, dx in ipairs({-0.1, 0, 0.1}) do
        ctx:moveTo(x + r * dx, top + r * 0.3)
        ctx:lineTo(x + r * dx, y + r)
    end
    ctx:stroke()
    ctx:restore()
    ctx.fillStyle = "#111827"
    ctx:beginPath()
    ctx:ellipse(
        x,
        y - r * 0.93,
        r * 0.24,
        r * 0.15,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:beginPath()
    ctx:ellipse(
        x,
        y - r * 1.1,
        r * 0.13,
        r * 0.17,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = "#f8fafc"
    ctx.lineWidth = math.max(1, r * 0.05)
    ctx:beginPath()
    ctx:moveTo(x - r * 0.12, y - r * 1)
    ctx:lineTo(x + r * 0.12, y - r * 1)
    ctx:stroke()
    ctx:restore()
end
--- An open palm (tsuppari) at (x, y), fingers pointing along `angle`.
function ____exports.drawPalm(ctx, x, y, angle, size)
    local L = size
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    ctx.strokeStyle = "#7c2d12"
    ctx.lineWidth = math.max(1, L * 0.045)
    ctx.fillStyle = "#f5d0a9"
    ctx:beginPath()
    ctx:ellipse(
        0,
        0,
        L * 0.3,
        L * 0.36,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    do
        local i = 0
        while i < 4 do
            local fy = (i - 1.5) * L * 0.17
            local len = L * ((i == 0 or i == 3) and 0.3 or 0.36)
            ctx:beginPath()
            ctx:ellipse(
                L * 0.28 + len * 0.5,
                fy,
                len * 0.55,
                L * 0.08,
                0,
                0,
                math.pi * 2
            )
            ctx:fill()
            ctx:stroke()
            i = i + 1
        end
    end
    ctx:beginPath()
    ctx:ellipse(
        L * 0.12,
        -L * 0.38,
        L * 0.2,
        L * 0.08,
        -0.7,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = "rgba(254,243,199,0.85)"
    ctx.lineWidth = math.max(1, L * 0.05)
    ctx:beginPath()
    for ____, a in ipairs({-0.55, 0, 0.55}) do
        ctx:moveTo(
            L * 0.82 + dm.cos(a) * L * 0.12,
            dm.sin(a) * L * 0.5
        )
        ctx:lineTo(
            L * 0.82 + dm.cos(a) * L * 0.34,
            dm.sin(a) * L * 0.7
        )
    end
    ctx:stroke()
    ctx:restore()
end
function drawShoveTrail(ctx, e, alpha)
    local sp = dm.hypot(e.vel.x, e.vel.y)
    if sp < 1 then
        return
    end
    local dx = e.vel.x / sp
    local dy = e.vel.y / sp
    local px = -dy
    local py = dx
    local r = e.radius
    ctx:save()
    ctx.lineCap = "round"
    ctx.lineWidth = 3
    for ____, off in ipairs({-0.7, -0.25, 0.25, 0.7}) do
        local sx = e.pos.x + px * off * r - dx * r * 0.5
        local sy = e.pos.y + py * off * r - dy * r * 0.5
        local L = r * (1 + 1.4 * alpha) * (1 - math.abs(off) * 0.4)
        local g = ctx:createLinearGradient(sx, sy, sx - dx * L, sy - dy * L)
        g:addColorStop(
            0,
            ("rgba(253,230,138," .. tostring(0.85 * alpha)) .. ")"
        )
        g:addColorStop(1, "rgba(245,158,11,0)")
        ctx.strokeStyle = g
        ctx:beginPath()
        ctx:moveTo(sx, sy)
        ctx:lineTo(sx - dx * L, sy - dy * L)
        ctx:stroke()
    end
    ctx:restore()
end
function drawCrack(ctx, k, fade)
    local u = k.age / CRACK_LIFE
    local a = fade * (u < 0.5 and 1 or 1 - (u - 0.5) / 0.5)
    local n = inward(k.wall)
    ctx:save()
    ctx:translate(k.pos.x, k.pos.y)
    ctx:rotate(dm.atan2(n.y, n.x))
    local size = BALL_RADIUS * (0.9 + 1.3 * k.power)
    local g = ctx:createRadialGradient(
        0,
        0,
        0,
        0,
        0,
        size * 0.7
    )
    g:addColorStop(
        0,
        ("rgba(254,243,199," .. tostring(0.55 * a)) .. ")"
    )
    g:addColorStop(1, "rgba(245,158,11,0)")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        size * 0.7,
        -math.pi / 2,
        math.pi / 2
    )
    ctx:fill()
    ctx.strokeStyle = ("rgba(231,229,228," .. tostring(0.9 * a)) .. ")"
    ctx.lineWidth = 2
    ctx.lineJoin = "round"
    local branches = 5
    do
        local i = 0
        while i < branches do
            local t = (i + 0.5) / branches
            local ang = -1.25 + 2.5 * t + ((k.seed * 97 + i * 31) % 1 - 0.5) * 0.35
            local len = size * (0.55 + 0.45 * ((k.seed * 53 + i * 17) % 1))
            local jag = ((k.seed * 71 + i * 13) % 1 - 0.5) * 0.5
            ctx:beginPath()
            ctx:moveTo(0, 0)
            ctx:lineTo(
                dm.cos(ang + jag) * len * 0.45,
                dm.sin(ang + jag) * len * 0.45
            )
            ctx:lineTo(
                dm.cos(ang - jag * 0.6) * len,
                dm.sin(ang - jag * 0.6) * len
            )
            ctx:stroke()
            i = i + 1
        end
    end
    ctx.strokeStyle = ("rgba(253,230,138," .. tostring(a)) .. ")"
    ctx.lineWidth = 4
    ctx:beginPath()
    ctx:moveTo(1, -size * 0.6)
    ctx:lineTo(1, size * 0.6)
    ctx:stroke()
    ctx:restore()
end
--- The wrestler is this many times heavier than a normal ball: bumping into it barely moves it.
local SUMO_MASS = 3
--- Minimum time between two shoves.
____exports.SHOVE_COOLDOWN = 1.2
--- Shove speed added to the enemy, away from the sumo: base + share of the closing speed.
local SHOVE_BASE = 520
local SHOVE_PER_CLOSING = 0.6
local SHOVE_MAX = 1100
--- A wall hit this soon after a shove is a slam.
____exports.SLAM_WINDOW = 1
--- Wall impacts slower than this (speed into the wall) don't count as a slam.
local SLAM_MIN_SPEED = 280
____exports.SLAM_MIN_DAMAGE = 5
____exports.SLAM_MAX_DAMAGE = 17
--- Impact speed (into the wall) that deals the maximum slam damage.
local SLAM_FULL_SPEED = 950
--- A ball counts as touching a wall when its rim is this close to it.
local CONTACT_EPS = 1
--- Stomp (shiko): starts when the enemy centre comes this close, then shakes the ground around the sumo.
____exports.STOMP_COOLDOWN = 4
local STOMP_WINDUP = 0.35
local STOMP_RANGE = BALL_RADIUS * 4.6
STOMP_REACH = BALL_RADIUS * 5.2
____exports.STOMP_DAMAGE = 2
--- Push of the stomp shockwave: strongest point blank, weaker at the edge.
local STOMP_PUSH_NEAR = 760
local STOMP_PUSH_FAR = 460
local STOMP_RING_LIFE = 0.45
local PALM_LIFE = 0.28
CRACK_LIFE = 0.9
local WALLS = {"left", "right", "top", "bottom"}
--- Gap between the ball's rim and `wall`.
local function gapTo(b, wall, size)
    repeat
        local ____switch5 = wall
        local ____cond5 = ____switch5 == "left"
        if ____cond5 then
            return b.pos.x - b.radius
        end
        ____cond5 = ____cond5 or ____switch5 == "right"
        if ____cond5 then
            return size - b.radius - b.pos.x
        end
        ____cond5 = ____cond5 or ____switch5 == "top"
        if ____cond5 then
            return b.pos.y - b.radius
        end
        ____cond5 = ____cond5 or ____switch5 == "bottom"
        if ____cond5 then
            return size - b.radius - b.pos.y
        end
    until true
end
--- 相扑 SUMO — no weapon, just weight. Bumping into the enemy shoves it away
-- hard; if the shoved enemy is smashed into a wall shortly after, the wall
-- does the damage.
____exports.SumoAbility = __TS__Class()
local SumoAbility = ____exports.SumoAbility
SumoAbility.name = "SumoAbility"
__TS__ClassExtends(SumoAbility, Ability)
function SumoAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.cooldown = 0
    self.slamWindow = 0
    self.prevVel = {x = 0, y = 0}
    self.palms = {}
    self.cracks = {}
    self.squash = 0
    self.stompCooldown = 1.5
    self.windup = -1
    self.rings = {}
    owner.mass = SUMO_MASS
end
function SumoAbility.prototype.prePhysics(self, _dt)
    local e = self.enemy
    self.prevVel = {x = e.vel.x, y = e.vel.y}
end
function SumoAbility.prototype.onBallContact(self, c)
    local o = self.owner
    local e = c.other
    if self.cooldown > 0 or o.disarmed or not self.world.combatActive or not e.alive then
        return
    end
    if not e.movable or e.attachedTo or o.attachedTo then
        return
    end
    local n = c.normal
    self:push(
        e,
        n,
        math.min(SHOVE_MAX, SHOVE_BASE + c.closingSpeed * SHOVE_PER_CLOSING)
    )
    self.cooldown = ____exports.SHOVE_COOLDOWN
    self.squash = PALM_LIFE
    local ____self_palms_0 = self.palms
    ____self_palms_0[#____self_palms_0 + 1] = {
        pos = {x = c.point.x, y = c.point.y},
        angle = dm.atan2(n.y, n.x),
        age = 0
    }
    self.world:addShake(3)
    self.world:sound("heavyHit", 0.55, 0.55)
    self.world.effects:burst(
        c.point,
        {
            count = 10,
            color = {"#fde68a", "#f59e0b", "#ffffff"},
            shape = "spark",
            speed = {120, 320},
            size = {2, 4},
            life = {0.15, 0.35},
            direction = dm.atan2(n.y, n.x),
            spread = 0.9
        }
    )
    self.world.effects:burst(c.point, {
        count = 1,
        color = "#fef3c7",
        shape = "ring",
        speed = {0, 0},
        size = {BALL_RADIUS * 0.5, BALL_RADIUS * 0.5},
        life = {0.3, 0.3},
        endScale = 3.2
    })
end
function SumoAbility.prototype.push(self, e, n, power)
    local along = e.vel.x * n.x + e.vel.y * n.y
    local add = math.max(0, along) + power - along
    local ____e_vel_1, ____x_2 = e.vel, "x"
    ____e_vel_1[____x_2] = ____e_vel_1[____x_2] + n.x * add
    local ____e_vel_3, ____y_4 = e.vel, "y"
    ____e_vel_3[____y_4] = ____e_vel_3[____y_4] + n.y * add
    self.slamWindow = ____exports.SLAM_WINDOW
end
function SumoAbility.prototype.enemyDistance(self)
    local o = self.owner.pos
    local e = self.enemy.pos
    return dm.hypot(e.x - o.x, e.y - o.y)
end
function SumoAbility.prototype.updateStomp(self, dt)
    local o = self.owner
    local e = self.enemy
    if self.windup >= 0 then
        if o.disarmed or not self.world.combatActive or not e.alive then
            self.windup = -1
            return
        end
        self.windup = self.windup + dt
        if self.windup >= STOMP_WINDUP then
            self:stomp()
        end
        return
    end
    self.stompCooldown = math.max(0, self.stompCooldown - dt)
    if self.stompCooldown > 0 or o.disarmed or not self.world.combatActive or not e.alive then
        return
    end
    if o.pinned or o.rooted or o.attachedTo then
        return
    end
    if self:enemyDistance() > STOMP_RANGE then
        return
    end
    self.windup = 0
    self.world:sound("whoosh", 0.3, 0.5)
end
function SumoAbility.prototype.stomp(self)
    local o = self.owner
    local e = self.enemy
    self.windup = -1
    self.stompCooldown = ____exports.STOMP_COOLDOWN
    local ____self_rings_5 = self.rings
    ____self_rings_5[#____self_rings_5 + 1] = {pos = {x = o.pos.x, y = o.pos.y}, age = 0}
    self.world:addShake(4)
    self.world:sound("heavyHit", 0.7, 0.45)
    local fx = self.world.effects
    fx:burst(o.pos, {
        count = 16,
        color = {"#e7d3b5", "#d6c3a5", "#a8a29e"},
        shape = "smoke",
        speed = {140, 300},
        size = {7, 13},
        life = {0.35, 0.7},
        endScale = 2,
        drag = 4,
        jitter = o.radius * 0.6,
        front = false
    })
    local d = self:enemyDistance()
    if d > STOMP_REACH then
        return
    end
    local n = d > 0.000001 and ({x = (e.pos.x - o.pos.x) / d, y = (e.pos.y - o.pos.y) / d}) or ({x = 1, y = 0})
    local at = {x = e.pos.x - n.x * e.radius, y = e.pos.y - n.y * e.radius}
    local dealt = self.world:damage(e, ____exports.STOMP_DAMAGE, {kind = "slam", source = o, at = at})
    if dealt <= 0 or not e.alive or not e.movable or e.attachedTo then
        return
    end
    local u = clamp((d - o.radius - e.radius) / (STOMP_REACH - o.radius - e.radius), 0, 1)
    self:push(
        e,
        n,
        lerp(STOMP_PUSH_NEAR, STOMP_PUSH_FAR, u)
    )
end
function SumoAbility.prototype.update(self, dt)
    self:updateStomp(dt)
    for ____, r in ipairs(self.rings) do
        r.age = r.age + dt
    end
    self.rings = __TS__ArrayFilter(
        self.rings,
        function(____, r) return r.age < STOMP_RING_LIFE end
    )
    self.cooldown = math.max(0, self.cooldown - dt)
    self.squash = math.max(0, self.squash - dt)
    for ____, p in ipairs(self.palms) do
        p.age = p.age + dt
    end
    self.palms = __TS__ArrayFilter(
        self.palms,
        function(____, p) return p.age < PALM_LIFE end
    )
    for ____, k in ipairs(self.cracks) do
        k.age = k.age + dt
    end
    self.cracks = __TS__ArrayFilter(
        self.cracks,
        function(____, k) return k.age < CRACK_LIFE end
    )
    if self.slamWindow <= 0 then
        return
    end
    self.slamWindow = math.max(0, self.slamWindow - dt)
    self:detectSlam()
end
function SumoAbility.prototype.detectSlam(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local s = self.world.size
    local best = nil
    local bestSpeed = 0
    for ____, w in ipairs(WALLS) do
        do
            if gapTo(e, w, s) > CONTACT_EPS then
                goto __continue36
            end
            local n = inward(w)
            local before = -(self.prevVel.x * n.x + self.prevVel.y * n.y)
            local after = e.vel.x * n.x + e.vel.y * n.y
            if before <= 0 or after <= 0 then
                goto __continue36
            end
            if after > bestSpeed then
                best = w
                bestSpeed = after
            end
        end
        ::__continue36::
    end
    if best == nil then
        return
    end
    self.slamWindow = 0
    if bestSpeed < SLAM_MIN_SPEED then
        return
    end
    local u = clamp((bestSpeed - SLAM_MIN_SPEED) / (SLAM_FULL_SPEED - SLAM_MIN_SPEED), 0, 1)
    local dmg = math.floor(lerp(____exports.SLAM_MIN_DAMAGE, ____exports.SLAM_MAX_DAMAGE, u) + 0.5)
    local n = inward(best)
    local at = {x = e.pos.x - n.x * e.radius, y = e.pos.y - n.y * e.radius}
    local dealt = self.world:damage(e, dmg, {kind = "slam", source = self.owner, at = at, shake = 2 + dmg * 0.4})
    if dealt <= 0 then
        return
    end
    local ____self_cracks_6 = self.cracks
    ____self_cracks_6[#____self_cracks_6 + 1] = {
        pos = at,
        wall = best,
        age = 0,
        power = u,
        seed = self.world.effects:random()
    }
    local fx = self.world.effects
    local dir = dm.atan2(n.y, n.x)
    fx:burst(
        at,
        {
            count = 5 + math.floor(u * 8 + 0.5),
            color = {"#a8a29e", "#78716c", "#d6d3d1"},
            shape = "shard",
            speed = {120, 360},
            size = {2.5, 6},
            life = {0.35, 0.8},
            direction = dir,
            spread = 1.2,
            gravity = 0
        }
    )
    fx:burst(at, {
        count = 6,
        color = {"#fde68a", "#f5d0a9", "#ffffff"},
        shape = "smoke",
        speed = {40, 160},
        size = {6, 12},
        life = {0.4, 0.8},
        endScale = 2.2,
        direction = dir,
        spread = 1.4,
        front = false
    })
end
function SumoAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    local e = self.enemy
    if self.slamWindow > 0 and e.alive then
        local sp = dm.hypot(e.vel.x, e.vel.y)
        local u = clamp((sp - 320) / 500, 0, 1) * fade
        if u > 0 then
            drawShoveTrail(ctx, e, u)
        end
    end
    for ____, k in ipairs(self.cracks) do
        drawCrack(ctx, k, fade)
    end
    for ____, r in ipairs(self.rings) do
        drawShockwave(ctx, r.pos, r.age / STOMP_RING_LIFE, fade)
    end
    ctx:restore()
end
function SumoAbility.prototype.renderUnderBall(self, ctx)
    if self.windup < 0 then
        return
    end
    local o = self.owner
    local u = clamp(self.windup / STOMP_WINDUP, 0, 1)
    local r = lerp(STOMP_REACH, o.radius * 1.1, u * u)
    ctx:save()
    ctx.strokeStyle = ("rgba(245,158,11," .. tostring(0.25 + 0.6 * u)) .. ")"
    ctx.lineWidth = 2 + 2 * u
    ctx:setLineDash({10, 8})
    ctx.lineDashOffset = -self.world.time * 60
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        r,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:setLineDash({})
    ctx.fillStyle = ("rgba(41,37,36," .. tostring(0.35 * u)) .. ")"
    ctx:beginPath()
    ctx:ellipse(
        o.pos.x,
        o.pos.y + o.radius * 0.9,
        o.radius * (1 + 0.2 * u),
        o.radius * 0.35,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function SumoAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    drawSumoBody(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        self.squash > 0 and self.squash / PALM_LIFE or 0
    )
end
function SumoAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.palms == 0 then
        return
    end
    ctx:save()
    for ____, p in ipairs(self.palms) do
        local u = p.age / PALM_LIFE
        local reach = BALL_RADIUS * (0.15 + 0.5 * math.min(1, u * 4))
        ctx.globalAlpha = fade * (u < 0.6 and 1 or 1 - (u - 0.6) / 0.4)
        ____exports.drawPalm(
            ctx,
            p.pos.x + dm.cos(p.angle) * reach - dm.cos(p.angle) * BALL_RADIUS * 0.35,
            p.pos.y + dm.sin(p.angle) * reach - dm.sin(p.angle) * BALL_RADIUS * 0.35,
            p.angle,
            BALL_RADIUS * 1.35
        )
    end
    ctx:restore()
end
function ____exports.drawSumoPortrait(ctx, cx, cy, r, color)
    local wallX = cx + r * 2.35
    ctx.fillStyle = "#292524"
    ctx:fillRect(wallX, cy - r * 3, r * 2, r * 6)
    ctx.strokeStyle = "#fde68a"
    ctx.lineWidth = 3
    ctx:beginPath()
    ctx:moveTo(wallX, cy - r * 3)
    ctx:lineTo(wallX, cy + r * 3)
    ctx:stroke()
    local vr = r * 0.5
    local vy = cy - r * 0.75
    drawCrack(ctx, {
        pos = {x = wallX, y = vy},
        wall = "right",
        age = 0,
        power = 0.7,
        seed = 0.37
    }, 1)
    ctx.fillStyle = "#d4d4d8"
    ctx:beginPath()
    ctx:arc(
        wallX - vr,
        vy,
        vr,
        0,
        math.pi * 2
    )
    ctx:fill()
    local bx = cx - r * 0.75
    local by = cy + r * 0.55
    local br = r * 0.95
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        bx,
        by,
        br,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawSumoBody(
        ctx,
        bx,
        by,
        br,
        0
    )
    local aim = -0.45
    ____exports.drawPalm(
        ctx,
        bx + dm.cos(aim) * br * 1.55,
        by + dm.sin(aim) * br * 1.55,
        aim,
        br * 1.3
    )
end
____exports.sumoDef = {
    id = "sumo",
    nameEn = "SUMO",
    ruleValues = {
        shoveCooldown = ____exports.SHOVE_COOLDOWN,
        slamWindow = ____exports.SLAM_WINDOW,
        slamMinDamage = ____exports.SLAM_MIN_DAMAGE,
        slamMaxDamage = ____exports.SLAM_MAX_DAMAGE,
        stompCooldown = ____exports.STOMP_COOLDOWN,
        stompDamage = ____exports.STOMP_DAMAGE
    },
    palette = {ball = "#f5d0a9", text = "#7c2d12", accent = "#f59e0b"},
    mirrorPalette = {ball = "#b45309", text = "#fff7ed", accent = "#fbbf24"},
    create = function(w, b) return __TS__New(____exports.SumoAbility, w, b) end,
    drawPortrait = ____exports.drawSumoPortrait
}
return ____exports
