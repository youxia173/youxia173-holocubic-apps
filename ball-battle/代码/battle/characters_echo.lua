-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArraySome = ____lualib.__TS__ArraySome
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawEchoTrail, JUMP
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local FIXED_DT = ____constants.FIXED_DT
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
function drawEchoTrail(ctx, pts, r, color, alpha)
    local n = #pts
    if n < 2 then
        return
    end
    ctx:save()
    ctx.lineCap = "round"
    ctx.strokeStyle = color
    do
        local i = 1
        while i < n do
            do
                local a = pts[i]
                local b = pts[i + 1]
                if dm.hypot(b.x - a.x, b.y - a.y) > JUMP then
                    goto __continue56
                end
                local u = i / (n - 1)
                ctx.globalAlpha = alpha * 0.28 * u
                ctx.lineWidth = r * (0.5 + 1.3 * u)
                ctx:beginPath()
                ctx:moveTo(a.x, a.y)
                ctx:lineTo(b.x, b.y)
                ctx:stroke()
            end
            ::__continue56::
            i = i + 1
        end
    end
    ctx:restore()
end
--- A translucent copy of the ball: tinted body, a glitchy double rim and a
-- small rewind mark (`glyph`). `shimmer` drives the rim's flicker (0 = steady).
function ____exports.drawEcho(ctx, x, y, r, color, alpha, shimmer, glyph)
    if glyph == nil then
        glyph = true
    end
    if alpha <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = ctx.globalAlpha * alpha
    local base = ctx.globalAlpha
    ctx.fillStyle = color
    ctx.globalAlpha = base * 0.34
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.globalAlpha = base
    ctx.fillStyle = "rgba(255,255,255,0.1)"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r * 0.55,
        0,
        math.pi * 2
    )
    ctx:fill()
    if glyph then
        local g = r * 0.2
        ctx.fillStyle = "rgba(255,255,255,0.7)"
        ctx:beginPath()
        for ____, off in ipairs({-g * 0.95, g * 0.95}) do
            ctx:moveTo(x + off - g, y)
            ctx:lineTo(x + off + g * 0.9, y - g)
            ctx:lineTo(x + off + g * 0.9, y + g)
            ctx:closePath()
        end
        ctx:fill()
    end
    local jitter = shimmer == 0 and 0 or 1.6 * dm.sin(shimmer * 3.1)
    ctx.lineWidth = 2
    ctx.strokeStyle = "rgba(253,164,175,0.85)"
    ctx:beginPath()
    ctx:arc(
        x - 1.5 - jitter,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,255,255,0.6)"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    ctx:arc(
        x + 1.5 + jitter,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
local R = BALL_RADIUS
--- Owner positions kept for replaying (s).
local HISTORY = 4
local FIRST_ECHO = 1.6
--- Time between echoes (s).
____exports.ECHO_INTERVAL = 1.1
--- How long an echo lives, replaying that many seconds of the owner's path (s).
____exports.ECHO_LIFE = 2.6
--- An echo replays the owner's path from this many seconds ago (s).
____exports.LAG_MIN = 1
____exports.LAG_MAX = 4
local LAG_STEP = 0.1
--- Two echoes never replay lags closer than this, so they don't stack (s).
local LAG_GAP = 0.35
--- How far ahead the enemy's path is predicted when picking a lag (s): the whole replay.
local SCORE_HORIZON = ____exports.ECHO_LIFE
local SCORE_SAMPLE = 0.1
--- Later prediction samples are trusted less: added distance per second ahead.
local SCORE_TIME_PENALTY = 30
____exports.MAX_ECHOES = 3
____exports.ECHO_DAMAGE = 4
--- Each echo hits the same target at most once per this long (s).
____exports.HIT_COOLDOWN = 0.5
local ECHO_RADIUS = R * 0.9
local ECHO_KNOCK = 120
--- A fresh echo can't hit until it has faded in (s).
local ARM_TIME = 0.15
local FADE_IN = 0.15
local FADE_OUT = 0.3
--- Afterimage dots trailing each echo: count and spacing in steps.
local TRAIL_DOTS = 4
local TRAIL_SPACING = 8
JUMP = 40
local function steps(s)
    return math.floor(s / FIXED_DT + 0.5)
end
local HISTORY_STEPS = steps(HISTORY)
local LIFE_STEPS = steps(____exports.ECHO_LIFE)
--- 残影 AFTERIMAGE — records its own path. Every so often an afterimage
-- appears and replays exactly what the owner did a few seconds earlier, same
-- positions and same timing, picking the stretch of memory most likely to
-- run into the enemy. Echoes pass through everything and sting on contact.
____exports.EchoAbility = __TS__Class()
local EchoAbility = ____exports.EchoAbility
EchoAbility.name = "EchoAbility"
__TS__ClassExtends(EchoAbility, Ability)
function EchoAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.xs = {}
    self.ys = {}
    self.count = 0
    self.echoes = {}
    self.timer = FIRST_ECHO
end
function EchoAbility.prototype.update(self, dt)
    self:record()
    for ____, e in ipairs(self.echoes) do
        e.age = e.age + 1
        e.hitCooldown = math.max(0, e.hitCooldown - dt)
    end
    self.echoes = __TS__ArrayFilter(
        self.echoes,
        function(____, e) return e.age < LIFE_STEPS end
    )
    if self.world.combatActive then
        local armed = not self.owner.disarmed
        if armed then
            self.timer = self.timer - dt
        end
        if armed and self.timer <= 0 and #self.echoes < ____exports.MAX_ECHOES and self:spawn() then
            self.timer = self.timer + ____exports.ECHO_INTERVAL
        else
            self.timer = math.max(0, self.timer)
        end
    end
    self:hitEnemy()
end
function EchoAbility.prototype.record(self)
    local i = self.count % (HISTORY_STEPS + 1)
    self.xs[i + 1] = self.owner.pos.x
    self.ys[i + 1] = self.owner.pos.y
    self.count = self.count + 1
end
function EchoAbility.prototype.past(self, back)
    local oldest = math.max(0, self.count - (HISTORY_STEPS + 1))
    local k = math.max(oldest, self.count - 1 - back)
    local i = k % (HISTORY_STEPS + 1)
    return {x = self.xs[i + 1], y = self.ys[i + 1]}
end
function EchoAbility.prototype.echoPos(self, e)
    return self:past(e.lag)
end
function EchoAbility.prototype.spawn(self)
    local enemy = self.enemy
    if not enemy.alive then
        return false
    end
    local s = self.world.size
    local available = self.count - 1
    local minLag = steps(____exports.LAG_MIN)
    local maxLag = math.min(
        steps(____exports.LAG_MAX),
        available
    )
    if maxLag < minLag then
        return false
    end
    local samples = {}
    local every = steps(SCORE_SAMPLE)
    do
        local ahead = every
        while ahead <= steps(SCORE_HORIZON) do
            local at = enemy.movable and predictPosition(enemy, ahead * FIXED_DT, s) or ({x = enemy.pos.x, y = enemy.pos.y})
            samples[#samples + 1] = {ahead = ahead, at = at}
            ahead = ahead + every
        end
    end
    local best = -1
    local bestScore = math.huge
    local lagStep = steps(LAG_STEP)
    do
        local lag = minLag
        while lag <= maxLag do
            do
                if __TS__ArraySome(
                    self.echoes,
                    function(____, e) return math.abs(e.lag - lag) < steps(LAG_GAP) end
                ) then
                    goto __continue21
                end
                local score = math.huge
                for ____, smp in ipairs(samples) do
                    if smp.ahead > lag then
                        break
                    end
                    local p = self:past(lag - smp.ahead)
                    local d = dm.hypot(p.x - smp.at.x, p.y - smp.at.y) + smp.ahead * FIXED_DT * SCORE_TIME_PENALTY
                    if d < score then
                        score = d
                    end
                end
                if score < bestScore then
                    bestScore = score
                    best = lag
                end
            end
            ::__continue21::
            lag = lag + lagStep
        end
    end
    if best < 0 then
        return false
    end
    local echo = {
        lag = best,
        age = 0,
        hitCooldown = 0,
        phase = self.world.effects:random() * math.pi * 2
    }
    local ____self_echoes_0 = self.echoes
    ____self_echoes_0[#____self_echoes_0 + 1] = echo
    local at = self:echoPos(echo)
    local fx = self.world.effects
    fx:burst(at, {
        count = 1,
        color = "#fda4af",
        shape = "ring",
        speed = {0, 0},
        size = {ECHO_RADIUS * 0.5, ECHO_RADIUS * 0.5},
        life = {0.35, 0.35},
        endScale = 2.6,
        front = false
    })
    fx:burst(at, {
        count = 10,
        color = {self.owner.color, "#fda4af", "#ffffff"},
        shape = "spark",
        speed = {40, 160},
        size = {1.5, 3},
        life = {0.25, 0.5},
        jitter = ECHO_RADIUS * 0.5,
        front = false
    })
    self.world:sound("whoosh", 0.35, 0.6)
    return true
end
function EchoAbility.prototype.hitEnemy(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local reach = e.radius + ECHO_RADIUS
    for ____, echo in ipairs(self.echoes) do
        do
            if echo.hitCooldown > 0 or echo.age * FIXED_DT < ARM_TIME then
                goto __continue32
            end
            local p = self:echoPos(echo)
            local dx = e.pos.x - p.x
            local dy = e.pos.y - p.y
            local d2 = dx * dx + dy * dy
            if d2 >= reach * reach then
                goto __continue32
            end
            local d = math.sqrt(d2)
            local nx = d > 0.000001 and dx / d or 1
            local ny = d > 0.000001 and dy / d or 0
            echo.hitCooldown = ____exports.HIT_COOLDOWN
            self.world:damage(e, ____exports.ECHO_DAMAGE, {
                kind = "echo",
                source = self.owner,
                at = {x = p.x + nx * ECHO_RADIUS, y = p.y + ny * ECHO_RADIUS},
                knock = {x = nx * ECHO_KNOCK, y = ny * ECHO_KNOCK},
                shake = 2
            })
            if not e.alive then
                return
            end
        end
        ::__continue32::
    end
end
function EchoAbility.prototype.echoAlpha(self, e)
    local t = e.age * FIXED_DT
    return math.min(
        clamp(t / FADE_IN, 0, 1),
        clamp((____exports.ECHO_LIFE - t) / FADE_OUT, 0, 1)
    )
end
function EchoAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.echoes == 0 then
        return
    end
    local color = self.owner.color
    local now = self.world.time
    ctx:save()
    for ____, e in ipairs(self.echoes) do
        do
            local a = self:echoAlpha(e) * fade
            if a <= 0 then
                goto __continue40
            end
            local span = math.min(e.age, TRAIL_DOTS * TRAIL_SPACING)
            local pts = {}
            do
                local k = span
                while k >= 0 do
                    pts[#pts + 1] = self:past(e.lag + k)
                    k = k - 1
                end
            end
            drawEchoTrail(
                ctx,
                pts,
                ECHO_RADIUS,
                color,
                a
            )
            do
                local i = TRAIL_DOTS
                while i >= 1 do
                    do
                        local back = i * TRAIL_SPACING
                        if back > e.age then
                            goto __continue45
                        end
                        local p = self:past(e.lag + back)
                        ____exports.drawEcho(
                            ctx,
                            p.x,
                            p.y,
                            ECHO_RADIUS * (1 - i * 0.08),
                            color,
                            a * 0.4 * (1 - i / (TRAIL_DOTS + 1)),
                            0,
                            false
                        )
                    end
                    ::__continue45::
                    i = i - 1
                end
            end
            local p = self:echoPos(e)
            ____exports.drawEcho(
                ctx,
                p.x,
                p.y,
                ECHO_RADIUS,
                color,
                a,
                now * 2 + e.phase
            )
        end
        ::__continue40::
    end
    ctx:restore()
end
function EchoAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    local color = o.color
    ctx:save()
    for ____, ____value in ipairs({{16, 0.14}, {8, 0.26}}) do
        local back = ____value[1]
        local alpha = ____value[2]
        do
            if back >= self.count then
                goto __continue49
            end
            local p = self:past(back)
            if dm.hypot(p.x - o.pos.x, p.y - o.pos.y) > JUMP * 2 then
                goto __continue49
            end
            ctx.globalAlpha = alpha
            ctx.fillStyle = color
            ctx:beginPath()
            ctx:arc(
                p.x,
                p.y,
                o.radius * o.drawScale,
                0,
                math.pi * 2
            )
            ctx:fill()
        end
        ::__continue49::
    end
    ctx:restore()
end
function ____exports.drawEchoPortrait(ctx, cx, cy, r, color)
    local pts = {}
    do
        local i = 0
        while i <= 24 do
            local u = i / 24
            pts[#pts + 1] = {
                x = cx - r * 1.55 + u * r * 2.35,
                y = cy + r * 1.35 - u * r * 2 - dm.sin(u * math.pi) * r * 0.45
            }
            i = i + 1
        end
    end
    drawEchoTrail(
        ctx,
        pts,
        r * 0.8,
        color,
        1.4
    )
    for ____, ____value in ipairs({{0, 0.55}, {9, 0.8}}) do
        local i = ____value[1]
        local a = ____value[2]
        ____exports.drawEcho(
            ctx,
            pts[i + 1].x,
            pts[i + 1].y,
            r * 0.72,
            color,
            a,
            0,
            i == 9
        )
    end
    local head = pts[25]
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        head.x,
        head.y,
        r * 0.85,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.echoDef = {
    id = "echo",
    nameEn = "AFTERIMAGE",
    ruleValues = {
        echoInterval = ____exports.ECHO_INTERVAL,
        lagMin = ____exports.LAG_MIN,
        lagMax = ____exports.LAG_MAX,
        echoLife = ____exports.ECHO_LIFE,
        maxEchoes = ____exports.MAX_ECHOES,
        echoDamage = ____exports.ECHO_DAMAGE,
        hitCooldown = ____exports.HIT_COOLDOWN
    },
    palette = {ball = "#fb7185", text = "#ffffff", accent = "#fda4af"},
    mirrorPalette = {ball = "#9f1239", text = "#ffe4e6", accent = "#fb7185"},
    create = function(w, b) return __TS__New(____exports.EchoAbility, w, b) end,
    drawPortrait = ____exports.drawEchoPortrait
}
return ____exports
