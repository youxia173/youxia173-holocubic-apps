-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawShard
local dm = require("core.dmath")
local ____vec = require("core.vec")
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function drawShard(ctx, pos, shape)
    -- A short bright sliver remains legible against the dark floor even
    -- when the arena holds all sixty pieces.
    local a, c = shape[1], shape[3]
    ctx:segment(pos.x+a.x, pos.y+a.y, pos.x+c.x, pos.y+c.y, 0xc4d7e7, 2)
end
____exports.MIN_SHARDS = 2
____exports.MAX_SHARDS = 5
____exports.SHARD_DAMAGE = 2
____exports.MAX_LIVE_SHARDS = 60
--- Collision radius of a shard.
local SHARD_RADIUS = BALL_RADIUS * 0.3
--- Shards skid this far into the arena before settling.
local SKID = BALL_RADIUS * 1
local SETTLE_RATE = 10
--- 玻璃渣 — every wall bounce shatters a handful of glass splinters onto the
-- floor by the wall. They stay until something rolls over them; each one
-- the enemy crosses cuts it for 1.
____exports.GlassAbility = __TS__Class()
local GlassAbility = ____exports.GlassAbility
GlassAbility.name = "GlassAbility"
__TS__ClassExtends(GlassAbility, Ability)
function GlassAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.shards = {}
end
function GlassAbility.prototype.onWallBounce(self, e)
    if self.owner.disarmed then
        return
    end
    local rng = self.world.rng
    local n = rng:int(____exports.MIN_SHARDS, ____exports.MAX_SHARDS)
    local inward = dm.atan2(e.normal.y, e.normal.x)
    do
        local i = 0
        while i < n do
            local a = inward + rng:range(-1.05, 1.05)
            local dist = SKID * rng:range(0.4, 1.4)
            local speed = dist * SETTLE_RATE
            local sides = rng:int(3, 5)
            local size = BALL_RADIUS * rng:range(0.15, 0.45)
            local rot = rng:range(0, math.pi * 2)
            local shape = {}
            do
                local k = 0
                while k < sides do
                    local t = rot + k / sides * math.pi * 2 + rng:range(-0.3, 0.3)
                    local r = size * rng:range(0.6, 1)
                    shape[#shape + 1] = {
                        x = dm.cos(t) * r,
                        y = dm.sin(t) * r
                    }
                    k = k + 1
                end
            end
            local ____self_shards_0 = self.shards
            ____self_shards_0[#____self_shards_0 + 1] = {
                pos = {x = e.point.x, y = e.point.y},
                vel = {
                    x = dm.cos(a) * speed,
                    y = dm.sin(a) * speed
                },
                shape = shape,
                born = self.world.time
            }
            i = i + 1
        end
    end
    while #self.shards > ____exports.MAX_LIVE_SHARDS do
        table.remove(self.shards, 1)
    end
    self.world.effects:burst(e.point, {
        count = 4,
        color = {"#e2e8f0", "#64748b"},
        speed = {40, 120},
        size = {1, 2.5},
        life = {0.15, 0.3}
    })
    self.world:sound("clack", 0.35, 2)
end
function GlassAbility.prototype.update(self, dt)
    local k = dm.exp(-SETTLE_RATE * dt)
    local s = self.world.size
    for ____, sh in ipairs(self.shards) do
        local ____sh_vel_1, ____x_2 = sh.vel, "x"
        ____sh_vel_1[____x_2] = ____sh_vel_1[____x_2] * k
        local ____sh_vel_3, ____y_4 = sh.vel, "y"
        ____sh_vel_3[____y_4] = ____sh_vel_3[____y_4] * k
        sh.pos.x = math.min(
            s - 4,
            math.max(4, sh.pos.x + sh.vel.x * dt)
        )
        sh.pos.y = math.min(
            s - 4,
            math.max(4, sh.pos.y + sh.vel.y * dt)
        )
    end
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local reach = e.radius + SHARD_RADIUS
    self.shards = __TS__ArrayFilter(
        self.shards,
        function(____, sh)
            if distSq(sh.pos, e.pos) >= reach * reach then
                return true
            end
            self.world:damage(e, ____exports.SHARD_DAMAGE, {kind = "glass", source = self.owner, at = sh.pos})
            return false
        end
    )
end
function GlassAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, sh in ipairs(self.shards) do
        drawShard(ctx, sh.pos, sh.shape)
    end
    ctx:restore()
end
function GlassAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local r = o.radius
    ctx:segment(o.pos.x-r*0.68,o.pos.y-r*0.40,o.pos.x-r*0.34,o.pos.y-r*0.66,0xf0f8ff,2)
    ctx:disc(o.pos.x+r*0.49,o.pos.y+r*0.38,r*0.09,0xb6d9e8)
end
function ____exports.drawGlassPortrait(ctx, cx, cy, r, color)
    local pieces = {
        {-1.9, 1.7, 0.3},
        {-1.4, 2, 1.4},
        {1.6, 1.8, 2.2},
        {2, 1.4, 0.9},
        {1.9, -1.6, 2.8}
    }
    for ____, ____value in ipairs(pieces) do
        local dx = ____value[1]
        local dy = ____value[2]
        local rot = ____value[3]
        local shape = __TS__ArrayMap(
            {0, 1, 2},
            function(____, k) return {
                x = dm.cos(rot + k * 2.1) * r * 0.32,
                y = dm.sin(rot + k * 2.1) * r * 0.32
            } end
        )
        drawShard(ctx, {x = cx + dx * r, y = cy + dy * r}, shape)
    end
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
    local g = ctx:createRadialGradient(
        cx - r * 0.35,
        cy - r * 0.35,
        r * 0.05,
        cx,
        cy,
        r * 0.9
    )
    g:addColorStop(0, "rgba(255,255,255,0.6)")
    g:addColorStop(1, "rgba(120,160,200,0.2)")
    ctx.fillStyle = g
    ctx:fill()
end
____exports.glassDef = {
    id = "glass",
    nameEn = "GLASS BALL",
    ruleValues = {minShards = ____exports.MIN_SHARDS, maxShards = ____exports.MAX_SHARDS, shardDamage = ____exports.SHARD_DAMAGE, maxLiveShards = ____exports.MAX_LIVE_SHARDS},
    palette = {ball = "#a9cce0", text = "#ffffff", accent = "#b8c8d8"},
    mirrorPalette = {ball = "#64748b", text = "#f1f5f9", accent = "#94a3b8"},
    create = function(w, b) return __TS__New(____exports.GlassAbility, w, b) end,
    drawPortrait = ____exports.drawGlassPortrait
}
return ____exports
