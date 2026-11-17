-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__ParseInt = ____lualib.__TS__ParseInt
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local quadPoint, hash, hexRgb, mix
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function quadPoint(a, c, b, t)
    local u = 1 - t
    return {x = u * u * a.x + 2 * u * t * c.x + t * t * b.x, y = u * u * a.y + 2 * u * t * c.y + t * t * b.y}
end
-- The sampled cable never moves. Reject distant segments before projecting.
local function cableTouches(pos, cable, reach)
    local x,y=pos.x,pos.y
    if x+reach<cable.minX or x-reach>cable.maxX or
       y+reach<cable.minY or y-reach>cable.maxY then return false end
    local reachSq=reach*reach
    for i=1,#cable.pts-1 do
        local p=cable.pts[i]
        if x+reach>=p.minX and x-reach<=p.maxX and y+reach>=p.minY and y-reach<=p.maxY then
            local t=0
            if p.lenSq>=1e-9 then
                t=clamp(((x-p.x)*p.dx+(y-p.y)*p.dy)/p.lenSq,0,1)
            end
            local dx,dy=x-(p.x+p.dx*t),y-(p.y+p.dy*t)
            if dx*dx+dy*dy<reachSq then return true end
        end
    end
    return false
end
function hash(n)
    local x = dm.sin(n * 12.9898) * 43758.5453
    return x - math.floor(x)
end
function hexRgb(hex)
    local v = __TS__ParseInt(
        string.sub(hex, 2),
        16
    )
    return {(v) >> 16 & 255, (v) >> 8 & 255, v & 255}
end
function mix(hex, to, t)
    local a = hexRgb(hex)
    local b = hexRgb(to)
    local c = __TS__ArrayMap(
        a,
        function(____, v, i) return math.floor(v + (b[i + 1] - v) * t + 0.5) end
    )
    return ((((("rgb(" .. tostring(c[1])) .. ",") .. tostring(c[2])) .. ",") .. tostring(c[3])) .. ")"
end
--- A coloured tube along a quadratic curve: darker edge, body, lighter core
-- line and a few clamps. `dim` (0..1) darkens it as it dies.
function ____exports.drawCable(ctx, a, c, b, color, width, dim)
    if dim == nil then
        dim = 0
    end
    local dark = "#141414"
    local body = mix(color, dark, dim * 0.7)
    local edge = mix(color, dark, 0.45 + dim * 0.4)
    local core = dim > 0 and mix(color, "#ffffff", 0.45 * (1 - dim)) or mix(color, "#ffffff", 0.45)
    local function path()
        ctx:beginPath()
        ctx:moveTo(a.x, a.y)
        ctx:quadraticCurveTo(c.x, c.y, b.x, b.y)
    end
    ctx:save()
    ctx.lineCap = "butt"
    ctx.strokeStyle = edge
    ctx.lineWidth = width
    path()
    ctx:stroke()
    ctx.strokeStyle = body
    ctx.lineWidth = width * 0.68
    path()
    ctx:stroke()
    ctx.strokeStyle = core
    ctx.lineWidth = math.max(0.8, width * 0.2)
    path()
    ctx:stroke()
    local chord = dm.hypot(b.x - a.x, b.y - a.y)
    local ts = chord > BALL_RADIUS * 8 and ({0.25, 0.5, 0.75}) or ({0.33, 0.67})
    ctx.fillStyle = mix(color, dark, 0.55 + dim * 0.3)
    for ____, t in ipairs(ts) do
        local p = quadPoint(a, c, b, t)
        local tx = 2 * (1 - t) * (c.x - a.x) + 2 * t * (b.x - c.x)
        local ty = 2 * (1 - t) * (c.y - a.y) + 2 * t * (b.y - c.y)
        ctx:save()
        ctx:translate(p.x, p.y)
        ctx:rotate(dm.atan2(ty, tx))
        local l = width * 1.2
        local w = width * 1.3
        ctx:fillRect(-l / 2, -w / 2, l, w)
        ctx:restore()
    end
    ctx:restore()
end
--- Small dark square plug seated against the wall at `at`.
function ____exports.drawPlug(ctx, at, normal, size)
    local cx = at.x + normal.x * size * 0.5
    local cy = at.y + normal.y * size * 0.5
    ctx:save()
    ctx.fillStyle = "#26262b"
    ctx.strokeStyle = "#0c0c0e"
    ctx.lineWidth = 1
    ctx:fillRect(cx - size / 2, cy - size / 2, size, size)
    ctx:strokeRect(cx - size / 2, cy - size / 2, size, size)
    ctx.fillStyle = "#4b4b52"
    ctx:fillRect(cx - size * 0.18, cy - size * 0.18, size * 0.36, size * 0.36)
    ctx:restore()
end
____exports.CABLE_LIFE = 4
____exports.MAX_CABLES = 6
____exports.SHOCK_DURATION = 1.5
____exports.SHOCK_TICK = 0.5
____exports.SHOCK_DAMAGE = 3
--- Speed multiplier while shocked.
____exports.SHOCK_SLOW = 0.12
--- The slow is re-applied every step, so it only needs to outlive one step.
local SLOW_REFRESH = 0.1
--- Apex displacement of the bowed cable, as a fraction of its chord.
local BOW = 0.1
--- Polyline resolution used for collision.
local SEGMENTS = 12
--- Extra reach beyond the enemy radius for touching a cable (≈ half the tube).
local TOUCH_MARGIN = BALL_RADIUS * 0.12
local TUBE_WIDTH = BALL_RADIUS * 0.23
local PLUG_SIZE = BALL_RADIUS * 0.34
--- The cable darkens, thins and fades over its last moments (s).
local FADE_TIME = 0.6
--- A second bounce closer than this to the held anchor (a corner double
-- bounce, or the same wall again) re-anchors instead of stringing a stub.
local MIN_CHORD = BALL_RADIUS * 2
____exports.CABLE_COLORS = {
    "#e43630",
    "#f08a28",
    "#f6cc24",
    "#24a254",
    "#36b4d8",
    "#3c5ade",
    "#7e4ecc"
}
--- 电缆 — CABLE BALL. Every wall bounce alternately plants a plug and then
-- strings a coloured cable from the plug to the next bounce point. Cables
-- stay live for a few seconds; touching one shocks the enemy, slowing it to a
-- crawl and zapping it repeatedly until the shock wears off.
____exports.CableAbility = __TS__Class()
local CableAbility = ____exports.CableAbility
CableAbility.name = "CableAbility"
__TS__ClassExtends(CableAbility, Ability)
function CableAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.cables = {}
    self.anchor = nil
    self.shockUntil = -math.huge
    self.nextTick = 0
end
function CableAbility.prototype.onWallBounce(self, e)
    if not self.world.combatActive or self.owner.disarmed then
        self.anchor = nil
        return
    end
    local here = {point = {x = e.point.x, y = e.point.y}, normal = {x = e.normal.x, y = e.normal.y}, wall = e.wall, color = ""}
    local held = self.anchor
    if not held then
        here.color = self.world.rng:pick(____exports.CABLE_COLORS)
        self.anchor = here
        self.world:sound("place", 0.35, 1.3)
        return
    end
    local chord = dm.hypot(here.point.x - held.point.x, here.point.y - held.point.y)
    if held.wall == here.wall or chord < MIN_CHORD then
        here.color = held.color
        self.anchor = here
        return
    end
    here.color = held.color
    self:string(held, here)
    self.anchor = nil
end
function CableAbility.prototype.string(self, a, b)
    local dx = b.point.x - a.point.x
    local dy = b.point.y - a.point.y
    local chord = dm.hypot(dx, dy)
    local side = self.world.rng:sign()
    local off = 2 * BOW * chord * side
    local control = {x = (a.point.x + b.point.x) / 2 + -dy / chord * off, y = (a.point.y + b.point.y) / 2 + dx / chord * off}
    local pts = {}
    do
        local i = 0
        while i <= SEGMENTS do
            pts[#pts + 1] = quadPoint(a.point, control, b.point, i / SEGMENTS)
            i = i + 1
        end
    end
    for i=1,#pts-1 do
        local p,q=pts[i],pts[i+1]
        p.dx,p.dy=q.x-p.x,q.y-p.y
        p.lenSq=p.dx*p.dx+p.dy*p.dy
        p.minX,p.maxX=math.min(p.x,q.x),math.max(p.x,q.x)
        p.minY,p.maxY=math.min(p.y,q.y),math.max(p.y,q.y)
    end
    if #self.cables >= ____exports.MAX_CABLES then
        table.remove(self.cables, 1)
    end
    local ____self_cables_0 = self.cables
    ____self_cables_0[#____self_cables_0 + 1] = {
        a = a,
        b = b,
        control = control,
        pts = pts,
        minX = math.min(a.point.x, b.point.x, control.x),
        maxX = math.max(a.point.x, b.point.x, control.x),
        minY = math.min(a.point.y, b.point.y, control.y),
        maxY = math.max(a.point.y, b.point.y, control.y),
        color = a.color,
        age = 0
    }
    self.world:sound("thread", 0.6, 0.7)
    self.world.effects:burst(
        b.point,
        {
            count = 8,
            color = {"#ffffff", "#fef08a", a.color},
            shape = "spark",
            speed = {80, 240},
            size = {1.5, 3},
            life = {0.15, 0.3},
            direction = dm.atan2(b.normal.y, b.normal.x),
            spread = 1.2
        }
    )
end
function CableAbility.prototype.update(self, dt)
    for i=#self.cables,1,-1 do
        local c=self.cables[i]
        c.age=c.age+dt
        if c.age>=____exports.CABLE_LIFE then table.remove(self.cables,i) end
    end
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local now = self.world.time
    local reach = e.radius + TOUCH_MARGIN
    local touching=false
    for _,c in ipairs(self.cables) do
        if cableTouches(e.pos,c,reach) then touching=true;break end
    end
    if touching then
        if now >= self.shockUntil then
            self.nextTick = now
            self.world:sound("zap", 0.5, 1.2)
        end
        self.shockUntil = now + ____exports.SHOCK_DURATION
    end
    if now >= self.shockUntil then
        return
    end
    e:applySlow(____exports.SHOCK_SLOW, SLOW_REFRESH)
    if now >= self.nextTick then
        self.nextTick = self.nextTick + ____exports.SHOCK_TICK
        self.world:damage(e, ____exports.SHOCK_DAMAGE, {kind = "cable", source = self.owner, at = e.pos})
    end
end
-- On the 192 px field the live tube is only two pixels wide. Trace its
-- existing collision curve in thirds and mark both terminals.
local litColors, fadedColors = {}, {}
for _, hex in ipairs(____exports.CABLE_COLORS) do
    local color = tonumber(hex:sub(2), 16)
    litColors[hex] = color
    fadedColors[hex] = (color >> 1) & 0x7f7f7f
end
local function terminal(ctx, h)
    local x = h.point.x + h.normal.x * PLUG_SIZE * 0.5
    local y = h.point.y + h.normal.y * PLUG_SIZE * 0.5
    ctx:disc(x, y, PLUG_SIZE * 0.5, 0x87939f)
end
function CableAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade < 0.1 then return end
    ctx:save()
    for _, cable in ipairs(self.cables) do
        local k = clamp((____exports.CABLE_LIFE - cable.age) / FADE_TIME, 0, 1)
        local points = cable.pts
        local color = k < 0.5 and fadedColors[cable.color] or litColors[cable.color]
        local width = k < 0.5 and 1 or 2
        ctx.globalAlpha = fade * k
        for i=1,9,4 do
            local a,b = points[i],points[i+4]
            ctx:segment(a.x,a.y,b.x,b.y,color,width)
        end
        terminal(ctx,cable.a)
        terminal(ctx,cable.b)
    end
    local h = self.anchor
    if h and self.owner.alive then
        ctx.globalAlpha = fade
        ctx:segment(h.point.x,h.point.y,self.owner.pos.x,self.owner.pos.y,litColors[h.color],1)
        terminal(ctx,h)
    end
    ctx:restore()
end
-- renderUnderBall would paint the same solid circle as the body, immediately
-- underneath it. The backend has no shadow blur.
local sparkDirections = {{1,0},{0.5,0.866},{-0.5,0.866},{-1,0},{-0.5,-0.866},{0.5,-0.866}}
function CableAbility.prototype.renderFront(self, ctx)
    if self.presence < 0.1 or not self.shocked then return end
    local e = self.enemy
    local frame = math.floor(self.world.time * 20)
    local radius = e.radius + 2
    for i,dir in ipairs(sparkDirections) do
        local length = radius + 4 + (frame+i*3)%8
        ctx:segment(e.pos.x+dir[1]*radius,e.pos.y+dir[2]*radius,
                    e.pos.x+dir[1]*length,e.pos.y+dir[2]*length,0xe5f8ff,1)
    end
end
__TS__SetDescriptor(
    CableAbility.prototype,
    "shocked",
    {get = function(self)
        return self.enemy.alive and self.world.time < self.shockUntil
    end},
    true
)
function ____exports.drawCablePortrait(ctx, cx, cy, r, color)
    local w = r * 0.23
    local runs = {{
        {x = cx - 2.4 * r, y = cy - 1.3 * r},
        {x = cx + 0.6 * r, y = cy - 2.4 * r},
        {x = 1, y = 0},
        {x = 0, y = 1},
        "#e43630"
    }, {
        {x = cx - 2.4 * r, y = cy + 1.1 * r},
        {x = cx + 2.4 * r, y = cy + 1.9 * r},
        {x = 1, y = 0},
        {x = -1, y = 0},
        "#36b4d8"
    }, {
        {x = cx + 1.4 * r, y = cy - 2.4 * r},
        {x = cx + 2.4 * r, y = cy + 0.2 * r},
        {x = 0, y = 1},
        {x = -1, y = 0},
        "#24a254"
    }}
    for ____, ____value in ipairs(runs) do
        local a = ____value[1]
        local b = ____value[2]
        local na = ____value[3]
        local nb = ____value[4]
        local c = ____value[5]
        local dx = b.x - a.x
        local dy = b.y - a.y
        local l = dm.hypot(dx, dy)
        local ctrl = {x = (a.x + b.x) / 2 + -dy / l * 0.2 * l, y = (a.y + b.y) / 2 + dx / l * 0.2 * l}
        ____exports.drawCable(
            ctx,
            a,
            ctrl,
            b,
            c,
            w
        )
        ____exports.drawPlug(ctx, a, na, r * 0.34)
        ____exports.drawPlug(ctx, b, nb, r * 0.34)
    end
    ctx:save()
    ctx.shadowColor = "rgba(246,204,36,0.6)"
    ctx.shadowBlur = 14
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
    ctx:restore()
end
____exports.cableDef = {
    id = "cable",
    nameEn = "CABLE BALL",
    ruleValues = {
        maxCables = ____exports.MAX_CABLES,
        cableLife = ____exports.CABLE_LIFE,
        shockDuration = ____exports.SHOCK_DURATION,
        shockTick = ____exports.SHOCK_TICK,
        shockDamage = ____exports.SHOCK_DAMAGE,
        shockSlowPercent = math.floor(____exports.SHOCK_SLOW * 100 + 0.5)
    },
    palette = {ball = "#f6cc24", text = "#ffffff", accent = "#f6cc24"},
    mirrorPalette = {ball = "#a16207", text = "#fef9c3", accent = "#eab308"},
    create = function(w, b) return __TS__New(____exports.CableAbility, w, b) end,
    drawPortrait = ____exports.drawCablePortrait
}
return ____exports
