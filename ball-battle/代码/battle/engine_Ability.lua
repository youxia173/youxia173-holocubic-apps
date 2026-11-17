-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local ____exports = {}
--- A character's weapon / special behaviour. Each ball owns exactly one
-- ability. Hooks are invoked by the World in this order every fixed step:
-- 
--   prePhysics → (integrate, walls → onWallBounce, ball contacts → onBallContact)
--   → update → statuses
-- 
-- Rendering hooks receive a context already transformed into world units.
____exports.Ability = __TS__Class()
local Ability = ____exports.Ability
Ability.name = "Ability"
function Ability.prototype.____constructor(self, world, owner)
    self.world = world
    self.owner = owner
end
function Ability.prototype.prePhysics(self, _dt)
end
function Ability.prototype.update(self, _dt)
end
function Ability.prototype.onWallBounce(self, _e)
end
function Ability.prototype.onBallContact(self, _c)
end
function Ability.prototype.onOwnerDamaged(self, _amount, _opts)
end
function Ability.prototype.collidesWith(self, _other)
    return true
end
function Ability.prototype.renderBack(self, _ctx)
end
function Ability.prototype.renderOverlay(self, _ctx)
end
function Ability.prototype.renderUnderBall(self, _ctx)
end
function Ability.prototype.renderOverBall(self, _ctx)
end
function Ability.prototype.renderFront(self, _ctx)
end
__TS__SetDescriptor(
    Ability.prototype,
    "enemy",
    {get = function(self)
        return self.world:opponentOf(self.owner)
    end},
    true
)
__TS__SetDescriptor(
    Ability.prototype,
    "presence",
    {get = function(self)
        if self.owner.alive then
            return 1
        end
        return math.max(0, 1 - (self.world.time - self.owner.deathTime) / 0.8)
    end},
    true
)
__TS__SetDescriptor(
    Ability.prototype,
    "outgoingDamageScale",
    {get = function(self)
        return 1
    end},
    true
)
return ____exports
