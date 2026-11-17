-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayIndexOf = ____lualib.__TS__ArrayIndexOf
local __TS__ArraySplice = ____lualib.__TS__ArraySplice
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function ____exports.drawOrb(ctx, x, y, r, color, glow)
    ctx:save()
    ctx.shadowColor = glow
    ctx.shadowBlur = r * 0.9
    local g = ctx:createRadialGradient(
        x - r * 0.35,
        y - r * 0.35,
        r * 0.1,
        x,
        y,
        r
    )
    g:addColorStop(0, "#ffffff")
    g:addColorStop(0.25, glow)
    g:addColorStop(1, color)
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
--- Spiky white hair on top and a dark blindfold across the middle.
function ____exports.drawGojoFace(ctx, x, y, r)
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:clip()
    ctx.fillStyle = "#1e1b4b"
    ctx:fillRect(x - r, y - r * 0.24, r * 2, r * 0.48)
    ctx:restore()
    ctx:save()
    ctx.fillStyle = "#f1f0ff"
    ctx:beginPath()
    local spikes = 7
    ctx:moveTo(x - r * 0.95, y - r * 0.3)
    do
        local i = 0
        while i <= spikes do
            local a = math.pi + i / spikes * math.pi
            local tipR = r * (1.32 + i % 2 * 0.12)
            local valleyA = a + math.pi / spikes / 2
            ctx:lineTo(
                x + dm.cos(a) * tipR,
                y + dm.sin(a) * tipR - r * 0.05
            )
            if i < spikes then
                ctx:lineTo(
                    x + dm.cos(valleyA) * r * 0.92,
                    y + dm.sin(valleyA) * r * 0.92
                )
            end
            i = i + 1
        end
    end
    ctx:lineTo(x + r * 0.95, y - r * 0.3)
    ctx:quadraticCurveTo(x, y - r * 0.55, x - r * 0.95, y - r * 0.3)
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
____exports.ORBS = {blue = {
    radius = 15,
    speed = 290,
    color = "#2d9edb",
    glow = "#67e8f9",
    weight = 0.5,
    lifetime = 8
}, red = {
    radius = 16,
    speed = 290,
    color = "#e14c48",
    glow = "#fca5a5",
    weight = 0.32,
    lifetime = 8
}, purple = {
    radius = 22,
    speed = 170,
    color = "#a23bd3",
    glow = "#e879f9",
    weight = 0.18,
    lifetime = 7
}}
____exports.RED_DAMAGE = 7
____exports.PURPLE_DAMAGE = 15
____exports.BLUE_TICK_DAMAGE = 1
local BLUE_TICK_INTERVAL = 0.4
--- Blue orbs latch a tether onto an enemy within this centre distance.
local BLUE_RANGE = BALL_RADIUS * 5.2
local MAX_BLUE = 6
--- Minimum time between two orb spawns (s).
local SPAWN_SPACING = 0.6
--- 五条悟 — every wall bounce releases a cursed-technique orb that bounces
-- around the arena on its own. Blue ("苍") lingers and leeches the enemy
-- through a tether while close; red ("赫") explodes on contact; the rare
-- slow purple ("茈") hits hardest.
____exports.GojoAbility = __TS__Class()
local GojoAbility = ____exports.GojoAbility
GojoAbility.name = "GojoAbility"
__TS__ClassExtends(GojoAbility, Ability)
function GojoAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.orbs = {}
    self.sinceSpawn = SPAWN_SPACING
end
function GojoAbility.prototype.onWallBounce(self, e)
    if self.sinceSpawn < SPAWN_SPACING or self.owner.disarmed or not self.world.combatActive then
        return
    end
    self.sinceSpawn = 0
    local rng = self.world.rng
    local roll = rng:next()
    local kind = roll < ____exports.ORBS.blue.weight and "blue" or (roll < ____exports.ORBS.blue.weight + ____exports.ORBS.red.weight and "red" or "purple")
    if kind == "blue" then
        local blues = __TS__ArrayFilter(
            self.orbs,
            function(____, o) return o.kind == "blue" end
        )
        if #blues >= MAX_BLUE then
            __TS__ArraySplice(
                self.orbs,
                __TS__ArrayIndexOf(self.orbs, blues[1]),
                1
            )
        end
    end
    local base = dm.atan2(e.normal.y, e.normal.x)
    local a = base + rng:range(-1.1, 1.1)
    local sp = ____exports.ORBS[kind].speed
    local ____self_orbs_0 = self.orbs
    ____self_orbs_0[#____self_orbs_0 + 1] = {
        kind = kind,
        pos = {x = self.owner.pos.x, y = self.owner.pos.y},
        vel = {
            x = dm.cos(a) * sp,
            y = dm.sin(a) * sp
        },
        age = 0,
        tick = BLUE_TICK_INTERVAL
    }
    self.world.effects:burst(self.owner.pos, {
        count = 10,
        color = {____exports.ORBS[kind].glow, "#ffffff"},
        speed = {40, 160},
        size = {2, 4},
        life = {0.25, 0.5}
    })
    self.world:sound("place", 0.45, kind == "purple" and 0.6 or (kind == "red" and 0.9 or 1.3))
end
function GojoAbility.prototype.update(self, dt)
    self.sinceSpawn = self.sinceSpawn + dt
    local s = self.world.size
    local e = self.enemy
    local kept = {}
    for ____, o in ipairs(self.orbs) do
        do
            local spec = ____exports.ORBS[o.kind]
            o.age = o.age + dt
            local ____o_pos_1, ____x_2 = o.pos, "x"
            ____o_pos_1[____x_2] = ____o_pos_1[____x_2] + o.vel.x * dt
            local ____o_pos_3, ____y_4 = o.pos, "y"
            ____o_pos_3[____y_4] = ____o_pos_3[____y_4] + o.vel.y * dt
            local r = spec.radius
            if o.pos.x < r and o.vel.x < 0 then
                o.vel.x = -o.vel.x
            elseif o.pos.x > s - r and o.vel.x > 0 then
                o.vel.x = -o.vel.x
            end
            if o.pos.y < r and o.vel.y < 0 then
                o.vel.y = -o.vel.y
            elseif o.pos.y > s - r and o.vel.y > 0 then
                o.vel.y = -o.vel.y
            end
            if e.alive and self.world.combatActive then
                local d = dm.hypot(e.pos.x - o.pos.x, e.pos.y - o.pos.y)
                if o.kind == "blue" then
                    if d < BLUE_RANGE then
                        o.tick = o.tick - dt
                        if o.tick <= 0 then
                            o.tick = o.tick + BLUE_TICK_INTERVAL
                            self.world:damage(e, ____exports.BLUE_TICK_DAMAGE, {kind = "cursed", source = self.owner, at = e.pos})
                        end
                    else
                        o.tick = math.min(o.tick, BLUE_TICK_INTERVAL)
                    end
                elseif d < e.radius + r then
                    local dmg = o.kind == "red" and ____exports.RED_DAMAGE or ____exports.PURPLE_DAMAGE
                    local n = {x = (e.pos.x - o.pos.x) / (d or 1), y = (e.pos.y - o.pos.y) / (d or 1)}
                    self.world.effects:burst(o.pos, {
                        count = o.kind == "purple" and 26 or 16,
                        color = {spec.color, spec.glow, "#ffffff"},
                        speed = {80, 360},
                        size = {2, 5},
                        life = {0.3, 0.7}
                    })
                    self.world:damage(e, dmg, {
                        kind = "cursed",
                        source = self.owner,
                        at = o.pos,
                        knock = {x = n.x * 160, y = n.y * 160},
                        shake = o.kind == "purple" and 6 or 3
                    })
                    goto __continue8
                end
            end
            if o.age < spec.lifetime then
                kept[#kept + 1] = o
            end
        end
        ::__continue8::
    end
    self.orbs = kept
end
function GojoAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local e = self.enemy
    if not e.alive then
        return
    end
    ctx:save()
    ctx.strokeStyle = "rgba(186,230,253,0.75)"
    ctx.lineWidth = 1.3
    local t = self.world.time
    for ____, o in ipairs(self.orbs) do
        do
            if o.kind ~= "blue" then
                goto __continue24
            end
            local dx = e.pos.x - o.pos.x
            local dy = e.pos.y - o.pos.y
            local d = dm.hypot(dx, dy)
            if d >= BLUE_RANGE then
                goto __continue24
            end
            ctx.globalAlpha = fade * (1 - d / BLUE_RANGE) * 0.9 + 0.1
            local nx = -dy / (d or 1)
            local ny = dx / (d or 1)
            for ____, phase in ipairs({0, math.pi}) do
                ctx:beginPath()
                do
                    local i = 0
                    while i <= 12 do
                        local u = i / 12
                        local wob = dm.sin(u * math.pi * 3 + t * 14 + phase) * 4 * dm.sin(u * math.pi)
                        local x = o.pos.x + dx * u + nx * wob
                        local y = o.pos.y + dy * u + ny * wob
                        if i == 0 then
                            ctx:moveTo(x, y)
                        else
                            ctx:lineTo(x, y)
                        end
                        i = i + 1
                    end
                end
                ctx:stroke()
            end
        end
        ::__continue24::
    end
    ctx:restore()
end
function GojoAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    for ____, o in ipairs(self.orbs) do
        local spec = ____exports.ORBS[o.kind]
        local life = math.min(1, (spec.lifetime - o.age) / 0.4, o.age / 0.15)
        ctx:save()
        ctx.globalAlpha = fade * math.max(0, life)
        ____exports.drawOrb(
            ctx,
            o.pos.x,
            o.pos.y,
            spec.radius,
            spec.color,
            spec.glow
        )
        ctx:restore()
    end
end
function GojoAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    ____exports.drawGojoFace(ctx, o.pos.x, o.pos.y, o.radius)
end
function ____exports.drawGojoPortrait(ctx, cx, cy, r, color)
    ____exports.drawOrb(
        ctx,
        cx - r * 1.7,
        cy - r * 1.3,
        r * 0.42,
        ____exports.ORBS.blue.color,
        ____exports.ORBS.blue.glow
    )
    ____exports.drawOrb(
        ctx,
        cx + r * 1.7,
        cy - r * 1.1,
        r * 0.45,
        ____exports.ORBS.red.color,
        ____exports.ORBS.red.glow
    )
    ____exports.drawOrb(
        ctx,
        cx + r * 1.2,
        cy + r * 1.6,
        r * 0.6,
        ____exports.ORBS.purple.color,
        ____exports.ORBS.purple.glow
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy + r * 0.2,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawGojoFace(ctx, cx, cy + r * 0.2, r)
end
____exports.gojoDef = {
    id = "gojo",
    nameEn = "GOJO",
    ruleValues = {blueTickDamage = ____exports.BLUE_TICK_DAMAGE, redDamage = ____exports.RED_DAMAGE, purpleDamage = ____exports.PURPLE_DAMAGE},
    palette = {ball = "#fed989", text = "#ffffff", accent = "#fed989"},
    mirrorPalette = {ball = "#d6b4f5", text = "#ffffff", accent = "#c084fc"},
    create = function(w, b) return __TS__New(____exports.GojoAbility, w, b) end,
    drawPortrait = ____exports.drawGojoPortrait
}
return ____exports
