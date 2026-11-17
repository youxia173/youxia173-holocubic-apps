-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local HOLE_OFFSET, HOLE_RADIUS
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
--- The skep hive drawn over the ball: banded straw coils, a warm highlight and
-- the dark entrance hole. Re-applies the hit flash the bands would hide.
function ____exports.drawHiveBody(ctx, x, y, r, flash)
    if flash == nil then
        flash = 0
    end
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        x,
        y,
        r,
        0,
        math.pi * 2
    )
    ctx:clip()
    local hl = ctx:createRadialGradient(
        x - r * 0.35,
        y - r * 0.45,
        r * 0.05,
        x - r * 0.35,
        y - r * 0.45,
        r * 0.8
    )
    hl:addColorStop(0, "rgba(255,202,91,0.95)")
    hl:addColorStop(1, "rgba(255,202,91,0)")
    ctx.fillStyle = hl
    ctx:fillRect(x - r, y - r, r * 2, r * 2)
    do
        local i = -2
        while i <= 2 do
            local by = y + i * r * 0.36 + r * 0.16
            ctx.fillStyle = "#db9725"
            ctx:fillRect(x - r, by - r * 0.11, r * 2, r * 0.09)
            ctx.fillStyle = "#ca762e"
            ctx:fillRect(x - r, by - r * 0.03, r * 2, r * 0.07)
            i = i + 1
        end
    end
    local rim = ctx:createRadialGradient(
        x,
        y,
        r * 0.55,
        x,
        y,
        r
    )
    rim:addColorStop(0, "rgba(120,60,10,0)")
    rim:addColorStop(1, "rgba(120,60,10,0.35)")
    ctx.fillStyle = rim
    ctx:fillRect(x - r, y - r, r * 2, r * 2)
    local hx = x
    local hy = y + r * HOLE_OFFSET
    local hr = r * HOLE_RADIUS
    ctx.fillStyle = "#210906"
    ctx:beginPath()
    ctx:arc(
        hx,
        hy,
        hr * 1.25,
        math.pi,
        0
    )
    ctx:lineTo(hx + hr * 1.25, hy + hr * 0.6)
    ctx:lineTo(hx - hr * 1.25, hy + hr * 0.6)
    ctx:closePath()
    ctx:fill()
    if flash > 0 then
        ctx.fillStyle = ("rgba(255,255,255," .. tostring(math.min(1, flash / 0.12) * 0.75)) .. ")"
        ctx:fillRect(x - r, y - r, r * 2, r * 2)
    end
    ctx:restore()
end
--- Cartoon side-view bee centred at (x, y) facing `angle`. `R` is the ball
-- radius the proportions are based on (≈1.3R long, ≈0.5R thick); `flap` in
-- [-1, 1] drives the wing flutter.
function ____exports.drawBee(ctx, x, y, angle, R, flap)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    if dm.cos(angle) < 0 then
        ctx:scale(1, -1)
    end
    ctx.lineWidth = math.max(0.8, R * 0.035)
    ctx.strokeStyle = "#1c1206"
    ctx.fillStyle = "#1c1206"
    ctx:beginPath()
    ctx:moveTo(-R * 0.5, -R * 0.07)
    ctx:lineTo(-R * 0.66, 0)
    ctx:lineTo(-R * 0.5, R * 0.07)
    ctx:closePath()
    ctx:fill()
    local bx = -R * 0.06
    local rx = R * 0.48
    local ry = R * 0.25
    ctx:beginPath()
    ctx:ellipse(
        bx,
        0,
        rx,
        ry,
        0,
        0,
        math.pi * 2
    )
    ctx.fillStyle = "#ffd23f"
    ctx:fill()
    ctx:save()
    ctx:clip()
    ctx.fillStyle = "#1c1206"
    for ____, sx in ipairs({-0.36, -0.08, 0.2}) do
        ctx:fillRect(bx + sx * R, -ry, R * 0.13, ry * 2)
    end
    ctx:restore()
    ctx:beginPath()
    ctx:ellipse(
        bx,
        0,
        rx,
        ry,
        0,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.fillStyle = "#6b4219"
    ctx:beginPath()
    ctx:arc(
        R * 0.48,
        -R * 0.02,
        R * 0.18,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    ctx.fillStyle = "#ffffff"
    ctx:beginPath()
    ctx:arc(
        R * 0.55,
        -R * 0.07,
        R * 0.055,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = "#000000"
    ctx:beginPath()
    ctx:arc(
        R * 0.57,
        -R * 0.07,
        R * 0.028,
        0,
        math.pi * 2
    )
    ctx:fill()
    local wingH = R * (0.1 + 0.16 * (0.5 + 0.5 * flap))
    ctx.fillStyle = "rgba(200,232,255,0.6)"
    ctx.strokeStyle = "rgba(255,255,255,0.85)"
    ctx:beginPath()
    ctx:ellipse(
        -R * 0.02,
        -ry - wingH * 0.85,
        R * 0.26,
        wingH,
        -0.25,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    ctx:restore()
end
local FIRST_BATCH = 3
____exports.BATCH_INTERVAL = 3.2
____exports.BATCH_START = 5
____exports.BATCH_MAX = 6
____exports.MAX_BEES = 16
____exports.BEE_LIFE = 1.65
local BEE_SPEED = 520
--- Max steering rate (rad/s).
local BEE_TURN_RATE = 6
--- Lateral wobble added to the flight direction so bees don't stack (rad).
local WOBBLE_AMPLITUDE = 0.4
____exports.STING_DAMAGE = 1
local STING_COOLDOWN = 0.6
--- Contact radius of a bee.
local BEE_RADIUS = BALL_RADIUS * 0.3
--- A freshly emerged bee can't sting yet (s).
local SPAWN_DELAY = 0.1
--- Delay between consecutive bees leaving the hive within one batch (s).
local EMERGE_GAP = 0.05
--- Angular spacing of a batch's initial headings (rad).
local FAN_STEP = 0.45
local POP_TIME = 0.12
local FADE_TIME = 0.25
HOLE_OFFSET = 0.52
HOLE_RADIUS = 0.15
--- 蜂巢 (HIVE) — a skep beehive. Every few seconds a batch of bees pours out
-- of its entrance hole, each batch one bee bigger than the last. Bees home in
-- on the enemy, sting on touch and buzz back off before diving in again; they
-- only live a couple of seconds.
____exports.HiveAbility = __TS__Class()
local HiveAbility = ____exports.HiveAbility
HiveAbility.name = "HiveAbility"
__TS__ClassExtends(HiveAbility, Ability)
function HiveAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.bees = {}
    self.timer = FIRST_BATCH
    self.batches = 0
    self.queued = 0
    self.queueIndex = 0
    self.queueSize = 0
    self.emergeTimer = 0
end
function HiveAbility.prototype.update(self, dt)
    local armed = self.world.combatActive and not self.owner.disarmed
    if armed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.BATCH_INTERVAL
            self:startBatch()
        end
        if self.queued > 0 then
            self.emergeTimer = self.emergeTimer - dt
            while self.queued > 0 and self.emergeTimer <= 0 do
                self.emergeTimer = self.emergeTimer + EMERGE_GAP
                self:emerge()
            end
        end
    end
    self:updateBees(dt)
end
function HiveAbility.prototype.startBatch(self)
    local size = math.min(____exports.BATCH_MAX, ____exports.BATCH_START + self.batches)
    self.batches = self.batches + 1
    self.queueSize = size
    self.queueIndex = 0
    self.queued = size
    self.emergeTimer = 0
    self.world.effects:burst(self.hole, {
        count = 12,
        color = {"#ff9a1f", "#ffc247", "#ff6a00"},
        shape = "spark",
        speed = {60, 200},
        size = {1.5, 3},
        life = {0.15, 0.35},
        direction = math.pi / 2,
        spread = 1.2
    })
    self.world:sound("whoosh", 0.35, 1.7)
end
function HiveAbility.prototype.emerge(self)
    local index = self.queueIndex
    self.queueIndex = self.queueIndex + 1
    self.queued = self.queued - 1
    if #self.bees >= ____exports.MAX_BEES then
        return
    end
    local rng = self.world.rng
    local hole = self.hole
    local e = self.enemy.pos
    local toEnemy = dm.atan2(e.y - hole.y, e.x - hole.x)
    local heading = toEnemy + (index - (self.queueSize - 1) / 2) * FAN_STEP + rng:range(-0.15, 0.15)
    local ____self_bees_0 = self.bees
    ____self_bees_0[#____self_bees_0 + 1] = {
        pos = {x = hole.x, y = hole.y},
        heading = heading,
        dir = heading,
        age = 0,
        life = ____exports.BEE_LIFE,
        cooldown = SPAWN_DELAY,
        wobblePhase = rng:range(0, math.pi * 2),
        wobbleFreq = rng:range(8, 12)
    }
    self.world.effects:burst(hole, {
        count = 3,
        color = {"#ff9a1f", "#ffc247"},
        shape = "spark",
        speed = {40, 140},
        size = {1.2, 2.4},
        life = {0.12, 0.25},
        direction = heading,
        spread = 0.8
    })
end
function HiveAbility.prototype.updateBees(self, dt)
    local target = self.enemy
    local size = self.world.size
    local kept = {}
    for ____, b in ipairs(self.bees) do
        do
            b.age = b.age + dt
            b.life = b.life - dt
            b.cooldown = math.max(0, b.cooldown - dt)
            if b.life <= 0 then
                goto __continue11
            end
            kept[#kept + 1] = b
            if target.alive then
                local want = dm.atan2(target.pos.y - b.pos.y, target.pos.x - b.pos.x)
                local turn = BEE_TURN_RATE * dt
                b.heading = b.heading + clamp(
                    angleDiff(b.heading, want),
                    -turn,
                    turn
                )
            end
            b.dir = b.heading + WOBBLE_AMPLITUDE * dm.sin(b.wobblePhase + b.age * b.wobbleFreq)
            b.pos.x = clamp(
                b.pos.x + dm.cos(b.dir) * BEE_SPEED * dt,
                BEE_RADIUS,
                size - BEE_RADIUS
            )
            b.pos.y = clamp(
                b.pos.y + dm.sin(b.dir) * BEE_SPEED * dt,
                BEE_RADIUS,
                size - BEE_RADIUS
            )
            self:trySting(b, target)
        end
        ::__continue11::
    end
    self.bees = kept
end
function HiveAbility.prototype.trySting(self, b, target)
    if not target.alive or not self.world.combatActive or b.cooldown > 0 then
        return
    end
    local dx = target.pos.x - b.pos.x
    local dy = target.pos.y - b.pos.y
    local reach = target.radius + BEE_RADIUS
    if dx * dx + dy * dy >= reach * reach then
        return
    end
    b.cooldown = STING_COOLDOWN
    local d = dm.hypot(dx, dy) or 1
    self.world:damage(target, ____exports.STING_DAMAGE, {kind = "sting", source = self.owner, at = {x = b.pos.x + dx / d * BEE_RADIUS, y = b.pos.y + dy / d * BEE_RADIUS}})
    b.heading = dm.atan2(-dy, -dx)
    b.dir = b.heading
end
function HiveAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local x, y, r = o.pos.x, o.pos.y, o.radius * o.drawScale
    local straw = o.flash > 0 and 0xffe8a6 or 0xf1ae39
    ctx:segment(x-r*0.68,y-r*0.45,x+r*0.68,y-r*0.45,straw,2)
    ctx:segment(x-r*0.83,y+r*0.37,x+r*0.83,y+r*0.37,straw,2)
    ctx:disc(x,y+r*HOLE_OFFSET,r*HOLE_RADIUS,0x341808)
end
function HiveAbility.prototype.renderFront(self, ctx)
    if self.presence < 0.1 then return end
    for _, bee in ipairs(self.bees) do
        local x, y = bee.pos.x, bee.pos.y
        local r = BALL_RADIUS * clamp(bee.age / POP_TIME, 0.3, 1)
        local dx, dy = dm.cos(bee.dir) * r, dm.sin(bee.dir) * r
        local wing = dm.sin(self.world.time * 55 + bee.wobblePhase * 3) > 0 and 0.36 or 0.23
        if dx < 0 then wing = -wing end
        local body = bee.life > FADE_TIME and 0xffc444 or 0xc79843
        ctx:segment(x-dx*0.45,y-dy*0.45,x+dx*0.42,y+dy*0.42,body,3)
        ctx:segment(x+dy*0.15,y-dx*0.15,x-dy*0.15,y+dx*0.15,0x352315,2)
        ctx:disc(x+dy*wing,y-dx*wing,r*0.15,0xd5eefa)
    end
end
__TS__SetDescriptor(
    HiveAbility.prototype,
    "hole",
    {get = function(self)
        local o = self.owner
        return {x = o.pos.x, y = o.pos.y + o.radius * HOLE_OFFSET}
    end},
    true
)
function ____exports.drawHivePortrait(ctx, cx, cy, r, color)
    local bees = {{1.75, -1.3, 0.5, 0.8}, {-1.8, -1, 2.7, -0.4}, {1.5, 1.55, 2.2, 0.2}, {-1.4, 1.75, -0.6, 1}}
    for ____, ____value in ipairs(bees) do
        local dx = ____value[1]
        local dy = ____value[2]
        local a = ____value[3]
        local f = ____value[4]
        ____exports.drawBee(
            ctx,
            cx + dx * r,
            cy + dy * r,
            a,
            r * 0.85,
            f
        )
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawHiveBody(ctx, cx, cy, r)
end
____exports.hiveDef = {
    id = "hive",
    nameEn = "HIVE",
    ruleValues = {
        batchInterval = ____exports.BATCH_INTERVAL,
        batchStart = ____exports.BATCH_START,
        batchMax = ____exports.BATCH_MAX,
        stingDamage = ____exports.STING_DAMAGE,
        beeLife = ____exports.BEE_LIFE,
        maxBees = ____exports.MAX_BEES
    },
    palette = {ball = "#feac31", text = "#ffffff", accent = "#c08a2a"},
    mirrorPalette = {ball = "#e8863a", text = "#ffffff", accent = "#a8561c"},
    create = function(w, b) return __TS__New(____exports.HiveAbility, w, b) end,
    drawPortrait = ____exports.drawHivePortrait
}
return ____exports
