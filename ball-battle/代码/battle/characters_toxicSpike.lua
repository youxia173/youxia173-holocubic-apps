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
local distanceToTriangle = ____geometry.distanceToTriangle
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____draw = require("render.draw")
local drawSpikeShape = ____draw.drawSpikeShape
local SPIKE_HEIGHT = 38
local SPIKE_HALF_WIDTH = 11
____exports.MAX_SPIKES = 22
local GROW_TIME = 0.18
____exports.SPIKE_DAMAGE = 3
--- Per-spike re-hit cooldown (s).
local SPIKE_COOLDOWN = 0.6
____exports.POISON_TICKS = 3
____exports.MAX_POISON_STACKS = 6
local SPIKE_KNOCK = 240
--- Spikes evicted by the cap fade out over this long.
local EVICT_FADE = 0.3
--- 毒刺 — every wall bounce plants a poisoned spike where it hit. Enemies
-- touching a spike take damage and gain a stack of poison that keeps
-- ticking. Spikes stay for the rest of the fight, so the arena slowly
-- becomes a minefield.
____exports.ToxicSpikeAbility = __TS__Class()
local ToxicSpikeAbility = ____exports.ToxicSpikeAbility
ToxicSpikeAbility.name = "ToxicSpikeAbility"
__TS__ClassExtends(ToxicSpikeAbility, Ability)
function ToxicSpikeAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.spikes = {}
end
function ToxicSpikeAbility.prototype.onWallBounce(self, e)
    if self.owner.disarmed then
        return
    end
    local tilt = self.world.rng:range(-0.28, 0.28)
    local c = dm.cos(tilt)
    local s = dm.sin(tilt)
    local n = e.normal
    local ____self_spikes_0 = self.spikes
    ____self_spikes_0[#____self_spikes_0 + 1] = {
        base = {x = e.point.x, y = e.point.y},
        normal = {x = n.x, y = n.y},
        dir = {x = n.x * c - n.y * s, y = n.x * s + n.y * c},
        born = self.world.time,
        lastHit = -math.huge,
        evicted = -1
    }
    local alive = __TS__ArrayFilter(
        self.spikes,
        function(____, sp) return sp.evicted < 0 end
    )
    if #alive > ____exports.MAX_SPIKES then
        alive[1].evicted = self.world.time
    end
    self.world.effects:burst(
        {x = e.point.x + n.x * 10, y = e.point.y + n.y * 10},
        {
            count = 8,
            color = {"#86efac", "#4ade80", "#a3e635"},
            shape = "smoke",
            speed = {20, 90},
            size = {5, 10},
            life = {0.4, 0.8},
            endScale = 2,
            direction = dm.atan2(n.y, n.x),
            spread = 1.2
        }
    )
    self.world:sound("place", 0.45, 1.2)
end
function ToxicSpikeAbility.prototype.geometry(self, sp)
    if sp.mature and sp.evicted < 0 then return sp.mature end
    local t = self.world.time
    local grow = clamp((t - sp.born) / GROW_TIME, 0, 1)
    local shrink = sp.evicted >= 0 and clamp(1 - (t - sp.evicted) / EVICT_FADE, 0, 1) or 1
    local h = SPIKE_HEIGHT * grow * shrink
    local w = SPIKE_HALF_WIDTH * (0.4 + 0.6 * grow) * shrink
    local tx = -sp.normal.y
    local ty = sp.normal.x
    local geometry = {tip = {x = sp.base.x + sp.dir.x * h, y = sp.base.y + sp.dir.y * h}, left = {x = sp.base.x + tx * w, y = sp.base.y + ty * w}, right = {x = sp.base.x - tx * w, y = sp.base.y - ty * w}}
    if grow==1 and sp.evicted<0 then sp.mature=geometry end
    return geometry
end
function ToxicSpikeAbility.prototype.update(self)
    local now = self.world.time
    for i=#self.spikes,1,-1 do
        local evicted=self.spikes[i].evicted
        if evicted>=0 and now-evicted>=EVICT_FADE then table.remove(self.spikes,i) end
    end
    local enemy = self.enemy
    if not enemy.alive then
        return
    end
    for ____, sp in ipairs(self.spikes) do
        do
            if sp.evicted >= 0 or now - sp.born < GROW_TIME * 0.6 then
                goto __continue10
            end
            if now - sp.lastHit < SPIKE_COOLDOWN then
                goto __continue10
            end
            -- All three triangle vertices lie within SPIKE_HEIGHT of the base.
            local reach=SPIKE_HEIGHT+enemy.radius
            if math.abs(enemy.pos.x-sp.base.x)>reach or math.abs(enemy.pos.y-sp.base.y)>reach then
                goto __continue10
            end
            local g = self:geometry(sp)
            if distanceToTriangle(enemy.pos, g.tip, g.left, g.right) >= enemy.radius then
                goto __continue10
            end
            sp.lastHit = now
            local dealt = self.world:damage(enemy, ____exports.SPIKE_DAMAGE, {
                kind = "spike",
                source = self.owner,
                at = g.tip,
                knock = {x = sp.normal.x * SPIKE_KNOCK, y = sp.normal.y * SPIKE_KNOCK},
                shake = 2
            })
            if dealt > 0 then
                enemy:applyPoison(____exports.POISON_TICKS, self.owner, ____exports.MAX_POISON_STACKS)
            end
        end
        ::__continue10::
    end
end
function ToxicSpikeAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha=fade
    local now = self.world.time
    for ____, sp in ipairs(self.spikes) do
        local g = self:geometry(sp)
        local base,tip=sp.base,g.tip
        local mx,my=(base.x+tip.x)*0.5,(base.y+tip.y)*0.5
        local width=math.max(1,math.floor((math.abs(g.left.x-g.right.x)+math.abs(g.left.y-g.right.y))*0.32))
        ctx:segment(base.x,base.y,mx,my,0x49882a,width)
        ctx:segment(mx,my,tip.x,tip.y,0x8ddb4f,math.max(1,width//3))
        local glow = 1 - (now - sp.lastHit) / 0.35
        if glow > 0 then
            ctx:disc(g.tip.x,g.tip.y,5,0xd9f99d)
        end
    end
    ctx:restore()
end
function ____exports.drawToxicSpikePortrait(ctx, cx, cy, r, color)
    local floor = cy + r * 1.75
    for ____, ____value in ipairs({{-1.7, 0.8}, {-0.95, 1.05}, {1, 0.95}, {1.65, 0.75}}) do
        local dx = ____value[1]
        local h = ____value[2]
        local x = cx + dx * r
        drawSpikeShape(ctx, {x = x, y = floor - h * r}, {x = x - r * 0.28, y = floor}, {x = x + r * 0.28, y = floor})
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy - r * 0.15,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.toxicSpikeDef = {
    id = "toxicSpike",
    nameEn = "TOXIC SPIKE",
    ruleValues = {spikeDamage = ____exports.SPIKE_DAMAGE, poisonTicks = ____exports.POISON_TICKS, maxPoisonStacks = ____exports.MAX_POISON_STACKS, maxSpikes = ____exports.MAX_SPIKES},
    palette = {ball = "#7cc520", text = "#ffffff", accent = "#84cc16"},
    mirrorPalette = {ball = "#166534", text = "#dcfce7", accent = "#22c55e"},
    create = function(w, b) return __TS__New(____exports.ToxicSpikeAbility, w, b) end,
    drawPortrait = ____exports.drawToxicSpikePortrait
}
return ____exports
