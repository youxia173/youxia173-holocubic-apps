-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____exports = {}
____exports.sin = math.sin
____exports.cos = math.cos
____exports.tan = math.tan
____exports.asin = math.asin
____exports.acos = math.acos
____exports.atan = math.atan
____exports.exp = math.exp
____exports.log = math.log
____exports.atan2 = math.atan
function ____exports.pow(x, y)
    return x ^ y
end
function ____exports.hypot(x, y, z)
    if z == nil then
        z = 0
    end
    return math.sqrt(x * x + y * y + z * z)
end
return ____exports
