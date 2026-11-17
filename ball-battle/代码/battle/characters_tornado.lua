-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArraySome = ____lualib.__TS__ArraySome
local __TS__ArrayFind = ____lualib.__TS__ArrayFind
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function ____exports.drawTornado(ctx, x, y, r, spin, time)
    ctx:save()
    local g = ctx:createRadialGradient(
        x,
        y,
        0,
        x,
        y,
        r
    )
    g:addColorStop(0, "rgba(63,63,70,0.45)")
    g:addColorStop(1, "rgba(63,63,70,0)")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = "rgba(212,212,216,0.55)"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    local jit = math.floor(time * 20)
    do
        local i = 0
        while i <= 6 do
            local a = spin * 0.5 + i / 6 * math.pi * 2
            local w = 1 + 0.06 * dm.sin(jit * 1.7 + i * 2.3)
            local px = x + dm.cos(a) * r * w
            local py = y + dm.sin(a) * r * w
            if i == 0 then
                ctx:moveTo(px, py)
            else
                ctx:lineTo(px, py)
            end
            i = i + 1
        end
    end
    ctx:stroke()
    ctx.strokeStyle = "#f4f4f5"
    ctx.lineWidth = 1.6
    ctx.lineCap = "round"
    do
        local arm = 0
        while arm < 4 do
            ctx:beginPath()
            do
                local k = 0
                while k <= 14 do
                    local u = k / 14
                    local a = spin + arm * (math.pi / 2) + u * 3.2
                    local rr = r * (0.12 + 0.8 * u)
                    local px = x + dm.cos(a) * rr
                    local py = y + dm.sin(a) * rr
                    if k == 0 then
                        ctx:moveTo(px, py)
                    else
                        ctx:lineTo(px, py)
                    end
                    k = k + 1
                end
            end
            ctx:stroke()
            arm = arm + 1
        end
    end
    ctx:restore()
end
local FIRST_SPAWN = 1.5
____exports.SPAWN_INTERVAL = 2.7
--- The cast ring shows this long before a tornado appears (s).
local TELEGRAPH = 0.5
____exports.TORNADO_RADIUS = BALL_RADIUS * 1.55
local SEEK_SPEED = 108
local CARRY_SPEED = 52
local TURN_RATE = 2.2
local IDLE_LIFETIME = 9
local MAX_TORNADOES = 4
local GROW_TIME = 0.25
--- Capture timeline: damage starts after HOLD_DELAY, then TICKS ticks.
local HOLD_DELAY = 0.75
____exports.TICKS = 4
local TICK_INTERVAL = 0.25
____exports.TICK_DAMAGE = 2
local HOLD_TIME = 1.8
local FADE_TIME = 0.25
--- 飓风 — leaves a slow, homing tornado behind every few seconds. A tornado
-- that reaches the enemy sweeps it up, holds it spinning in the eye for a
-- moment while battering it, then blows itself out.
____exports.TornadoAbility = __TS__Class()
local TornadoAbility = ____exports.TornadoAbility
TornadoAbility.name = "TornadoAbility"
__TS__ClassExtends(TornadoAbility, Ability)
function TornadoAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.tornadoes = {}
    self.timer = FIRST_SPAWN
end
function TornadoAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.SPAWN_INTERVAL
            self:spawn()
        end
    end
    local e = self.enemy
    local s = self.world.size
    local kept = {}
    for ____, t in ipairs(self.tornadoes) do
        do
            t.age = t.age + dt
            t.spin = t.spin + dt * 4.5
            if t.dying >= 0 then
                t.dying = t.dying - dt
                if t.dying > 0 then
                    kept[#kept + 1] = t
                end
                goto __continue5
            end
            if t.age > IDLE_LIFETIME and not t.captured then
                t.dying = FADE_TIME
                kept[#kept + 1] = t
                goto __continue5
            end
            if e.alive then
                local want = dm.atan2(e.pos.y - t.pos.y, e.pos.x - t.pos.x)
                local diff = want - t.heading
                while diff > math.pi do
                    diff = diff - math.pi * 2
                end
                while diff < -math.pi do
                    diff = diff + math.pi * 2
                end
                t.heading = t.heading + clamp(diff, -TURN_RATE * dt, TURN_RATE * dt)
            end
            local sp = t.captured and CARRY_SPEED or SEEK_SPEED
            t.pos.x = clamp(
                t.pos.x + dm.cos(t.heading) * sp * dt,
                ____exports.TORNADO_RADIUS * 0.5,
                s - ____exports.TORNADO_RADIUS * 0.5
            )
            t.pos.y = clamp(
                t.pos.y + dm.sin(t.heading) * sp * dt,
                ____exports.TORNADO_RADIUS * 0.5,
                s - ____exports.TORNADO_RADIUS * 0.5
            )
            if t.captured then
                self:hold(t, dt)
            elseif t.age > GROW_TIME and e.alive and self.world.combatActive and not e.pinned and not self:isHeld(e) then
                if distSq(e.pos, t.pos) < ____exports.TORNADO_RADIUS * ____exports.TORNADO_RADIUS then
                    t.captured = e
                    t.holdT = 0
                    t.ticksDone = 0
                    e:applyRoot(HOLD_TIME)
                    self.world:sound("whoosh", 0.6, 0.6)
                end
            end
            kept[#kept + 1] = t
        end
        ::__continue5::
    end
    self.tornadoes = kept
end
function TornadoAbility.prototype.isHeld(self, b)
    return __TS__ArraySome(
        self.tornadoes,
        function(____, t) return t.captured == b and t.dying < 0 end
    )
end
function TornadoAbility.prototype.spawn(self)
    if #self.tornadoes >= MAX_TORNADOES then
        local idle = __TS__ArrayFind(
            self.tornadoes,
            function(____, t) return not t.captured and t.dying < 0 end
        )
        if idle then
            idle.dying = FADE_TIME
        end
    end
    local o = self.owner
    local ____self_tornadoes_0 = self.tornadoes
    ____self_tornadoes_0[#____self_tornadoes_0 + 1] = {
        pos = {x = o.pos.x, y = o.pos.y},
        heading = dm.atan2(self.enemy.pos.y - o.pos.y, self.enemy.pos.x - o.pos.x),
        age = 0,
        spin = self.world.rng:range(0, math.pi * 2),
        captured = nil,
        holdT = 0,
        ticksDone = 0,
        dying = -1
    }
    self.world:sound("whoosh", 0.5, 0.8)
end
function TornadoAbility.prototype.hold(self, t, dt)
    local e = t.captured
    t.holdT = t.holdT + dt
    if not e.alive or t.holdT >= HOLD_TIME then
        t.captured = nil
        t.dying = FADE_TIME
        return
    end
    if not e.pinned then
        local k = 1 - dm.exp(-10 * dt)
        local ____e_pos_1, ____x_2 = e.pos, "x"
        ____e_pos_1[____x_2] = ____e_pos_1[____x_2] + (t.pos.x - e.pos.x) * k
        local ____e_pos_3, ____y_4 = e.pos, "y"
        ____e_pos_3[____y_4] = ____e_pos_3[____y_4] + (t.pos.y - e.pos.y) * k
    end
    local due = math.floor((t.holdT - HOLD_DELAY) / TICK_INTERVAL) + 1
    while t.ticksDone < math.min(____exports.TICKS, due) and t.holdT >= HOLD_DELAY do
        t.ticksDone = t.ticksDone + 1
        self.world:damage(e, ____exports.TICK_DAMAGE, {kind = "wind", source = self.owner, at = e.pos})
    end
end
function TornadoAbility.prototype.renderUnderBall(self, ctx)
    if not self.world.combatActive or self.timer > TELEGRAPH or self.owner.disarmed then
        return
    end
    local o = self.owner
    local u = 1 - self.timer / TELEGRAPH
    ctx:save()
    ctx.globalAlpha = 0.25 + 0.5 * u
    ctx.strokeStyle = "#71717a"
    ctx.lineWidth = 1.5
    local a0 = self.world.time * 5
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        o.radius * 1.45,
        a0,
        a0 + math.pi * 1.4
    )
    ctx:stroke()
    ctx.fillStyle = "#e4e4e7"
    do
        local i = 0
        while i < 3 do
            local a = a0 + i * 2.1
            ctx:beginPath()
            ctx:arc(
                o.pos.x + dm.cos(a) * o.radius * 1.45,
                o.pos.y + dm.sin(a) * o.radius * 1.45,
                2,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx:restore()
end
function TornadoAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    for ____, t in ipairs(self.tornadoes) do
        local grow = clamp(t.age / GROW_TIME, 0.25, 1)
        local alpha = t.dying >= 0 and clamp(t.dying / FADE_TIME, 0, 1) or 1
        ctx:save()
        ctx.globalAlpha = fade * alpha
        if t.captured then
            local c = t.captured
            ctx.fillStyle = "rgba(255,255,255,0.3)"
            ctx:beginPath()
            ctx:arc(
                c.pos.x,
                c.pos.y,
                c.radius,
                0,
                math.pi * 2
            )
            ctx:fill()
        end
        ____exports.drawTornado(
            ctx,
            t.pos.x,
            t.pos.y,
            ____exports.TORNADO_RADIUS * grow,
            t.spin,
            self.world.time
        )
        ctx:restore()
    end
end
function ____exports.drawTornadoPortrait(ctx, cx, cy, r, color)
    ____exports.drawTornado(
        ctx,
        cx + r * 1.1,
        cy - r * 0.9,
        r * 1.3,
        0.8,
        0
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.7,
        cy + r * 0.8,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.tornadoDef = {
    id = "tornado",
    nameEn = "TORNADO",
    ruleValues = {spawnInterval = ____exports.SPAWN_INTERVAL, ticks = ____exports.TICKS, tickDamage = ____exports.TICK_DAMAGE},
    palette = {ball = "#4d7d89", text = "#ffffff", accent = "#6f9aa6"},
    mirrorPalette = {ball = "#334155", text = "#e2e8f0", accent = "#94a3b8"},
    create = function(w, b) return __TS__New(____exports.TornadoAbility, w, b) end,
    drawPortrait = ____exports.drawTornadoPortrait
}
return ____exports
