-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawSparks
local dm = require("core.dmath")
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
function drawSparks(ctx, cx, cy, r0, r1, count, t)
    ctx:save()
    ctx.strokeStyle = "#fef9c3"
    ctx.lineWidth = 1.4
    ctx.lineCap = "round"
    ctx:beginPath()
    do
        local i = 0
        while i < count do
            local k = math.floor(t * 12) * 31 + i * 97
            local function h(n)
                local x = dm.sin(n * 12.9898 + k * 78.233) * 43758.5453
                return x - math.floor(x)
            end
            local a = h(1) * math.pi * 2
            local rr = r0 + (r1 - r0) * h(2)
            local len = 4 + h(3) * 7
            local x = cx + dm.cos(a) * rr
            local y = cy + dm.sin(a) * rr
            local dir = a + math.pi / 2 + (h(4) - 0.5)
            ctx:moveTo(x, y)
            ctx:lineTo(
                x + dm.cos(dir) * len * 0.5 + (h(5) - 0.5) * 3,
                y + dm.sin(dir) * len * 0.5 + (h(6) - 0.5) * 3
            )
            ctx:lineTo(
                x + dm.cos(dir) * len,
                y + dm.sin(dir) * len
            )
            i = i + 1
        end
    end
    ctx:stroke()
    ctx:restore()
end
____exports.STUN_DURATION = 3
____exports.SHOCK_DAMAGE = 4
local SHOCK_INTERVAL = 0.5
____exports.SHOCK_TICKS = 5
--- Re-apply cooldown measured from the start of a stun (s).
____exports.SHOCK_COOLDOWN = 3.5
local AURA_SPARKS = 9
--- 雷电 — body contact electrocutes the enemy: it freezes in place for a few
-- seconds and takes a burst of shock damage over time. Its weapon keeps
-- working while frozen.
____exports.ElectricAbility = __TS__Class()
local ElectricAbility = ____exports.ElectricAbility
ElectricAbility.name = "ElectricAbility"
__TS__ClassExtends(ElectricAbility, Ability)
function ElectricAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.shock = nil
    self.cooldown = 0
    self.auraSeed = 0
end
function ElectricAbility.prototype.onBallContact(self, c)
    if self.shock or self.cooldown > 0 or self.owner.disarmed or not self.world.combatActive then
        return
    end
    local target = c.other
    if target.invulnerable then
        return
    end
    target:applyRoot(____exports.STUN_DURATION)
    self.shock = {target = target, ticksLeft = ____exports.SHOCK_TICKS, timer = SHOCK_INTERVAL, age = 0}
    self.cooldown = ____exports.SHOCK_COOLDOWN
    self.world.effects:burst(c.point, {
        count = 14,
        color = {"#fef08a", "#ffffff", "#facc15"},
        shape = "spark",
        speed = {150, 420},
        size = {1.5, 3.5},
        life = {0.15, 0.35}
    })
    self.world:sound("zap", 0.9)
end
function ElectricAbility.prototype.update(self, dt)
    self.cooldown = math.max(0, self.cooldown - dt)
    self.auraSeed = self.auraSeed + dt
    local sh = self.shock
    if not sh then
        return
    end
    sh.age = sh.age + dt
    if not sh.target.alive or not self.world.combatActive or sh.age >= ____exports.STUN_DURATION then
        self.shock = nil
        return
    end
    sh.timer = sh.timer - dt
    if sh.timer > 0 or sh.ticksLeft <= 0 then
        return
    end
    sh.timer = sh.timer + SHOCK_INTERVAL
    sh.ticksLeft = sh.ticksLeft - 1
    self.world:damage(sh.target, ____exports.SHOCK_DAMAGE, {kind = "shock", source = self.owner})
end
function ElectricAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    local pulse = 0.5 + 0.5 * dm.sin(self.auraSeed * 2.3) * dm.sin(self.auraSeed * 0.9 + 1)
    local r = o.radius * (1.4 + 0.5 * pulse)
    local g = ctx:createRadialGradient(
        o.pos.x,
        o.pos.y,
        o.radius * 0.8,
        o.pos.x,
        o.pos.y,
        r
    )
    g:addColorStop(0, "rgba(250,204,21,0.28)")
    g:addColorStop(1, "rgba(250,204,21,0)")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawSparks(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * 1.05,
        r,
        math.floor(AURA_SPARKS * (0.4 + 0.6 * pulse)),
        self.auraSeed
    )
end
function ElectricAbility.prototype.renderFront(self, ctx)
    local sh = self.shock
    if not sh or self.presence <= 0 then
        return
    end
    local t = sh.target
    ctx:save()
    ctx.globalAlpha = 0.35
    ctx.fillStyle = "#fef3c7"
    ctx:beginPath()
    ctx:arc(
        t.pos.x,
        t.pos.y,
        t.radius,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
    drawSparks(
        ctx,
        t.pos.x,
        t.pos.y,
        t.radius * 0.85,
        t.radius * 1.25,
        7,
        self.auraSeed * 3
    )
end
function ____exports.drawElectricPortrait(ctx, cx, cy, r, color)
    local g = ctx:createRadialGradient(
        cx,
        cy,
        r * 0.8,
        cx,
        cy,
        r * 1.9
    )
    g:addColorStop(0, "rgba(250,204,21,0.35)")
    g:addColorStop(1, "rgba(250,204,21,0)")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 1.9,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawSparks(
        ctx,
        cx,
        cy,
        r * 1.05,
        r * 1.8,
        12,
        3.7
    )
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
____exports.electricDef = {
    id = "electric",
    nameEn = "ELECTRIC",
    ruleValues = {stunDuration = ____exports.STUN_DURATION, shockDamage = ____exports.SHOCK_DAMAGE, shockTicks = ____exports.SHOCK_TICKS, shockCooldown = ____exports.SHOCK_COOLDOWN},
    palette = {ball = "#f5d129", text = "#ffffff", accent = "#facc15"},
    mirrorPalette = {ball = "#a16207", text = "#fef9c3", accent = "#eab308"},
    create = function(w, b) return __TS__New(____exports.ElectricAbility, w, b) end,
    drawPortrait = ____exports.drawElectricPortrait
}
return ____exports
