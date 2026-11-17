-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ArrayEvery = ____lualib.__TS__ArrayEvery
local __TS__ArrayMap = ____lualib.__TS__ArrayMap
local __TS__ArraySort = ____lualib.__TS__ArraySort
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawKnifeTrail, drawClockRim, drawClockFace, drawStopwatch, TAU, KNIFE_LENGTH
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local cube = ____vec.cube
local distSq = ____vec.distSq
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
function drawKnifeTrail(ctx, k)
    local back = KNIFE_LENGTH * 1.6
    local dx = dm.cos(k.angle)
    local dy = dm.sin(k.angle)
    local g = ctx:createLinearGradient(k.pos.x - dx * back, k.pos.y - dy * back, k.pos.x, k.pos.y)
    g:addColorStop(0, "rgba(226,232,240,0)")
    g:addColorStop(1, "rgba(226,232,240,0.55)")
    ctx.strokeStyle = g
    ctx.lineWidth = 3
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(k.pos.x - dx * back, k.pos.y - dy * back)
    ctx:lineTo(k.pos.x, k.pos.y)
    ctx:stroke()
end
--- A throwing knife centred at (x, y), blade pointing along `angle`.
-- `glint` 0..1 adds a white shine along the blade.
function ____exports.drawKnife(ctx, x, y, angle, length, glint)
    local L = length
    local w = L * 0.17
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx.lineJoin = "round"
    ctx.fillStyle = "#e2e8f0"
    ctx.strokeStyle = "#475569"
    ctx.lineWidth = math.max(0.8, L * 0.035)
    ctx:beginPath()
    ctx:moveTo(-L * 0.1, -w * 0.55)
    ctx:lineTo(L * 0.3, -w * 0.55)
    ctx:quadraticCurveTo(L * 0.45, -w * 0.4, L * 0.5, 0)
    ctx:lineTo(L * 0.3, w * 0.5)
    ctx:lineTo(-L * 0.1, w * 0.5)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    if glint > 0 then
        ctx.strokeStyle = ("rgba(255,255,255," .. tostring(0.9 * glint)) .. ")"
        ctx.lineWidth = math.max(0.8, L * 0.04)
        ctx:beginPath()
        ctx:moveTo(-L * 0.05, -w * 0.15)
        ctx:lineTo(L * 0.36, -w * 0.15)
        ctx:stroke()
    end
    ctx.fillStyle = "#ca8a04"
    ctx:fillRect(-L * 0.14, -w * 1.05, L * 0.06, w * 2.1)
    ctx.fillStyle = "#1f2937"
    ctx:fillRect(-L * 0.46, -w * 0.38, L * 0.33, w * 0.76)
    ctx.fillStyle = "#fbbf24"
    ctx:beginPath()
    ctx:arc(
        -L * 0.48,
        0,
        w * 0.48,
        0,
        TAU
    )
    ctx:fill()
    ctx:restore()
end
function drawClockRim(ctx, x, y, r, charge)
    ctx:save()
    ctx.strokeStyle = "rgba(28,25,23,0.55)"
    ctx.lineCap = "round"
    do
        local i = 0
        while i < 12 do
            local a = i / 12 * TAU
            local long = i % 3 == 0
            ctx.lineWidth = long and 2.4 or 1.4
            local r0 = r * (long and 0.74 or 0.8)
            ctx:beginPath()
            ctx:moveTo(
                x + dm.cos(a) * r0,
                y + dm.sin(a) * r0
            )
            ctx:lineTo(
                x + dm.cos(a) * r * 0.9,
                y + dm.sin(a) * r * 0.9
            )
            ctx:stroke()
            i = i + 1
        end
    end
    if charge > 0 then
        ctx.strokeStyle = charge >= 1 and "#fef08a" or "rgba(254,240,138,0.8)"
        ctx.lineWidth = 2.6
        ctx:beginPath()
        ctx:arc(
            x,
            y,
            r + 3,
            -math.pi / 2,
            -math.pi / 2 + TAU * charge
        )
        ctx:stroke()
    end
    ctx:restore()
end
function drawClockFace(ctx, x, y, r, hand, remaining, alpha)
    ctx:save()
    ctx.globalAlpha = alpha * 0.32
    ctx.strokeStyle = "#e2e8f0"
    ctx.lineWidth = 3
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        TAU
    )
    ctx:stroke()
    ctx.lineCap = "round"
    do
        local i = 0
        while i < 12 do
            local a = i / 12 * TAU
            local long = i % 3 == 0
            ctx.lineWidth = long and 6 or 3
            local r0 = r * (long and 0.8 or 0.87)
            ctx:beginPath()
            ctx:moveTo(
                x + dm.cos(a) * r0,
                y + dm.sin(a) * r0
            )
            ctx:lineTo(
                x + dm.cos(a) * r * 0.95,
                y + dm.sin(a) * r * 0.95
            )
            ctx:stroke()
            i = i + 1
        end
    end
    local hour = hand / 12
    ctx.lineWidth = 7
    ctx:beginPath()
    ctx:moveTo(x, y)
    ctx:lineTo(
        x + dm.cos(hour - math.pi / 2) * r * 0.48,
        y + dm.sin(hour - math.pi / 2) * r * 0.48
    )
    ctx:stroke()
    ctx.lineWidth = 4
    ctx:beginPath()
    ctx:moveTo(x, y)
    ctx:lineTo(
        x + dm.cos(hand - math.pi / 2) * r * 0.74,
        y + dm.sin(hand - math.pi / 2) * r * 0.74
    )
    ctx:stroke()
    ctx.fillStyle = "#e2e8f0"
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        8,
        0,
        TAU
    )
    ctx:fill()
    if remaining > 0 then
        ctx.globalAlpha = alpha * 0.6
        ctx.strokeStyle = "#fde047"
        ctx.lineWidth = 6
        ctx:beginPath()
        ctx:arc(
            x,
            y,
            r + 9,
            -math.pi / 2,
            -math.pi / 2 + TAU * remaining
        )
        ctx:stroke()
    end
    ctx:restore()
end
function drawStopwatch(ctx, x, y, r, remaining)
    ctx:save()
    ctx.fillStyle = "#f8fafc"
    ctx:fillRect(x - 2, y - r - 4, 4, 3)
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        TAU
    )
    ctx:fill()
    ctx.fillStyle = "#ca8a04"
    if remaining > 0 then
        ctx:beginPath()
        ctx:moveTo(x, y)
        ctx:arc(
            x,
            y,
            r * 0.78,
            -math.pi / 2,
            -math.pi / 2 + TAU * remaining
        )
        ctx:closePath()
        ctx:fill()
    end
    ctx.strokeStyle = "#1c1917"
    ctx.lineWidth = 1.4
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        TAU
    )
    ctx:stroke()
    ctx:restore()
end
local R = BALL_RADIUS
TAU = math.pi * 2
local FIRST_STOP = 3
--- Pause between the end of one time stop and the start of the next (s).
____exports.STOP_COOLDOWN = 6.5
--- Length of the first time stop (s).
____exports.STOP_START = 0.9
--- Every later time stop lasts this much longer (s)…
____exports.STOP_GROWTH = 0.15
--- …up to this length (s).
____exports.STOP_MAX = 1.5
--- A knife is thrown into the frozen air this often during a stop (s).
____exports.KNIFE_INTERVAL = 0.1
____exports.KNIFE_DAMAGE = 1
--- Between time stops, a single knife is thrown straight at the enemy this often (s).
____exports.TOSS_INTERVAL = 1.2
local FIRST_TOSS = 1
--- Time a thrown knife takes to reach its spot in the ring (s).
local KNIFE_FLY_IN = 0.15
local KNIFE_SPEED = 950
KNIFE_LENGTH = R * 1.15
--- Distance from the enemy's centre to the hanging knives.
local RING_RADIUS = R * 2.4
--- Second ring used when the knives have to bunch up (enemy near a wall).
local RING_OUTER = R * 2.95
--- Hanging knives keep at least this far inside the arena.
local RING_MARGIN = 12
--- Knives closer together than this along the ring alternate between the inner and outer ring.
local CROWDED_SPACING = R * 0.75
--- Visual timing of the grey "frozen world" sphere.
local SPHERE_GROW = 0.35
local RESUME_FADE = 0.35
--- 时停 TIME STOP — every few seconds the owner stops time for the enemy:
-- the enemy freezes in place (rooted and disarmed) and the world turns grey,
-- while the owner keeps moving and throws knives that hang in mid-air in a
-- ring around the frozen enemy. When time resumes all of them fly at once.
-- Each stop lasts a little longer than the previous one, so it fits more
-- knives. Released knives keep flying until they hit or reach a wall.
____exports.TimeStopAbility = __TS__Class()
local TimeStopAbility = ____exports.TimeStopAbility
TimeStopAbility.name = "TimeStopAbility"
__TS__ClassExtends(TimeStopAbility, Ability)
function TimeStopAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.cooldown = FIRST_STOP
    self.stop = nil
    self.stops = 0
    self.knives = {}
    self.tossTimer = FIRST_TOSS
    self.stopOrigin = {x = 0, y = 0}
    self.stopBegan = -math.huge
    self.stopEnded = -math.huge
    self.frozenHand = 0
end
function TimeStopAbility.prototype.durationOf(self, n)
    return math.min(____exports.STOP_MAX, ____exports.STOP_START + ____exports.STOP_GROWTH * n)
end
function TimeStopAbility.prototype.update(self, dt)
    if self.stop then
        self:updateStop(self.stop, dt)
    else
        self.cooldown = math.max(0, self.cooldown - dt)
        if self:canStart() then
            self:begin()
        else
            self:updateToss(dt)
        end
    end
    self:updateKnives(dt)
end
function TimeStopAbility.prototype.onOwnerDamaged(self, _amount, _opts)
    if self.owner.hp > 0 or not self.stop then
        return
    end
    local fx = self.world.effects
    for ____, k in ipairs(self.knives) do
        do
            if k.state == "flying" then
                goto __continue10
            end
            fx:burst(k.pos, {
                count = 4,
                color = {"#e5e7eb", "#cbd5e1", "#ffffff"},
                shape = "spark",
                speed = {30, 120},
                size = {1.5, 3},
                life = {0.2, 0.4},
                gravity = 300
            })
        end
        ::__continue10::
    end
    self.knives = __TS__ArrayFilter(
        self.knives,
        function(____, k) return k.state == "flying" end
    )
    self.stop = nil
    self.stopEnded = self.world.time
end
function TimeStopAbility.prototype.canStart(self)
    local o = self.owner
    local e = self.enemy
    if self.cooldown > 0 or not self.world.combatActive or o.disarmed or not e.alive then
        return false
    end
    if o.pinned or o.attachedTo or e.invulnerable then
        return false
    end
    return true
end
function TimeStopAbility.prototype.begin(self)
    local o = self.owner
    local e = self.enemy
    local duration = self:durationOf(self.stops)
    self.stops = self.stops + 1
    local count = math.floor((duration - KNIFE_FLY_IN) / ____exports.KNIFE_INTERVAL + 0.000001) + 1
    self.stop = {
        t = 0,
        duration = duration,
        slots = self:planRing(count),
        thrown = 0,
        throwTimer = 0.05
    }
    self:freezeEnemy(duration)
    self.stopOrigin = {x = o.pos.x, y = o.pos.y}
    self.stopBegan = self.world.time
    self.frozenHand = self.world.time * 0.9
    local fx = self.world.effects
    fx:burst(o.pos, {
        count = 1,
        color = "#fde047",
        shape = "ring",
        speed = {0, 0},
        size = {o.radius, o.radius},
        life = {0.45, 0.45},
        endScale = 6
    })
    fx:burst(e.pos, {
        count = 1,
        color = "#e2e8f0",
        shape = "ring",
        speed = {0, 0},
        size = {e.radius * 1.6, e.radius * 1.6},
        life = {0.35, 0.35},
        endScale = 0.6
    })
    self.world:sound("disarm", 0.9, 0.55)
    self.world:sound("thunder", 0.35, 1.6)
    self.world:addShake(3)
end
function TimeStopAbility.prototype.freezeEnemy(self, remaining)
    local e = self.enemy
    if not e.alive or remaining <= 0 then
        return
    end
    e:applyRoot(remaining)
    e:applyDisarm(remaining)
end
function TimeStopAbility.prototype.planRing(self, count)
    local e = self.enemy.pos
    local o = self.owner.pos
    local s = self.world.size
    local function inside(a, r)
        local x = e.x + dm.cos(a) * r
        local y = e.y + dm.sin(a) * r
        return x >= RING_MARGIN and x <= s - RING_MARGIN and y >= RING_MARGIN and y <= s - RING_MARGIN
    end
    local SAMPLES = 72
    local free = {}
    do
        local i = 0
        while i < SAMPLES do
            free[#free + 1] = inside(i / SAMPLES * TAU, RING_RADIUS)
            i = i + 1
        end
    end
    local facing = dm.atan2(o.y - e.y, o.x - e.x)
    local angles
    --- Gap between neighbouring knives along the ring.
    local spacing
    if __TS__ArrayEvery(
        free,
        function(____, f) return f end
    ) then
        local step = TAU / count
        angles = {}
        do
            local i = 0
            while i < count do
                angles[#angles + 1] = facing + i * step
                i = i + 1
            end
        end
        spacing = RING_RADIUS * step
    else
        local bestStart = 0
        local bestLen = 0
        do
            local i = 0
            while i < SAMPLES do
                do
                    if not free[i + 1] or free[(i + SAMPLES - 1) % SAMPLES + 1] then
                        goto __continue30
                    end
                    local n = 0
                    while n < SAMPLES and free[(i + n) % SAMPLES + 1] do
                        n = n + 1
                    end
                    if n > bestLen then
                        bestLen = n
                        bestStart = i
                    end
                end
                ::__continue30::
                i = i + 1
            end
        end
        if bestLen == 0 then
            bestStart = math.floor(dm.atan2(s / 2 - e.y, s / 2 - e.x) / TAU * SAMPLES + 0.5)
            bestLen = 1
        end
        local a0 = bestStart / SAMPLES * TAU
        local span = (bestLen - 1) / SAMPLES * TAU
        angles = {}
        do
            local i = 0
            while i < count do
                angles[#angles + 1] = a0 + (count == 1 and span / 2 or span * i / (count - 1))
                i = i + 1
            end
        end
        spacing = count > 1 and RING_RADIUS * span / (count - 1) or math.huge
    end
    local order = __TS__ArrayMap(
        angles,
        function(____, a, i) return {
            a = a,
            i = i,
            d = math.abs(dm.atan2(
                dm.sin(a - facing),
                dm.cos(a - facing)
            ))
        } end
    )
    __TS__ArraySort(
        order,
        function(____, p, q) return p.d - q.d or p.i - q.i end
    )
    local crowded = spacing < CROWDED_SPACING
    return __TS__ArrayMap(
        order,
        function(____, ____bindingPattern0)
            local i
            local a
            a = ____bindingPattern0.a
            i = ____bindingPattern0.i
            local r = crowded and i % 2 == 1 and inside(a, RING_OUTER) and RING_OUTER or RING_RADIUS
            return {
                x = e.x + dm.cos(a) * r,
                y = e.y + dm.sin(a) * r
            }
        end
    )
end
function TimeStopAbility.prototype.updateStop(self, st, dt)
    st.t = st.t + dt
    local remaining = st.duration - st.t
    if remaining <= 0 or not self.enemy.alive or not self.world.combatActive then
        self:resume()
        return
    end
    self:freezeEnemy(remaining)
    st.throwTimer = st.throwTimer - dt
    if st.throwTimer <= 0 and st.thrown < #st.slots and not self.owner.disarmed then
        st.throwTimer = st.throwTimer + ____exports.KNIFE_INTERVAL
        self:throwKnife(st.slots[st.thrown + 1])
        st.thrown = st.thrown + 1
    elseif st.throwTimer < 0 then
        st.throwTimer = 0
    end
end
function TimeStopAbility.prototype.throwKnife(self, slot)
    local o = self.owner.pos
    local angle = dm.atan2(slot.y - o.y, slot.x - o.x)
    local ____self_knives_0 = self.knives
    ____self_knives_0[#____self_knives_0 + 1] = {
        state = "thrown",
        from = {x = o.x, y = o.y},
        slot = slot,
        pos = {x = o.x, y = o.y},
        angle = angle,
        vel = {x = 0, y = 0},
        t = 0
    }
    self.world:sound("throw", 0.35, 1.5)
end
function TimeStopAbility.prototype.updateToss(self, dt)
    local o = self.owner
    local e = self.enemy
    if not self.world.combatActive or o.disarmed or o.pinned or o.attachedTo or not e.alive then
        return
    end
    self.tossTimer = self.tossTimer - dt
    if self.tossTimer > 0 then
        return
    end
    self.tossTimer = self.tossTimer + ____exports.TOSS_INTERVAL
    local p = e.pos
    do
        local i = 0
        while i < 2 do
            local t = math.max(
                0,
                dm.hypot(p.x - o.pos.x, p.y - o.pos.y) - o.radius
            ) / KNIFE_SPEED
            p = predictPosition(e, t, self.world.size)
            i = i + 1
        end
    end
    local angle = dm.atan2(p.y - o.pos.y, p.x - o.pos.x)
    local dx = dm.cos(angle)
    local dy = dm.sin(angle)
    local start = {x = o.pos.x + dx * o.radius, y = o.pos.y + dy * o.radius}
    local ____self_knives_1 = self.knives
    ____self_knives_1[#____self_knives_1 + 1] = {
        state = "flying",
        from = start,
        slot = start,
        pos = {x = start.x, y = start.y},
        angle = angle,
        vel = {x = dx * KNIFE_SPEED, y = dy * KNIFE_SPEED},
        t = 0
    }
    self.world:sound("throw", 0.3, 1.6)
end
function TimeStopAbility.prototype.resume(self)
    self.stop = nil
    self.cooldown = ____exports.STOP_COOLDOWN
    self.stopEnded = self.world.time
    local e = self.enemy
    local launched = 0
    for ____, k in ipairs(self.knives) do
        do
            if k.state == "flying" then
                goto __continue51
            end
            if k.state == "thrown" then
                k.pos = {x = k.slot.x, y = k.slot.y}
            end
            k.angle = dm.atan2(e.pos.y - k.pos.y, e.pos.x - k.pos.x)
            k.state = "flying"
            k.vel = {
                x = dm.cos(k.angle) * KNIFE_SPEED,
                y = dm.sin(k.angle) * KNIFE_SPEED
            }
            launched = launched + 1
        end
        ::__continue51::
    end
    if launched > 0 then
        self.world:sound("whoosh", 0.8, 1.3)
    end
    self.world.effects:burst(e.pos, {
        count = 1,
        color = "#fde047",
        shape = "ring",
        speed = {0, 0},
        size = {RING_RADIUS, RING_RADIUS},
        life = {0.25, 0.25},
        endScale = 0.35
    })
end
function TimeStopAbility.prototype.updateKnives(self, dt)
    local e = self.enemy
    local s = self.world.size
    local fx = self.world.effects
    local kept = {}
    for ____, k in ipairs(self.knives) do
        do
            k.t = k.t + dt
            if k.state == "thrown" then
                local u = clamp(k.t / KNIFE_FLY_IN, 0, 1)
                local ease = 1 - cube(1 - u)
                k.pos = {x = k.from.x + (k.slot.x - k.from.x) * ease, y = k.from.y + (k.slot.y - k.from.y) * ease}
                if u >= 1 then
                    k.state = "hanging"
                    fx:burst(k.pos, {
                        count = 3,
                        color = {"#ffffff", "#e2e8f0"},
                        shape = "spark",
                        speed = {20, 70},
                        size = {1.2, 2.2},
                        life = {0.12, 0.25}
                    })
                end
            end
            if k.state ~= "flying" then
                if e.alive then
                    k.angle = dm.atan2(e.pos.y - k.pos.y, e.pos.x - k.pos.x)
                end
                kept[#kept + 1] = k
                goto __continue57
            end
            local ____k_pos_2, ____x_3 = k.pos, "x"
            ____k_pos_2[____x_3] = ____k_pos_2[____x_3] + k.vel.x * dt
            local ____k_pos_4, ____y_5 = k.pos, "y"
            ____k_pos_4[____y_5] = ____k_pos_4[____y_5] + k.vel.y * dt
            local half = KNIFE_LENGTH / 2
            local tip = {
                x = k.pos.x + dm.cos(k.angle) * half,
                y = k.pos.y + dm.sin(k.angle) * half
            }
            if e.alive and self.world.combatActive and distSq(tip, e.pos) < sq(e.radius) then
                self.world:damage(e, ____exports.KNIFE_DAMAGE, {kind = "knife", source = self.owner, at = tip, shake = 1})
                goto __continue57
            end
            if tip.x < 0 or tip.x > s or tip.y < 0 or tip.y > s then
                local at = {
                    x = clamp(tip.x, 0, s),
                    y = clamp(tip.y, 0, s)
                }
                fx:burst(at, {
                    count = 5,
                    color = {"#e5e7eb", "#ffffff", "#fde047"},
                    shape = "spark",
                    speed = {60, 200},
                    size = {1.2, 2.5},
                    life = {0.12, 0.28}
                })
                goto __continue57
            end
            kept[#kept + 1] = k
        end
        ::__continue57::
    end
    self.knives = kept
end
function TimeStopAbility.prototype.frozenLevel(self)
    local now = self.world.time
    if self.stop then
        return clamp((now - self.stopBegan) / 0.12, 0, 1)
    end
    return clamp(1 - (now - self.stopEnded) / RESUME_FADE, 0, 1)
end
function TimeStopAbility.prototype.renderOverlay(self, ctx)
    local level = self:frozenLevel() * self.presence
    if level <= 0 then
        return
    end
    local s = self.world.size
    local now = self.world.time
    local o = self.stopOrigin
    local far = math.sqrt(math.max(
        sq(o.x),
        sq(s - o.x)
    ) + math.max(
        sq(o.y),
        sq(s - o.y)
    ))
    local grow = clamp((now - self.stopBegan) / SPHERE_GROW, 0, 1)
    local radius = far * (1 - cube(1 - grow))
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        o.x,
        o.y,
        math.max(1, radius),
        0,
        TAU
    )
    ctx:clip()
    ctx.globalAlpha = level
    ctx.globalCompositeOperation = "saturation"
    ctx.fillStyle = "#808080"
    ctx:fillRect(0, 0, s, s)
    ctx.globalCompositeOperation = "source-over"
    ctx.fillStyle = "rgba(148,163,184,0.13)"
    ctx:fillRect(0, 0, s, s)
    drawClockFace(
        ctx,
        s / 2,
        s / 2,
        s * 0.36,
        self.frozenHand,
        self:remainingFraction(),
        level
    )
    ctx:restore()
    if grow < 1 and self.stop then
        ctx:save()
        ctx.globalAlpha = (1 - grow) * self.presence
        ctx.strokeStyle = "#fef9c3"
        ctx.lineWidth = 3
        ctx:beginPath()
        ctx:arc(
            o.x,
            o.y,
            math.max(1, radius),
            0,
            TAU
        )
        ctx:stroke()
        ctx:restore()
    end
end
function TimeStopAbility.prototype.remainingFraction(self)
    if not self.stop then
        return 0
    end
    return clamp(1 - self.stop.t / self.stop.duration, 0, 1)
end
function TimeStopAbility.prototype.renderUnderBall(self, ctx)
    local level = self.stop and self:frozenLevel() or 0
    if level <= 0 then
        return
    end
    local o = self.owner
    local pulse = 0.85 + 0.15 * dm.sin(self.world.time * 12)
    local r = o.radius * 1.75
    local g = ctx:createRadialGradient(
        o.pos.x,
        o.pos.y,
        o.radius * 0.8,
        o.pos.x,
        o.pos.y,
        r
    )
    g:addColorStop(
        0,
        ("rgba(253,224,71," .. tostring(0.55 * level * pulse)) .. ")"
    )
    g:addColorStop(1, "rgba(253,224,71,0)")
    ctx.fillStyle = g
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        r,
        0,
        TAU
    )
    ctx:fill()
end
function TimeStopAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local charge = self.stop and 1 or 1 - clamp(self.cooldown / ____exports.STOP_COOLDOWN, 0, 1)
    drawClockRim(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius,
        charge
    )
end
function TimeStopAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local e = self.enemy
    local level = self:frozenLevel() * fade
    ctx:save()
    if level > 0 and self.stop and e.alive then
        ctx:save()
        ctx:beginPath()
        ctx:arc(
            e.pos.x,
            e.pos.y,
            e.radius * e.drawScale + 1,
            0,
            TAU
        )
        ctx:clip()
        ctx.globalAlpha = level
        ctx.globalCompositeOperation = "saturation"
        ctx.fillStyle = "#808080"
        ctx:fillRect(e.pos.x - e.radius * 2, e.pos.y - e.radius * 2, e.radius * 4, e.radius * 4)
        ctx.globalCompositeOperation = "source-over"
        ctx.fillStyle = "rgba(203,213,225,0.18)"
        ctx:fillRect(e.pos.x - e.radius * 2, e.pos.y - e.radius * 2, e.radius * 4, e.radius * 4)
        ctx:restore()
        ctx.globalAlpha = level
        drawStopwatch(
            ctx,
            e.pos.x - e.radius * 0.8,
            e.pos.y - e.radius - 10,
            8,
            self:remainingFraction()
        )
    end
    ctx.globalAlpha = fade
    for ____, k in ipairs(self.knives) do
        if k.state == "thrown" then
            local u = clamp(k.t / KNIFE_FLY_IN, 0, 1)
            ____exports.drawKnife(
                ctx,
                k.pos.x,
                k.pos.y,
                k.angle + (1 - u) * TAU * 1.25,
                KNIFE_LENGTH,
                0
            )
        elseif k.state == "hanging" then
            ____exports.drawKnife(
                ctx,
                k.pos.x,
                k.pos.y,
                k.angle,
                KNIFE_LENGTH,
                0.5 + 0.5 * dm.sin(self.world.time * 6 + k.slot.x * 0.05)
            )
        else
            drawKnifeTrail(ctx, k)
            ____exports.drawKnife(
                ctx,
                k.pos.x,
                k.pos.y,
                k.angle,
                KNIFE_LENGTH,
                1
            )
        end
    end
    ctx:restore()
end
function ____exports.drawTimeStopPortrait(ctx, cx, cy, r, color)
    do
        local i = 0
        while i < 8 do
            local a = i / 8 * TAU + math.pi / 8
            local d = r * 2.05
            ____exports.drawKnife(
                ctx,
                cx + dm.cos(a) * d,
                cy + dm.sin(a) * d,
                a + math.pi,
                r * 1.25,
                0.6
            )
            i = i + 1
        end
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.9,
        0,
        TAU
    )
    ctx:fill()
    local rr = r * 0.9
    drawClockRim(
        ctx,
        cx,
        cy,
        rr,
        0
    )
    ctx:save()
    ctx.strokeStyle = "#1c1917"
    ctx.lineCap = "round"
    ctx.lineWidth = r * 0.12
    ctx:beginPath()
    ctx:moveTo(cx, cy)
    ctx:lineTo(
        cx + dm.cos(-math.pi * 0.83) * rr * 0.45,
        cy + dm.sin(-math.pi * 0.83) * rr * 0.45
    )
    ctx:stroke()
    ctx.lineWidth = r * 0.08
    ctx:beginPath()
    ctx:moveTo(cx, cy)
    ctx:lineTo(
        cx + dm.cos(-math.pi * 0.17) * rr * 0.65,
        cy + dm.sin(-math.pi * 0.17) * rr * 0.65
    )
    ctx:stroke()
    ctx.fillStyle = "#1c1917"
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.09,
        0,
        TAU
    )
    ctx:fill()
    ctx:restore()
end
____exports.timeStopDef = {
    id = "timeStop",
    nameEn = "TIME STOP",
    ruleValues = {
        stopCooldown = ____exports.STOP_COOLDOWN,
        stopStart = ____exports.STOP_START,
        stopGrowth = ____exports.STOP_GROWTH,
        stopMax = ____exports.STOP_MAX,
        knifeInterval = ____exports.KNIFE_INTERVAL,
        knifeDamage = ____exports.KNIFE_DAMAGE,
        tossInterval = ____exports.TOSS_INTERVAL
    },
    palette = {ball = "#d4af37", text = "#1c1917", accent = "#fde047"},
    mirrorPalette = {ball = "#78350f", text = "#fef9c3", accent = "#facc15"},
    create = function(w, b) return __TS__New(____exports.TimeStopAbility, w, b) end,
    drawPortrait = ____exports.drawTimeStopPortrait
}
return ____exports
