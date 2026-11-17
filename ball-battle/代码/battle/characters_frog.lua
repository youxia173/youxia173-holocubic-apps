-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local R, TIP_RADIUS, TONGUE_WIDTH, PAD_NOTCH, TONGUE_PINK, TONGUE_DARK
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local damp = ____vec.damp
local fromAngle = ____vec.fromAngle
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
--- A lily pad with a wedge cut out, the cut facing `angle`.
function ____exports.drawLilyPad(ctx, x, y, r, angle)
    local half = dm.asin(clamp(PAD_NOTCH / 2 / r, 0, 1))
    ctx:save()
    ctx.fillStyle = "rgba(91,170,34,0.55)"
    ctx.strokeStyle = "rgba(123,226,44,0.75)"
    ctx.lineWidth = 1.5
    ctx:beginPath()
    ctx:moveTo(x, y)
    ctx:arc(
        x,
        y,
        r,
        angle + half,
        angle - half + math.pi * 2
    )
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = "rgba(123,226,44,0.45)"
    ctx.lineWidth = 1
    ctx:beginPath()
    do
        local i = 1
        while i <= 4 do
            local a = angle + half + (math.pi * 2 - 2 * half) * i / 5
            ctx:moveTo(x, y)
            ctx:lineTo(
                x + dm.cos(a) * r * 0.8,
                y + dm.sin(a) * r * 0.8
            )
            i = i + 1
        end
    end
    ctx:stroke()
    ctx:restore()
end
--- Bulging eyes on the back rim and, when idle, a tongue nub facing `look`.
function ____exports.drawFrogFace(ctx, x, y, r, look, nub)
    ctx:save()
    if nub then
        ctx.fillStyle = TONGUE_PINK
        ctx:beginPath()
        ctx:arc(
            x + dm.cos(look) * r * 0.92,
            y + dm.sin(look) * r * 0.92,
            r * 0.25,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    local back = look + math.pi
    local er = r * 0.45
    for ____, off in ipairs({-0.7, 0.7}) do
        local a = back + off
        local ex = x + dm.cos(a) * r * 0.88
        local ey = y + dm.sin(a) * r * 0.88
        ctx.fillStyle = "#ffffff"
        ctx.strokeStyle = "rgba(30,60,10,0.6)"
        ctx.lineWidth = 1.2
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
        ctx.fillStyle = "#0b0b0b"
        ctx:beginPath()
        ctx:arc(
            ex + dm.cos(look) * er * 0.35,
            ey + dm.sin(look) * er * 0.35,
            er * 0.5,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
--- Pink wiggling tongue from `from` to `to`, with tick marks and a round sticky tip.
function ____exports.drawTongue(ctx, from, to, r, time, wiggle)
    if wiggle == nil then
        wiggle = 1
    end
    local dx = to.x - from.x
    local dy = to.y - from.y
    local length = dm.hypot(dx, dy)
    if length < 0.001 then
        return
    end
    local ux = dx / length
    local uy = dy / length
    local nx = -uy
    local ny = ux
    local segs = math.max(
        6,
        math.ceil(length / 6)
    )
    local amp = r * 0.16 * wiggle
    local pts = {}
    do
        local i = 0
        while i <= segs do
            local u = i / segs
            local s = u * length
            local off = amp * dm.sin(u * math.pi) * dm.sin(s * 0.09 - time * 24)
            pts[#pts + 1] = {x = from.x + ux * s + nx * off, y = from.y + uy * s + ny * off}
            i = i + 1
        end
    end
    local width = r * (TONGUE_WIDTH / R)
    local function path()
        ctx:beginPath()
        ctx:moveTo(pts[1].x, pts[1].y)
        for ____, p in ipairs(pts) do
            ctx:lineTo(p.x, p.y)
        end
    end
    ctx:save()
    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    ctx.strokeStyle = TONGUE_DARK
    ctx.lineWidth = width + 2.5
    path()
    ctx:stroke()
    ctx.strokeStyle = TONGUE_PINK
    ctx.lineWidth = width
    path()
    ctx:stroke()
    ctx.strokeStyle = "rgba(150,30,80,0.7)"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    local spacing = r * 0.55
    do
        local s = spacing
        while s < length - r * 0.4 do
            local i = math.min(
                segs - 1,
                math.floor(s / length * segs)
            )
            local a = pts[i + 1]
            local b = pts[i + 1 + 1]
            local sl = dm.hypot(b.x - a.x, b.y - a.y) or 1
            local px = -(b.y - a.y) / sl
            local py = (b.x - a.x) / sl
            local h = width * 0.32
            ctx:moveTo(a.x + px * h, a.y + py * h)
            ctx:lineTo(a.x - px * h, a.y - py * h)
            s = s + spacing
        end
    end
    ctx:stroke()
    local tr = r * (TIP_RADIUS / R)
    ctx.fillStyle = TONGUE_PINK
    ctx.strokeStyle = TONGUE_DARK
    ctx.lineWidth = 1.5
    ctx:beginPath()
    ctx:arc(
        to.x,
        to.y,
        tr,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "rgba(255,255,255,0.55)"
    ctx:beginPath()
    ctx:arc(
        to.x - tr * 0.3,
        to.y - tr * 0.3,
        tr * 0.3,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
R = BALL_RADIUS
--- Time between tongue shots, counted from the moment the tongue is back in the mouth (s).
____exports.TONGUE_COOLDOWN = 2.5
local FIRST_SHOT = 1
--- Tongue reach in ball radii (enemy centre must be within this to fire).
____exports.TONGUE_RANGE_R = 8.5
local TONGUE_RANGE = R * ____exports.TONGUE_RANGE_R
local EXTEND_TIME = 0.12
local RETRACT_TIME = 0.15
TIP_RADIUS = R * 0.45
TONGUE_WIDTH = R * 0.38
____exports.HIT_DAMAGE = 3
____exports.PULL_DAMAGE = 3
____exports.PULL_TICK = 0.26
local PULL_SPEED = 260
local MAX_PULL_TIME = 1.5
--- Swallowed once the prey's centre is this close to the frog's (× frog radius).
local SWALLOW_DISTANCE = 0.6
____exports.SWALLOW_TIME = 0.6
local SWALLOW_OPACITY = 0.35
local GRAB_ROOT = 3
--- After spitting the prey out the pair ignores collisions until separated, at most this long (s).
local SPIT_GHOST_MAX = 1.5
local PAD_RADIUS = R
PAD_NOTCH = R * 0.8
local PAD_LIFE = 8
local PAD_FADE_IN = 0.8
local PAD_FADE_OUT = 1
local MAX_PADS = 4
TONGUE_PINK = "#f880b0"
TONGUE_DARK = "#b8336e"
--- 青蛙 FROG — flicks a long sticky tongue at enemies in range. A hit drags
-- the prey back while chewing on it, swallows it whole for a moment and then
-- spits it out in a random direction. Lily pads drift on the floor purely
-- for decoration.
____exports.FrogAbility = __TS__Class()
local FrogAbility = ____exports.FrogAbility
FrogAbility.name = "FrogAbility"
__TS__ClassExtends(FrogAbility, Ability)
function FrogAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.state = "idle"
    self.stateTime = 0
    self.cooldown = FIRST_SHOT
    self.aim = 0
    self.aimPoint = {x = 0, y = 0}
    self.reach = 0
    self.prey = nil
    self.tickTimer = 0
    self.ghost = nil
    self.ghostTime = 0
    self.pads = {}
    self.padTimer = 0
    local e = self.enemy
    self.look = dm.atan2(e.pos.y - owner.pos.y, e.pos.x - owner.pos.x)
    for ____, age in ipairs({1.5, 4, 6.5}) do
        self:spawnPad(age)
    end
    self.padTimer = 1.2
end
function FrogAbility.prototype.update(self, dt)
    self:updatePads(dt)
    self:updateGhost(dt)
    if self.prey and not self:holdValid(self.prey) then
        self:release(false)
    end
    repeat
        local ____switch7 = self.state
        local ____cond7 = ____switch7 == "idle"
        if ____cond7 then
            if self.world.combatActive then
                self.cooldown = math.max(0, self.cooldown - dt)
            end
            self:tryFire()
            break
        end
        ____cond7 = ____cond7 or ____switch7 == "extend"
        if ____cond7 then
            self.stateTime = self.stateTime + dt
            if self.stateTime >= EXTEND_TIME then
                self:resolveShot()
            end
            break
        end
        ____cond7 = ____cond7 or ____switch7 == "retract"
        if ____cond7 then
            self.stateTime = self.stateTime + dt
            if self.stateTime >= RETRACT_TIME then
                self:setState("idle")
            end
            break
        end
        ____cond7 = ____cond7 or ____switch7 == "pull"
        if ____cond7 then
            self:pull(dt)
            break
        end
        ____cond7 = ____cond7 or ____switch7 == "swallow"
        if ____cond7 then
            self:digest(dt)
            break
        end
    until true
    self:updateLook(dt)
end
function FrogAbility.prototype.onOwnerDamaged(self, _amount, _opts)
    if self.owner.hp > 0 then
        return
    end
    if self.prey then
        self:release(false)
    end
    self:setState("idle")
    self.ghost = nil
end
function FrogAbility.prototype.collidesWith(self, other)
    return other ~= self.ghost
end
function FrogAbility.prototype.setState(self, s)
    if s == "idle" and self.state ~= "idle" then
        self.cooldown = ____exports.TONGUE_COOLDOWN
    end
    self.state = s
    self.stateTime = 0
end
function FrogAbility.prototype.tryFire(self)
    local o = self.owner
    local e = self.enemy
    if self.cooldown > 0 or not self.world.combatActive or o.disarmed or not e.alive then
        return
    end
    if o.pinned or o.attachedTo then
        return
    end
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local d = dm.hypot(dx, dy)
    if d > TONGUE_RANGE then
        return
    end
    self.aim = dm.atan2(dy, dx)
    self.reach = math.min(d, TONGUE_RANGE)
    self.aimPoint = {x = e.pos.x, y = e.pos.y}
    self:setState("extend")
    self.world:sound("whoosh", 0.5, 1.7)
end
function FrogAbility.prototype.resolveShot(self)
    local e = self.enemy
    local tip = self.aimPoint
    local hit = e.alive and self.world.combatActive and dm.hypot(tip.x - e.pos.x, tip.y - e.pos.y) <= e.radius + TIP_RADIUS
    if not hit then
        self:setState("retract")
        return
    end
    local dealt = self.world:damage(e, ____exports.HIT_DAMAGE, {kind = "tongue", source = self.owner, at = tip, shake = 3})
    self.world:sound("hook", 0.6, 1.3)
    self.world.effects:burst(tip, {
        count = 8,
        color = {TONGUE_PINK, "#ffffff"},
        speed = {60, 180},
        size = {1.5, 3.5},
        life = {0.2, 0.4}
    })
    if dealt == 0 or not e.alive or e.pinned or e.attachedTo then
        self:setState("retract")
        return
    end
    e:applyRoot(GRAB_ROOT)
    e.attachedTo = self.owner
    self.prey = e
    self.tickTimer = ____exports.PULL_TICK
    self:setState("pull")
end
function FrogAbility.prototype.holdValid(self, prey)
    return prey.alive and self.world.combatActive and prey.attachedTo == self.owner and not prey.pinned
end
function FrogAbility.prototype.keepRooted(self, prey)
    if not prey.rooted then
        prey:applyRoot(GRAB_ROOT)
    end
    prey.vel.x = 0
    prey.vel.y = 0
end
function FrogAbility.prototype.pull(self, dt)
    local e = self.prey
    local o = self.owner
    self.stateTime = self.stateTime + dt
    self:keepRooted(e)
    local dx = o.pos.x - e.pos.x
    local dy = o.pos.y - e.pos.y
    local d = dm.hypot(dx, dy)
    if d > 0.000001 then
        local step = math.min(d, PULL_SPEED * dt)
        local s = self.world.size
        e.pos.x = clamp(e.pos.x + dx / d * step, e.radius, s - e.radius)
        e.pos.y = clamp(e.pos.y + dy / d * step, e.radius, s - e.radius)
    end
    self.aim = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
    self.tickTimer = self.tickTimer - dt
    if self.tickTimer <= 0 then
        self.tickTimer = self.tickTimer + ____exports.PULL_TICK
        self.world:damage(e, ____exports.PULL_DAMAGE, {kind = "tongue", source = o, at = {x = e.pos.x, y = e.pos.y}})
        if not e.alive then
            self:release(false)
            return
        end
    end
    local left = dm.hypot(o.pos.x - e.pos.x, o.pos.y - e.pos.y)
    if left <= o.radius * SWALLOW_DISTANCE or self.stateTime >= MAX_PULL_TIME then
        self:swallow(e)
    end
end
function FrogAbility.prototype.swallow(self, e)
    e.pos.x = self.owner.pos.x
    e.pos.y = self.owner.pos.y
    e.opacity = SWALLOW_OPACITY
    self:setState("swallow")
    self.world:sound("bite", 0.7, 0.7)
end
function FrogAbility.prototype.digest(self, dt)
    local e = self.prey
    self.stateTime = self.stateTime + dt
    self:keepRooted(e)
    e.pos.x = self.owner.pos.x
    e.pos.y = self.owner.pos.y
    if self.stateTime >= ____exports.SWALLOW_TIME then
        self:release(true)
    end
end
function FrogAbility.prototype.release(self, spit)
    local e = self.prey
    if not e then
        return
    end
    local o = self.owner
    local wasPulling = self.state == "pull"
    self.prey = nil
    e.opacity = 1
    if e.attachedTo == o then
        e.attachedTo = nil
    end
    if e.alive then
        e:endRoot()
        if spit then
            local a = self.world.rng:range(0, math.pi * 2)
            e.vel = fromAngle(a, e.baseSpeed)
            self.world.effects:burst(o.pos, {
                count = 10,
                color = {"#bef264", "#ffffff", TONGUE_PINK},
                speed = {80, 220},
                size = {2, 4},
                life = {0.25, 0.5},
                direction = a,
                spread = 0.6
            })
            self.world:sound("whoosh", 0.6, 0.9)
        end
        self.ghost = e
        self.ghostTime = 0
    end
    if wasPulling then
        self.aim = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
        self.reach = dm.hypot(e.pos.x - o.pos.x, e.pos.y - o.pos.y)
        self:setState("retract")
    else
        self:setState("idle")
    end
end
function FrogAbility.prototype.updateGhost(self, dt)
    local g = self.ghost
    if not g then
        return
    end
    self.ghostTime = self.ghostTime + dt
    local apart = dm.hypot(g.pos.x - self.owner.pos.x, g.pos.y - self.owner.pos.y) >= g.radius + self.owner.radius
    if not g.alive or apart or self.ghostTime >= SPIT_GHOST_MAX then
        self.ghost = nil
    end
end
function FrogAbility.prototype.updateLook(self, dt)
    local o = self.owner
    local target = self.look
    if self.state == "idle" then
        local e = self.enemy
        if e.alive then
            target = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
        end
    else
        target = self.aim
    end
    self.look = lerpAngle(
        self.look,
        target,
        damp(12, dt)
    )
end
function FrogAbility.prototype.spawnPad(self, age)
    local fx = self.world.effects
    local s = self.world.size
    local r = PAD_RADIUS * (0.85 + 0.3 * fx:random())
    local ____self_pads_0 = self.pads
    ____self_pads_0[#____self_pads_0 + 1] = {
        x = r + fx:random() * (s - 2 * r),
        y = r + fx:random() * (s - 2 * r),
        r = r,
        angle = fx:random() * math.pi * 2,
        age = age
    }
end
function FrogAbility.prototype.updatePads(self, dt)
    for ____, p in ipairs(self.pads) do
        p.age = p.age + dt
    end
    self.pads = __TS__ArrayFilter(
        self.pads,
        function(____, p) return p.age < PAD_LIFE end
    )
    self.padTimer = self.padTimer - dt
    if self.padTimer <= 0 and #self.pads < MAX_PADS then
        self:spawnPad(0)
        self.padTimer = 2 + self.world.effects:random()
    end
end
function FrogAbility.prototype.tongueEnds(self)
    local o = self.owner
    local length
    local angle = self.aim
    repeat
        local ____switch56 = self.state
        local ____cond56 = ____switch56 == "extend"
        if ____cond56 then
            length = self.reach * clamp(self.stateTime / EXTEND_TIME, 0, 1)
            break
        end
        ____cond56 = ____cond56 or ____switch56 == "retract"
        if ____cond56 then
            length = self.reach * (1 - clamp(self.stateTime / RETRACT_TIME, 0, 1))
            break
        end
        ____cond56 = ____cond56 or ____switch56 == "pull"
        if ____cond56 then
            do
                local e = self.prey
                angle = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
                length = dm.hypot(e.pos.x - o.pos.x, e.pos.y - o.pos.y) - e.radius * 0.75
                break
            end
        end
        do
            return nil
        end
    until true
    local mouth = o.radius * 0.8
    if length <= mouth then
        return nil
    end
    return {
        from = {
            x = o.pos.x + dm.cos(angle) * mouth,
            y = o.pos.y + dm.sin(angle) * mouth
        },
        to = {
            x = o.pos.x + dm.cos(angle) * length,
            y = o.pos.y + dm.sin(angle) * length
        }
    }
end
function FrogAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    for ____, p in ipairs(self.pads) do
        do
            local a = math.min(
                clamp(p.age / PAD_FADE_IN, 0, 1),
                clamp((PAD_LIFE - p.age) / PAD_FADE_OUT, 0, 1)
            )
            if a <= 0 then
                goto __continue61
            end
            ctx:save()
            ctx.globalAlpha = fade * a
            ____exports.drawLilyPad(
                ctx,
                p.x,
                p.y,
                p.r,
                p.angle
            )
            ctx:restore()
        end
        ::__continue61::
    end
end
function FrogAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    if self.state == "swallow" and self.prey then
        ctx:save()
        ctx.globalAlpha = ctx.globalAlpha * 0.45
        ctx.fillStyle = self.prey.color
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            o.radius * 0.72,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:restore()
    end
    ____exports.drawFrogFace(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius,
        self.look,
        self.state == "idle"
    )
end
function FrogAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local ends = self:tongueEnds()
    if not ends then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    local wiggle = self.state == "pull" and 0.5 or 1
    ____exports.drawTongue(
        ctx,
        ends.from,
        ends.to,
        self.owner.radius,
        self.world.time,
        wiggle
    )
    ctx:restore()
end
function ____exports.drawFrogPortrait(ctx, cx, cy, r, color)
    ____exports.drawLilyPad(
        ctx,
        cx - r * 0.9,
        cy + r * 1.2,
        r * 1.15,
        -0.6
    )
    local look = -0.45
    local mouth = {
        x = cx + dm.cos(look) * r * 0.8,
        y = cy + dm.sin(look) * r * 0.8
    }
    local tip = {
        x = cx + dm.cos(look) * r * 2.15,
        y = cy + dm.sin(look) * r * 2.15
    }
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.25,
        cy + r * 0.15,
        r * 0.95,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawTongue(
        ctx,
        mouth,
        tip,
        r,
        0.4
    )
    ____exports.drawFrogFace(
        ctx,
        cx - r * 0.25,
        cy + r * 0.15,
        r * 0.95,
        look,
        false
    )
end
____exports.frogDef = {
    id = "frog",
    nameEn = "FROG",
    ruleValues = {
        tongueRangeR = ____exports.TONGUE_RANGE_R,
        tongueCooldown = ____exports.TONGUE_COOLDOWN,
        hitDamage = ____exports.HIT_DAMAGE,
        pullTick = ____exports.PULL_TICK,
        pullDamage = ____exports.PULL_DAMAGE,
        swallowTime = ____exports.SWALLOW_TIME
    },
    palette = {ball = "#7be22c", text = "#ffffff", accent = "#7de02d"},
    mirrorPalette = {ball = "#2f7d1a", text = "#ecfccb", accent = "#4ade80"},
    create = function(w, b) return __TS__New(____exports.FrogAbility, w, b) end,
    drawPortrait = ____exports.drawFrogPortrait
}
return ____exports
