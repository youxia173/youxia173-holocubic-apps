-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__Number = ____lualib.__TS__Number
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local handPoint, armPoints, strokeArms, noseTip, fillSnowBall, drawSnowmanSilhouette, BASE_R, MID_R, HEAD_R, MID_Y, HEAD_Y
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
function handPoint(m, side)
    local u = BALL_RADIUS
    return {x = m.pos.x + side * u * 0.7, y = m.pos.y + (MID_Y - 0.3) * u}
end
function armPoints(x, y, u, side, raised)
    local my = y + MID_Y * u
    local shoulder = {x = x + side * MID_R * u * 0.75, y = my - 0.05 * u}
    local hand = raised and ({x = x + side * 0.55 * u, y = my - 0.62 * u}) or ({x = x + side * 0.7 * u, y = my - 0.3 * u})
    local twig = {x = hand.x + side * 0.02 * u - (raised and side * 0.12 * u or 0), y = hand.y - 0.12 * u}
    return {shoulder, hand, twig}
end
function strokeArms(ctx, x, y, u, look, raised)
    for ____, side in ipairs({-1, 1}) do
        local shoulder, hand, twig = table.unpack(
            armPoints(
                x,
                y,
                u,
                side,
                raised and side == look
            ),
            1,
            3
        )
        local mid = {x = shoulder.x + (hand.x - shoulder.x) * 0.65, y = shoulder.y + (hand.y - shoulder.y) * 0.65}
        ctx:beginPath()
        ctx:moveTo(shoulder.x, shoulder.y)
        ctx:lineTo(hand.x, hand.y)
        ctx:moveTo(mid.x, mid.y)
        ctx:lineTo(twig.x, twig.y)
        ctx:stroke()
    end
end
function noseTip(x, y, u, look)
    return {x = x + look * (HEAD_R + 0.2) * u, y = y + (HEAD_Y + 0.04) * u}
end
function fillSnowBall(ctx, x, y, r)
    local g = ctx:createRadialGradient(
        x - r * 0.35,
        y - r * 0.4,
        r * 0.1,
        x,
        y,
        r
    )
    g:addColorStop(0, "#ffffff")
    g:addColorStop(0.6, "#f1f5f9")
    g:addColorStop(1, "#c7dcf0")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.strokeStyle = "rgba(100,116,139,0.35)"
    ctx.lineWidth = 1
    ctx:stroke()
end
--- A three-ball snowman standing upright, base centre at (x, y), sized in
-- units of `u` (one ball radius). `look` (±1) is the side it faces.
function ____exports.drawSnowmanFigure(ctx, x, y, u, look, raised)
    if raised == nil then
        raised = false
    end
    ctx:save()
    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    ctx.strokeStyle = "#6b4423"
    ctx.lineWidth = math.max(1.2, u * 0.06)
    strokeArms(
        ctx,
        x,
        y,
        u,
        look,
        raised
    )
    fillSnowBall(ctx, x, y, BASE_R * u)
    fillSnowBall(ctx, x, y + MID_Y * u, MID_R * u)
    fillSnowBall(ctx, x, y + HEAD_Y * u, HEAD_R * u)
    ctx.fillStyle = "#111827"
    for ____, dy in ipairs({-0.12, 0.05, 0.22}) do
        ctx:beginPath()
        ctx:arc(
            x + look * 0.03 * u,
            y + (MID_Y + dy) * u,
            math.max(1, 0.045 * u),
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    local neckY = y + (HEAD_Y + HEAD_R - 0.05) * u
    ctx.fillStyle = "#3d7fd0"
    ctx:beginPath()
    ctx:ellipse(
        x,
        neckY,
        0.3 * u,
        0.08 * u,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:save()
    ctx:translate(x - look * 0.13 * u, neckY)
    ctx:rotate(look * 0.18)
    ctx:fillRect(-0.06 * u, 0, 0.12 * u, 0.34 * u)
    ctx.fillStyle = "#2f69b3"
    ctx:fillRect(-0.06 * u, 0.26 * u, 0.12 * u, 0.04 * u)
    ctx:restore()
    ctx.fillStyle = "#2f69b3"
    ctx:fillRect(x - 0.3 * u, neckY - 0.012 * u, 0.6 * u, 0.024 * u)
    local hy = y + HEAD_Y * u
    ctx.fillStyle = "#111827"
    for ____, side in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:arc(
            x + side * 0.1 * u + look * 0.04 * u,
            hy - 0.07 * u,
            math.max(1, 0.04 * u),
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    local tip = noseTip(x, y, u, look)
    ctx.fillStyle = "#f97316"
    ctx:beginPath()
    ctx:moveTo(x + look * 0.06 * u, hy - 0.01 * u)
    ctx:lineTo(tip.x, tip.y)
    ctx:lineTo(x + look * 0.06 * u, hy + 0.08 * u)
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
function drawSnowmanSilhouette(ctx, x, y, u, look, raised, color)
    ctx:save()
    ctx.fillStyle = color
    ctx.strokeStyle = color
    ctx.lineCap = "round"
    ctx.lineWidth = math.max(1.2, u * 0.06)
    strokeArms(
        ctx,
        x,
        y,
        u,
        look,
        raised
    )
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        BASE_R * u,
        0,
        math.pi * 2
    )
    ctx:moveTo(x + MID_R * u, y + MID_Y * u)
    ctx:arc(
        x,
        y + MID_Y * u,
        MID_R * u,
        0,
        math.pi * 2
    )
    ctx:moveTo(x + HEAD_R * u, y + HEAD_Y * u)
    ctx:arc(
        x,
        y + HEAD_Y * u,
        HEAD_R * u,
        0,
        math.pi * 2
    )
    ctx:fill("nonzero")
    local hy = y + HEAD_Y * u
    local tip = noseTip(x, y, u, look)
    ctx:beginPath()
    ctx:moveTo(x + look * 0.06 * u, hy - 0.01 * u)
    ctx:lineTo(tip.x, tip.y)
    ctx:lineTo(x + look * 0.06 * u, hy + 0.08 * u)
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
--- Most snowmen standing at once; building another melts the oldest.
____exports.MAX_SNOWMEN = 8
--- Time a snowman stands at full strength (s).
____exports.SOLID_LIFE = 3
--- Melt-away fade after the solid life (s).
____exports.MELT_TIME = 0.3
local SPAWN_FADE = 0.2
--- Delay before a fresh snowman's first throw (s).
____exports.FIRST_THROW = 0.3
____exports.THROW_INTERVAL = 0.5
--- Snowball speed (u/s).
____exports.SNOWBALL_SPEED = 480
____exports.SNOWBALL_RADIUS = 4
____exports.SNOWBALL_DAMAGE = 2
--- Contact reported on consecutive steps counts as one collision (s).
local CONTACT_GUARD = 0.04
--- How long the throwing arm stays raised after a throw (s).
local ARM_RAISE = 0.18
BASE_R = 0.5
MID_R = 0.37
HEAD_R = 0.28
MID_Y = -0.72
HEAD_Y = -1.28
--- Distance from the base centre to the top of the head.
local FIG_TOP = -HEAD_Y + HEAD_R
--- Horizontal reach of the stick arms from the centre line.
local FIG_HALF_WIDTH = 0.75
--- Base centre sits this far inside the wall it was built against.
local WALL_INSET = 0.5
--- 雪人 — a snowball of a ball. Every wall bounce and every collision with the
-- enemy leaves a little snowman standing at the impact point. Each snowman
-- lobs snowballs at the enemy for a few seconds and then melts away.
____exports.SnowmanAbility = __TS__Class()
local SnowmanAbility = ____exports.SnowmanAbility
SnowmanAbility.name = "SnowmanAbility"
__TS__ClassExtends(SnowmanAbility, Ability)
function SnowmanAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.snowmen = {}
    self.snowballs = {}
    self.lastContact = -math.huge
end
function SnowmanAbility.prototype.onWallBounce(self, e)
    if self.owner.disarmed or not self.world.combatActive then
        return
    end
    local inset = WALL_INSET * BALL_RADIUS
    self:build({x = e.point.x + e.normal.x * inset, y = e.point.y + e.normal.y * inset})
end
function SnowmanAbility.prototype.onBallContact(self, c)
    if c.other ~= self.enemy then
        return
    end
    local now = self.world.time
    local fresh = now - self.lastContact > CONTACT_GUARD
    self.lastContact = now
    if not fresh or self.owner.disarmed or not self.world.combatActive then
        return
    end
    self:build(c.point)
end
function SnowmanAbility.prototype.build(self, at)
    local s = self.world.size
    local u = BALL_RADIUS
    local pos = {
        x = clamp(at.x, FIG_HALF_WIDTH * u, s - FIG_HALF_WIDTH * u),
        y = clamp(at.y, FIG_TOP * u, s - BASE_R * u)
    }
    local standing = __TS__ArrayFilter(
        self.snowmen,
        function(____, m) return m.age < ____exports.SOLID_LIFE end
    )
    if #standing >= ____exports.MAX_SNOWMEN then
        standing[1].age = ____exports.SOLID_LIFE
    end
    local ____self_snowmen_0 = self.snowmen
    ____self_snowmen_0[#____self_snowmen_0 + 1] = {pos = pos, age = 0, throwTimer = ____exports.FIRST_THROW, lastThrow = -math.huge}
    self.world.effects:burst({x = pos.x, y = pos.y - u * 0.5}, {
        count = 10,
        color = {"#ffffff", "#e0f2fe", "#cbd5e1"},
        speed = {40, 150},
        size = {2, 4},
        life = {0.25, 0.5},
        jitter = u * 0.3
    })
    self.world:sound("place", 0.35, 1.4)
end
function SnowmanAbility.prototype.update(self, dt)
    local e = self.enemy
    local canThrow = self.world.combatActive and not self.owner.disarmed and e.alive
    local kept = {}
    for ____, m in ipairs(self.snowmen) do
        do
            m.age = m.age + dt
            if m.age >= ____exports.SOLID_LIFE + ____exports.MELT_TIME then
                goto __continue11
            end
            kept[#kept + 1] = m
            if m.age >= ____exports.SOLID_LIFE then
                goto __continue11
            end
            m.throwTimer = m.throwTimer - dt
            if m.throwTimer > 0 then
                goto __continue11
            end
            m.throwTimer = m.throwTimer + ____exports.THROW_INTERVAL
            if canThrow then
                self:throwFrom(m)
            end
        end
        ::__continue11::
    end
    self.snowmen = kept
    self:moveSnowballs(dt)
end
function SnowmanAbility.prototype.throwFrom(self, m)
    local e = self.enemy
    local from = handPoint(m, e.pos.x >= m.pos.x and 1 or -1)
    local dx = e.pos.x - from.x
    local dy = e.pos.y - from.y
    local d = dm.hypot(dx, dy) or 1
    local ____self_snowballs_1 = self.snowballs
    ____self_snowballs_1[#____self_snowballs_1 + 1] = {pos = from, vel = {x = dx / d * ____exports.SNOWBALL_SPEED, y = dy / d * ____exports.SNOWBALL_SPEED}}
    m.lastThrow = m.age
    self.world:sound("throw", 0.18, 1.5)
end
function SnowmanAbility.prototype.moveSnowballs(self, dt)
    local s = self.world.size
    local e = self.enemy
    local reach = e.radius + ____exports.SNOWBALL_RADIUS
    local kept = {}
    for ____, b in ipairs(self.snowballs) do
        do
            local ____b_pos_2, ____x_3 = b.pos, "x"
            ____b_pos_2[____x_3] = ____b_pos_2[____x_3] + b.vel.x * dt
            local ____b_pos_4, ____y_5 = b.pos, "y"
            ____b_pos_4[____y_5] = ____b_pos_4[____y_5] + b.vel.y * dt
            local r = ____exports.SNOWBALL_RADIUS
            if b.pos.x < r or b.pos.x > s - r or b.pos.y < r or b.pos.y > s - r then
                self.world.effects:burst(
                    {
                        x = clamp(b.pos.x, 0, s),
                        y = clamp(b.pos.y, 0, s)
                    },
                    {
                        count = 3,
                        color = {"#ffffff", "#e0f2fe"},
                        speed = {20, 80},
                        size = {1.2, 2.4},
                        life = {0.15, 0.3}
                    }
                )
                goto __continue19
            end
            if e.alive and distSq(e.pos, b.pos) < reach * reach then
                self.world:damage(e, ____exports.SNOWBALL_DAMAGE, {kind = "snowball", source = self.owner, at = {x = b.pos.x, y = b.pos.y}})
                goto __continue19
            end
            kept[#kept + 1] = b
        end
        ::__continue19::
    end
    self.snowballs = kept
end
function SnowmanAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local r = o.radius * o.drawScale
    local g = ctx:createRadialGradient(
        o.pos.x - r * 0.35,
        o.pos.y - r * 0.4,
        r * 0.1,
        o.pos.x,
        o.pos.y,
        r
    )
    g:addColorStop(0, "rgba(255,255,255,0.35)")
    g:addColorStop(0.55, "rgba(203,213,225,0.08)")
    g:addColorStop(1, "rgba(100,116,139,0.32)")
    ctx:save()
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function SnowmanAbility.prototype.renderOverlay(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.snowmen == 0 then
        return
    end
    local e = self.enemy
    for ____, m in ipairs(self.snowmen) do
        local look = e.pos.x >= m.pos.x and 1 or -1
        local raised = m.age - m.lastThrow < ARM_RAISE
        local alpha = 1
        local tint = nil
        local tintAmount = 0
        if m.age < SPAWN_FADE then
            local k = m.age / SPAWN_FADE
            alpha = 0.35 + 0.65 * k
            tint = "#9ca3af"
            tintAmount = 1 - k
        elseif m.age >= ____exports.SOLID_LIFE then
            local k = clamp((m.age - ____exports.SOLID_LIFE) / ____exports.MELT_TIME, 0, 1)
            alpha = 1 - k * k
            tint = "#374151"
            tintAmount = clamp(k * 2, 0, 1)
        end
        ctx:save()
        ctx.globalAlpha = fade * alpha
        ____exports.drawSnowmanFigure(
            ctx,
            m.pos.x,
            m.pos.y,
            BALL_RADIUS,
            look,
            raised
        )
        if tint and tintAmount > 0 then
            ctx.globalAlpha = fade * alpha * tintAmount
            drawSnowmanSilhouette(
                ctx,
                m.pos.x,
                m.pos.y,
                BALL_RADIUS,
                look,
                raised,
                tint
            )
        end
        ctx:restore()
    end
end
function SnowmanAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.snowballs == 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, b in ipairs(self.snowballs) do
        local sp = dm.hypot(b.vel.x, b.vel.y) or 1
        ctx.strokeStyle = "rgba(224,242,254,0.35)"
        ctx.lineWidth = ____exports.SNOWBALL_RADIUS * 1.4
        ctx.lineCap = "round"
        ctx:beginPath()
        ctx:moveTo(b.pos.x - b.vel.x / sp * 10, b.pos.y - b.vel.y / sp * 10)
        ctx:lineTo(b.pos.x, b.pos.y)
        ctx:stroke()
        ctx.fillStyle = "#ffffff"
        ctx.strokeStyle = "rgba(100,116,139,0.6)"
        ctx.lineWidth = 0.8
        ctx:beginPath()
        ctx:arc(
            b.pos.x,
            b.pos.y,
            ____exports.SNOWBALL_RADIUS,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:stroke()
    end
    ctx:restore()
end
function ____exports.drawSnowmanPortrait(ctx, cx, cy, r, color)
    local u = r * 0.8
    ____exports.drawSnowmanFigure(
        ctx,
        cx - 1.75 * r,
        cy + 1.55 * r,
        u,
        1,
        true
    )
    ____exports.drawSnowmanFigure(
        ctx,
        cx + 1.8 * r,
        cy - 0.4 * r,
        u,
        -1
    )
    local balls = {{-1.1, 0.25}, {1.15, -0.85}, {0.6, 1.6}}
    for ____, ____value in ipairs(balls) do
        local dx = ____value[1]
        local dy = ____value[2]
        ctx.fillStyle = "#ffffff"
        ctx:beginPath()
        ctx:arc(
            cx + dx * r,
            cy + dy * r,
            r * 0.11,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.85,
        0,
        math.pi * 2
    )
    ctx:fill()
    local g = ctx:createRadialGradient(
        cx - r * 0.3,
        cy - r * 0.35,
        r * 0.1,
        cx,
        cy,
        r * 0.85
    )
    g:addColorStop(0, "rgba(255,255,255,0.35)")
    g:addColorStop(1, "rgba(100,116,139,0.32)")
    ctx.fillStyle = g
    ctx:fill()
end
local function num(v)
    return __TS__Number(__TS__NumberToFixed(v, 2))
end
____exports.snowmanDef = {
    id = "snowman",
    nameEn = "SNOWMAN",
    ruleValues = {
        maxSnowmen = ____exports.MAX_SNOWMEN,
        snowmanLife = num(____exports.SOLID_LIFE + ____exports.MELT_TIME),
        throwInterval = ____exports.THROW_INTERVAL,
        snowballDamage = ____exports.SNOWBALL_DAMAGE
    },
    palette = {ball = "#f4f4f4", text = "#64748b", accent = "#e5e7eb"},
    mirrorPalette = {ball = "#bcd7ee", text = "#1e3a5f", accent = "#93c5fd"},
    create = function(w, b) return __TS__New(____exports.SnowmanAbility, w, b) end,
    drawPortrait = ____exports.drawSnowmanPortrait
}
return ____exports
