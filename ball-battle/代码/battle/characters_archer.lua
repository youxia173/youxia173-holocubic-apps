-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local ARROW_LENGTH, BOW_APEX, BOW_TIP_X, BOW_HALF_SPAN
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local damp = ____vec.damp
local distSq = ____vec.distSq
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
--- A recurve bow facing `angle` around a ball of radius `r` at (cx, cy).
-- `pull` 0..1 draws the string back towards the centre; any pull shows a
-- nocked arrow on the string.
function ____exports.drawBow(ctx, cx, cy, angle, r, pull)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local apex = BOW_APEX * r
    local tipX = BOW_TIP_X * r
    local span = BOW_HALF_SPAN * r
    local nockX = tipX * (1 - pull)
    ctx.strokeStyle = "#d4d4d8"
    ctx.lineWidth = math.max(0.8, r * 0.035)
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(tipX, -span)
    ctx:lineTo(nockX, 0)
    ctx:lineTo(tipX, span)
    ctx:stroke()
    if pull > 0 then
        ____exports.drawArrow(
            ctx,
            nockX,
            0,
            0,
            r,
            false
        )
    end
    local function limb(side)
        ctx:moveTo(apex, 0)
        ctx:bezierCurveTo(
            apex + r * 0.02,
            side * r * 0.7,
            tipX - r * 0.25,
            side * span * 0.82,
            tipX,
            side * span
        )
    end
    ctx:beginPath()
    limb(-1)
    limb(1)
    ctx.lineCap = "round"
    ctx.strokeStyle = "#3f1d0e"
    ctx.lineWidth = r * 0.2
    ctx:stroke()
    local wood = ctx:createLinearGradient(tipX, -span, apex, span)
    wood:addColorStop(0, "#7d3c1f")
    wood:addColorStop(0.5, "#a0522d")
    wood:addColorStop(1, "#7d3c1f")
    ctx.strokeStyle = wood
    ctx.lineWidth = r * 0.13
    ctx:stroke()
    ctx.fillStyle = "#4a2512"
    ctx:fillRect(apex - r * 0.1, -r * 0.2, r * 0.18, r * 0.4)
    ctx.fillStyle = "#c08457"
    ctx:fillRect(apex - r * 0.1, -r * 0.02, r * 0.18, r * 0.04)
    ctx.fillStyle = "#e5e7eb"
    for ____, side in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:arc(
            tipX,
            side * span,
            r * 0.05,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
--- An arrow with its tail at (x, y) pointing along `angle`, sized for a ball of radius `r`.
function ____exports.drawArrow(ctx, x, y, angle, r, trail)
    local L = ARROW_LENGTH * (r / BALL_RADIUS)
    local headLen = r * 0.42
    local headHalf = r * 0.15
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    if trail then
        ctx.fillStyle = "#ffffff"
        do
            local i = 1
            while i <= 4 do
                ctx.globalAlpha = ctx.globalAlpha * 0.78
                ctx:beginPath()
                ctx:arc(
                    -i * r * 0.28,
                    0,
                    math.max(0.7, r * 0.04),
                    0,
                    math.pi * 2
                )
                ctx:fill()
                i = i + 1
            end
        end
    end
    ctx:restore()
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.strokeStyle = "#8b3a2a"
    ctx.lineWidth = math.max(1.2, r * 0.07)
    ctx.lineCap = "butt"
    ctx:beginPath()
    ctx:moveTo(0, 0)
    ctx:lineTo(L - headLen + 1, 0)
    ctx:stroke()
    ctx.fillStyle = "#e5e7eb"
    ctx.strokeStyle = "#9ca3af"
    ctx.lineWidth = 0.75
    for ____, side in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:moveTo(r * 0.04, 0)
        ctx:lineTo(0, side * r * 0.17)
        ctx:lineTo(r * 0.22, side * r * 0.17)
        ctx:lineTo(r * 0.52, 0)
        ctx:closePath()
        ctx:fill()
        ctx:stroke()
    end
    local steel = ctx:createLinearGradient(L - headLen, -headHalf, L - headLen, headHalf)
    steel:addColorStop(0, "#f3f4f6")
    steel:addColorStop(1, "#9ca3af")
    ctx.fillStyle = steel
    ctx.strokeStyle = "#4b5563"
    ctx.lineWidth = 0.8
    ctx:beginPath()
    ctx:moveTo(L, 0)
    ctx:lineTo(L - headLen, -headHalf)
    ctx:lineTo(L - headLen * 0.82, 0)
    ctx:lineTo(L - headLen, headHalf)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx:restore()
end
____exports.ARROW_DAMAGE = 1
--- Arrow flight speed (units/s); arrows fly straight and break on the walls.
____exports.ARROW_SPEED = 800
--- Delay before the first shot of the fight (s).
____exports.FIRST_SHOT = 0.5
--- Fire interval before the ramp starts (s).
____exports.BASE_INTERVAL = 0.45
--- The interval is multiplied by this every second once the ramp starts.
____exports.INTERVAL_DECAY = 0.85
--- Fight time after which the fire rate starts ramping up (s).
____exports.RAMP_START = 0.8
--- Fastest possible fire interval (s) — a stream of ~10 arrows per second.
____exports.MIN_INTERVAL = 0.2
--- Fraction of each interval spent at full draw before the release.
local DRAW_FRACTION = 0.4
--- Below this interval the bow is held at full draw permanently (s).
local ALWAYS_DRAWN_BELOW = 0.2
ARROW_LENGTH = BALL_RADIUS * 2.5
--- Collision reach of the arrow head beyond the enemy's radius.
local ARROW_HIT_SLACK = BALL_RADIUS * 0.15
--- Safety cap; at the top fire rate only ~8 arrows are ever in the air.
local MAX_ARROWS = 40
BOW_APEX = 1.4
BOW_TIP_X = 0.7
BOW_HALF_SPAN = 1.2
--- How quickly the bow swings round to follow the enemy between shots (1/s).
local BOW_TURN_RATE = 12
--- Seconds between shots at combat time `t`.
function ____exports.fireInterval(t)
    return math.max(
        ____exports.MIN_INTERVAL,
        ____exports.BASE_INTERVAL * dm.pow(
            ____exports.INTERVAL_DECAY,
            math.max(0, t - ____exports.RAMP_START)
        )
    )
end
--- 弓箭手 ARCHER V2 — draws a recurve bow at the enemy and looses arrows
-- straight at its current position for 1 damage each. The fire rate keeps
-- ramping up until the bow pours out a continuous stream of arrows.
____exports.ArcherAbility = __TS__Class()
local ArcherAbility = ____exports.ArcherAbility
ArcherAbility.name = "ArcherAbility"
__TS__ClassExtends(ArcherAbility, Ability)
function ArcherAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.arrows = {}
    self.clock = 0
    self.timer = ____exports.FIRST_SHOT
    self.interval = ____exports.FIRST_SHOT
    local e = world:opponentOf(owner)
    self.bowAngle = dm.atan2(e.pos.y - owner.pos.y, e.pos.x - owner.pos.x)
end
function ArcherAbility.prototype.update(self, dt)
    if self.enemy.alive then
        self.bowAngle = lerpAngle(
            self.bowAngle,
            self.aimAngle,
            damp(BOW_TURN_RATE, dt)
        )
    end
    self:updateShooting(dt)
    self:updateArrows(dt)
end
function ArcherAbility.prototype.updateShooting(self, dt)
    if not self.world.combatActive then
        return
    end
    self.clock = self.clock + dt
    if self.owner.disarmed or not self.enemy.alive then
        return
    end
    self.timer = self.timer - dt
    if self.timer > 0 then
        return
    end
    self:shoot()
    self.interval = ____exports.fireInterval(self.clock)
    self.timer = self.timer + self.interval
    if self.timer <= 0 then
        self.timer = self.interval
    end
end
function ArcherAbility.prototype.shoot(self)
    local o = self.owner
    local angle = self.aimAngle
    self.bowAngle = angle
    local dir = {
        x = dm.cos(angle),
        y = dm.sin(angle)
    }
    if #self.arrows >= MAX_ARROWS then
        table.remove(self.arrows, 1)
    end
    local arrow = {head = {x = o.pos.x + dir.x * ARROW_LENGTH, y = o.pos.y + dir.y * ARROW_LENGTH}, dir = dir, age = 0}
    local ____self_arrows_0 = self.arrows
    ____self_arrows_0[#____self_arrows_0 + 1] = arrow
    self:tryHit(arrow, {x = o.pos.x + dir.x * o.radius, y = o.pos.y + dir.y * o.radius})
    local apex = {x = o.pos.x + dir.x * BOW_APEX * o.radius, y = o.pos.y + dir.y * BOW_APEX * o.radius}
    self.world.effects:burst(apex, {
        count = 5,
        color = {"#c4b5fd", "#ddd6fe", "#ffffff"},
        shape = "spark",
        speed = {50, 160},
        size = {1.2, 2.6},
        life = {0.1, 0.25},
        direction = angle,
        spread = 1.3
    })
    self.world:sound("whoosh", 0.22, 1.7)
end
function ArcherAbility.prototype.tryHit(self, arrow, from)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return false
    end
    local at = closestPointOnSegment(e.pos, from, arrow.head)
    local reach = e.radius + ARROW_HIT_SLACK
    if distSq(at, e.pos) > reach * reach then
        return false
    end
    self.world:damage(e, ____exports.ARROW_DAMAGE, {kind = "arrow", source = self.owner, at = at})
    arrow.age = -1
    return true
end
function ArcherAbility.prototype.updateArrows(self, dt)
    local s = self.world.size
    local kept = {}
    for ____, a in ipairs(self.arrows) do
        do
            if a.age < 0 then
                goto __continue17
            end
            a.age = a.age + dt
            local from = {x = a.head.x, y = a.head.y}
            local ____a_head_1, ____x_2 = a.head, "x"
            ____a_head_1[____x_2] = ____a_head_1[____x_2] + a.dir.x * ____exports.ARROW_SPEED * dt
            local ____a_head_3, ____y_4 = a.head, "y"
            ____a_head_3[____y_4] = ____a_head_3[____y_4] + a.dir.y * ____exports.ARROW_SPEED * dt
            if self:tryHit(a, from) then
                goto __continue17
            end
            local h = a.head
            if h.x < 0 or h.x > s or h.y < 0 or h.y > s then
                local wall = {
                    x = clamp(h.x, 0, s),
                    y = clamp(h.y, 0, s)
                }
                self.world.effects:burst(wall, {
                    count = 3,
                    color = {"#d1d5db", "#9ca3af"},
                    shape = "spark",
                    speed = {40, 120},
                    size = {1, 2},
                    life = {0.1, 0.2}
                })
                goto __continue17
            end
            kept[#kept + 1] = a
        end
        ::__continue17::
    end
    self.arrows = kept
end
function ArcherAbility.prototype.renderOverBall(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local o = self.owner
    ctx:save()
    ctx.globalAlpha = fade
    ____exports.drawBow(
        ctx,
        o.pos.x,
        o.pos.y,
        self.bowAngle,
        o.radius,
        self.pull
    )
    ctx:restore()
end
function ArcherAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.arrows == 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, a in ipairs(self.arrows) do
        local tail = {x = a.head.x - a.dir.x * ARROW_LENGTH, y = a.head.y - a.dir.y * ARROW_LENGTH}
        ____exports.drawArrow(
            ctx,
            tail.x,
            tail.y,
            dm.atan2(a.dir.y, a.dir.x),
            BALL_RADIUS,
            true
        )
    end
    ctx:restore()
end
__TS__SetDescriptor(
    ArcherAbility.prototype,
    "aimAngle",
    {get = function(self)
        local o = self.owner.pos
        local e = self.enemy.pos
        return dm.atan2(e.y - o.y, e.x - o.x)
    end},
    true
)
__TS__SetDescriptor(
    ArcherAbility.prototype,
    "pull",
    {get = function(self)
        if not self.world.combatActive or self.owner.disarmed or not self.enemy.alive then
            return 0
        end
        local interval = ____exports.fireInterval(self.clock)
        if interval < ALWAYS_DRAWN_BELOW then
            return 1
        end
        local window = DRAW_FRACTION * self.interval
        if self.timer > window then
            return 0
        end
        return clamp((window - self.timer) / (window * 0.5), 0, 1)
    end},
    true
)
function ____exports.drawArcherPortrait(ctx, cx, cy, r, color)
    local br = r * 0.85
    local x = cx - r * 0.7
    local y = cy + r * 0.55
    local angle = -0.55
    ____exports.drawArrow(
        ctx,
        cx - r * 0.35,
        cy - r * 1.55,
        angle,
        br * 0.8,
        true
    )
    ctx:save()
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        br,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
    ____exports.drawBow(
        ctx,
        x,
        y,
        angle,
        br,
        1
    )
end
____exports.archerDef = {
    id = "archer",
    nameEn = "ARCHER V2",
    ruleValues = {
        arrowDamage = ____exports.ARROW_DAMAGE,
        firstShot = ____exports.FIRST_SHOT,
        baseInterval = ____exports.BASE_INTERVAL,
        rampStart = ____exports.RAMP_START,
        minInterval = ____exports.MIN_INTERVAL
    },
    palette = {ball = "#8b52ec", text = "#ffffff", accent = "#8256e4"},
    mirrorPalette = {ball = "#5b21b6", text = "#ede9fe", accent = "#a78bfa"},
    create = function(w, b) return __TS__New(____exports.ArcherAbility, w, b) end,
    drawPortrait = ____exports.drawArcherPortrait
}
return ____exports
