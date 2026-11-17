-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local easeOutBack, closestPointOnTriangle
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local pointInTriangle = ____geometry.pointInTriangle
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local dist = ____vec.dist
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function easeOutBack(u)
    local c = 1.9
    local v = u - 1
    return 1 + (c + 1) * v * v * v + c * v * v
end
function closestPointOnTriangle(p, tri)
    if pointInTriangle(p, tri.tip, tri.left, tri.right) then
        return {x = p.x, y = p.y}
    end
    local best = closestPointOnSegment(p, tri.left, tri.tip)
    local bestD = dist(p, best)
    for ____, c in ipairs({
        closestPointOnSegment(p, tri.tip, tri.right),
        closestPointOnSegment(p, tri.right, tri.left)
    }) do
        local d = dist(p, c)
        if d < bestD then
            best = c
            bestD = d
        end
    end
    return best
end
--- A grey steel spike: lit gradient face on one side, shaded face on the other, dark outline.
function ____exports.drawIronSpike(ctx, tip, left, right, alpha)
    if alpha == nil then
        alpha = 1
    end
    if alpha <= 0 then
        return
    end
    local midX = (left.x + right.x) / 2
    local midY = (left.y + right.y) / 2
    if dm.hypot(tip.x - midX, tip.y - midY) < 0.5 then
        return
    end
    ctx:save()
    ctx.globalAlpha = alpha
    ctx.lineJoin = "round"
    local dark = ctx:createLinearGradient(midX, midY, tip.x, tip.y)
    dark:addColorStop(0, "#3f434b")
    dark:addColorStop(1, "#6b7079")
    ctx:beginPath()
    ctx:moveTo(right.x, right.y)
    ctx:lineTo(tip.x, tip.y)
    ctx:lineTo(midX, midY)
    ctx:closePath()
    ctx.fillStyle = dark
    ctx:fill()
    local lit = ctx:createLinearGradient(midX, midY, tip.x, tip.y)
    lit:addColorStop(0, "#8b9099")
    lit:addColorStop(0.6, "#c4c8cf")
    lit:addColorStop(1, "#eef0f3")
    ctx:beginPath()
    ctx:moveTo(left.x, left.y)
    ctx:lineTo(tip.x, tip.y)
    ctx:lineTo(midX, midY)
    ctx:closePath()
    ctx.fillStyle = lit
    ctx:fill()
    ctx.strokeStyle = "rgba(255,255,255,0.55)"
    ctx.lineWidth = 0.8
    ctx:beginPath()
    ctx:moveTo(midX, midY)
    ctx:lineTo(tip.x, tip.y)
    ctx:stroke()
    ctx.strokeStyle = "#25282e"
    ctx.lineWidth = 1.3
    ctx:beginPath()
    ctx:moveTo(left.x, left.y)
    ctx:lineTo(tip.x, tip.y)
    ctx:lineTo(right.x, right.y)
    ctx:stroke()
    ctx:restore()
end
--- Delay between a wall bounce and its spike popping out (s).
____exports.SPIKE_DELAY = 0.65
____exports.SPIKE_DAMAGE = 5
--- The spike ball knows where its own spikes are and only grazes them.
____exports.SELF_DAMAGE = 1
____exports.MAX_SPIKES = 30
--- Per-spike, per-ball re-hit cooldown (s).
____exports.SPIKE_COOLDOWN = 0.4
local SPIKE_HALF_WIDTH = BALL_RADIUS * 0.5
local SPIKE_HEIGHT = BALL_RADIUS * 1.3
local GROW_TIME = 0.15
--- Extra reach of the hit test beyond the ball's radius.
local HIT_MARGIN = BALL_RADIUS * 0.12
--- Spikes evicted by the cap fade out over this long.
local EVICT_FADE = 0.25
--- 铁刺 (SPIKE) — every wall bounce leaves a puff of smoke, and a moment later
-- a permanent steel spike pops out of the wall at that spot. Spikes hurt ANY
-- ball that touches them, the spike ball included, so the arena slowly turns
-- into a hazard for both fighters.
____exports.SpikeAbility = __TS__Class()
local SpikeAbility = ____exports.SpikeAbility
SpikeAbility.name = "SpikeAbility"
__TS__ClassExtends(SpikeAbility, Ability)
function SpikeAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.pending = {}
    self.spikes = {}
end
function SpikeAbility.prototype.onWallBounce(self, e)
    if self.owner.disarmed or not self.world.combatActive then
        return
    end
    local n = e.normal
    local ____self_pending_0 = self.pending
    ____self_pending_0[#____self_pending_0 + 1] = {point = {x = e.point.x, y = e.point.y}, normal = {x = n.x, y = n.y}, due = self.world.time + ____exports.SPIKE_DELAY}
    local dir = dm.atan2(n.y, n.x)
    local puffAt = {x = e.point.x + n.x * BALL_RADIUS * 0.35, y = e.point.y + n.y * BALL_RADIUS * 0.35}
    self.world.effects:burst(puffAt, {
        count = 9,
        color = {"#f4f4f5", "#e4e4e7", "#d4d4d8"},
        shape = "smoke",
        speed = {15, 70},
        size = {BALL_RADIUS * 0.2, BALL_RADIUS * 0.36},
        life = {0.35, 0.5},
        endScale = 2,
        drag = 3.5,
        direction = dir,
        spread = 1.3,
        jitter = BALL_RADIUS * 0.25,
        front = false
    })
    self.world.effects:burst(e.point, {
        count = 4,
        color = {"#ffffff", "#e5e7eb"},
        shape = "spark",
        speed = {140, 300},
        size = {1.2, 2.4},
        life = {0.12, 0.28},
        direction = dir,
        spread = 1.1
    })
end
function SpikeAbility.prototype.update(self)
    local now = self.world.time
    self:spawnDue(now)
    for i=#self.spikes,1,-1 do
        local evicted=self.spikes[i].evicted
        if evicted>=0 and now-evicted>=EVICT_FADE then table.remove(self.spikes,i) end
    end
    if not self.world.combatActive then
        return
    end
    self:hitTest(self.enemy, now)
    self:hitTest(self.owner, now)
end
function SpikeAbility.prototype.spawnDue(self, now)
    if #self.pending == 0 or self.pending[1].due > now then
        return
    end
    local due = __TS__ArrayFilter(
        self.pending,
        function(____, p) return p.due <= now end
    )
    self.pending = __TS__ArrayFilter(
        self.pending,
        function(____, p) return p.due > now end
    )
    for ____, p in ipairs(due) do
        local ____self_spikes_1 = self.spikes
        ____self_spikes_1[#____self_spikes_1 + 1] = {
            base = p.point,
            normal = p.normal,
            born = now,
            lastHit = {-math.huge, -math.huge},
            evicted = -1
        }
        local alive = __TS__ArrayFilter(
            self.spikes,
            function(____, sp) return sp.evicted < 0 end
        )
        if #alive > ____exports.MAX_SPIKES then
            alive[1].evicted = now
        end
        self.world.effects:burst({x = p.point.x + p.normal.x * SPIKE_HEIGHT * 0.5, y = p.point.y + p.normal.y * SPIKE_HEIGHT * 0.5}, {
            count = 3,
            color = {"#ffffff", "#d1d5db"},
            shape = "spark",
            speed = {60, 160},
            size = {1, 2},
            life = {0.1, 0.2}
        })
        self.world:sound("place", 0.35, 0.75)
    end
end
function SpikeAbility.prototype.hitTest(self, ball, now)
    if not ball.alive then
        return
    end
    local ____self = ball == self.owner
    for ____, sp in ipairs(self.spikes) do
        do
            if sp.evicted >= 0 then
                goto __continue17
            end
            if now - sp.lastHit[ball.team + 1] < ____exports.SPIKE_COOLDOWN then
                goto __continue17
            end
            local reach=ball.radius+HIT_MARGIN+SPIKE_HEIGHT
            if math.abs(ball.pos.x-sp.base.x)>reach or math.abs(ball.pos.y-sp.base.y)>reach then
                goto __continue17
            end
            local tri = self:triangle(sp, false)
            local at = closestPointOnTriangle(ball.pos, tri)
            if dist(at, ball.pos) >= ball.radius + HIT_MARGIN then
                goto __continue17
            end
            sp.lastHit[ball.team + 1] = now
            if ____self then
                self.world:damage(ball, ____exports.SELF_DAMAGE, {kind = "ironSpike", at = at, shake = 1.5, noCredit = true})
            else
                self.world:damage(ball, ____exports.SPIKE_DAMAGE, {kind = "ironSpike", source = self.owner, at = at, shake = 1.5})
            end
        end
        ::__continue17::
    end
end
function SpikeAbility.prototype.triangle(self, sp, visual)
    if sp.mature and sp.evicted<0 then return sp.mature end
    local t = self.world.time
    local u = clamp((t - sp.born) / GROW_TIME, 0, 1)
    local grow = visual and easeOutBack(u) or u
    local shrink = sp.evicted >= 0 and clamp(1 - (t - sp.evicted) / EVICT_FADE, 0, 1) or 1
    local h = SPIKE_HEIGHT * grow * shrink
    local w = SPIKE_HALF_WIDTH * (0.35 + 0.65 * u) * shrink
    local n = sp.normal
    local tx = -n.y
    local ty = n.x
    local tri = {tip = {x = sp.base.x + n.x * h, y = sp.base.y + n.y * h}, left = {x = sp.base.x + tx * w, y = sp.base.y + ty * w}, right = {x = sp.base.x - tx * w, y = sp.base.y - ty * w}}
    if u==1 and sp.evicted<0 then sp.mature=tri end
    return tri
end
function SpikeAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    for _,sp in ipairs(self.spikes) do
        local tri=self:triangle(sp,true)
        local base,tip=sp.base,tri.tip
        local mx,my=(base.x+tip.x)*0.5,(base.y+tip.y)*0.5
        local width=math.max(1,math.floor((math.abs(tri.left.x-tri.right.x)+math.abs(tri.left.y-tri.right.y))*0.32))
        ctx.globalAlpha=fade*(sp.evicted<0 and 1 or clamp(1-(now-sp.evicted)/EVICT_FADE,0,1))
        ctx:segment(base.x,base.y,mx,my,0x737d89,width)
        ctx:segment(mx,my,tip.x,tip.y,0xd6e0eb,math.max(1,width//3))
    end
    ctx:restore()
end
function ____exports.drawSpikePortrait(ctx, cx, cy, r, color)
    local floor = cy + r * 1.8
    for ____, ____value in ipairs({{-1.75, 0.95}, {-1.25, 1.2}, {1.1, 1.25}, {1.6, 0.9}}) do
        local dx = ____value[1]
        local h = ____value[2]
        local x = cx + dx * r
        ____exports.drawIronSpike(ctx, {x = x, y = floor - h * r}, {x = x - r * 0.42, y = floor}, {x = x + r * 0.42, y = floor})
    end
    local wall = cx - r * 2.4
    local wy = cy - r * 1.05
    ____exports.drawIronSpike(ctx, {x = wall + r * 1.1, y = wy}, {x = wall, y = wy + r * 0.42}, {x = wall, y = wy - r * 0.42})
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy - r * 0.1,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    local sheen = ctx:createRadialGradient(
        cx - r * 0.35,
        cy - r * 0.5,
        r * 0.1,
        cx,
        cy - r * 0.1,
        r
    )
    sheen:addColorStop(0, "rgba(255,255,255,0.28)")
    sheen:addColorStop(1, "rgba(255,255,255,0)")
    ctx.fillStyle = sheen
    ctx:fill()
end
____exports.spikeDef = {
    id = "spike",
    nameEn = "SPIKE",
    ruleValues = {
        spikeDelay = ____exports.SPIKE_DELAY,
        spikeDamage = ____exports.SPIKE_DAMAGE,
        selfDamage = ____exports.SELF_DAMAGE,
        spikeCooldown = ____exports.SPIKE_COOLDOWN,
        maxSpikes = ____exports.MAX_SPIKES
    },
    palette = {ball = "#808088", text = "#ffffff", accent = "#9ca3af"},
    mirrorPalette = {ball = "#4b4f58", text = "#f4f4f5", accent = "#cbd5e1"},
    create = function(w, b) return __TS__New(____exports.SpikeAbility, w, b) end,
    drawPortrait = ____exports.drawSpikePortrait
}
return ____exports
