-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____exports = {}
local dm = require("core.dmath")
____exports.vec = function(x, y)
    if x == nil then
        x = 0
    end
    if y == nil then
        y = 0
    end
    return {x = x, y = y}
end
____exports.copy = function(v) return {x = v.x, y = v.y} end
____exports.add = function(a, b) return {x = a.x + b.x, y = a.y + b.y} end
____exports.sub = function(a, b) return {x = a.x - b.x, y = a.y - b.y} end
____exports.scale = function(v, s) return {x = v.x * s, y = v.y * s} end
____exports.dot = function(a, b) return a.x * b.x + a.y * b.y end
____exports.cross = function(a, b) return a.x * b.y - a.y * b.x end
--- Plain multiplication: the `**` operator is not bit-reproducible across JS engines (see dmath).
____exports.sq = function(v) return v * v end
____exports.cube = function(v) return v * v * v end
____exports.len = function(v) return dm.hypot(v.x, v.y) end
____exports.lenSq = function(v) return v.x * v.x + v.y * v.y end
____exports.dist = function(a, b) return dm.hypot(a.x - b.x, a.y - b.y) end
____exports.distSq = function(a, b) return ____exports.sq(a.x - b.x) + ____exports.sq(a.y - b.y) end
____exports.perp = function(v) return {x = -v.y, y = v.x} end
____exports.fromAngle = function(angle, length)
    if length == nil then
        length = 1
    end
    return {
        x = dm.cos(angle) * length,
        y = dm.sin(angle) * length
    }
end
____exports.angleOf = function(v) return dm.atan2(v.y, v.x) end
____exports.lerpVec = function(a, b, t) return {x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t} end
function ____exports.normalize(v)
    local l = dm.hypot(v.x, v.y)
    return l > 1e-9 and ({x = v.x / l, y = v.y / l}) or ({x = 0, y = 0})
end
--- In-place helpers for hot paths.
function ____exports.addInPlace(target, v, s)
    if s == nil then
        s = 1
    end
    target.x = target.x + v.x * s
    target.y = target.y + v.y * s
end
function ____exports.setVec(target, x, y)
    target.x = x
    target.y = y
end
____exports.clamp = function(v, min, max) return v < min and min or (v > max and max or v) end
____exports.lerp = function(a, b, t) return a + (b - a) * t end
--- Shortest signed difference between two angles, in (-PI, PI].
function ____exports.angleDiff(from, to)
    local d = (to - from) % (math.pi * 2)
    if d > math.pi then
        d = d - math.pi * 2
    end
    if d <= -math.pi then
        d = d + math.pi * 2
    end
    return d
end
function ____exports.lerpAngle(from, to, t)
    return from + ____exports.angleDiff(from, to) * t
end
--- Frame-rate independent exponential smoothing factor.
____exports.damp = function(rate, dt) return 1 - dm.exp(-rate * dt) end
return ____exports
