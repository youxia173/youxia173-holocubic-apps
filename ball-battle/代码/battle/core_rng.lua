-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__New = ____lualib.__TS__New
local ____exports = {}
--- Small, fast, seedable PRNG (mulberry32). Every source of randomness that can
-- influence a match outcome must come from a seeded Rng so a seed fully
-- reproduces a battle.
____exports.Rng = __TS__Class()
local Rng = ____exports.Rng
Rng.name = "Rng"
function Rng.prototype.____constructor(self, seed)
    self.state = 1 + seed % 2147483646
end
function Rng.prototype.next(self)
    self.state = 16807 * (self.state % 127773) - 2836 * math.floor(self.state / 127773)
    if self.state <= 0 then self.state = self.state + 2147483647 end
    return self.state / 2147483647
end
function Rng.prototype.range(self, min, max)
    return min + (max - min) * self:next()
end
function Rng.prototype.int(self, min, maxInclusive)
    return math.floor(self:range(min, maxInclusive + 1))
end
function Rng.prototype.chance(self, p)
    return self:next() < p
end
function Rng.prototype.sign(self)
    return self:next() < 0.5 and -1 or 1
end
function Rng.prototype.pick(self, items)
    return items[math.floor(self:next() * #items) + 1]
end
return ____exports
