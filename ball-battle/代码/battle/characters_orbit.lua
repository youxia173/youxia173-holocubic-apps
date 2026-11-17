-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__ArrayFrom = ____lualib.__TS__ArrayFrom
local __TS__ArrayReduce = ____lualib.__TS__ArrayReduce
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__ArrayForEach = ____lualib.__TS__ArrayForEach
local Set = ____lualib.Set
local __TS__New = ____lualib.__TS__New
local __TS__Iterator = ____lualib.__TS__Iterator
local ____exports = {}
local dm = require("core.dmath")
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____vec = require("core.vec")
local distSq = ____vec.distSq
function ____exports.drawOrbitOrb(ctx, x, y, r)
    if r <= 0 then
        return
    end
    local g = ctx:createRadialGradient(
        x - r * 0.35,
        y - r * 0.35,
        r * 0.1,
        x,
        y,
        r
    )
    g:addColorStop(0, "#ffd1e8")
    g:addColorStop(1, "#ec74aa")
    ctx:save()
    ctx.shadowColor = "#ff8cc6"
    ctx.shadowBlur = r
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
    ctx:restore()
end
local FIRST_SPAWN = 0.7
____exports.SPAWN_INTERVAL = 0.9
____exports.ORB_DAMAGE = 3
local ORB_RADIUS = 9
--- Ring k sits at RING_BASE + RING_STEP·k from the ball's centre.
local RING_BASE = BALL_RADIUS * 1.25
local RING_STEP = BALL_RADIUS * 1.13
--- Clockwise angular speed of each ring (rad/s).
local RING_SPEEDS = __TS__ArrayMap(
    {385, 240, 150, 120},
    function(____, d) return d * math.pi / 180 end
)
____exports.RING_COUNT = #RING_SPEEDS
--- Ring k holds 2k + 1 orbs.
local function capacity(ring)
    return 2 * ring + 1
end
____exports.MAX_ORBS = __TS__ArrayReduce(
    __TS__ArrayFrom(
        {length = ____exports.RING_COUNT},
        function(____, _, k) return capacity(k) end
    ),
    function(____, a, b) return a + b end,
    0
)
--- How fast orbs slide towards even spacing on their ring (1/s).
local SPACING_RATE = 1.5
local POP_TIME = 0.12
--- 轨道 — grows a solar system of small orbs: one every 0.7 s, filling
-- concentric rings from the inside out (1, 3, 5, 7). Each ring spins at its
-- own speed; an orb that touches the enemy deals 3 and is spent.
____exports.OrbitAbility = __TS__Class()
local OrbitAbility = ____exports.OrbitAbility
OrbitAbility.name = "OrbitAbility"
__TS__ClassExtends(OrbitAbility, Ability)
function OrbitAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.orbs = {}
    self.phases = __TS__ArrayMap(
        RING_SPEEDS,
        function() return 0 end
    )
    self.timer = FIRST_SPAWN
end
function OrbitAbility.prototype.update(self, dt)
    local active = self.world.combatActive
    if active then
        do
            local k = 0
            while k < ____exports.RING_COUNT do
                local ____self_phases_0, ____temp_1 = self.phases, k + 1
                ____self_phases_0[____temp_1] = ____self_phases_0[____temp_1] + RING_SPEEDS[k + 1] * dt
                k = k + 1
            end
        end
    end
    if active and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.SPAWN_INTERVAL
            self:spawn()
        end
    end
    self:relax(dt)
    for ____, o in ipairs(self.orbs) do
        o.age = o.age + dt
    end
    self:collide()
end
function OrbitAbility.prototype.spawn(self)
    if #self.orbs >= ____exports.MAX_ORBS then
        return
    end
    do
        local k = 0
        while k < ____exports.RING_COUNT do
            if #__TS__ArrayFilter(
                self.orbs,
                function(____, o) return o.ring == k end
            ) < capacity(k) then
                local ____self_orbs_2 = self.orbs
                ____self_orbs_2[#____self_orbs_2 + 1] = {
                    ring = k,
                    offset = self.world.rng:range(0, math.pi * 2),
                    age = 0
                }
                return
            end
            k = k + 1
        end
    end
end
function OrbitAbility.prototype.relax(self, dt)
    local k = 1 - dm.exp(-SPACING_RATE * dt)
    do
        local ring = 0
        while ring < ____exports.RING_COUNT do
            do
                local on = __TS__ArrayFilter(
                    self.orbs,
                    function(____, o) return o.ring == ring end
                )
                if #on < 2 then
                    goto __continue23
                end
                __TS__ArraySort(
                    on,
                    function(____, a, b) return a.offset - b.offset end
                )
                local step = math.pi * 2 / #on
                local sx = 0
                local sy = 0
                __TS__ArrayForEach(
                    on,
                    function(____, o, i)
                        sx = sx + dm.cos(o.offset - i * step)
                        sy = sy + dm.sin(o.offset - i * step)
                    end
                )
                local base = dm.atan2(sy, sx)
                __TS__ArrayForEach(
                    on,
                    function(____, o, i)
                        local target = base + i * step
                        local diff = (target - o.offset) % (math.pi * 2)
                        if diff > math.pi then
                            diff = diff - math.pi * 2
                        end
                        if diff < -math.pi then
                            diff = diff + math.pi * 2
                        end
                        target = o.offset + diff
                        o.offset = o.offset + (target - o.offset) * k
                    end
                )
            end
            ::__continue23::
            ring = ring + 1
        end
    end
end
function OrbitAbility.prototype.orbPos(self, o)
    local a = self.phases[o.ring + 1] + o.offset
    local r = RING_BASE + RING_STEP * o.ring
    return {
        x = self.owner.pos.x + dm.cos(a) * r,
        y = self.owner.pos.y + dm.sin(a) * r
    }
end
function OrbitAbility.prototype.collide(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local reach = e.radius + ORB_RADIUS
    self.orbs = __TS__ArrayFilter(
        self.orbs,
        function(____, o)
            if o.age < POP_TIME then
                return true
            end
            local p = self:orbPos(o)
            if distSq(p, e.pos) >= reach * reach then
                return true
            end
            self.world:damage(e, ____exports.ORB_DAMAGE, {kind = "orb", source = self.owner, at = p})
            return false
        end
    )
end
function OrbitAbility.prototype.renderUnderBall(self, ctx)
    if self.presence < 0.1 then return end
    local x, y = self.owner.pos.x, self.owner.pos.y
    local used = 0
    for _, orb in ipairs(self.orbs) do
        local bit = 1 << orb.ring
        if (used & bit) == 0 then
            used = used | bit
            local r = RING_BASE + RING_STEP * orb.ring
            -- Four faint ticks mark the extent of each occupied orbit.
            ctx:segment(x-r,y-3,x-r,y+3,0x5d526d,1)
            ctx:segment(x+r,y-3,x+r,y+3,0x5d526d,1)
            ctx:segment(x-3,y-r,x+3,y-r,0x5d526d,1)
            ctx:segment(x-3,y+r,x+3,y+r,0x5d526d,1)
        end
    end
end
function OrbitAbility.prototype.renderFront(self, ctx)
    if self.presence < 0.1 then return end
    for _, orb in ipairs(self.orbs) do
        local p = self:orbPos(orb)
        local r = ORB_RADIUS * math.min(1, orb.age / POP_TIME)
        ctx:disc(p.x, p.y, r, 0xec74aa)
        if r > 5 then ctx:disc(p.x-r*0.3, p.y-r*0.3, r*0.2, 0xffdaed) end
    end
end
function ____exports.drawOrbitPortrait(ctx, cx, cy, r, color)
    ctx:save()
    ctx.strokeStyle = "rgba(255,255,255,0.12)"
    ctx.lineWidth = 1.5
    for ____, k in ipairs({1.4, 2.3}) do
        ctx:beginPath()
        ctx:arc(
            cx,
            cy,
            r * k,
            0,
            math.pi * 2
        )
        ctx:stroke()
    end
    ctx:restore()
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawOrbitOrb(ctx, cx + r * 1.4, cy, r * 0.25)
    for ____, a in ipairs({0.6, 2.7, 4.8}) do
        ____exports.drawOrbitOrb(
            ctx,
            cx + dm.cos(a) * r * 2.3,
            cy + dm.sin(a) * r * 2.3,
            r * 0.25
        )
    end
end
____exports.orbitDef = {
    id = "orbit",
    nameEn = "ORBIT BALL",
    ruleValues = {spawnInterval = ____exports.SPAWN_INTERVAL, ringCount = ____exports.RING_COUNT, maxOrbs = ____exports.MAX_ORBS, orbDamage = ____exports.ORB_DAMAGE},
    palette = {ball = "#ff70b4", text = "#ffffff", accent = "#f672a8"},
    mirrorPalette = {ball = "#be185d", text = "#fce7f3", accent = "#ec4899"},
    create = function(w, b) return __TS__New(____exports.OrbitAbility, w, b) end,
    drawPortrait = ____exports.drawOrbitPortrait
}
return ____exports
