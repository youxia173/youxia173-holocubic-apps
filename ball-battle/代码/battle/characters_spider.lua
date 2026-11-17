-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawDagger, LEG_REACH
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleOf = ____vec.angleOf
local clamp = ____vec.clamp
local dist = ____vec.dist
local len = ____vec.len
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function ____exports.drawWeb(ctx, x, y, r)
    local spokes = 12
    ctx.strokeStyle = "#e4e4e7"
    ctx.lineWidth = 1
    ctx:beginPath()
    do
        local i = 0
        while i < spokes do
            local a = i / spokes * math.pi * 2
            ctx:moveTo(x, y)
            ctx:lineTo(
                x + dm.cos(a) * r,
                y + dm.sin(a) * r
            )
            i = i + 1
        end
    end
    do
        local ring = 1
        while ring <= 4 do
            local rr = r * ring / 4
            do
                local i = 0
                while i <= spokes do
                    local a = i / spokes * math.pi * 2
                    local px = x + dm.cos(a) * rr
                    local py = y + dm.sin(a) * rr
                    if i == 0 then
                        ctx:moveTo(px, py)
                    else
                        ctx:lineTo(px, py)
                    end
                    i = i + 1
                end
            end
            ring = ring + 1
        end
    end
    ctx:stroke()
    ctx.fillStyle = "#ffffff"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        2.5,
        0,
        math.pi * 2
    )
    ctx:fill()
end
function drawDagger(ctx, x, y)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(math.pi / 4)
    ctx.fillStyle = "#f8fafc"
    ctx:fillRect(-1.5, -10, 3, 12)
    ctx.fillStyle = "#ef4444"
    ctx:beginPath()
    ctx:moveTo(-1.5, 2)
    ctx:lineTo(0, 6)
    ctx:lineTo(1.5, 2)
    ctx:fill()
    ctx.fillStyle = "#f8fafc"
    ctx:fillRect(-4, -11, 8, 2)
    ctx:restore()
end
--- Eight legs, two per diagonal, wobbling while the spider moves.
function ____exports.drawSpiderLegs(ctx, cx, cy, r, heading, phase, moving)
    local reach = LEG_REACH * (r / BALL_RADIUS)
    ctx:save()
    ctx.lineCap = "round"
    local offsets = {-0.65, -0.44, 0.44, 0.65}
    local i = 0
    for ____, side in ipairs({-1, 1}) do
        for ____, off in ipairs(offsets) do
            local wobble = moving and dm.sin(phase + i * 1.3) * 0.17 or 0
            local a = heading + side * (math.pi / 2) + off + wobble
            local kneeA = a - side * 0.12
            local kx = cx + dm.cos(kneeA) * reach * 0.6
            local ky = cy + dm.sin(kneeA) * reach * 0.6
            local tx = cx + dm.cos(a) * reach
            local ty = cy + dm.sin(a) * reach
            ctx.strokeStyle = "#1e2a6e"
            ctx.lineWidth = 3
            ctx:beginPath()
            ctx:moveTo(cx, cy)
            ctx:lineTo(kx, ky)
            ctx:lineTo(tx, ty)
            ctx:stroke()
            ctx.strokeStyle = "#c7d2fe"
            ctx.lineWidth = 2.4
            ctx:beginPath()
            ctx:moveTo(kx + (tx - kx) * 0.75, ky + (ty - ky) * 0.75)
            ctx:lineTo(tx, ty)
            ctx:stroke()
            i = i + 1
        end
    end
    ctx:restore()
end
local FIRST_SHOT_DELAY = 2
--- Cooldown from launch when the web catches something (s).
____exports.HIT_COOLDOWN = 6.5
--- Cooldown from launch when the web misses (s).
local MISS_COOLDOWN = 3
local WEB_RADIUS = BALL_RADIUS * 1.4
local WEB_RANGE = 420
local WEB_FLIGHT_TIME = 0.9
--- The web lingers this long after landing empty (s).
local MISS_LINGER = 0.4
____exports.TRAP_DURATION = 2.6
--- The trapped enemy's disarm is refreshed every step it stays in the web, so it ends with the trap.
local DISARM_REFRESH = 0.1
--- Speed at which the spider scuttles to its catch.
local APPROACH_SPEED = 520
--- Centre distance while the spider is clamped onto its prey.
local GRIP_DISTANCE = BALL_RADIUS * 1.5
____exports.BITE_DAMAGE = 1
--- Bites per second ramps up with fight time: base + slope·t, capped.
local BITE_RATE_BASE = 5
local BITE_RATE_SLOPE = 0.12
local BITE_RATE_MAX = 9
LEG_REACH = BALL_RADIUS * 2.5
--- Bite rate (per second) at a given fight time.
function ____exports.biteRate(fightTime)
    return math.min(BITE_RATE_MAX, BITE_RATE_BASE + BITE_RATE_SLOPE * fightTime)
end
--- 蜘蛛 — shoots a web at the enemy. A caught enemy is stuck in place for a
-- few seconds while the spider scuttles over, clamps on and bites
-- rapidly. Bites get faster the longer the fight lasts. A trapped enemy
-- is disarmed: it can't start new attacks until the web lets go.
____exports.SpiderAbility = __TS__Class()
local SpiderAbility = ____exports.SpiderAbility
SpiderAbility.name = "SpiderAbility"
__TS__ClassExtends(SpiderAbility, Ability)
function SpiderAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.web = nil
    self.cooldown = FIRST_SHOT_DELAY
    self.gripped = false
    self.gripAngle = 0
    self.biteTimer = 0
    self.legPhase = 0
    self.heading = angleOf(owner.vel)
end
function SpiderAbility.prototype.update(self, dt)
    local o = self.owner
    self.legPhase = self.legPhase + dt * 7
    if len(o.vel) > 5 and not self.gripped then
        self.heading = angleOf(o.vel)
    end
    self.cooldown = math.max(0, self.cooldown - dt)
    local web = self.web
    if not web then
        if self.cooldown <= 0 and not o.disarmed and self.world.combatActive and self.enemy.alive then
            self:shoot()
        end
        return
    end
    repeat
        local ____switch8 = web.kind
        local ____cond8 = ____switch8 == "flying"
        if ____cond8 then
            self:updateFlight(web, dt)
            break
        end
        ____cond8 = ____cond8 or ____switch8 == "landed"
        if ____cond8 then
            web.linger = web.linger - dt
            if web.linger <= 0 then
                self.web = nil
            end
            break
        end
        ____cond8 = ____cond8 or ____switch8 == "caught"
        if ____cond8 then
            self:updateCatch(web, dt)
            break
        end
    until true
end
function SpiderAbility.prototype.shoot(self)
    local o = self.owner
    local e = self.enemy
    local aim = {x = e.pos.x + e.vel.x * 0.35, y = e.pos.y + e.vel.y * 0.35}
    local dx = aim.x - o.pos.x
    local dy = aim.y - o.pos.y
    local d = dm.hypot(dx, dy) or 1
    local reach = math.min(WEB_RANGE, d)
    local s = self.world.size
    local to = {
        x = clamp(o.pos.x + dx / d * reach, WEB_RADIUS * 0.5, s - WEB_RADIUS * 0.5),
        y = clamp(o.pos.y + dy / d * reach, WEB_RADIUS * 0.5, s - WEB_RADIUS * 0.5)
    }
    self.web = {kind = "flying", from = {x = o.pos.x, y = o.pos.y}, to = to, t = 0}
    self.cooldown = MISS_COOLDOWN
    self.world:sound("web", 0.7)
end
function SpiderAbility.prototype.flightPos(self, w)
    local u = clamp(w.t / WEB_FLIGHT_TIME, 0, 1)
    local k = 1 - (1 - u) * (1 - u)
    return {x = w.from.x + (w.to.x - w.from.x) * k, y = w.from.y + (w.to.y - w.from.y) * k}
end
function SpiderAbility.prototype.updateFlight(self, w, dt)
    w.t = w.t + dt
    local p = self:flightPos(w)
    local e = self.enemy
    if e.alive and not e.invulnerable and self.world.combatActive and dist(p, e.pos) < WEB_RADIUS * 0.75 + e.radius then
        self:catch(e, w.t)
        return
    end
    if w.t >= WEB_FLIGHT_TIME then
        self.web = {kind = "landed", at = p, linger = MISS_LINGER}
    end
end
function SpiderAbility.prototype.catch(self, prey, flightTime)
    prey:applyRoot(____exports.TRAP_DURATION)
    prey:applyDisarm(DISARM_REFRESH)
    self.web = {kind = "caught", prey = prey, time = ____exports.TRAP_DURATION}
    self.cooldown = math.max(self.cooldown, ____exports.HIT_COOLDOWN - flightTime)
    self.world:sound("web", 0.9, 0.7)
end
function SpiderAbility.prototype.updateCatch(self, w, dt)
    local o = self.owner
    local prey = w.prey
    w.time = w.time - dt
    if w.time <= 0 or not prey.alive or prey.invulnerable or not self.world.combatActive then
        self:release()
        return
    end
    prey:applyDisarm(DISARM_REFRESH)
    if not self.gripped then
        local dx = prey.pos.x - o.pos.x
        local dy = prey.pos.y - o.pos.y
        local d = dm.hypot(dx, dy) or 1
        if d <= GRIP_DISTANCE + 6 then
            self.gripped = true
            self.gripAngle = dm.atan2(o.pos.y - prey.pos.y, o.pos.x - prey.pos.x)
            o.pinned = true
            o.attachedTo = prey
            self.biteTimer = 0.05
        elseif o.movable then
            o.vel = {x = dx / d * APPROACH_SPEED, y = dy / d * APPROACH_SPEED}
        elseif not prey.pinned then
            local step = math.min(APPROACH_SPEED * dt, d - (GRIP_DISTANCE + 6))
            local s = self.world.size
            prey.pos.x = clamp(prey.pos.x - dx / d * step, prey.radius, s - prey.radius)
            prey.pos.y = clamp(prey.pos.y - dy / d * step, prey.radius, s - prey.radius)
        end
        return
    end
    o.pos.x = prey.pos.x + dm.cos(self.gripAngle) * GRIP_DISTANCE
    o.pos.y = prey.pos.y + dm.sin(self.gripAngle) * GRIP_DISTANCE
    o.vel = {x = 0, y = 0}
    self.heading = self.gripAngle + math.pi
    self.biteTimer = self.biteTimer - dt
    if self.biteTimer > 0 then
        return
    end
    self.biteTimer = self.biteTimer + 1 / ____exports.biteRate(self.world.fightTime)
    local at = {x = (o.pos.x + prey.pos.x) / 2, y = (o.pos.y + prey.pos.y) / 2}
    self.world:damage(prey, ____exports.BITE_DAMAGE, {kind = "spiderBite", source = o, at = at})
end
function SpiderAbility.prototype.release(self)
    local o = self.owner
    if self.gripped then
        o.pinned = false
        o.attachedTo = nil
        local s = o.baseSpeed
        o.vel = {
            x = dm.cos(self.gripAngle) * s,
            y = dm.sin(self.gripAngle) * s
        }
    end
    self.gripped = false
    self.web = nil
end
function SpiderAbility.prototype.collidesWith(self, other)
    local ____opt_0 = self.web
    return not ((____opt_0 and ____opt_0.kind) == "caught" and self.web.prey == other)
end
function SpiderAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    local web = self.web
    if fade <= 0 or not web then
        return
    end
    local o = self.owner.pos
    local hub
    local alpha = fade
    if web.kind == "flying" then
        hub = self:flightPos(web)
    elseif web.kind == "landed" then
        hub = web.at
        alpha = alpha * clamp(web.linger / MISS_LINGER, 0, 1)
    else
        hub = web.prey.pos
    end
    ctx:save()
    ctx.globalAlpha = alpha
    if not self.gripped then
        ctx.strokeStyle = "#d4d4d8"
        ctx.lineWidth = 1.2
        ctx:beginPath()
        ctx:moveTo(o.x, o.y)
        ctx:lineTo(hub.x, hub.y)
        ctx:stroke()
    end
    local grow = web.kind == "flying" and clamp(web.t / 0.15, 0.3, 1) or 1
    ____exports.drawWeb(ctx, hub.x, hub.y, WEB_RADIUS * grow)
    ctx:restore()
end
function SpiderAbility.prototype.renderFront(self, ctx)
    local web = self.web
    if not web or web.kind ~= "caught" or self.presence <= 0 then
        return
    end
    local p = web.prey
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        p.pos.x,
        p.pos.y,
        p.radius,
        0,
        math.pi * 2
    )
    ctx:clip()
    ctx.strokeStyle = "rgba(255,255,255,0.75)"
    ctx.lineWidth = 1.6
    local t = self.world.time
    do
        local i = 0
        while i < 6 do
            local a0 = i / 6 * math.pi * 2 + t * 1.5
            ctx:beginPath()
            do
                local k = 0
                while k <= 12 do
                    local u = k / 12
                    local a = a0 + u * 2.2
                    local rr = p.radius * (1 - u * 0.85)
                    local x = p.pos.x + dm.cos(a) * rr
                    local y = p.pos.y + dm.sin(a) * rr
                    if k == 0 then
                        ctx:moveTo(x, y)
                    else
                        ctx:lineTo(x, y)
                    end
                    k = k + 1
                end
            end
            ctx:stroke()
            i = i + 1
        end
    end
    ctx:restore()
    if self.gripped then
        drawDagger(ctx, p.pos.x + p.radius * 0.8, p.pos.y - p.radius * 0.9)
    end
end
function SpiderAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    ____exports.drawSpiderLegs(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius,
        self.heading,
        self.legPhase,
        len(o.vel) > 5 or self.gripped
    )
end
function ____exports.drawSpiderPortrait(ctx, cx, cy, r, color)
    ____exports.drawWeb(ctx, cx + r * 1.5, cy + r * 1.4, r * 0.9)
    ____exports.drawSpiderLegs(
        ctx,
        cx,
        cy,
        r * 0.8,
        -math.pi / 2,
        0,
        false
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.8,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.spiderDef = {
    id = "spider",
    nameEn = "SPIDER",
    ruleValues = {trapDuration = ____exports.TRAP_DURATION, biteDamage = ____exports.BITE_DAMAGE, hitCooldown = ____exports.HIT_COOLDOWN},
    palette = {ball = "#1b2a6b", text = "#ffffff", accent = "#5068d8"},
    mirrorPalette = {ball = "#3b0764", text = "#f3e8ff", accent = "#a855f7"},
    create = function(w, b) return __TS__New(____exports.SpiderAbility, w, b) end,
    drawPortrait = ____exports.drawSpiderPortrait
}
return ____exports
