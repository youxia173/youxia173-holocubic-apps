-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawNumber
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____draw = require("render.draw")
local PIXEL_FONT = ____draw.PIXEL_FONT
function drawNumber(ctx, value, x, y, color, size, glow, scale)
    ctx.font = (("700 " .. tostring(math.floor(size * scale + 0.5))) .. "px ") .. PIXEL_FONT
    ctx.strokeStyle = "rgba(0,0,0,0.85)"
    ctx.lineWidth = 4
    ctx:strokeText(
        tostring(value),
        x,
        y
    )
    if glow > 0 then
        ctx.shadowColor = color
        ctx.shadowBlur = glow
    end
    ctx.fillStyle = color
    ctx:fillText(
        tostring(value),
        x,
        y
    )
    ctx.shadowBlur = 0
end
--- Time from one roll starting to the next (s).
____exports.ROLL_INTERVAL = 1.6
--- How long the digits spin before locking in (s).
local ROLL_TIME = 0.7
--- The locked number hovers this long before being thrown (s).
local SHOW_TIME = 0.2
____exports.MAX_NUMBER = 999
--- Tail exponent of the Pareto roll: P(n ≥ x) ≈ x^-ALPHA. Smaller means
-- more frequent huge numbers.
local ALPHA = 1
local THROW_SPEED = 470
--- Homing turn rate (rad/s) — thrown numbers curve, but can be dodged.
local TURN_RATE = 2.4
local THROW_LIFETIME = 2.6
local HIT_PADDING = 6
--- Rolls one number in [1, MAX_NUMBER] from a heavy-tailed distribution.
function ____exports.rollNumber(u)
    local v = math.floor(1 / dm.pow(
        math.max(u, 1e-9),
        1 / ALPHA
    ))
    return clamp(v, 1, ____exports.MAX_NUMBER)
end
--- Probability that a single roll is at least `x`.
function ____exports.chanceAtLeast(x)
    return dm.pow(x, -ALPHA)
end
--- Visual tier of a number: colour, size and how dramatic the hit is.
local function tier(value)
    if value >= 100 then
        return {color = "#ff3b3b", size = 40, glow = 22}
    end
    if value >= 50 then
        return {color = "#fb923c", size = 34, glow = 14}
    end
    if value >= 10 then
        return {color = "#facc15", size = 28, glow = 8}
    end
    return {color = "#f8fafc", size = 22, glow = 0}
end
--- 术理球 — keeps doing sums. Every so often it rolls a random number,
-- usually tiny but occasionally in the hundreds, and hurls it at the
-- enemy: whatever the number says is the damage.
____exports.MathBallAbility = __TS__Class()
local MathBallAbility = ____exports.MathBallAbility
MathBallAbility.name = "MathBallAbility"
__TS__ClassExtends(MathBallAbility, Ability)
function MathBallAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.state = {kind = "idle", timer = 0.8}
    self.thrown = {}
    self.shownDigits = 0
end
function MathBallAbility.prototype.update(self, dt)
    self:updateRoll(dt)
    self:updateThrown(dt)
end
function MathBallAbility.prototype.updateRoll(self, dt)
    local st = self.state
    repeat
        local ____switch10 = st.kind
        local ____cond10 = ____switch10 == "idle"
        if ____cond10 then
            if not self.world.combatActive or self.owner.disarmed then
                return
            end
            st.timer = st.timer - dt
            if st.timer <= 0 then
                self.state = {
                    kind = "rolling",
                    t = 0,
                    value = ____exports.rollNumber(self.world.rng:next()),
                    flicker = 0
                }
            end
            break
        end
        ____cond10 = ____cond10 or ____switch10 == "rolling"
        if ____cond10 then
            st.t = st.t + dt
            st.flicker = st.flicker - dt
            if st.flicker <= 0 then
                st.flicker = 0.05
                self.shownDigits = 1 + math.floor(self.world.effects:random() * 99)
                self.world:sound("roll", 0.25, 0.9 + st.t)
            end
            if st.t >= ROLL_TIME then
                self.state = {kind = "showing", t = 0, value = st.value}
                self.world:sound(st.value >= 50 and "jackpot" or "place", st.value >= 50 and 0.9 or 0.5, 1.4)
            end
            break
        end
        ____cond10 = ____cond10 or ____switch10 == "showing"
        if ____cond10 then
            st.t = st.t + dt
            if st.t >= SHOW_TIME then
                self:throwNumber(st.value)
                self.state = {kind = "idle", timer = ____exports.ROLL_INTERVAL - ROLL_TIME - SHOW_TIME}
            end
            break
        end
    until true
end
function MathBallAbility.prototype.throwNumber(self, value)
    local o = self.owner
    local e = self.enemy
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local d = dm.hypot(dx, dy) or 1
    local ____self_thrown_0 = self.thrown
    ____self_thrown_0[#____self_thrown_0 + 1] = {value = value, pos = {x = o.pos.x, y = o.pos.y - o.radius - 14}, vel = {x = dx / d * THROW_SPEED, y = dy / d * THROW_SPEED}, age = 0}
    self.world:sound("throw", 0.5, value >= 50 and 0.7 or 1.1)
end
function MathBallAbility.prototype.updateThrown(self, dt)
    local e = self.enemy
    local s = self.world.size
    local kept = {}
    for ____, t in ipairs(self.thrown) do
        do
            t.age = t.age + dt
            if e.alive then
                local want = dm.atan2(e.pos.y - t.pos.y, e.pos.x - t.pos.x)
                local cur = dm.atan2(t.vel.y, t.vel.x)
                local diff = want - cur
                while diff > math.pi do
                    diff = diff - math.pi * 2
                end
                while diff < -math.pi do
                    diff = diff + math.pi * 2
                end
                local a = cur + clamp(diff, -TURN_RATE * dt, TURN_RATE * dt)
                t.vel = {
                    x = dm.cos(a) * THROW_SPEED,
                    y = dm.sin(a) * THROW_SPEED
                }
            end
            local ____t_pos_1, ____x_2 = t.pos, "x"
            ____t_pos_1[____x_2] = ____t_pos_1[____x_2] + t.vel.x * dt
            local ____t_pos_3, ____y_4 = t.pos, "y"
            ____t_pos_3[____y_4] = ____t_pos_3[____y_4] + t.vel.y * dt
            local reach = e.radius + HIT_PADDING + tier(t.value).size * 0.3
            if e.alive and self.world.combatActive and distSq(t.pos, e.pos) < reach * reach then
                local big = t.value >= 50
                self.world:damage(
                    e,
                    t.value,
                    {
                        kind = "math",
                        source = self.owner,
                        at = t.pos,
                        knock = {
                            x = t.vel.x / THROW_SPEED * math.min(500, 120 + t.value * 3),
                            y = t.vel.y / THROW_SPEED * math.min(500, 120 + t.value * 3)
                        },
                        shake = big and math.min(14, 4 + t.value / 15) or 1
                    }
                )
                goto __continue18
            end
            local out = t.pos.x < -40 or t.pos.x > s + 40 or t.pos.y < -40 or t.pos.y > s + 40
            if t.age < THROW_LIFETIME and not out then
                kept[#kept + 1] = t
            end
        end
        ::__continue18::
    end
    self.thrown = kept
end
function MathBallAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local o = self.owner
    ctx:save()
    ctx.globalAlpha = fade
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx.lineJoin = "round"
    local st = self.state
    if st.kind == "rolling" then
        drawNumber(
            ctx,
            self.shownDigits,
            o.pos.x,
            o.pos.y - o.radius - 16,
            "#a5b4fc",
            22,
            0,
            1
        )
    elseif st.kind == "showing" then
        local pop = 1 + math.max(0, 0.12 - st.t) * 4
        local tr = tier(st.value)
        drawNumber(
            ctx,
            st.value,
            o.pos.x,
            o.pos.y - o.radius - 16,
            tr.color,
            tr.size,
            tr.glow,
            pop
        )
    end
    for ____, t in ipairs(self.thrown) do
        local tr = tier(t.value)
        local life = math.min(1, (THROW_LIFETIME - t.age) / 0.3)
        ctx.globalAlpha = fade * life * 0.35
        local sp = dm.hypot(t.vel.x, t.vel.y) or 1
        ctx.strokeStyle = tr.color
        ctx.lineWidth = math.max(2, tr.size * 0.25)
        ctx:beginPath()
        ctx:moveTo(t.pos.x, t.pos.y)
        ctx:lineTo(t.pos.x - t.vel.x / sp * tr.size * 1.2, t.pos.y - t.vel.y / sp * tr.size * 1.2)
        ctx:stroke()
        ctx.globalAlpha = fade * life
        drawNumber(
            ctx,
            t.value,
            t.pos.x,
            t.pos.y,
            tr.color,
            tr.size,
            tr.glow,
            1
        )
    end
    ctx:restore()
end
function MathBallAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    ctx:save()
    ctx.globalAlpha = 0.25
    ctx.fillStyle = "#ffffff"
    ctx.font = ("700 " .. tostring(math.floor(o.radius * 1.5 + 0.5))) .. "px serif"
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx:fillText("Σ", o.pos.x, o.pos.y + 2)
    ctx:restore()
end
function ____exports.drawMathBallPortrait(ctx, cx, cy, r, color)
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.5,
        cy + r * 0.5,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx.lineJoin = "round"
    drawNumber(
        ctx,
        7,
        cx - r * 1.6,
        cy - r * 1.3,
        "#f8fafc",
        r * 0.6,
        0,
        1
    )
    drawNumber(
        ctx,
        42,
        cx + r * 0.4,
        cy - r * 1.6,
        "#facc15",
        r * 0.75,
        6,
        1
    )
    drawNumber(
        ctx,
        365,
        cx + r * 1.3,
        cy - r * 0.2,
        "#ff3b3b",
        r * 0.9,
        14,
        1
    )
end
____exports.mathBallDef = {
    id = "mathBall",
    nameEn = "MATH BALL",
    ruleValues = {
        rollInterval = ____exports.ROLL_INTERVAL,
        maxNumber = ____exports.MAX_NUMBER,
        chanceTwoDigitsPercent = math.floor(____exports.chanceAtLeast(10) * 100 + 0.5),
        chanceThreeDigitsPercent = __TS__NumberToFixed(
            ____exports.chanceAtLeast(100) * 100,
            1
        )
    },
    palette = {ball = "#c026d3", text = "#ffffff", accent = "#e879f9"},
    mirrorPalette = {ball = "#6d28d9", text = "#ede9fe", accent = "#a78bfa"},
    create = function(w, b) return __TS__New(____exports.MathBallAbility, w, b) end,
    drawPortrait = ____exports.drawMathBallPortrait
}
return ____exports
