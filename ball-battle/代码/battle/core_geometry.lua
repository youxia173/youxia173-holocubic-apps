-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local Error = ____lualib.Error
local RangeError = ____lualib.RangeError
local ReferenceError = ____lualib.ReferenceError
local SyntaxError = ____lualib.SyntaxError
local TypeError = ____lualib.TypeError
local URIError = ____lualib.URIError
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local dist = ____vec.dist
local sub = ____vec.sub
local dot = ____vec.dot
local cross = ____vec.cross
function ____exports.closestPointOnSegment(p, a, b)
    local abx = b.x - a.x
    local aby = b.y - a.y
    local l2 = abx * abx + aby * aby
    if l2 < 1e-9 then
        return {x = a.x, y = a.y}
    end
    local t = clamp(((p.x - a.x) * abx + (p.y - a.y) * aby) / l2, 0, 1)
    return {x = a.x + abx * t, y = a.y + aby * t}
end
function ____exports.distanceToSegment(p, a, b)
    return dist(
        p,
        ____exports.closestPointOnSegment(p, a, b)
    )
end
--- Circle vs oriented rectangle. Returns the closest point on the box to the
-- circle center when overlapping, otherwise null.
function ____exports.circleBoxContact(center, radius, box)
    local c = dm.cos(box.angle)
    local s = dm.sin(box.angle)
    local dx = center.x - box.center.x
    local dy = center.y - box.center.y
    local lx = dx * c + dy * s
    local ly = -dx * s + dy * c
    local cx = clamp(lx, -box.halfLength, box.halfLength)
    local cy = clamp(ly, -box.halfWidth, box.halfWidth)
    local ddx = lx - cx
    local ddy = ly - cy
    if ddx * ddx + ddy * ddy > radius * radius then
        return nil
    end
    return {x = box.center.x + cx * c - cy * s, y = box.center.y + cx * s + cy * c}
end
function ____exports.pointInTriangle(p, a, b, c)
    local d1 = cross(
        sub(b, a),
        sub(p, a)
    )
    local d2 = cross(
        sub(c, b),
        sub(p, b)
    )
    local d3 = cross(
        sub(a, c),
        sub(p, c)
    )
    local hasNeg = d1 < 0 or d2 < 0 or d3 < 0
    local hasPos = d1 > 0 or d2 > 0 or d3 > 0
    return not (hasNeg and hasPos)
end
--- Distance from a point to a filled triangle (0 when inside).
function ____exports.distanceToTriangle(p, a, b, c)
    if ____exports.pointInTriangle(p, a, b, c) then
        return 0
    end
    return math.min(
        ____exports.distanceToSegment(p, a, b),
        ____exports.distanceToSegment(p, b, c),
        ____exports.distanceToSegment(p, c, a)
    )
end
--- An immutable polyline parametrised by arc length. Sampling outside
-- [0, length] extrapolates along the end tangents so moving objects can enter
-- and leave smoothly.
____exports.Polyline = __TS__Class()
local Polyline = ____exports.Polyline
Polyline.name = "Polyline"
function Polyline.prototype.____constructor(self, points)
    if #points < 2 then
        error(
            __TS__New(Error, "Polyline needs at least two points"),
            0
        )
    end
    self.points = points
    local cum = {0}
    do
        local i = 1
        while i < #points do
            cum[#cum + 1] = cum[i] + dist(points[i], points[i + 1])
            i = i + 1
        end
    end
    self.cumulative = cum
    self.length = cum[#cum]
end
function Polyline.prototype.segmentIndex(self, d)
    local lo = 0
    local hi = #self.cumulative - 2
    while lo < hi do
        local mid = (lo + hi + 1) >> 1
        if self.cumulative[mid + 1] <= d then
            lo = mid
        else
            hi = mid - 1
        end
    end
    return lo
end
function Polyline.prototype.sample(self, d)
    local pts = self.points
    if d <= 0 then
        local a = pts[1]
        local angle = self:segmentAngle(0)
        return {
            pos = {
                x = a.x + dm.cos(angle) * d,
                y = a.y + dm.sin(angle) * d
            },
            angle = angle
        }
    end
    if d >= self.length then
        local last = #pts - 1
        local b = pts[last + 1]
        local angle = self:segmentAngle(last - 1)
        local over = d - self.length
        return {
            pos = {
                x = b.x + dm.cos(angle) * over,
                y = b.y + dm.sin(angle) * over
            },
            angle = angle
        }
    end
    local i = self:segmentIndex(d)
    local a = pts[i + 1]
    local b = pts[i + 1 + 1]
    local segLen = self.cumulative[i + 1 + 1] - self.cumulative[i + 1]
    local t = segLen > 1e-9 and (d - self.cumulative[i + 1]) / segLen or 0
    return {
        pos = {x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t},
        angle = dm.atan2(b.y - a.y, b.x - a.x)
    }
end
function Polyline.prototype.segmentAngle(self, i)
    local pts = self.points
    local j = i
    while j < #pts - 1 and dist(pts[j + 1], pts[j + 1 + 1]) < 0.000001 do
        j = j + 1
    end
    if j >= #pts - 1 then
        j = i
    end
    local a = pts[j + 1]
    local b = pts[math.min(j + 1, #pts - 1) + 1]
    return dm.atan2(b.y - a.y, b.x - a.x)
end
--- Reflects velocity v about a unit normal n.
function ____exports.reflect(v, n)
    local d = 2 * dot(v, n)
    return {x = v.x - d * n.x, y = v.y - d * n.y}
end
return ____exports
