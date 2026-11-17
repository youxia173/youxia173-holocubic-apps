-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____vec = require("core.vec")
local distSq = ____vec.distSq
local len = ____vec.len
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
function ____exports.drawShurikenStar(ctx, x, y, r, angle)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx:beginPath()
    do
        local i = 0
        while i < 4 do
            local a = i * math.pi / 2
            local tip = {
                x = dm.cos(a) * r,
                y = dm.sin(a) * r
            }
            local next = {
                x = dm.cos(a + math.pi / 2) * r,
                y = dm.sin(a + math.pi / 2) * r
            }
            if i == 0 then
                ctx:moveTo(tip.x, tip.y)
            end
            local mid = a + math.pi / 4
            ctx:quadraticCurveTo(
                dm.cos(mid) * r * 0.12,
                dm.sin(mid) * r * 0.12,
                next.x,
                next.y
            )
            i = i + 1
        end
    end
    ctx:closePath()
    local g = ctx:createLinearGradient(-r, -r, r, r)
    g:addColorStop(0, "#e2e8f0")
    g:addColorStop(0.5, "#a9b8d0")
    g:addColorStop(1, "#d0daf0")
    ctx.fillStyle = g
    ctx:fill()
    ctx.strokeStyle = "#64748b"
    ctx.lineWidth = 1
    ctx:stroke()
    ctx.fillStyle = "#f8fafc"
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        r * 0.26,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "#101830"
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        r * 0.12,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
____exports.STAR_DAMAGE = 5
local STAR_SPEED = 420
--- Collision reach added to the enemy's radius.
local STAR_HIT_RADIUS = 12
local STAR_DRAW_RADIUS = 20
local FIRST_VOLLEY_DELAY = 0.8
--- Pause after the last star of a volley before the next volley (s).
____exports.VOLLEY_COOLDOWN = 3.8
--- Gap between stars inside one volley (s).
local VOLLEY_SPACING = 0.375
____exports.MAX_VOLLEY = 4
--- Safety bounds; stars normally live until they hit.
local STAR_LIFETIME = 12
local MAX_STARS = 10
--- Volley size grows over the fight: 1, 1, 2, 3, 4, 5, 5, …
function ____exports.volleySize(index)
    return math.min(
        ____exports.MAX_VOLLEY,
        1 + math.floor(index * 0.8)
    )
end
--- 手里剑 — throws volleys of spinning stars along its own heading. Stars
-- ricochet off walls forever until they find the enemy. Volleys grow
-- larger as the fight goes on.
____exports.ShurikenAbility = __TS__Class()
local ShurikenAbility = ____exports.ShurikenAbility
ShurikenAbility.name = "ShurikenAbility"
__TS__ClassExtends(ShurikenAbility, Ability)
function ShurikenAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.stars = {}
    self.timer = FIRST_VOLLEY_DELAY
    self.volleyIndex = 0
    self.pending = 0
end
function ShurikenAbility.prototype.update(self, dt)
    self:updateThrowing(dt)
    self:updateStars(dt)
end
function ShurikenAbility.prototype.updateThrowing(self, dt)
    if not self.world.combatActive or self.owner.disarmed then
        return
    end
    self.timer = self.timer - dt
    if self.timer > 0 then
        return
    end
    if self.pending == 0 then
        self.pending = ____exports.volleySize(self.volleyIndex)
        self.volleyIndex = self.volleyIndex + 1
    end
    self:throwStar()
    self.pending = self.pending - 1
    self.timer = self.pending > 0 and VOLLEY_SPACING or ____exports.VOLLEY_COOLDOWN
end
function ShurikenAbility.prototype.throwStar(self)
    local o = self.owner
    local sp = len(o.vel)
    local dir = sp > 1 and ({x = o.vel.x / sp, y = o.vel.y / sp}) or ({x = 1, y = 0})
    if #self.stars >= MAX_STARS then
        table.remove(self.stars, 1)
    end
    local ____self_stars_0 = self.stars
    ____self_stars_0[#____self_stars_0 + 1] = {
        pos = {x = o.pos.x, y = o.pos.y},
        vel = {x = dir.x * STAR_SPEED, y = dir.y * STAR_SPEED},
        age = 0,
        spin = self.world.rng:range(0, math.pi * 2)
    }
    self.world:sound("throw", 0.5)
end
function ShurikenAbility.prototype.updateStars(self, dt)
    local s = self.world.size
    local e = self.enemy
    local r = STAR_DRAW_RADIUS * 0.6
    local kept = {}
    for ____, st in ipairs(self.stars) do
        do
            st.age = st.age + dt
            st.spin = st.spin + dt * 7
            local ____st_pos_1, ____x_2 = st.pos, "x"
            ____st_pos_1[____x_2] = ____st_pos_1[____x_2] + st.vel.x * dt
            local ____st_pos_3, ____y_4 = st.pos, "y"
            ____st_pos_3[____y_4] = ____st_pos_3[____y_4] + st.vel.y * dt
            if st.pos.x < r and st.vel.x < 0 then
                st.vel.x = -st.vel.x
            elseif st.pos.x > s - r and st.vel.x > 0 then
                st.vel.x = -st.vel.x
            end
            if st.pos.y < r and st.vel.y < 0 then
                st.vel.y = -st.vel.y
            elseif st.pos.y > s - r and st.vel.y > 0 then
                st.vel.y = -st.vel.y
            end
            local reach = e.radius + STAR_HIT_RADIUS
            if e.alive and self.world.combatActive and distSq(st.pos, e.pos) < reach * reach then
                self.world:damage(e, ____exports.STAR_DAMAGE, {kind = "shuriken", source = self.owner, at = st.pos})
                goto __continue11
            end
            if st.age < STAR_LIFETIME then
                kept[#kept + 1] = st
            end
        end
        ::__continue11::
    end
    self.stars = kept
end
function ShurikenAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, st in ipairs(self.stars) do
        local sp = len(st.vel) or 1
        ctx.strokeStyle = "rgba(203,213,225,0.25)"
        ctx.lineWidth = 3
        ctx:beginPath()
        ctx:moveTo(st.pos.x, st.pos.y)
        ctx:lineTo(st.pos.x - st.vel.x / sp * 26, st.pos.y - st.vel.y / sp * 26)
        ctx:stroke()
        ____exports.drawShurikenStar(
            ctx,
            st.pos.x,
            st.pos.y,
            STAR_DRAW_RADIUS,
            st.spin
        )
    end
    ctx:restore()
end
function ____exports.drawShurikenPortrait(ctx, cx, cy, r, color)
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
    ____exports.drawShurikenStar(
        ctx,
        cx + r * 1.7,
        cy - r * 1.2,
        r * 0.6,
        0.3
    )
    ____exports.drawShurikenStar(
        ctx,
        cx - r * 1.6,
        cy + r * 1.4,
        r * 0.5,
        1.1
    )
end
____exports.shurikenDef = {
    id = "shuriken",
    nameEn = "SHURIKEN",
    ruleValues = {starDamage = ____exports.STAR_DAMAGE, maxVolley = ____exports.MAX_VOLLEY, volleyCooldown = ____exports.VOLLEY_COOLDOWN},
    palette = {ball = "#31a7f9", text = "#ffffff", accent = "#3ca0f0"},
    mirrorPalette = {ball = "#1d4ed8", text = "#dbeafe", accent = "#3b82f6"},
    create = function(w, b) return __TS__New(____exports.ShurikenAbility, w, b) end,
    drawPortrait = ____exports.drawShurikenPortrait
}
return ____exports
