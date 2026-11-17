-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local BASE_SPEED = ____constants.BASE_SPEED
local ____registry = require("characters.registry")
local CHARACTERS = ____registry.CHARACTERS
local FIRST_ROLL = 0.7
--- Neutral pause between two forms (s).
____exports.NEUTRAL_TIME = 0.5
--- Colour-cycling roll before a form locks in (s).
local ROLL_TIME = 0.8
local ROLL_FLICKER = 0.15
--- How long each borrowed form lasts (s).
____exports.FORM_TIME = 12
--- Borrowed forms hit harder: every transformation restarts the form's
-- cooldowns and ramp-ups, which this compensates for.
____exports.FORM_DAMAGE_BONUS = 1.5
local NEUTRAL_COLOR = "#2a1650"
--- 模仿者 — has no weapon of its own. It keeps rolling a random character
-- from the roster and becomes it for a few seconds, using that character's
-- full ability, then goes back to neutral and rolls again. HP carries over.
____exports.MimicAbility = __TS__Class()
local MimicAbility = ____exports.MimicAbility
MimicAbility.name = "MimicAbility"
__TS__ClassExtends(MimicAbility, Ability)
function MimicAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.phase = "neutral"
    self.timer = FIRST_ROLL
    self.form = nil
    self.formDef = nil
    self.next = nil
    self.baseColor = owner.color
    self.baseText = owner.textColor
    owner.color = NEUTRAL_COLOR
end
function MimicAbility.prototype.prePhysics(self, dt)
    local ____opt_0 = self.form
    if ____opt_0 ~= nil then
        ____opt_0:prePhysics(dt)
    end
end
function MimicAbility.prototype.update(self, dt)
    local o = self.owner
    local blocked = o.disarmed or o.rooted or not self.world.combatActive
    if self.phase ~= "form" and not blocked then
        self.timer = self.timer - dt
    end
    repeat
        local ____switch6 = self.phase
        local ____cond6 = ____switch6 == "neutral"
        if ____cond6 then
            if self.timer <= 0 then
                self.phase = "roll"
                self.timer = ROLL_TIME
                self.next = self.world.rng:pick(self.pool)
                self.world:sound("roll", 0.3, 0.7)
            end
            break
        end
        ____cond6 = ____cond6 or ____switch6 == "roll"
        if ____cond6 then
            o.color = self.pool[math.floor(self.world.time / ROLL_FLICKER) % #self.pool + 1].palette.ball
            if self.timer <= 0 then
                self:transform()
            end
            break
        end
        ____cond6 = ____cond6 or ____switch6 == "form"
        if ____cond6 then
            self.timer = self.timer - dt
            local ____opt_2 = self.form
            if ____opt_2 ~= nil then
                ____opt_2:update(dt)
            end
            if self.timer <= 0 then
                self:revert()
            end
            break
        end
    until true
end
function MimicAbility.prototype.transform(self)
    local def = self.next or self.world.rng:pick(self.pool)
    local o = self.owner
    self.formDef = def
    self.form = def.create(self.world, o)
    self.phase = "form"
    self.timer = ____exports.FORM_TIME
    o.color = def.palette.ball
    o.textColor = def.palette.text
    self.world.effects:burst(o.pos, {
        count = 22,
        color = {def.palette.accent, "#ffffff"},
        speed = {80, 260},
        size = {2, 4.5},
        life = {0.3, 0.6}
    })
    self.world:sound("jackpot", 0.5, 0.8)
end
function MimicAbility.prototype.revert(self)
    self:clearFormState()
    self.form = nil
    self.formDef = nil
    self.phase = "neutral"
    self.timer = ____exports.NEUTRAL_TIME
    self.owner.color = NEUTRAL_COLOR
    self.owner.textColor = self.baseText
    self.world.effects:burst(self.owner.pos, {
        count = 16,
        color = {"#7c3aed", "#c4b5fd"},
        speed = {60, 200},
        size = {2, 4},
        life = {0.3, 0.5}
    })
end
function MimicAbility.prototype.clearFormState(self)
    local o = self.owner
    local e = self.enemy
    o.pinned = false
    o.invulnerable = false
    o.attachedTo = nil
    o.baseSpeed = BASE_SPEED
    o.radius = BALL_RADIUS
    o.mass = 1
    local s = self.world.size
    o.pos.x = clamp(o.pos.x, o.radius, s - o.radius)
    o.pos.y = clamp(o.pos.y, o.radius, s - o.radius)
    if e.attachedTo == o then
        e.attachedTo = nil
    end
    e.opacity = 1
    e.drawScale = 1
    if e.rooted then
        e:endRoot()
    end
end
function MimicAbility.prototype.onWallBounce(self, e)
    local ____opt_4 = self.form
    if ____opt_4 ~= nil then
        ____opt_4:onWallBounce(e)
    end
end
function MimicAbility.prototype.onBallContact(self, c)
    local ____opt_6 = self.form
    if ____opt_6 ~= nil then
        ____opt_6:onBallContact(c)
    end
end
function MimicAbility.prototype.onOwnerDamaged(self, amount, opts)
    local ____opt_8 = self.form
    if ____opt_8 ~= nil then
        ____opt_8:onOwnerDamaged(amount, opts)
    end
end
function MimicAbility.prototype.collidesWith(self, other)
    local ____table_form_10
    if self.form then
        ____table_form_10 = self.form:collidesWith(other)
    else
        ____table_form_10 = true
    end
    return ____table_form_10
end
function MimicAbility.prototype.renderBack(self, ctx)
    local ____opt_11 = self.form
    if ____opt_11 ~= nil then
        ____opt_11:renderBack(ctx)
    end
end
function MimicAbility.prototype.renderOverlay(self, ctx)
    local ____opt_13 = self.form
    if ____opt_13 ~= nil then
        ____opt_13:renderOverlay(ctx)
    end
end
function MimicAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    if self.phase == "neutral" then
        local g = ctx:createRadialGradient(
            o.pos.x,
            o.pos.y,
            o.radius * 0.8,
            o.pos.x,
            o.pos.y,
            o.radius * 1.5
        )
        g:addColorStop(0, "rgba(139,92,246,0.35)")
        g:addColorStop(1, "rgba(139,92,246,0)")
        ctx.fillStyle = g
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            o.radius * 1.5,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    local ____opt_15 = self.form
    if ____opt_15 ~= nil then
        ____opt_15:renderUnderBall(ctx)
    end
end
function MimicAbility.prototype.renderOverBall(self, ctx)
    local ____opt_17 = self.form
    if ____opt_17 ~= nil then
        ____opt_17:renderOverBall(ctx)
    end
    local o = self.owner
    if self.phase == "form" and self.formDef then
        ctx:save()
        ctx.strokeStyle = self.formDef.palette.accent
        ctx.globalAlpha = 0.8
        ctx.lineWidth = 2.5
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            o.radius + 4,
            -math.pi / 2,
            -math.pi / 2 + self.timer / ____exports.FORM_TIME * math.pi * 2
        )
        ctx:stroke()
        ctx:restore()
    end
end
function MimicAbility.prototype.renderFront(self, ctx)
    local ____opt_19 = self.form
    if ____opt_19 ~= nil then
        ____opt_19:renderFront(ctx)
    end
end
__TS__SetDescriptor(
    MimicAbility.prototype,
    "pool",
    {get = function(self)
        return __TS__ArrayFilter(
            CHARACTERS,
            function(____, c) return c.id ~= "mimic" end
        )
    end},
    true
)
__TS__SetDescriptor(
    MimicAbility.prototype,
    "borrowedCharacter",
    {get = function(self)
        local ____temp_21
        if self.phase == "form" then
            ____temp_21 = self.formDef
        else
            ____temp_21 = nil
        end
        return ____temp_21
    end},
    true
)
__TS__SetDescriptor(
    MimicAbility.prototype,
    "outgoingDamageScale",
    {get = function(self)
        return self.form and ____exports.FORM_DAMAGE_BONUS or 1
    end},
    true
)
__TS__SetDescriptor(
    MimicAbility.prototype,
    "ownColor",
    {get = function(self)
        return self.baseColor
    end},
    true
)
function ____exports.drawMimicPortrait(ctx, cx, cy, r, color)
    local ghosts = {{-1.5, -1.3, "#8e1b1b"}, {1.6, -1.2, "#8b5cf6"}, {1.4, 1.5, "#f5b326"}, {-1.5, 1.4, "#7cc520"}}
    for ____, ____value in ipairs(ghosts) do
        local dx = ____value[1]
        local dy = ____value[2]
        local c = ____value[3]
        ctx.globalAlpha = 0.45
        ctx.fillStyle = c
        ctx:beginPath()
        ctx:arc(
            cx + dx * r,
            cy + dy * r,
            r * 0.55,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx.globalAlpha = 1
    local g = ctx:createRadialGradient(
        cx,
        cy,
        r * 0.8,
        cx,
        cy,
        r * 1.4
    )
    g:addColorStop(0, "rgba(139,92,246,0.45)")
    g:addColorStop(1, "rgba(139,92,246,0)")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 1.4,
        0,
        math.pi * 2
    )
    ctx:fill()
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
____exports.mimicDef = {
    id = "mimic",
    nameEn = "MIMIC BALL",
    ruleValues = {formTime = ____exports.FORM_TIME, formDamageBonus = ____exports.FORM_DAMAGE_BONUS, neutralTime = ____exports.NEUTRAL_TIME},
    palette = {ball = "#2a1650", text = "#ffffff", accent = "#8b5cf6"},
    mirrorPalette = {ball = "#3f1d38", text = "#fce7f3", accent = "#db2777"},
    create = function(w, b) return __TS__New(____exports.MimicAbility, w, b) end,
    drawPortrait = ____exports.drawMimicPortrait
}
return ____exports
