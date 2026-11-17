-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
--- A translucent blue copy of the ball with a soft glow. `alpha` 0..1 scales its opacity.
function ____exports.drawGhost(ctx, x, y, r, alpha)
    if alpha <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * alpha
    local glow = ctx:createRadialGradient(
        x,
        y,
        r * 0.8,
        x,
        y,
        r * 1.45
    )
    glow:addColorStop(0, "rgba(59,130,246,0.35)")
    glow:addColorStop(1, "rgba(59,130,246,0)")
    ctx.fillStyle = glow
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 1.45,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "rgba(42,119,253,0.4)"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "rgba(147,197,253,0.28)"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 0.62,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = "rgba(191,219,254,0.5)"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
local FIRST_DROP = 1.5
--- Time between ghost drops (s).
____exports.DROP_INTERVAL = 1.5
____exports.MAX_GHOSTS = 4
____exports.GHOST_RADIUS = BALL_RADIUS * 0.85
____exports.GHOST_DAMAGE = 9
--- A fresh ghost can't go off until it is this old (s).
____exports.ARM_TIME = 0.3
local FADE_IN = 0.2
local BLAST_SHOW = 0.25
--- 克隆 CLONE BALL — leaves translucent copies of itself where it has been.
-- A copy stays put until the enemy runs into it, then bursts: the enemy
-- takes damage and bounces off as if it had hit a solid ball.
____exports.CloneAbility = __TS__Class()
local CloneAbility = ____exports.CloneAbility
CloneAbility.name = "CloneAbility"
__TS__ClassExtends(CloneAbility, Ability)
function CloneAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.ghosts = {}
    self.blasts = {}
    self.timer = FIRST_DROP
end
function CloneAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.DROP_INTERVAL
            if #self.ghosts < ____exports.MAX_GHOSTS then
                self:drop()
            end
        end
    end
    for ____, g in ipairs(self.ghosts) do
        g.age = g.age + dt
    end
    for ____, b in ipairs(self.blasts) do
        b.age = b.age + dt
    end
    self.blasts = __TS__ArrayFilter(
        self.blasts,
        function(____, b) return b.age < BLAST_SHOW end
    )
    self:trigger()
end
function CloneAbility.prototype.drop(self)
    local at = {x = self.owner.pos.x, y = self.owner.pos.y}
    local ____self_ghosts_0 = self.ghosts
    ____self_ghosts_0[#____self_ghosts_0 + 1] = {
        pos = at,
        age = 0,
        phase = self.world.effects:random() * math.pi * 2
    }
    self.world.effects:burst(at, {
        count = 12,
        color = {"#bfdbfe", "#93c5fd", "#e0f2fe", "#ffffff"},
        shape = "spark",
        speed = {60, 200},
        size = {1.5, 3},
        life = {0.2, 0.45},
        jitter = ____exports.GHOST_RADIUS * 0.4
    })
    self.world:sound("place", 0.4, 1.3)
end
function CloneAbility.prototype.trigger(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local reach = e.radius + ____exports.GHOST_RADIUS
    local kept = {}
    for ____, g in ipairs(self.ghosts) do
        do
            local dx = e.pos.x - g.pos.x
            local dy = e.pos.y - g.pos.y
            local d2 = dx * dx + dy * dy
            if g.age < ____exports.ARM_TIME or d2 >= reach * reach then
                kept[#kept + 1] = g
                goto __continue14
            end
            self:burst(
                g,
                dx,
                dy,
                math.sqrt(d2)
            )
        end
        ::__continue14::
    end
    self.ghosts = kept
end
function CloneAbility.prototype.burst(self, g, dx, dy, d)
    local e = self.enemy
    local nx = d > 0.000001 and dx / d or 1
    local ny = d > 0.000001 and dy / d or 0
    if e.movable then
        local vn = e.vel.x * nx + e.vel.y * ny
        if vn < 0 then
            local ____e_vel_1, ____x_2 = e.vel, "x"
            ____e_vel_1[____x_2] = ____e_vel_1[____x_2] - 2 * vn * nx
            local ____e_vel_3, ____y_4 = e.vel, "y"
            ____e_vel_3[____y_4] = ____e_vel_3[____y_4] - 2 * vn * ny
        end
    end
    local at = {x = g.pos.x + nx * ____exports.GHOST_RADIUS, y = g.pos.y + ny * ____exports.GHOST_RADIUS}
    self.world:damage(e, ____exports.GHOST_DAMAGE, {kind = "ghost", source = self.owner, at = at, shake = 3})
    local ____self_blasts_5 = self.blasts
    ____self_blasts_5[#____self_blasts_5 + 1] = {pos = {x = g.pos.x, y = g.pos.y}, age = 0}
    local fx = self.world.effects
    fx:burst(g.pos, {
        count = 1,
        color = "#dbeafe",
        shape = "ring",
        speed = {0, 0},
        size = {BALL_RADIUS * 0.75, BALL_RADIUS * 0.75},
        life = {0.3, 0.3},
        endScale = 2
    })
    fx:burst(g.pos, {
        count = 16,
        color = {"#e5e7eb", "#d1d5db", "#f8fafc", "#cbd5e1"},
        shape = "smoke",
        speed = {60, 230},
        size = {8, 15},
        life = {0.5, 1},
        endScale = 1.8,
        drag = 3.2,
        jitter = ____exports.GHOST_RADIUS * 0.3
    })
    fx:burst(g.pos, {
        count = 8,
        color = {"#bfdbfe", "#ffffff"},
        shape = "spark",
        speed = {140, 320},
        size = {1.5, 3},
        life = {0.15, 0.35}
    })
end
function CloneAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    for ____, g in ipairs(self.ghosts) do
        local u = clamp(g.age / FADE_IN, 0, 1)
        local shimmer = 0.9 + 0.1 * dm.sin(now * 3 + g.phase)
        ____exports.drawGhost(
            ctx,
            g.pos.x,
            g.pos.y,
            ____exports.GHOST_RADIUS * (0.7 + 0.3 * u),
            u * shimmer
        )
    end
    ctx:restore()
end
function CloneAbility.prototype.renderFront(self, ctx)
    if #self.blasts == 0 then
        return
    end
    ctx:save()
    for ____, b in ipairs(self.blasts) do
        local u = b.age / BLAST_SHOW
        local r = BALL_RADIUS * (0.8 + 0.7 * u)
        local g = ctx:createRadialGradient(
            b.pos.x,
            b.pos.y,
            0,
            b.pos.x,
            b.pos.y,
            r
        )
        g:addColorStop(
            0,
            ("rgba(255,255,255," .. tostring(0.95 * (1 - u))) .. ")"
        )
        g:addColorStop(
            0.5,
            ("rgba(191,219,254," .. tostring(0.7 * (1 - u))) .. ")"
        )
        g:addColorStop(1, "rgba(96,165,250,0)")
        ctx.fillStyle = g
        ctx:beginPath()
        ctx:arc(
            b.pos.x,
            b.pos.y,
            r,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
function ____exports.drawClonePortrait(ctx, cx, cy, r, color)
    ____exports.drawGhost(
        ctx,
        cx - r * 1.45,
        cy + r * 1.3,
        r * 0.7,
        0.85
    )
    ____exports.drawGhost(
        ctx,
        cx - r * 1.4,
        cy - r * 0.8,
        r * 0.7,
        0.95
    )
    ____exports.drawGhost(
        ctx,
        cx + r * 1.35,
        cy - r * 1.35,
        r * 0.7,
        1
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx + r * 0.35,
        cy + r * 0.45,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.cloneDef = {
    id = "clone",
    nameEn = "CLONE BALL",
    ruleValues = {dropInterval = ____exports.DROP_INTERVAL, maxGhosts = ____exports.MAX_GHOSTS, ghostDamage = ____exports.GHOST_DAMAGE},
    palette = {ball = "#2a77fd", text = "#ffffff", accent = "#2f71f2"},
    mirrorPalette = {ball = "#1e3a8a", text = "#dbeafe", accent = "#60a5fa"},
    create = function(w, b) return __TS__New(____exports.CloneAbility, w, b) end,
    drawPortrait = ____exports.drawClonePortrait
}
return ____exports
