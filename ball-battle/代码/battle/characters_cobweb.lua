-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
____exports.MAX_THREADS = 24
____exports.THREAD_DAMAGE = 1
--- Per-thread re-hit cooldown (s).
local THREAD_COOLDOWN = 0.7
--- Sticky silk briefly slows whatever brushes through it.
local SLOW_FACTOR = 0.72
local SLOW_DURATION = 0.35
local EVICT_FADE = 0.35
--- 蜘蛛网 — every wall bounce pins a strand of silk to the wall. All strands
-- stay attached to the ball and sweep across the arena as it moves; any
-- strand the enemy touches cuts it and slows it down.
____exports.CobwebAbility = __TS__Class()
local CobwebAbility = ____exports.CobwebAbility
CobwebAbility.name = "CobwebAbility"
__TS__ClassExtends(CobwebAbility, Ability)
function CobwebAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.threads = {}
    self.silkUntil = -math.huge
end
function CobwebAbility.prototype.onWallBounce(self, e)
    if self.owner.disarmed then
        return
    end
    local ____self_threads_0 = self.threads
    ____self_threads_0[#____self_threads_0 + 1] = {anchor = {x = e.point.x, y = e.point.y}, born = self.world.time, lastHit = -math.huge, evicted = -1}
    local alive = __TS__ArrayFilter(
        self.threads,
        function(____, t) return t.evicted < 0 end
    )
    if #alive > ____exports.MAX_THREADS then
        alive[1].evicted = self.world.time
    end
    self.world.effects:burst(
        e.point,
        {
            count = 5,
            color = "#f4f4f5",
            shape = "spark",
            speed = {40, 140},
            size = {1.5, 3},
            life = {0.2, 0.4},
            direction = dm.atan2(e.normal.y, e.normal.x),
            spread = 1.1
        }
    )
    self.world:sound("place", 0.3, 1.6)
end
function CobwebAbility.prototype.update(self)
    local now = self.world.time
    self.threads = __TS__ArrayFilter(
        self.threads,
        function(____, t) return t.evicted < 0 or now - t.evicted < EVICT_FADE end
    )
    local enemy = self.enemy
    if not enemy.alive then
        return
    end
    local r2 = enemy.radius * enemy.radius
    local center = self.owner.pos
    for ____, t in ipairs(self.threads) do
        do
            if t.evicted >= 0 or now - t.lastHit < THREAD_COOLDOWN then
                goto __continue9
            end
            local p = closestPointOnSegment(enemy.pos, t.anchor, center)
            if distSq(p, enemy.pos) >= r2 then
                goto __continue9
            end
            t.lastHit = now
            local dealt = self.world:damage(enemy, ____exports.THREAD_DAMAGE, {kind = "thread", source = self.owner, at = p})
            if dealt > 0 then
                enemy:applySlow(SLOW_FACTOR, SLOW_DURATION)
                self.silkUntil = now + SLOW_DURATION
            end
        end
        ::__continue9::
    end
end
function CobwebAbility.prototype.renderFront(self, ctx)
    local e = self.enemy
    local left = self.silkUntil - self.world.time
    if not e.alive or left <= 0 or self.presence <= 0 then
        return
    end
    local r = e.radius
    ctx:save()
    ctx.globalAlpha = math.min(1, left / 0.15) * 0.7
    ctx.strokeStyle = "#f4f4f5"
    ctx.lineWidth = 1
    ctx:beginPath()
    for ____, a in ipairs({
        0.3,
        1.4,
        2.5,
        3.9,
        5.1
    }) do
        ctx:moveTo(
            e.pos.x + dm.cos(a) * r,
            e.pos.y + dm.sin(a) * r
        )
        ctx:lineTo(
            e.pos.x + dm.cos(a + 2.4) * r,
            e.pos.y + dm.sin(a + 2.4) * r
        )
    end
    ctx:stroke()
    ctx:restore()
end
function CobwebAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local now = self.world.time
    local o = self.owner.pos
    ctx:save()
    ctx.lineCap = "round"
    for ____, t in ipairs(self.threads) do
        do
            local evict = t.evicted >= 0 and math.max(0, 1 - (now - t.evicted) / EVICT_FADE) or 1
            local twang = math.max(0, 1 - (now - t.lastHit) / 0.3)
            local alpha = fade * evict
            if alpha <= 0 then
                goto __continue20
            end
            ctx.globalAlpha = alpha * (0.75 + 0.25 * twang)
            ctx.strokeStyle = twang > 0 and "#ffffff" or "#d4d4d8"
            ctx.lineWidth = 1.3 + twang * 1.6
            ctx:beginPath()
            ctx:moveTo(t.anchor.x, t.anchor.y)
            if twang > 0 then
                local mx = (t.anchor.x + o.x) / 2
                local my = (t.anchor.y + o.y) / 2
                local dx = o.x - t.anchor.x
                local dy = o.y - t.anchor.y
                local l = dm.hypot(dx, dy) or 1
                local wob = dm.sin(now * 60) * twang * 7
                ctx:quadraticCurveTo(mx - dy / l * wob, my + dx / l * wob, o.x, o.y)
            else
                ctx:lineTo(o.x, o.y)
            end
            ctx:stroke()
            ctx.fillStyle = "#f4f4f5"
            ctx:beginPath()
            ctx:arc(
                t.anchor.x,
                t.anchor.y,
                2.4,
                0,
                math.pi * 2
            )
            ctx:fill()
        end
        ::__continue20::
    end
    ctx:restore()
end
function ____exports.drawCobwebPortrait(ctx, cx, cy, r, color)
    ctx:save()
    ctx.strokeStyle = "#d4d4d8"
    ctx.lineWidth = 1.2
    local anchors = {
        {-2.3, -1.9},
        {-0.6, -2.3},
        {1.4, -2.3},
        {2.4, -0.6},
        {2.4, 1.6},
        {0.5, 2.3},
        {-1.7, 2.3},
        {-2.4, 0.4}
    }
    for ____, ____value in ipairs(anchors) do
        local ax = ____value[1]
        local ay = ____value[2]
        ctx:beginPath()
        ctx:moveTo(cx + ax * r, cy + ay * r)
        ctx:lineTo(cx, cy)
        ctx:stroke()
        ctx.fillStyle = "#f4f4f5"
        ctx:beginPath()
        ctx:arc(
            cx + ax * r,
            cy + ay * r,
            2,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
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
end
____exports.cobwebDef = {
    id = "cobweb",
    nameEn = "COBWEB",
    ruleValues = {threadDamage = ____exports.THREAD_DAMAGE, maxThreads = ____exports.MAX_THREADS},
    palette = {ball = "#f4f4f5", text = "#52525b", accent = "#e4e4e7"},
    mirrorPalette = {ball = "#9ca3af", text = "#1f2937", accent = "#9ca3af"},
    create = function(w, b) return __TS__New(____exports.CobwebAbility, w, b) end,
    drawPortrait = ____exports.drawCobwebPortrait
}
return ____exports
