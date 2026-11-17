-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____exports = {}
--- Where a ball will be after `t` seconds if it keeps its current velocity,
-- reflecting off the arena walls.
function ____exports.predictPosition(ball, t, size)
    local r = ball.radius
    local span = size - 2 * r
    local function fold(p, v)
        local m = ((p - r + v * t) % (2 * span) + 2 * span) % (2 * span)
        return r + (m <= span and m or 2 * span - m)
    end
    return {
        x = fold(ball.pos.x, ball.vel.x),
        y = fold(ball.pos.y, ball.vel.y)
    }
end
return ____exports
