-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local pseudo
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function pseudo(n)
    local x = dm.sin(n * 12.9898) * 43758.5453
    return x - math.floor(x)
end
function ____exports.drawBolt(ctx, from, to, seed)
    local dx = to.x - from.x
    local dy = to.y - from.y
    local len = dm.hypot(dx, dy) or 1
    local nx = -dy / len
    local ny = dx / len
    local segs = math.max(
        4,
        math.floor(len / 18)
    )
    local pts = {from}
    do
        local i = 1
        while i < segs do
            local u = i / segs
            local off = (pseudo(seed + i) - 0.5) * 22
            pts[#pts + 1] = {x = from.x + dx * u + nx * off, y = from.y + dy * u + ny * off}
            i = i + 1
        end
    end
    pts[#pts + 1] = to
    local function path()
        ctx:beginPath()
        ctx:moveTo(pts[1].x, pts[1].y)
        for ____, p in ipairs(pts) do
            ctx:lineTo(p.x, p.y)
        end
    end
    ctx.lineJoin = "round"
    ctx.shadowColor = "#38bdf8"
    ctx.shadowBlur = 14
    ctx.strokeStyle = "rgba(125,211,252,0.6)"
    ctx.lineWidth = 7
    path()
    ctx:stroke()
    ctx.shadowBlur = 0
    ctx.strokeStyle = "#f0f9ff"
    ctx.lineWidth = 2.5
    path()
    ctx:stroke()
    ctx.fillStyle = "#ffffff"
    ctx:beginPath()
    ctx:arc(
        to.x,
        to.y,
        7,
        0,
        math.pi * 2
    )
    ctx:fill()
end
function ____exports.drawCrown(ctx, x, y, w)
    local h = w * 0.55
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(-0.15)
    ctx.fillStyle = "#facc15"
    ctx.strokeStyle = "#a16207"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    ctx:moveTo(-w / 2, h / 2)
    ctx:lineTo(-w / 2, -h / 4)
    ctx:lineTo(-w / 4, h / 8)
    ctx:lineTo(0, -h / 2)
    ctx:lineTo(w / 4, h / 8)
    ctx:lineTo(w / 2, -h / 4)
    ctx:lineTo(w / 2, h / 2)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#ef4444"
    ctx:beginPath()
    ctx:arc(
        0,
        h / 4,
        w * 0.07,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
local FIRST_STRIKE = 1.35
____exports.STRIKE_INTERVAL = 4
____exports.TELEGRAPH_TIME = 0.75
____exports.BOLTS = 3
--- Targets are picked within this distance of Zeus.
local TARGET_RANGE = BALL_RADIUS * 5.7
local MARK_RADIUS = BALL_RADIUS * 0.55
--- Telegraph marks creep towards the enemy while charging (units/s).
local MARK_DRIFT = 260
--- Blast radius around each bolt's endpoint.
local BLAST_RADIUS = BALL_RADIUS * 1.4
local BOLT_HALF_WIDTH = BALL_RADIUS * 0.2
____exports.BOLT_DAMAGE = 10
local BOLT_SHOW = 0.85
--- 宙斯 — every few seconds marks three spots around itself; the marks
-- creep towards the enemy and then lightning strikes from Zeus to each of
-- them, blasting anything on the bolt or at its end.
____exports.ZeusAbility = __TS__Class()
local ZeusAbility = ____exports.ZeusAbility
ZeusAbility.name = "ZeusAbility"
__TS__ClassExtends(ZeusAbility, Ability)
function ZeusAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.timer = FIRST_STRIKE
    self.marks = {}
    self.charge = 0
    self.bolts = {}
end
function ZeusAbility.prototype.update(self, dt)
    for ____, b in ipairs(self.bolts) do
        b.age = b.age + dt
    end
    self.bolts = __TS__ArrayFilter(
        self.bolts,
        function(____, b) return b.age < BOLT_SHOW end
    )
    if not self.world.combatActive then
        return
    end
    if #self.marks > 0 then
        self.charge = self.charge + dt
        self:driftMarks(dt)
        if self.charge >= ____exports.TELEGRAPH_TIME then
            self:strike()
        end
        return
    end
    if self.owner.disarmed then
        return
    end
    self.timer = self.timer - dt
    if self.timer <= 0 then
        self.timer = self.timer + ____exports.STRIKE_INTERVAL
        self:mark()
    end
end
function ZeusAbility.prototype.mark(self)
    local rng = self.world.rng
    local s = self.world.size
    local o = self.owner.pos
    self.marks = {}
    do
        local i = 0
        while i < ____exports.BOLTS do
            local a = rng:range(0, math.pi * 2)
            local d = rng:range(BALL_RADIUS * 1.2, TARGET_RANGE)
            local ____self_marks_0 = self.marks
            ____self_marks_0[#____self_marks_0 + 1] = {
                x = clamp(
                    o.x + dm.cos(a) * d,
                    MARK_RADIUS,
                    s - MARK_RADIUS
                ),
                y = clamp(
                    o.y + dm.sin(a) * d,
                    MARK_RADIUS,
                    s - MARK_RADIUS
                )
            }
            i = i + 1
        end
    end
    self.charge = 0
    self.world:sound("zap", 0.3, 0.6)
end
function ZeusAbility.prototype.driftMarks(self, dt)
    local e = self.enemy.pos
    for ____, m in ipairs(self.marks) do
        do
            local dx = e.x - m.x
            local dy = e.y - m.y
            local d = dm.hypot(dx, dy)
            if d < 1 then
                goto __continue15
            end
            local step = math.min(d, MARK_DRIFT * dt)
            m.x = m.x + dx / d * step
            m.y = m.y + dy / d * step
        end
        ::__continue15::
    end
end
function ZeusAbility.prototype.strike(self)
    local o = self.owner.pos
    local e = self.enemy
    for ____, m in ipairs(self.marks) do
        do
            local from = {x = o.x, y = o.y}
            local ____self_bolts_1 = self.bolts
            ____self_bolts_1[#____self_bolts_1 + 1] = {
                from = from,
                to = {x = m.x, y = m.y},
                age = 0,
                seed = self.world.rng:next() * 1000
            }
            self.world.effects:burst(m, {
                count = 16,
                color = {"#e5e7eb", "#cbd5e1", "#9ca3af"},
                shape = "smoke",
                speed = {30, 150},
                size = {6, 12},
                life = {0.4, 0.8},
                endScale = 2
            })
            self.world.effects:burst(m, {
                count = 10,
                color = {"#e0f2fe", "#ffffff", "#7dd3fc"},
                shape = "spark",
                speed = {120, 360},
                size = {1.5, 3.5},
                life = {0.15, 0.35}
            })
            if not e.alive then
                goto __continue19
            end
            local onBolt = (function()
                local p = closestPointOnSegment(e.pos, from, m)
                return dm.hypot(p.x - e.pos.x, p.y - e.pos.y) < e.radius + BOLT_HALF_WIDTH
            end)()
            local inBlast = dm.hypot(e.pos.x - m.x, e.pos.y - m.y) < e.radius + BLAST_RADIUS
            if onBolt or inBlast then
                self.world:damage(e, ____exports.BOLT_DAMAGE, {kind = "lightning", source = self.owner, at = m, shake = 6})
            end
        end
        ::__continue19::
    end
    self.marks = {}
    self.world:sound("thunder", 1)
    self.world:addShake(3)
end
function ZeusAbility.prototype.renderBack(self, ctx)
    if self.presence <= 0 or #self.marks == 0 then
        return
    end
    local u = clamp(self.charge / ____exports.TELEGRAPH_TIME, 0, 1)
    ctx:save()
    for ____, m in ipairs(self.marks) do
        ctx.fillStyle = ("rgba(13,34,51," .. tostring(0.5 + 0.3 * u)) .. ")"
        ctx:beginPath()
        ctx:arc(
            m.x,
            m.y,
            MARK_RADIUS,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx.strokeStyle = ("rgba(186,230,253," .. tostring(0.5 + 0.5 * u)) .. ")"
        ctx.lineWidth = 1.5
        ctx:stroke()
        ctx.strokeStyle = "rgba(186,230,253,0.4)"
        ctx:beginPath()
        ctx:arc(
            m.x,
            m.y,
            MARK_RADIUS + (1 - u) * BLAST_RADIUS,
            0,
            math.pi * 2
        )
        ctx:stroke()
    end
    ctx:restore()
end
function ZeusAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    for ____, b in ipairs(self.bolts) do
        local life = 1 - b.age / BOLT_SHOW
        local seed = b.seed + math.floor(b.age * 14) * 17
        ctx:save()
        ctx.globalAlpha = fade * life * (0.7 + 0.3 * dm.sin(b.age * 60))
        ____exports.drawBolt(ctx, b.from, b.to, seed)
        ctx:restore()
    end
end
function ZeusAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    ____exports.drawCrown(ctx, o.pos.x, o.pos.y - o.radius * 0.95, o.radius * 0.9)
end
function ____exports.drawZeusPortrait(ctx, cx, cy, r, color)
    ____exports.drawBolt(ctx, {x = cx, y = cy}, {x = cx + r * 2, y = cy + r * 1.6}, 3)
    ____exports.drawBolt(ctx, {x = cx, y = cy}, {x = cx - r * 2.1, y = cy + r * 1.2}, 9)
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
    ____exports.drawCrown(ctx, cx, cy - r * 0.85, r * 0.85)
end
____exports.zeusDef = {
    id = "zeus",
    nameEn = "ZEUS",
    ruleValues = {strikeInterval = ____exports.STRIKE_INTERVAL, bolts = ____exports.BOLTS, telegraphTime = ____exports.TELEGRAPH_TIME, boltDamage = ____exports.BOLT_DAMAGE},
    palette = {ball = "#4cb4f4", text = "#ffffff", accent = "#50b0f8"},
    mirrorPalette = {ball = "#0e7490", text = "#cffafe", accent = "#22d3ee"},
    create = function(w, b) return __TS__New(____exports.ZeusAbility, w, b) end,
    drawPortrait = ____exports.drawZeusPortrait
}
return ____exports
