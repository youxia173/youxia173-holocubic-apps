-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawTurret
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function drawTurret(ctx, wall, at, size)
    local pos = wall == "top" and ({x = at, y = 0}) or (wall == "bottom" and ({x = at, y = size}) or (wall == "left" and ({x = 0, y = at}) or ({x = size, y = at})))
    local angle = wall == "top" and math.pi / 2 or (wall == "bottom" and -math.pi / 2 or (wall == "left" and 0 or math.pi))
    ctx:save()
    ctx:translate(pos.x, pos.y)
    ctx:rotate(angle)
    ctx.fillStyle = "#9f8a92"
    ctx:fillRect(0, -7, 6, 14)
    ctx.fillStyle = "#6b5a60"
    ctx:fillRect(6, -3, 7, 6)
    ctx.fillStyle = "#ef4444"
    ctx:beginPath()
    ctx:arc(
        3,
        0,
        2,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
--- A glowing beam from a to b; `grow` animates it extending from a.
function ____exports.drawBeam(ctx, a, b, glow, core, width, grow)
    if grow == nil then
        grow = 1
    end
    local bx = a.x + (b.x - a.x) * grow
    local by = a.y + (b.y - a.y) * grow
    ctx:save()
    ctx.lineCap = "round"
    ctx.shadowColor = glow
    ctx.shadowBlur = 10
    ctx.strokeStyle = glow
    ctx.globalAlpha = ctx.globalAlpha * 0.55
    ctx.lineWidth = width * 2
    ctx:beginPath()
    ctx:moveTo(a.x, a.y)
    ctx:lineTo(bx, by)
    ctx:stroke()
    ctx.globalAlpha = ctx.globalAlpha / 0.55
    ctx.shadowBlur = 0
    ctx.strokeStyle = core
    ctx.lineWidth = math.max(1, width * 0.6)
    ctx:beginPath()
    ctx:moveTo(a.x, a.y)
    ctx:lineTo(bx, by)
    ctx:stroke()
    ctx:restore()
end
--- Beam reaches enemies within this centre distance.
____exports.V1_RANGE = BALL_RADIUS * 8.5
____exports.V1_DAMAGE = 1
____exports.V1_TICK = 0.2
--- 激光 V1 — whenever the enemy is within range, a beam locks onto it and
-- burns steadily.
____exports.LaserV1Ability = __TS__Class()
local LaserV1Ability = ____exports.LaserV1Ability
LaserV1Ability.name = "LaserV1Ability"
__TS__ClassExtends(LaserV1Ability, Ability)
function LaserV1Ability.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.tick = ____exports.V1_TICK
    self.firing = false
end
function LaserV1Ability.prototype.update(self, dt)
    local e = self.enemy
    local o = self.owner
    self.firing = e.alive and self.world.combatActive and not o.disarmed and distSq(e.pos, o.pos) < ____exports.V1_RANGE * ____exports.V1_RANGE
    if not self.firing then
        self.tick = math.min(self.tick, ____exports.V1_TICK)
        return
    end
    self.tick = self.tick - dt
    if self.tick > 0 then
        return
    end
    self.tick = self.tick + ____exports.V1_TICK
    local d = dm.hypot(e.pos.x - o.pos.x, e.pos.y - o.pos.y) or 1
    local at = {x = e.pos.x - (e.pos.x - o.pos.x) / d * e.radius, y = e.pos.y - (e.pos.y - o.pos.y) / d * e.radius}
    self.world:damage(e, ____exports.V1_DAMAGE, {kind = "laser", source = o, at = at})
end
function LaserV1Ability.prototype.renderBack(self, ctx)
    if not self.firing or self.presence <= 0 then
        return
    end
    local o = self.owner
    local e = self.enemy
    local d = dm.hypot(e.pos.x - o.pos.x, e.pos.y - o.pos.y) or 1
    local ux = (e.pos.x - o.pos.x) / d
    local uy = (e.pos.y - o.pos.y) / d
    local a = {x = o.pos.x + ux * o.radius, y = o.pos.y + uy * o.radius}
    local b = {x = e.pos.x - ux * e.radius, y = e.pos.y - uy * e.radius}
    ____exports.drawBeam(
        ctx,
        a,
        b,
        "#ff8925",
        "#ffd29a",
        5 + dm.sin(self.world.time * 40) * 1
    )
end
____exports.V2_DAMAGE = 2
local V2_COOLDOWN = 1
____exports.V2_MAX_LINES = 8
local LINE_HALF_WIDTH = 4
--- 激光 V2 — its flight path between two wall bounces is frozen into a
-- permanent laser line. The web grows with every bounce; enemies crossing
-- a line get burned.
____exports.LaserV2Ability = __TS__Class()
local LaserV2Ability = ____exports.LaserV2Ability
LaserV2Ability.name = "LaserV2Ability"
__TS__ClassExtends(LaserV2Ability, Ability)
function LaserV2Ability.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.lines = {}
    self.anchor = nil
end
function LaserV2Ability.prototype.onWallBounce(self, e)
    local p = {x = e.point.x, y = e.point.y}
    if self.anchor and not self.owner.disarmed then
        local ____self_lines_0 = self.lines
        ____self_lines_0[#____self_lines_0 + 1] = {a = self.anchor, b = p, lastHit = -math.huge, born = self.world.time}
        if #self.lines > ____exports.V2_MAX_LINES then
            table.remove(self.lines, 1)
        end
        self.world:sound("laser", 0.3, 1.3)
    end
    self.anchor = p
end
function LaserV2Ability.prototype.update(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local now = self.world.time
    local reach = e.radius + LINE_HALF_WIDTH
    for ____, l in ipairs(self.lines) do
        do
            if now - l.lastHit < V2_COOLDOWN then
                goto __continue12
            end
            local p = closestPointOnSegment(e.pos, l.a, l.b)
            if distSq(p, e.pos) >= reach * reach then
                goto __continue12
            end
            l.lastHit = now
            self.world:damage(e, ____exports.V2_DAMAGE, {kind = "laser", source = self.owner, at = p})
        end
        ::__continue12::
    end
end
function LaserV2Ability.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    ctx.globalAlpha = fade
    for ____, l in ipairs(self.lines) do
        local flash = math.max(0, 1 - (now - l.lastHit) / 0.25)
        local grow = clamp((now - l.born) / 0.15, 0, 1)
        ____exports.drawBeam(
            ctx,
            l.a,
            l.b,
            "#913ff5",
            flash > 0 and "#ffffff" or "#e5aef4",
            3.2 + flash * 2,
            grow
        )
        for ____, p in ipairs({l.a, l.b}) do
            ctx.strokeStyle = "#e5aef4"
            ctx.lineWidth = 1.5
            ctx:beginPath()
            ctx:arc(
                p.x,
                p.y,
                4,
                0,
                math.pi * 2
            )
            ctx:stroke()
        end
    end
    if self.anchor then
        ctx.globalAlpha = fade * 0.45
        ctx.strokeStyle = "#c4a1f5"
        ctx.lineWidth = 1.2
        ctx:beginPath()
        ctx:moveTo(self.anchor.x, self.anchor.y)
        ctx:lineTo(self.owner.pos.x, self.owner.pos.y)
        ctx:stroke()
    end
    ctx:restore()
end
____exports.V3_DAMAGE = 1
____exports.V3_PERIOD = 0.75
local V3_FLASH = 0.12
local V3_TELEGRAPH = 0.25
____exports.V3_MAX_TURRETS = 24
local V3_BEAM_HALF_WIDTH = 5
--- 激光 V3 — every wall bounce bolts a turret to that wall. Each turret
-- fires a beam straight across the arena once a second.
____exports.LaserV3Ability = __TS__Class()
local LaserV3Ability = ____exports.LaserV3Ability
LaserV3Ability.name = "LaserV3Ability"
__TS__ClassExtends(LaserV3Ability, Ability)
function LaserV3Ability.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.turrets = {}
end
function LaserV3Ability.prototype.onWallBounce(self, e)
    if self.owner.disarmed then
        return
    end
    local vertical = e.wall == "top" or e.wall == "bottom"
    local ____self_turrets_1 = self.turrets
    ____self_turrets_1[#____self_turrets_1 + 1] = {wall = e.wall, at = vertical and e.point.x or e.point.y, timer = ____exports.V3_PERIOD, flash = 0}
    if #self.turrets > ____exports.V3_MAX_TURRETS then
        table.remove(self.turrets, 1)
    end
    self.world:sound("place", 0.35, 1.5)
end
function LaserV3Ability.prototype.update(self, dt)
    local active = self.world.combatActive
    for ____, t in ipairs(self.turrets) do
        do
            t.flash = math.max(0, t.flash - dt)
            if not active then
                goto __continue27
            end
            t.timer = t.timer - dt
            if t.timer > 0 then
                goto __continue27
            end
            t.timer = t.timer + ____exports.V3_PERIOD
            t.flash = V3_FLASH
            self:fire(t)
        end
        ::__continue27::
    end
end
function LaserV3Ability.prototype.fire(self, t)
    local e = self.enemy
    if not e.alive then
        return
    end
    local vertical = t.wall == "top" or t.wall == "bottom"
    local off = vertical and math.abs(e.pos.x - t.at) or math.abs(e.pos.y - t.at)
    if off >= e.radius + V3_BEAM_HALF_WIDTH then
        return
    end
    local at = vertical and ({x = t.at, y = e.pos.y}) or ({x = e.pos.x, y = t.at})
    self.world:damage(e, ____exports.V3_DAMAGE, {kind = "laser", source = self.owner, at = at})
end
function LaserV3Ability.prototype.beamEnds(self, t)
    local s = self.world.size
    local vertical = t.wall == "top" or t.wall == "bottom"
    return vertical and ({{x = t.at, y = 0}, {x = t.at, y = s}}) or ({{x = 0, y = t.at}, {x = s, y = t.at}})
end
function LaserV3Ability.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local s = self.world.size
    ctx:save()
    ctx.globalAlpha = fade
    for ____, t in ipairs(self.turrets) do
        local a, b = table.unpack(
            self:beamEnds(t),
            1,
            2
        )
        if t.flash > 0 then
            ____exports.drawBeam(
                ctx,
                a,
                b,
                "#e11d48",
                "#ffe4e6",
                4 * (t.flash / V3_FLASH) + 1.5
            )
        elseif t.timer < V3_TELEGRAPH and self.world.combatActive then
            ctx.strokeStyle = ("rgba(190,18,60," .. tostring(0.5 * (1 - t.timer / V3_TELEGRAPH))) .. ")"
            ctx.lineWidth = 1
            ctx:beginPath()
            ctx:moveTo(a.x, a.y)
            ctx:lineTo(b.x, b.y)
            ctx:stroke()
        end
        drawTurret(ctx, t.wall, t.at, s)
    end
    ctx:restore()
end
local function ball(ctx, x, y, r, color)
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
end
function ____exports.drawLaserV1Portrait(ctx, cx, cy, r, color)
    local target = {x = cx + r * 1.9, y = cy - r * 1.2}
    ____exports.drawBeam(
        ctx,
        {x = cx, y = cy + r * 0.5},
        target,
        "#ff8925",
        "#ffd29a",
        4
    )
    ball(
        ctx,
        target.x,
        target.y,
        r * 0.45,
        "#3f3f46"
    )
    ball(
        ctx,
        cx - r * 0.3,
        cy + r * 0.5,
        r * 0.9,
        color
    )
end
function ____exports.drawLaserV2Portrait(ctx, cx, cy, r, color)
    local pts = {
        {x = cx - r * 2.4, y = cy - r * 0.6},
        {x = cx - r * 0.2, y = cy - r * 2.4},
        {x = cx + r * 2.4, y = cy - r * 0.2},
        {x = cx + r * 0.3, y = cy + r * 2.4},
        {x = cx - r * 2.4, y = cy + r * 1.2}
    }
    do
        local i = 0
        while i < #pts - 1 do
            ____exports.drawBeam(
                ctx,
                pts[i + 1],
                pts[i + 1 + 1],
                "#913ff5",
                "#e5aef4",
                2.5
            )
            i = i + 1
        end
    end
    ball(
        ctx,
        cx,
        cy,
        r * 0.85,
        color
    )
end
function ____exports.drawLaserV3Portrait(ctx, cx, cy, r, color)
    ____exports.drawBeam(
        ctx,
        {x = cx - r * 1.4, y = cy - r * 2.6},
        {x = cx - r * 1.4, y = cy + r * 2.6},
        "#e11d48",
        "#ffe4e6",
        3
    )
    ____exports.drawBeam(
        ctx,
        {x = cx - r * 2.6, y = cy + r * 1.3},
        {x = cx + r * 2.6, y = cy + r * 1.3},
        "#e11d48",
        "#ffe4e6",
        3
    )
    ball(
        ctx,
        cx + r * 0.6,
        cy - r * 0.4,
        r * 0.9,
        color
    )
end
____exports.laserV1Def = {
    id = "laserV1",
    nameEn = "LASER V1",
    ruleValues = {
        v1Tick = ____exports.V1_TICK,
        v1Damage = ____exports.V1_DAMAGE,
        rangeRadii = __TS__NumberToFixed(____exports.V1_RANGE / BALL_RADIUS, 0)
    },
    palette = {ball = "#ff8925", text = "#ffffff", accent = "#fa8228"},
    mirrorPalette = {ball = "#c2410c", text = "#ffedd5", accent = "#f97316"},
    create = function(w, b) return __TS__New(____exports.LaserV1Ability, w, b) end,
    drawPortrait = ____exports.drawLaserV1Portrait
}
____exports.laserV2Def = {
    id = "laserV2",
    nameEn = "LASER V2",
    ruleValues = {v2Damage = ____exports.V2_DAMAGE, v2MaxLines = ____exports.V2_MAX_LINES},
    palette = {ball = "#913ff5", text = "#ffffff", accent = "#9d55f5"},
    mirrorPalette = {ball = "#4c1d95", text = "#ede9fe", accent = "#8b5cf6"},
    create = function(w, b) return __TS__New(____exports.LaserV2Ability, w, b) end,
    drawPortrait = ____exports.drawLaserV2Portrait
}
____exports.laserV3Def = {
    id = "laserV3",
    nameEn = "LASER V3",
    ruleValues = {v3Period = ____exports.V3_PERIOD, v3Damage = ____exports.V3_DAMAGE, v3MaxTurrets = ____exports.V3_MAX_TURRETS},
    palette = {ball = "#62202a", text = "#ffffff", accent = "#b8394a"},
    mirrorPalette = {ball = "#881337", text = "#ffe4e6", accent = "#fb7185"},
    create = function(w, b) return __TS__New(____exports.LaserV3Ability, w, b) end,
    drawPortrait = ____exports.drawLaserV3Portrait
}
return ____exports
