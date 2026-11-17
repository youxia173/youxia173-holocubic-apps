-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayEntries = ____lualib.__TS__ArrayEntries
local __TS__Iterator = ____lualib.__TS__Iterator
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__ArrayForEach = ____lualib.__TS__ArrayForEach
local __TS__ArrayFrom = ____lualib.__TS__ArrayFrom
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawPuddle
local dm = require("core.dmath")
local ____vec = require("core.vec")
local distSq = ____vec.distSq
local len = ____vec.len
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function drawPuddle(ctx, p, scale, color)
    ctx.fillStyle = color
    ctx:beginPath()
    __TS__ArrayForEach(
        p.shape,
        function(____, v, i)
            local x = p.pos.x + v.x * scale
            local y = p.pos.y + v.y * scale
            if i == 0 then
                ctx:moveTo(x, y)
            else
                ctx:lineTo(x, y)
            end
        end
    )
    ctx:closePath()
    ctx:fill()
end
local FIRST_SPIT = 0.75
____exports.SPIT_INTERVAL = 0.9
local GLOB_FLIGHT = 0.15
____exports.PUDDLE_RADIUS = BALL_RADIUS * 0.47
--- Extra reach for touching a puddle (the source footage is generous).
local TOUCH_SLACK = 5
____exports.MAX_PUDDLES = 12
local FRESH_TIME = 4
____exports.ACID_DAMAGE = 2
local ACID_TICK = 0.5
--- A puddle keeps burning this long after the last touch (s).
local LINGER = 0.5
--- Standing in several puddles multiplies each tick, up to this many.
____exports.MAX_STACK = 2
--- 强酸 — spits a glob of acid behind itself every 0.7 s. The puddles stay
-- for good. Touching acid sets the enemy burning for a while; standing in
-- several puddles at once makes each tick hurt more.
____exports.AcidAbility = __TS__Class()
local AcidAbility = ____exports.AcidAbility
AcidAbility.name = "AcidAbility"
__TS__ClassExtends(AcidAbility, Ability)
function AcidAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.globs = {}
    self.puddles = {}
    self.timer = FIRST_SPIT
    self.lastTouch = -math.huge
    self.nextTick = 0
end
function AcidAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.SPIT_INTERVAL
            self:spit()
        end
    end
    for ____, g in ipairs(self.globs) do
        g.t = g.t + dt
    end
    for ____, g in ipairs(self.globs) do
        if g.t >= GLOB_FLIGHT then
            self:land(g.to)
        end
    end
    self.globs = __TS__ArrayFilter(
        self.globs,
        function(____, g) return g.t < GLOB_FLIGHT end
    )
    self:burn()
end
function AcidAbility.prototype.spit(self)
    local o = self.owner
    local rng = self.world.rng
    local sp = len(o.vel) or 1
    local back = dm.atan2(-o.vel.y / sp, -o.vel.x / sp) + rng:range(-0.8, 0.8)
    local dist = BALL_RADIUS * rng:range(1.2, 2.4)
    local s = self.world.size
    local to = {
        x = math.min(
            s - ____exports.PUDDLE_RADIUS,
            math.max(
                ____exports.PUDDLE_RADIUS,
                o.pos.x + dm.cos(back) * dist
            )
        ),
        y = math.min(
            s - ____exports.PUDDLE_RADIUS,
            math.max(
                ____exports.PUDDLE_RADIUS,
                o.pos.y + dm.sin(back) * dist
            )
        )
    }
    local ____self_globs_0 = self.globs
    ____self_globs_0[#____self_globs_0 + 1] = {from = {x = o.pos.x, y = o.pos.y}, to = to, t = 0}
end
function AcidAbility.prototype.land(self, at)
    local rng = self.world.rng
    local sides = rng:int(5, 7)
    local shape = {}
    do
        local i = 0
        while i < sides do
            local a = i / sides * math.pi * 2 + rng:range(-0.25, 0.25)
            local r = ____exports.PUDDLE_RADIUS * rng:range(0.75, 1.15)
            shape[#shape + 1] = {
                x = dm.cos(a) * r,
                y = dm.sin(a) * r
            }
            i = i + 1
        end
    end
    local bubbles = {}
    do
        local i = 0
        while i < 5 do
            local a = rng:range(0, math.pi * 2)
            local r = ____exports.PUDDLE_RADIUS * 0.7 * math.sqrt(rng:next())
            bubbles[#bubbles + 1] = {
                x = dm.cos(a) * r,
                y = dm.sin(a) * r
            }
            i = i + 1
        end
    end
    if #self.puddles >= ____exports.MAX_PUDDLES then
        table.remove(self.puddles, 1)
    end
    local ____self_puddles_1 = self.puddles
    ____self_puddles_1[#____self_puddles_1 + 1] = {pos = {x = at.x, y = at.y}, born = self.world.time, shape = shape, bubbles = bubbles}
    self.world.effects:burst(at, {
        count = 6,
        color = {"#d2e498", "#84cc16"},
        speed = {30, 110},
        size = {2, 3.5},
        life = {0.2, 0.4}
    })
end
function AcidAbility.prototype.burn(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local now = self.world.time
    local reach = e.radius + ____exports.PUDDLE_RADIUS + TOUCH_SLACK
    local touching = 0
    for ____, p in ipairs(self.puddles) do
        if distSq(e.pos, p.pos) < reach * reach then
            touching = touching + 1
        end
    end
    if touching > 0 then
        if now - self.lastTouch > LINGER then
            self.nextTick = now
        end
        self.lastTouch = now
    end
    if now - self.lastTouch > LINGER or now < self.nextTick then
        return
    end
    self.nextTick = now + ACID_TICK
    local stack = math.min(
        ____exports.MAX_STACK,
        math.max(1, touching)
    )
    self.world:damage(e, ____exports.ACID_DAMAGE * stack, {kind = "acid", source = self.owner, at = e.pos})
end
function AcidAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    for ____, p in ipairs(self.puddles) do
        local age = now - p.born
        local grow = math.min(1, age / 0.18)
        local fresh = age < FRESH_TIME
        drawPuddle(ctx, p, grow, fresh and "#2a5a14" or "#1c441a")
        if fresh then
            ctx.fillStyle = "#a3e635"
            for ____, ____value in __TS__Iterator(__TS__ArrayEntries(p.bubbles)) do
                local i = ____value[1]
                local b = ____value[2]
                local pulse = 0.5 + 0.5 * dm.sin(now * 6 + i * 1.9)
                ctx:beginPath()
                ctx:arc(
                    p.pos.x + b.x * grow,
                    p.pos.y + b.y * grow,
                    1.2 + pulse * 1.6,
                    0,
                    math.pi * 2
                )
                ctx:fill()
            end
        end
    end
    ctx:restore()
end
function AcidAbility.prototype.renderFront(self, ctx)
    if self.presence <= 0 then
        return
    end
    ctx:save()
    ctx.fillStyle = "#d2e498"
    for ____, g in ipairs(self.globs) do
        local u = g.t / GLOB_FLIGHT
        ctx:beginPath()
        ctx:arc(
            g.from.x + (g.to.x - g.from.x) * u,
            g.from.y + (g.to.y - g.from.y) * u - dm.sin(u * math.pi) * 10,
            3.5,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    local e = self.enemy
    if e.alive and self.burning then
        ctx:beginPath()
        ctx:arc(
            e.pos.x,
            e.pos.y,
            e.radius,
            0,
            math.pi * 2
        )
        ctx:clip()
        ctx.fillStyle = "rgba(20,83,45,0.75)"
        local t = math.floor(self.world.time * 8)
        do
            local i = 0
            while i < 9 do
                local h = dm.sin((t + i * 7.3) * 12.9898) * 43758.5453
                local u = h - math.floor(h)
                local a = u * math.pi * 2
                local r = e.radius * (0.2 + 0.75 * (i * 0.37 % 1))
                ctx:beginPath()
                ctx:arc(
                    e.pos.x + dm.cos(a) * r,
                    e.pos.y + dm.sin(a) * r,
                    2.5,
                    0,
                    math.pi * 2
                )
                ctx:fill()
                i = i + 1
            end
        end
    end
    ctx:restore()
end
__TS__SetDescriptor(
    AcidAbility.prototype,
    "burning",
    {get = function(self)
        return self.world.time - self.lastTouch <= LINGER
    end},
    true
)
function ____exports.drawAcidPortrait(ctx, cx, cy, r, color)
    local blobs = {{-1.8, 1.2, "#1c441a"}, {-0.9, 1.9, "#2a5a14"}, {1.6, 1.5, "#1c441a"}, {1.9, -1.3, "#2a5a14"}}
    for ____, ____value in ipairs(blobs) do
        local dx = ____value[1]
        local dy = ____value[2]
        local c = ____value[3]
        local shape = __TS__ArrayFrom(
            {length = 6},
            function(____, _, i)
                local a = i / 6 * math.pi * 2
                local rr = r * 0.5 * (0.8 + 0.3 * dm.sin(i * 2.7 + dx))
                return {
                    x = dm.cos(a) * rr,
                    y = dm.sin(a) * rr
                }
            end
        )
        drawPuddle(ctx, {pos = {x = cx + dx * r, y = cy + dy * r}, shape = shape}, 1, c)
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
end
____exports.acidDef = {
    id = "acid",
    nameEn = "ACID BALL",
    ruleValues = {spitInterval = ____exports.SPIT_INTERVAL, acidDamage = ____exports.ACID_DAMAGE, maxStack = ____exports.MAX_STACK, maxPuddles = ____exports.MAX_PUDDLES},
    palette = {ball = "#0f542c", text = "#ffffff", accent = "#2f8a4f"},
    mirrorPalette = {ball = "#3f6212", text = "#ecfccb", accent = "#84cc16"},
    create = function(w, b) return __TS__New(____exports.AcidAbility, w, b) end,
    drawPortrait = ____exports.drawAcidPortrait
}
return ____exports
