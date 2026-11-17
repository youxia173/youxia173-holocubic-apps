-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local ____exports = {}
local dm = require("core.dmath")
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local BASE_SPEED = ____constants.BASE_SPEED
local STARTING_HP = ____constants.STARTING_HP
____exports.Ball = __TS__Class()
local Ball = ____exports.Ball
Ball.name = "Ball"
function Ball.prototype.____constructor(self, init)
    self.radius = BALL_RADIUS
    self.mass = 1
    self.baseSpeed = BASE_SPEED
    self.hp = STARTING_HP
    self.maxHp = STARTING_HP
    self.alive = true
    self.deathTime = -1
    self.pinned = false
    self.attachedTo = nil
    self.drawScale = 1
    self.opacity = 1
    self.invulnerable = false
    self.flash = 0
    self.poison = {}
    self.slowTimer = 0
    self.slowFactor = 1
    self.rootTimer = 0
    self.rootHeading = 0
    self.disarmTimer = 0
    self.id = init.id
    self.team = init.team
    self.charId = init.charId
    self.color = init.color
    self.textColor = init.textColor
    self.pos = init.pos
    self.vel = init.vel
end
function Ball.prototype.applyDisarm(self, duration)
    self.disarmTimer = math.max(self.disarmTimer, duration)
end
function Ball.prototype.applySlow(self, factor, duration)
    if self.slowTimer <= 0 or factor <= self.slowFactor then
        self.slowFactor = factor
    end
    self.slowTimer = math.max(self.slowTimer, duration)
end
function Ball.prototype.applyRoot(self, duration)
    if self.rootTimer <= 0 and (self.vel.x ~= 0 or self.vel.y ~= 0) then
        self.rootHeading = dm.atan2(self.vel.y, self.vel.x)
    end
    self.rootTimer = math.max(self.rootTimer, duration)
    self.vel = {x = 0, y = 0}
end
function Ball.prototype.endRoot(self)
    if self.rootTimer <= 0 then
        return
    end
    self.rootTimer = 0
    local s = self.baseSpeed * 0.5
    self.vel = {
        x = dm.cos(self.rootHeading) * s,
        y = dm.sin(self.rootHeading) * s
    }
end
function Ball.prototype.tickRoot(self, dt)
    if self.rootTimer <= 0 then
        return
    end
    self.rootTimer = math.max(0, self.rootTimer - dt)
    self.vel = {x = 0, y = 0}
    if self.rootTimer == 0 then
        local s = self.baseSpeed * 0.5
        self.vel = {
            x = dm.cos(self.rootHeading) * s,
            y = dm.sin(self.rootHeading) * s
        }
    end
end
function Ball.prototype.applyPoison(self, ticks, source, maxStacks)
    if #self.poison >= maxStacks then
        __TS__ArraySort(
            self.poison,
            function(____, a, b) return a.ticksLeft - b.ticksLeft end
        )
        self.poison[1].ticksLeft = ticks
        return
    end
    local ____self_poison_0 = self.poison
    ____self_poison_0[#____self_poison_0 + 1] = {ticksLeft = ticks, timer = 1, source = source}
end
__TS__SetDescriptor(
    Ball.prototype,
    "speedFactor",
    {get = function(self)
        return self.slowTimer > 0 and self.slowFactor or 1
    end},
    true
)
__TS__SetDescriptor(
    Ball.prototype,
    "rooted",
    {get = function(self)
        return self.rootTimer > 0
    end},
    true
)
__TS__SetDescriptor(
    Ball.prototype,
    "movable",
    {get = function(self)
        return not self.pinned and self.rootTimer <= 0
    end},
    true
)
__TS__SetDescriptor(
    Ball.prototype,
    "disarmed",
    {get = function(self)
        return self.disarmTimer > 0
    end},
    true
)
__TS__SetDescriptor(
    Ball.prototype,
    "poisonStacks",
    {get = function(self)
        return #self.poison
    end},
    true
)
return ____exports
