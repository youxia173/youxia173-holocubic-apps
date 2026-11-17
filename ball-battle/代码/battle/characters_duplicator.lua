-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local PIXEL_FONT = ____draw.PIXEL_FONT
local ____minions = require("characters.minions")
local Swarm = ____minions.Swarm
--- A short silver dagger sticking out of a minion in direction `a`.
function ____exports.drawDagger(ctx, x, y, a, r)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(a)
    ctx.fillStyle = "#e5e7eb"
    ctx.strokeStyle = "#6b7280"
    ctx.lineWidth = 1
    ctx:beginPath()
    ctx:moveTo(r * 0.6, -r * 0.18)
    ctx:lineTo(r * 1.65, 0)
    ctx:lineTo(r * 0.6, r * 0.18)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#78350f"
    ctx:fillRect(r * 0.4, -r * 0.3, r * 0.2, r * 0.6)
    ctx:restore()
end
local FIRST_WAVE = 0.3
____exports.WAVE_INTERVAL = 8
____exports.CLONES_PER_WAVE = 4
--- Clone HP, which also ticks down by one per second.
____exports.CLONE_HP = 5
local MARK_TIME = 0.4
local CLONE_RADIUS = BALL_RADIUS * 0.6
____exports.CLONE_DAMAGE = 2
local CLONE_COOLDOWN = 1
--- 复制者 — has no weapon of its own. Every few seconds it summons a swarm of
-- small dagger-wielding copies all over the arena; they hunt the enemy,
-- stabbing on contact, and crumble after a few seconds.
____exports.DuplicatorAbility = __TS__Class()
local DuplicatorAbility = ____exports.DuplicatorAbility
DuplicatorAbility.name = "DuplicatorAbility"
__TS__ClassExtends(DuplicatorAbility, Ability)
function DuplicatorAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.swarm = __TS__New(Swarm, {
        speed = 330,
        turnRate = 4,
        contactDamage = ____exports.CLONE_DAMAGE,
        contactCooldown = CLONE_COOLDOWN,
        kind = "stab",
        spawnDelay = 0.15
    })
    self.timer = FIRST_WAVE
    self.marks = {}
    self.markTimer = 0
end
function DuplicatorAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed and #self.marks == 0 then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.WAVE_INTERVAL
            self:markWave()
        end
    end
    if #self.marks > 0 then
        self.markTimer = self.markTimer - dt
        if self.markTimer <= 0 then
            self:releaseWave()
        end
    end
    self.swarm:update(self.world, self.owner, self.enemy, dt)
end
function DuplicatorAbility.prototype.markWave(self)
    local rng = self.world.rng
    local s = self.world.size
    self.marks = {}
    do
        local i = 0
        while i < ____exports.CLONES_PER_WAVE do
            local ____self_marks_0 = self.marks
            ____self_marks_0[#____self_marks_0 + 1] = {
                x = rng:range(CLONE_RADIUS, s - CLONE_RADIUS),
                y = rng:range(CLONE_RADIUS, s - CLONE_RADIUS)
            }
            i = i + 1
        end
    end
    self.markTimer = MARK_TIME
    self.world.effects:burst(self.owner.pos, {
        count = 18,
        color = {"#6a4cff", "#9a7cff", "#c4b5fd"},
        speed = {60, 220},
        size = {2, 4.5},
        life = {0.3, 0.6}
    })
    self.world:sound("place", 0.5, 0.5)
end
function DuplicatorAbility.prototype.releaseWave(self)
    local rng = self.world.rng
    for ____, m in ipairs(self.marks) do
        self.swarm:spawn(
            m,
            CLONE_RADIUS,
            ____exports.CLONE_HP,
            rng:range(0, math.pi * 2)
        )
    end
    self.marks = {}
    self.world:sound("throw", 0.5, 0.7)
end
function DuplicatorAbility.prototype.renderBack(self, ctx)
    if #self.marks == 0 or self.presence <= 0 then
        return
    end
    local u = 1 - self.markTimer / MARK_TIME
    ctx:save()
    ctx.strokeStyle = ("rgba(30,30,40," .. tostring(0.4 + 0.5 * u)) .. ")"
    ctx.fillStyle = ("rgba(120,120,130," .. tostring(0.15 * u)) .. ")"
    ctx.lineWidth = 1.5
    for ____, m in ipairs(self.marks) do
        ctx:beginPath()
        ctx:arc(
            m.x,
            m.y,
            CLONE_RADIUS * 0.4,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:stroke()
    end
    ctx:restore()
end
function DuplicatorAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, m in ipairs(self.swarm.minions) do
        local pop = clamp(m.age / 0.15, 0.2, 1)
        local r = m.radius * pop
        local a = dm.atan2(m.vel.y, m.vel.x)
        ____exports.drawDagger(
            ctx,
            m.pos.x,
            m.pos.y,
            a,
            r
        )
        ctx.fillStyle = self.owner.color
        ctx:beginPath()
        ctx:arc(
            m.pos.x,
            m.pos.y,
            r,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx.fillStyle = "#ffffff"
        ctx.font = (("700 " .. tostring(math.floor(r * 1.1 + 0.5))) .. "px ") .. PIXEL_FONT
        ctx.textAlign = "center"
        ctx.textBaseline = "middle"
        ctx:fillText(
            tostring(math.ceil(m.life)),
            m.pos.x,
            m.pos.y + 1
        )
    end
    ctx:restore()
end
function ____exports.drawDuplicatorPortrait(ctx, cx, cy, r, color)
    local spots = {
        {-1.9, -1.5, 0.6},
        {1.8, -1.6, 2.4},
        {1.9, 1.4, 3.5},
        {-1.7, 1.7, -0.7},
        {0.2, -2.3, 1.6}
    }
    for ____, ____value in ipairs(spots) do
        local dx = ____value[1]
        local dy = ____value[2]
        local a = ____value[3]
        local x = cx + dx * r
        local y = cy + dy * r
        ____exports.drawDagger(
            ctx,
            x,
            y,
            a,
            r * 0.42
        )
        ctx.fillStyle = color
        ctx:beginPath()
        ctx:arc(
            x,
            y,
            r * 0.42,
            0,
            math.pi * 2
        )
        ctx:fill()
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
____exports.duplicatorDef = {
    id = "duplicator",
    nameEn = "DUPLICATOR",
    ruleValues = {waveInterval = ____exports.WAVE_INTERVAL, clonesPerWave = ____exports.CLONES_PER_WAVE, cloneDamage = ____exports.CLONE_DAMAGE, cloneHp = ____exports.CLONE_HP},
    palette = {ball = "#888888", text = "#ffffff", accent = "#a3a3a3"},
    mirrorPalette = {ball = "#57534e", text = "#f5f5f4", accent = "#a8a29e"},
    create = function(w, b) return __TS__New(____exports.DuplicatorAbility, w, b) end,
    drawPortrait = ____exports.drawDuplicatorPortrait
}
return ____exports
