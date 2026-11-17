-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function ____exports.drawBlackHole(ctx, x, y, r, spin, active)
    local band = ctx:createRadialGradient(
        x,
        y,
        r * 0.7,
        x,
        y,
        r * 1.35
    )
    band:addColorStop(0, "rgba(30,27,75,0)")
    band:addColorStop(0.35, "rgba(30,27,100,0.75)")
    band:addColorStop(1, "rgba(30,27,75,0)")
    ctx.fillStyle = band
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 1.35,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = active and "#f5f3ff" or "#c7d2fe"
    ctx.lineWidth = active and 2.4 or 1.6
    ctx.shadowColor = "#a5b4fc"
    ctx.shadowBlur = active and 12 or 6
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.shadowBlur = 0
    ctx.strokeStyle = "rgba(199,210,254,0.55)"
    ctx.lineWidth = 1.2
    do
        local i = 0
        while i < 6 do
            local a0 = spin * 2.2 + i / 6 * math.pi * 2
            local rr = r * (1.08 + 0.18 * (i * 37 % 5) / 5)
            ctx:beginPath()
            ctx:arc(
                x,
                y,
                rr,
                a0,
                a0 + 0.7
            )
            ctx:stroke()
            i = i + 1
        end
    end
end
local FIRST_SPAWN = 2
--- Average gap between new holes (s); each gap is randomised ±30%.
____exports.SPAWN_INTERVAL = 1.5
____exports.HOLE_LIFETIME = 3.5
local GROW_TIME = 0.5
local FADE_TIME = 0.5
--- Capture radius: the enemy is caught once its centre is inside.
____exports.HOLE_RADIUS = BALL_RADIUS * 1.8
local MAX_HOLES = 4
____exports.HOLE_DAMAGE = 5
____exports.HOLE_TICK = 0.75
--- Spring constant of the pull towards the centre (1/s²). A ball cruising
-- at speed v settles into an orbit of radius v/√k.
local PULL = 110
--- 黑洞 — keeps opening small black holes at random spots. An enemy that
-- drifts into one is caught in its gravity, orbiting the centre and taking
-- heavy damage until the hole collapses.
____exports.BlackHoleAbility = __TS__Class()
local BlackHoleAbility = ____exports.BlackHoleAbility
BlackHoleAbility.name = "BlackHoleAbility"
__TS__ClassExtends(BlackHoleAbility, Ability)
function BlackHoleAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.holes = {}
    self.timer = FIRST_SPAWN
end
function BlackHoleAbility.prototype.update(self, dt)
    local rng = self.world.rng
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.SPAWN_INTERVAL * rng:range(0.7, 1.3)
            self:spawn()
        end
    end
    local e = self.enemy
    local kept = {}
    for ____, h in ipairs(self.holes) do
        do
            h.age = h.age + dt
            h.spin = h.spin + dt
            if h.age >= ____exports.HOLE_LIFETIME then
                goto __continue5
            end
            kept[#kept + 1] = h
            local collapsing = h.age > ____exports.HOLE_LIFETIME - FADE_TIME
            if not e.alive or h.age < GROW_TIME * 0.6 or collapsing then
                h.captured = nil
                goto __continue5
            end
            local dx = e.pos.x - h.pos.x
            local dy = e.pos.y - h.pos.y
            if not h.captured then
                if dx * dx + dy * dy > ____exports.HOLE_RADIUS * ____exports.HOLE_RADIUS or e.pinned then
                    goto __continue5
                end
                h.captured = e
                h.tick = 0
                self.world:sound("whoosh", 0.4, 0.5)
            end
            if e.movable then
                local ____e_vel_0, ____x_1 = e.vel, "x"
                ____e_vel_0[____x_1] = ____e_vel_0[____x_1] - dx * PULL * dt
                local ____e_vel_2, ____y_3 = e.vel, "y"
                ____e_vel_2[____y_3] = ____e_vel_2[____y_3] - dy * PULL * dt
            end
            h.tick = h.tick - dt
            if h.tick <= 0 and self.world.combatActive then
                h.tick = h.tick + ____exports.HOLE_TICK
                self.world:damage(e, ____exports.HOLE_DAMAGE, {kind = "gravity", source = self.owner, at = e.pos})
            end
        end
        ::__continue5::
    end
    self.holes = kept
end
function BlackHoleAbility.prototype.spawn(self)
    local rng = self.world.rng
    local s = self.world.size
    local m = ____exports.HOLE_RADIUS
    if #self.holes >= MAX_HOLES then
        table.remove(self.holes, 1)
    end
    local ____self_holes_4 = self.holes
    ____self_holes_4[#____self_holes_4 + 1] = {
        pos = {
            x = rng:range(m, s - m),
            y = rng:range(m, s - m)
        },
        age = 0,
        captured = nil,
        tick = 0,
        spin = rng:range(0, math.pi * 2)
    }
end
function BlackHoleAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    for ____, h in ipairs(self.holes) do
        local grow = clamp(h.age / GROW_TIME, 0, 1)
        local shrink = clamp((____exports.HOLE_LIFETIME - h.age) / FADE_TIME, 0, 1)
        local r = ____exports.HOLE_RADIUS * (0.3 + 0.7 * grow)
        ctx:save()
        ctx.globalAlpha = fade * shrink
        ____exports.drawBlackHole(
            ctx,
            h.pos.x,
            h.pos.y,
            r,
            h.spin,
            h.captured ~= nil
        )
        ctx:restore()
    end
end
function ____exports.drawBlackHolePortrait(ctx, cx, cy, r, color)
    ____exports.drawBlackHole(
        ctx,
        cx + r * 1,
        cy - r * 0.9,
        r * 1.2,
        0.6,
        true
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
    ctx.strokeStyle = "rgba(165,180,252,0.5)"
    ctx.lineWidth = 1.5
    ctx:stroke()
end
____exports.blackHoleDef = {
    id = "blackHole",
    nameEn = "BLACK HOLE",
    ruleValues = {spawnInterval = ____exports.SPAWN_INTERVAL, holeTick = ____exports.HOLE_TICK, holeDamage = ____exports.HOLE_DAMAGE, holeLifetime = ____exports.HOLE_LIFETIME},
    palette = {ball = "#12184e", text = "#ffffff", accent = "#4f5fd6"},
    mirrorPalette = {ball = "#1e1b4b", text = "#e0e7ff", accent = "#818cf8"},
    create = function(w, b) return __TS__New(____exports.BlackHoleAbility, w, b) end,
    drawPortrait = ____exports.drawBlackHolePortrait
}
return ____exports
