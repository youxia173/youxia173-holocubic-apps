-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayPush = ____lualib.__TS__ArrayPush
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local BLUE, rim, glowRgb
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local fromAngle = ____vec.fromAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
--- A portal oval centred on (x, y) with its inward normal along `angle`:
-- `half` along the wall, `depth` across. Half of it hides behind the wall.
function ____exports.drawPortal(ctx, x, y, angle, half, depth, color, time)
    if half < 0.5 then
        return
    end
    local rgb = glowRgb(color)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx:save()
    ctx:scale(depth * 2.6 / half, 1)
    local glow = ctx:createRadialGradient(
        0,
        0,
        half * 0.3,
        0,
        0,
        half * 1.15
    )
    glow:addColorStop(0, ("rgba(" .. rgb) .. ",0.35)")
    glow:addColorStop(1, ("rgba(" .. rgb) .. ",0)")
    ctx.fillStyle = glow
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        half * 1.15,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
    ctx.fillStyle = "#060b18"
    ctx:beginPath()
    ctx:ellipse(
        0,
        0,
        depth,
        half,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:save()
    ctx:beginPath()
    ctx:ellipse(
        0,
        0,
        depth,
        half,
        0,
        0,
        math.pi * 2
    )
    ctx:clip()
    ctx:scale(depth / half, 1)
    ctx.lineCap = "round"
    do
        local i = 0
        while i < 3 do
            local rr = half * (0.3 + 0.22 * i)
            local a0 = time * (3.2 - i * 0.7) * (color == "blue" and 1 or -1) + i * 2.1
            ctx.strokeStyle = ((("rgba(" .. rgb) .. ",") .. tostring(0.75 - i * 0.18)) .. ")"
            ctx.lineWidth = (2.6 - i * 0.5) * (half / math.max(depth, 1))
            ctx:beginPath()
            ctx:arc(
                0,
                0,
                rr,
                a0,
                a0 + 2.2
            )
            ctx:stroke()
            i = i + 1
        end
    end
    ctx:restore()
    ctx.strokeStyle = ("rgba(" .. rgb) .. ",0.35)"
    ctx.lineWidth = 9
    ctx:beginPath()
    ctx:ellipse(
        0,
        0,
        depth,
        half,
        0,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.strokeStyle = rim(color)
    ctx.lineWidth = 4
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,255,255,0.75)"
    ctx.lineWidth = 1.3
    ctx:stroke()
    ctx:restore()
end
--- Thin blue / orange ring spinning just inside the ball's rim.
function ____exports.drawPortalRing(ctx, x, y, r, spin)
    ctx:save()
    ctx.lineCap = "round"
    ctx.lineWidth = math.max(2, r * 0.11)
    local rr = r * 0.84
    ctx.strokeStyle = BLUE
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        rr,
        spin,
        spin + math.pi * 0.8
    )
    ctx:stroke()
    ctx.strokeStyle = "#ffe2bf"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        rr,
        spin + math.pi,
        spin + math.pi * 1.8
    )
    ctx:stroke()
    ctx:restore()
end
local R = BALL_RADIUS
local FIRST_OPEN = 1.2
--- Time from one portal pair opening to the next (s); it shrinks with every pair.
____exports.PORTAL_INTERVAL = 4.5
____exports.MIN_INTERVAL = 2.5
local INTERVAL_SHRINK = 0.96
--- How long a pair stays open at most; a new pair always replaces the old one (s).
____exports.PORTAL_LIFE = 3.4
--- Grow-in time; a portal only works once fully open (s).
local OPEN_TIME = 0.3
local CLOSE_TIME = 0.25
--- Half the length of a portal along its wall; a ball centred within it goes through.
local PORTAL_HALF = R * 1.55
--- How far the oval bulges into the arena (visual only).
local PORTAL_DEPTH = R * 0.65
--- Keeps portals off the corners so the exit always has room.
local CORNER_MARGIN = R * 0.4
--- Random shift of the entry / exit portal along its wall.
local ENTRY_JITTER = R * 0.25
local EXIT_JITTER = R * 0.6
--- A pair the owner went through closes this soon after (s).
local USED_LINGER = 0.35
--- The blue portal re-plants itself on the owner's new course at most this often (s).
local MOVE_COOLDOWN = 0.5
--- A ball that just came out of a portal can't enter one again for this long (s).
____exports.TELEPORT_COOLDOWN = 0.8
--- Portal dash: duration (s), speed, homing rate (rad/s).
____exports.DASH_TIME = 0.55
local DASH_SPEED = 820
local DASH_TURN = 6
____exports.DASH_DAMAGE = 12
--- Sideways shove when the dash punches through the enemy.
local DASH_KNOCK = 220
--- After landing the hit the dash keeps going straight at least this long, so the owner clears the enemy (s).
local PASS_TIME = 0.18
--- The owner phases through the enemy while dashing and until the two separate, at most this long after (s).
local PHASE_MAX = 0.6
--- Speed (× base) the owner keeps when a dash ends.
local DASH_END_SPEED = 1.25
local STREAK_POINTS = 14
local WARP_SHOW = 0.3
BLUE = "#38bdf8"
local BLUE_DEEP = "#0369a1"
local ORANGE = "#ff8a00"
local ORANGE_DEEP = "#c2410c"
local NORMALS = {left = {x = 1, y = 0}, right = {x = -1, y = 0}, top = {x = 0, y = 1}, bottom = {x = 0, y = -1}}
--- Unit vector along the wall: the inward normal turned by +90°.
local function tangentOf(wall)
    local n = NORMALS[wall]
    return {x = -n.y, y = n.x}
end
rim = function(c) return c == "blue" and BLUE or ORANGE end
local function deep(c)
    return c == "blue" and BLUE_DEEP or ORANGE_DEEP
end
glowRgb = function(c) return c == "blue" and "56,189,248" or "255,138,0" end
--- 传送门 PORTAL — opens a linked pair of portals on the walls: the blue one
-- right where the owner is about to bounce, the orange one on the wall
-- closest to the enemy. Any ball that runs into a portal (the enemy too)
-- comes out of the other one with its speed kept. When the owner comes
-- through, it is flung out in a short homing dash that rams the enemy.
____exports.PortalAbility = __TS__Class()
local PortalAbility = ____exports.PortalAbility
PortalAbility.name = "PortalAbility"
__TS__ClassExtends(PortalAbility, Ability)
function PortalAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.pair = nil
    self.closing = {}
    self.moveCooldown = 0
    self.openTimer = FIRST_OPEN
    self.interval = ____exports.PORTAL_INTERVAL
    self.teleportCooldown = {0, 0}
    self.dashing = false
    self.dashLeft = 0
    self.dashHit = false
    self.phaseLeft = 0
    self.dashDir = {x = 1, y = 0}
    self.dashColor = "orange"
    self.streak = {}
    self.warps = {}
end
function PortalAbility.prototype.prePhysics(self, dt)
    self.teleportCooldown[1] = math.max(0, self.teleportCooldown[1] - dt)
    self.teleportCooldown[2] = math.max(0, self.teleportCooldown[2] - dt)
    if self.dashing then
        self:steerDash(dt)
    end
    local pair = self.pair
    if not pair or pair.a.age < OPEN_TIME or pair.b.age < OPEN_TIME then
        return
    end
    for ____, b in ipairs(self.world.balls) do
        do
            if not b.alive or self.teleportCooldown[b.team + 1] > 0 or self:isHeld(b) then
                goto __continue10
            end
            if self:touching(b, pair.a, dt) then
                self:teleport(b, pair.a, pair.b)
            elseif self:touching(b, pair.b, dt) then
                self:teleport(b, pair.b, pair.a)
            end
        end
        ::__continue10::
    end
end
function PortalAbility.prototype.update(self, dt)
    self:updatePortals(dt)
    if self.dashing then
        self:checkDashHit()
    end
    self:updatePhase(dt)
    self:updateStreak()
    for ____, w in ipairs(self.warps) do
        w.age = w.age + dt
    end
    self.warps = __TS__ArrayFilter(
        self.warps,
        function(____, w) return w.age < WARP_SHOW end
    )
end
function PortalAbility.prototype.onWallBounce(self, _e)
    self:endDash()
end
function PortalAbility.prototype.onOwnerDamaged(self, _amount, _opts)
    if self.owner.hp <= 0 then
        self:endDash()
    end
end
function PortalAbility.prototype.collidesWith(self, other)
    return not (other == self.enemy and (self.dashing or self.phaseLeft > 0))
end
function PortalAbility.prototype.isHeld(self, b)
    local other = self.world:opponentOf(b)
    return b.pinned or b.attachedTo ~= nil or b.rooted or other.attachedTo == b
end
function PortalAbility.prototype.updatePortals(self, dt)
    for ____, c in ipairs(self.closing) do
        c.t = c.t + dt
    end
    self.closing = __TS__ArrayFilter(
        self.closing,
        function(____, c) return c.t < CLOSE_TIME end
    )
    self.moveCooldown = math.max(0, self.moveCooldown - dt)
    local pair = self.pair
    if pair then
        pair.age = pair.age + dt
        local ____pair_a_0, ____age_1 = pair.a, "age"
        ____pair_a_0[____age_1] = ____pair_a_0[____age_1] + dt
        local ____pair_b_2, ____age_3 = pair.b, "age"
        ____pair_b_2[____age_3] = ____pair_b_2[____age_3] + dt
        if pair.age >= ____exports.PORTAL_LIFE then
            self:closePair()
        else
            self:followOwner(pair)
        end
    end
    if not self.world.combatActive then
        return
    end
    self.openTimer = math.max(0, self.openTimer - dt)
    if self.openTimer > 0 or self.owner.disarmed or not self.enemy.alive then
        return
    end
    self:openPair()
    self.openTimer = self.interval
    self.interval = math.max(____exports.MIN_INTERVAL, self.interval * INTERVAL_SHRINK)
end
function PortalAbility.prototype.closePair(self)
    if not self.pair then
        return
    end
    __TS__ArrayPush(self.closing, {portal = self.pair.a, t = 0}, {portal = self.pair.b, t = 0})
    self.pair = nil
end
function PortalAbility.prototype.openPair(self)
    self:closePair()
    local o = self.owner
    local rng = self.world.rng
    local hit = self:nextWallHit(o, OPEN_TIME + 0.05)
    local entry = {
        wall = hit.wall,
        c = self:clampAlong(hit.c + rng:range(-ENTRY_JITTER, ENTRY_JITTER)),
        color = "blue",
        age = 0
    }
    local s = self.world.size
    local e = self.enemy
    local at = e.movable and predictPosition(
        e,
        math.min(hit.t, 2) + 0.15,
        s
    ) or ({x = e.pos.x, y = e.pos.y})
    local walls = {{"left", at.x, at.y}, {"right", s - at.x, at.y}, {"top", at.y, at.x}, {"bottom", s - at.y, at.x}}
    __TS__ArraySort(
        walls,
        function(____, p, q) return p[2] - q[2] end
    )
    local exit = nil
    for ____, ____value in ipairs(walls) do
        local wall = ____value[1]
        local along = ____value[3]
        do
            local c = self:clampAlong(along + rng:range(-EXIT_JITTER, EXIT_JITTER))
            if wall == entry.wall and math.abs(c - entry.c) < PORTAL_HALF * 2 + R then
                goto __continue38
            end
            exit = {wall = wall, c = c, color = "orange", age = 0}
            break
        end
        ::__continue38::
    end
    if not exit then
        exit = {wall = entry.wall == "left" and "right" or "left", c = s / 2, color = "orange", age = 0}
    end
    self.pair = {a = entry, b = exit, age = 0}
    self.moveCooldown = MOVE_COOLDOWN
    self:openBurst(entry)
    self:openBurst(exit)
    self.world:sound("zap", 0.35, 0.7)
end
function PortalAbility.prototype.openBurst(self, p)
    local n = NORMALS[p.wall]
    self.world.effects:burst(
        self:centerOf(p),
        {
            count = 14,
            color = {
                rim(p.color),
                "#ffffff",
                deep(p.color)
            },
            shape = "spark",
            speed = {80, 260},
            size = {1.5, 3.5},
            life = {0.25, 0.5},
            direction = dm.atan2(n.y, n.x),
            spread = 1.2,
            front = false
        }
    )
end
function PortalAbility.prototype.followOwner(self, pair)
    local o = self.owner
    if self.moveCooldown > 0 or pair.a.age < OPEN_TIME or o.disarmed or self:isHeld(o) or self.teleportCooldown[o.team + 1] > 0 then
        return
    end
    local hit = self:nextWallHit(o, OPEN_TIME + 0.05)
    if hit.t > ____exports.PORTAL_LIFE - pair.age then
        return
    end
    local a = pair.a
    if hit.wall == a.wall and math.abs(hit.c - a.c) <= PORTAL_HALF * 0.8 then
        return
    end
    local c = self:clampAlong(hit.c)
    local b = pair.b
    if hit.wall == b.wall and math.abs(c - b.c) < PORTAL_HALF * 2 + R then
        return
    end
    local ____self_closing_4 = self.closing
    ____self_closing_4[#____self_closing_4 + 1] = {portal = a, t = 0}
    pair.a = {wall = hit.wall, c = c, color = "blue", age = 0}
    self.moveCooldown = MOVE_COOLDOWN
    self:openBurst(pair.a)
    self.world:sound("zap", 0.25, 0.9)
end
function PortalAbility.prototype.clampAlong(self, c)
    local lo = PORTAL_HALF + CORNER_MARGIN
    return clamp(c, lo, self.world.size - lo)
end
function PortalAbility.prototype.nextWallHit(self, b, minTime)
    local s = self.world.size
    local r = b.radius
    local px = b.pos.x
    local py = b.pos.y
    local vx = b.vel.x
    local vy = b.vel.y
    if vx * vx + vy * vy < 1 then
        local near = {{"left", px, py}, {"right", s - px, py}, {"top", py, px}, {"bottom", s - py, px}}
        __TS__ArraySort(
            near,
            function(____, p, q) return p[2] - q[2] end
        )
        return {wall = near[1][1], c = near[1][3], t = 0}
    end
    local t = 0
    local wall = "left"
    do
        local i = 0
        while i < 4 do
            local tx = vx > 0 and (s - r - px) / vx or (vx < 0 and (px - r) / -vx or math.huge)
            local ty = vy > 0 and (s - r - py) / vy or (vy < 0 and (py - r) / -vy or math.huge)
            local step = math.max(
                0,
                math.min(tx, ty)
            )
            px = clamp(px + vx * step, r, s - r)
            py = clamp(py + vy * step, r, s - r)
            t = t + step
            if tx <= ty then
                wall = vx > 0 and "right" or "left"
                vx = -vx
            else
                wall = vy > 0 and "bottom" or "top"
                vy = -vy
            end
            if t >= minTime then
                break
            end
            i = i + 1
        end
    end
    return {wall = wall, c = (wall == "left" or wall == "right") and py or px, t = t}
end
function PortalAbility.prototype.centerOf(self, p)
    local s = self.world.size
    repeat
        local ____switch58 = p.wall
        local ____cond58 = ____switch58 == "left"
        if ____cond58 then
            return {x = 0, y = p.c}
        end
        ____cond58 = ____cond58 or ____switch58 == "right"
        if ____cond58 then
            return {x = s, y = p.c}
        end
        ____cond58 = ____cond58 or ____switch58 == "top"
        if ____cond58 then
            return {x = p.c, y = 0}
        end
        ____cond58 = ____cond58 or ____switch58 == "bottom"
        if ____cond58 then
            return {x = p.c, y = s}
        end
    until true
end
function PortalAbility.prototype.touching(self, b, p, dt)
    local n = NORMALS[p.wall]
    local vn = b.vel.x * n.x + b.vel.y * n.y
    if vn >= 0 then
        return false
    end
    local c = self:centerOf(p)
    local dx = b.pos.x - c.x
    local dy = b.pos.y - c.y
    local gap = dx * n.x + dy * n.y - b.radius
    if gap > -vn * dt + 0.5 then
        return false
    end
    local t = tangentOf(p.wall)
    return math.abs(dx * t.x + dy * t.y) <= PORTAL_HALF
end
function PortalAbility.prototype.teleport(self, b, p, q)
    local s = self.world.size
    local r = b.radius
    local np = NORMALS[p.wall]
    local tp = tangentOf(p.wall)
    local nq = NORMALS[q.wall]
    local tq = tangentOf(q.wall)
    local cp = self:centerOf(p)
    local cq = self:centerOf(q)
    local vn = b.vel.x * np.x + b.vel.y * np.y
    local vt = b.vel.x * tp.x + b.vel.y * tp.y
    local off = clamp((b.pos.x - cp.x) * tp.x + (b.pos.y - cp.y) * tp.y, -PORTAL_HALF, PORTAL_HALF)
    local from = {x = cp.x + tp.x * off, y = cp.y + tp.y * off}
    b.pos.x = clamp(cq.x - tq.x * off + nq.x * (r + 0.5), r, s - r)
    b.pos.y = clamp(cq.y - tq.y * off + nq.y * (r + 0.5), r, s - r)
    b.vel.x = -vn * nq.x - vt * tq.x
    b.vel.y = -vn * nq.y - vt * tq.y
    self.teleportCooldown[b.team + 1] = ____exports.TELEPORT_COOLDOWN
    local to = {x = cq.x - tq.x * off, y = cq.y - tq.y * off}
    local ____self_warps_5 = self.warps
    ____self_warps_5[#____self_warps_5 + 1] = {
        from = from,
        to = to,
        fromAngle = dm.atan2(np.y, np.x),
        toAngle = dm.atan2(nq.y, nq.x),
        radius = r,
        color = b.color,
        inColor = p.color,
        outColor = q.color,
        age = 0
    }
    local fx = self.world.effects
    fx:burst(
        from,
        {
            count = 10,
            color = {
                rim(p.color),
                b.color,
                "#ffffff"
            },
            shape = "spark",
            speed = {60, 220},
            size = {1.5, 3.5},
            life = {0.2, 0.4},
            direction = dm.atan2(np.y, np.x),
            spread = 1.1,
            jitter = R * 0.4
        }
    )
    fx:burst(
        b.pos,
        {
            count = 14,
            color = {
                rim(q.color),
                b.color,
                "#ffffff"
            },
            shape = "spark",
            speed = {100, 300},
            size = {1.5, 3.5},
            life = {0.2, 0.45},
            direction = dm.atan2(nq.y, nq.x),
            spread = 0.9,
            jitter = R * 0.3
        }
    )
    self.world:sound("whoosh", 0.55, 1.6)
    if b == self.owner then
        self:startDash(q)
        if self.pair then
            self.pair.age = math.max(self.pair.age, ____exports.PORTAL_LIFE - USED_LINGER)
        end
    end
end
function PortalAbility.prototype.startDash(self, exit)
    local o = self.owner
    local e = self.enemy
    if not self.world.combatActive or o.disarmed or not e.alive then
        return
    end
    self.dashing = true
    self.dashHit = false
    o.invulnerable = true
    self.dashLeft = ____exports.DASH_TIME
    self.dashColor = exit.color
    local aim = predictPosition(e, 0.12, self.world.size)
    self.dashDir = fromAngle(dm.atan2(aim.y - o.pos.y, aim.x - o.pos.x))
    o.vel = {x = self.dashDir.x * DASH_SPEED, y = self.dashDir.y * DASH_SPEED}
    self.streak = {{x = o.pos.x, y = o.pos.y}}
    self.world:sound("zap", 0.45, 1.5)
end
function PortalAbility.prototype.steerDash(self, dt)
    local o = self.owner
    local e = self.enemy
    if not self.world.combatActive or self:isHeld(o) or o.disarmed or not e.alive then
        self:endDash()
        return
    end
    if not self.dashHit then
        local cur = dm.atan2(self.dashDir.y, self.dashDir.x)
        local want = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
        local turn = DASH_TURN * dt
        self.dashDir = fromAngle(cur + clamp(
            angleDiff(cur, want),
            -turn,
            turn
        ))
    end
    o.vel = {x = self.dashDir.x * DASH_SPEED, y = self.dashDir.y * DASH_SPEED}
    self.dashLeft = self.dashLeft - dt
    if self.dashLeft <= 0 then
        self:endDash()
    end
end
function PortalAbility.prototype.checkDashHit(self)
    local o = self.owner
    local e = self.enemy
    if self.dashHit or not e.alive or not self.world.combatActive then
        return
    end
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local reach = o.radius + e.radius
    if dx * dx + dy * dy > reach * reach then
        return
    end
    self.dashHit = true
    self.dashLeft = math.max(self.dashLeft, PASS_TIME)
    local d = self.dashDir
    local side = dx * -d.y + dy * d.x >= 0 and 1 or -1
    local at = {x = (o.pos.x + e.pos.x) / 2, y = (o.pos.y + e.pos.y) / 2}
    self.world:damage(e, ____exports.DASH_DAMAGE, {
        kind = "portal",
        source = o,
        at = at,
        knock = {x = -d.y * side * DASH_KNOCK, y = d.x * side * DASH_KNOCK},
        shake = 5
    })
    local fx = self.world.effects
    fx:burst(
        at,
        {
            count = 1,
            color = rim(self.dashColor),
            shape = "ring",
            speed = {0, 0},
            size = {R * 0.6, R * 0.6},
            life = {0.3, 0.3},
            endScale = 2.6
        }
    )
    fx:burst(
        at,
        {
            count = 12,
            color = {
                rim(self.dashColor),
                "#ffffff"
            },
            shape = "spark",
            speed = {120, 340},
            size = {1.5, 3.5},
            life = {0.2, 0.4},
            direction = dm.atan2(d.y, d.x),
            spread = 0.7
        }
    )
    self.world:sound("heavyHit", 0.6, 1.3)
end
function PortalAbility.prototype.endDash(self)
    if not self.dashing then
        return
    end
    self.dashing = false
    self.dashLeft = 0
    self.owner.invulnerable = false
    self.phaseLeft = PHASE_MAX
    local o = self.owner
    if not o.movable then
        return
    end
    local sp = dm.hypot(o.vel.x, o.vel.y)
    local keep = o.baseSpeed * DASH_END_SPEED
    if sp > keep then
        o.vel.x = o.vel.x / sp * keep
        o.vel.y = o.vel.y / sp * keep
    end
end
function PortalAbility.prototype.updatePhase(self, dt)
    if self.phaseLeft <= 0 or self.dashing then
        return
    end
    local o = self.owner
    local e = self.enemy
    self.phaseLeft = math.max(0, self.phaseLeft - dt)
    local apart = dm.hypot(e.pos.x - o.pos.x, e.pos.y - o.pos.y) >= o.radius + e.radius
    if apart or not e.alive then
        self.phaseLeft = 0
    end
end
function PortalAbility.prototype.updateStreak(self)
    local o = self.owner
    if self.dashing then
        local ____self_streak_6 = self.streak
        ____self_streak_6[#____self_streak_6 + 1] = {x = o.pos.x, y = o.pos.y}
        if #self.streak > STREAK_POINTS then
            table.remove(self.streak, 1)
        end
    elseif #self.streak > 0 then
        table.remove(self.streak, 1)
        if #self.streak > 0 then
            table.remove(self.streak, 1)
        end
    end
end
function PortalAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local t = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    for ____, c in ipairs(self.closing) do
        self:drawOne(
            ctx,
            c.portal,
            1 - clamp(c.t / CLOSE_TIME, 0, 1),
            t
        )
    end
    if self.pair then
        for ____, p in ipairs({self.pair.a, self.pair.b}) do
            local u = clamp(p.age / OPEN_TIME, 0, 1)
            local k = 1 + 2.2 * (u - 1) * (u - 1) * (u - 1) + 1.2 * (u - 1) * (u - 1)
            self:drawOne(
                ctx,
                p,
                clamp(k, 0, 1.15),
                t
            )
        end
    end
    ctx:restore()
end
function PortalAbility.prototype.drawOne(self, ctx, p, k, time)
    if k <= 0 then
        return
    end
    local c = self:centerOf(p)
    local n = NORMALS[p.wall]
    ____exports.drawPortal(
        ctx,
        c.x,
        c.y,
        dm.atan2(n.y, n.x),
        PORTAL_HALF * k,
        PORTAL_DEPTH * math.min(1, k),
        p.color,
        time
    )
end
function PortalAbility.prototype.renderUnderBall(self, ctx)
    local pts = self.streak
    if #pts < 2 then
        return
    end
    local o = self.owner
    ctx:save()
    ctx.lineCap = "round"
    local n = #pts
    do
        local i = 1
        while i < n do
            local u = i / (n - 1)
            ctx.strokeStyle = ((("rgba(" .. glowRgb(self.dashColor)) .. ",") .. tostring(0.12 + 0.5 * u)) .. ")"
            ctx.lineWidth = o.radius * (0.4 + 1.4 * u)
            ctx:beginPath()
            ctx:moveTo(pts[i].x, pts[i].y)
            ctx:lineTo(pts[i + 1].x, pts[i + 1].y)
            ctx:stroke()
            i = i + 1
        end
    end
    ctx.strokeStyle = "rgba(255,255,255,0.55)"
    ctx.lineWidth = o.radius * 0.35
    ctx:beginPath()
    ctx:moveTo(
        pts[math.max(0, n - 6) + 1].x,
        pts[math.max(0, n - 6) + 1].y
    )
    do
        local i = math.max(0, n - 6) + 1
        while i < n do
            ctx:lineTo(pts[i + 1].x, pts[i + 1].y)
            i = i + 1
        end
    end
    ctx:stroke()
    if self.dashing then
        local g = ctx:createRadialGradient(
            o.pos.x,
            o.pos.y,
            o.radius * 0.8,
            o.pos.x,
            o.pos.y,
            o.radius * 1.6
        )
        g:addColorStop(
            0,
            ("rgba(" .. glowRgb(self.dashColor)) .. ",0.6)"
        )
        g:addColorStop(
            1,
            ("rgba(" .. glowRgb(self.dashColor)) .. ",0)"
        )
        ctx.fillStyle = g
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            o.radius * 1.6,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
function PortalAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    ____exports.drawPortalRing(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        self.world.time * 1.6
    )
end
function PortalAbility.prototype.renderFront(self, ctx)
    if #self.warps == 0 then
        return
    end
    ctx:save()
    for ____, w in ipairs(self.warps) do
        local u = w.age / WARP_SHOW
        local inK = 1 - clamp(u / 0.6, 0, 1)
        if inK > 0 then
            ctx:save()
            ctx:translate(w.from.x, w.from.y)
            ctx:rotate(w.fromAngle)
            ctx.globalAlpha = ctx.globalAlpha * (0.6 * inK)
            ctx.fillStyle = w.color
            ctx:beginPath()
            ctx:ellipse(
                w.radius * 0.5 * inK,
                0,
                w.radius * 0.5 * inK,
                w.radius * inK,
                0,
                0,
                math.pi * 2
            )
            ctx:fill()
            ctx:restore()
        end
        ctx:save()
        ctx:translate(w.to.x, w.to.y)
        ctx:rotate(w.toAngle)
        ctx.strokeStyle = rim(w.outColor)
        ctx.globalAlpha = ctx.globalAlpha * (0.9 * (1 - u))
        ctx.lineWidth = 3 * (1 - u) + 1
        ctx:beginPath()
        ctx:ellipse(
            0,
            0,
            PORTAL_DEPTH * (1 + 1.6 * u),
            PORTAL_HALF * (0.7 + 0.6 * u),
            0,
            0,
            math.pi * 2
        )
        ctx:stroke()
        ctx:restore()
    end
    ctx:restore()
end
function ____exports.drawPortalPortrait(ctx, cx, cy, r, color)
    local half = r * 1.35
    local depth = r * 0.5
    ____exports.drawPortal(
        ctx,
        cx - r * 1.95,
        cy + r * 0.2,
        0,
        half,
        depth,
        "blue",
        0.6
    )
    ____exports.drawPortal(
        ctx,
        cx + r * 2.05,
        cy - r * 0.35,
        math.pi,
        half,
        depth,
        "orange",
        0.2
    )
    ctx:save()
    ctx.lineCap = "round"
    do
        local i = 0
        while i < 3 do
            local y = cy - r * 0.35 + (i - 1) * r * 0.42
            ctx.strokeStyle = ("rgba(255,138,0," .. tostring(0.75 - i * 0.15)) .. ")"
            ctx.lineWidth = r * 0.16
            ctx:beginPath()
            ctx:moveTo(cx + r * 1.75, y)
            ctx:lineTo(cx + r * 1.05, y)
            ctx:stroke()
            i = i + 1
        end
    end
    ctx:restore()
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx + r * 0.05,
        cy - r * 0.35,
        r * 0.85,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawPortalRing(
        ctx,
        cx + r * 0.05,
        cy - r * 0.35,
        r * 0.85,
        0.5
    )
end
____exports.portalDef = {
    id = "portal",
    nameEn = "PORTAL",
    ruleValues = {
        portalInterval = ____exports.PORTAL_INTERVAL,
        minInterval = ____exports.MIN_INTERVAL,
        portalLife = ____exports.PORTAL_LIFE,
        dashTime = ____exports.DASH_TIME,
        dashDamage = ____exports.DASH_DAMAGE
    },
    palette = {ball = "#ff8a00", text = "#ffffff", accent = "#38bdf8"},
    mirrorPalette = {ball = "#0369a1", text = "#e0f2fe", accent = "#fb923c"},
    create = function(w, b) return __TS__New(____exports.PortalAbility, w, b) end,
    drawPortrait = ____exports.drawPortalPortrait
}
return ____exports
