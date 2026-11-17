-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__ParseInt = ____lualib.__TS__ParseInt
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local mixHex, SKELETON_RADIUS, BONE, BONE_DARK, BONE_TEXT, BOW
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local PIXEL_FONT = ____draw.PIXEL_FONT
function mixHex(a, b, t)
    local pa = __TS__ParseInt(
        string.sub(a, 2),
        16
    )
    local pb = __TS__ParseInt(
        string.sub(b, 2),
        16
    )
    local function ch(shift)
        local ca = (pa) >> shift & 255
        local cb = (pb) >> shift & 255
        return math.floor(ca + (cb - ca) * t + 0.5)
    end
    return ((((("rgb(" .. tostring(ch(16))) .. ",") .. tostring(ch(8))) .. ",") .. tostring(ch(0))) .. ")"
end
--- A skeleton archer: bone-grey disc with its remaining life, holding a bow
-- on the side facing `aim`. `dark` (0..1) blends it towards black as it dies.
function ____exports.drawSkeletonArcher(ctx, x, y, r, aim, life, dark)
    if dark == nil then
        dark = 0
    end
    ctx:save()
    ctx:translate(x, y)
    ctx.fillStyle = mixHex(BONE, BONE_DARK, dark)
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        r,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx.fillStyle = mixHex(BONE_TEXT, "#000000", dark)
    ctx.font = (("700 " .. tostring(math.floor(r * 1.1 + 0.5))) .. "px ") .. PIXEL_FONT
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx:fillText(
        tostring(life),
        0,
        1
    )
    ctx:rotate(aim)
    local k = r / SKELETON_RADIUS
    local half = BALL_RADIUS * 0.8 * k
    local theta = 1
    local rb = half / dm.sin(theta)
    local stringX = r * 0.7
    local cx = stringX - rb * dm.cos(theta)
    ctx.strokeStyle = mixHex("#d8d8dc", "#000000", dark)
    ctx.lineWidth = math.max(0.6, 1 * k)
    ctx:beginPath()
    ctx:moveTo(stringX, -half)
    ctx:lineTo(stringX, half)
    ctx:stroke()
    ctx.strokeStyle = mixHex(BOW, BONE_DARK, dark)
    ctx.lineWidth = 3.2 * k
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:arc(
        cx,
        0,
        rb,
        -theta,
        theta
    )
    ctx:stroke()
    ctx:restore()
end
--- A thin white arrow whose tip is at (x, y), pointing along `angle`.
function ____exports.drawArrow(ctx, x, y, angle, length)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    local head = length * 0.22
    ctx.strokeStyle = "#f4f4f5"
    ctx.lineWidth = 2
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(-length, 0)
    ctx:lineTo(-head * 0.6, 0)
    ctx:stroke()
    ctx.lineWidth = 1.5
    ctx:beginPath()
    ctx:moveTo(-length, 0)
    ctx:lineTo(-length - head * 0.5, -head * 0.45)
    ctx:moveTo(-length, 0)
    ctx:lineTo(-length - head * 0.5, head * 0.45)
    ctx:stroke()
    ctx.fillStyle = "#ffffff"
    ctx:beginPath()
    ctx:moveTo(0, 0)
    ctx:lineTo(-head, -head * 0.45)
    ctx:lineTo(-head, head * 0.45)
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
--- A small white skull with dark sunglasses, `w` wide, centred at (x, y).
function ____exports.drawSkull(ctx, x, y, w, tilt)
    local u = w / 2
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(tilt)
    ctx.fillStyle = "#f4f4f5"
    ctx.strokeStyle = "#2a2236"
    ctx.lineWidth = math.max(1, w * 0.05)
    ctx:beginPath()
    ctx:arc(
        0,
        -u * 0.15,
        u,
        math.pi * 0.82,
        math.pi * 0.18
    )
    ctx:lineTo(u * 0.55, u * 0.75)
    ctx:lineTo(-u * 0.55, u * 0.75)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx:beginPath()
    for ____, tx in ipairs({-0.2, 0.2}) do
        ctx:moveTo(u * tx, u * 0.48)
        ctx:lineTo(u * tx, u * 0.75)
    end
    ctx:stroke()
    ctx.fillStyle = "#2a2236"
    ctx:beginPath()
    ctx:moveTo(0, u * 0.12)
    ctx:lineTo(-u * 0.1, u * 0.32)
    ctx:lineTo(u * 0.1, u * 0.32)
    ctx:closePath()
    ctx:fill()
    ctx.fillStyle = "#111018"
    ctx:fillRect(-u * 0.85, -u * 0.32, u * 1.7, u * 0.12)
    for ____, sx in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:moveTo(sx * u * 0.08, -u * 0.3)
        ctx:lineTo(sx * u * 0.8, -u * 0.3)
        ctx:quadraticCurveTo(sx * u * 0.75, u * 0.08, sx * u * 0.42, u * 0.06)
        ctx:quadraticCurveTo(sx * u * 0.1, u * 0.04, sx * u * 0.08, -u * 0.3)
        ctx:fill()
    end
    ctx.fillStyle = "rgba(255,255,255,0.35)"
    ctx:fillRect(-u * 0.62, -u * 0.22, u * 0.18, u * 0.06)
    ctx:fillRect(u * 0.3, -u * 0.22, u * 0.18, u * 0.06)
    ctx:restore()
end
local FIRST_SUMMON = 0.7
--- Summon interval at the start of the fight (s).
____exports.SUMMON_INTERVAL_START = 1.1
--- The interval shrinks by this much per second of fight time.
____exports.SUMMON_INTERVAL_DECAY = 0.025
____exports.SUMMON_INTERVAL_MIN = 0.5
____exports.MAX_SKELETONS = 8
--- Skeleton lifetime in seconds (also shown as its number).
____exports.SKELETON_LIFE = 4.5
SKELETON_RADIUS = BALL_RADIUS * 0.6
local SKELETON_SPEED = 180
local SPAWN_MIN_DIST = BALL_RADIUS * 1.5
local SPAWN_MAX_DIST = BALL_RADIUS * 3
local SPAWN_POP = 0.15
--- Fade-to-dark duration once a skeleton's life runs out.
local DEATH_FADE = 0.4
local FIRST_ARROW = 0.4
____exports.ARROW_INTERVAL = 1
local ARROW_SPEED = 480
local ARROW_LIFE = 2
____exports.ARROW_DAMAGE = 1
--- Extra reach added to the enemy radius for an arrow tip to count as a hit.
local ARROW_HIT_SLACK = 3
local ARROW_LENGTH = BALL_RADIUS * 1.1
--- How fast a skeleton's bow swings towards the enemy (rad/s), purely visual.
local BOW_TURN_RATE = 10
BONE = "#b9b9c0"
BONE_DARK = "#1c1a22"
BONE_TEXT = "#3a3a42"
BOW = "#7a4a2e"
--- Summon interval after `fightTime` seconds of fighting.
function ____exports.summonInterval(fightTime)
    return math.max(____exports.SUMMON_INTERVAL_MIN, ____exports.SUMMON_INTERVAL_START - ____exports.SUMMON_INTERVAL_DECAY * fightTime)
end
--- 死灵巫师 (Necromancer) — has no attack of its own. It keeps raising
-- skeleton archers around itself, faster and faster as the fight drags on.
-- Each skeleton drifts in a straight line bouncing off walls, shoots arrows
-- at the enemy's current position, and crumbles after a few seconds.
____exports.NecromancerAbility = __TS__Class()
local NecromancerAbility = ____exports.NecromancerAbility
NecromancerAbility.name = "NecromancerAbility"
__TS__ClassExtends(NecromancerAbility, Ability)
function NecromancerAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.skeletons = {}
    self.arrows = {}
    self.timer = FIRST_SUMMON
end
function NecromancerAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.timer = self.timer - dt
        if self.timer <= 0 then
            self.timer = self.timer + ____exports.summonInterval(self.world.fightTime)
            self:summon()
        end
    end
    self:updateSkeletons(dt)
    self:updateArrows(dt)
end
function NecromancerAbility.prototype.summon(self)
    local alive = #__TS__ArrayFilter(
        self.skeletons,
        function(____, k) return k.life > 0 end
    )
    if alive >= ____exports.MAX_SKELETONS then
        return
    end
    local rng = self.world.rng
    local s = self.world.size
    local o = self.owner.pos
    local a = rng:range(0, math.pi * 2)
    local d = rng:range(SPAWN_MIN_DIST, SPAWN_MAX_DIST)
    local pos = {
        x = clamp(
            o.x + dm.cos(a) * d,
            SKELETON_RADIUS,
            s - SKELETON_RADIUS
        ),
        y = clamp(
            o.y + dm.sin(a) * d,
            SKELETON_RADIUS,
            s - SKELETON_RADIUS
        )
    }
    local heading = rng:range(0, math.pi * 2)
    local e = self.enemy.pos
    local ____self_skeletons_0 = self.skeletons
    ____self_skeletons_0[#____self_skeletons_0 + 1] = {
        pos = pos,
        vel = {
            x = dm.cos(heading) * SKELETON_SPEED,
            y = dm.sin(heading) * SKELETON_SPEED
        },
        life = ____exports.SKELETON_LIFE,
        age = 0,
        reload = FIRST_ARROW,
        aim = dm.atan2(e.y - pos.y, e.x - pos.x)
    }
    self.world.effects:burst(pos, {
        count = 12,
        color = {"#2a2533", "#3b3346", "#4c3d66", "#5b4a80"},
        shape = "smoke",
        speed = {20, 90},
        size = {BALL_RADIUS * 0.25, BALL_RADIUS * 0.5},
        life = {0.3, 0.6},
        endScale = 2,
        drag = 2.5,
        jitter = BALL_RADIUS * 0.4
    })
    self.world:sound("whoosh", 0.35, 0.6)
end
function NecromancerAbility.prototype.updateSkeletons(self, dt)
    local s = self.world.size
    local r = SKELETON_RADIUS
    local e = self.enemy
    local kept = {}
    for ____, k in ipairs(self.skeletons) do
        do
            k.age = k.age + dt
            k.life = k.life - dt
            if k.life <= -DEATH_FADE then
                goto __continue10
            end
            kept[#kept + 1] = k
            local ____k_pos_1, ____x_2 = k.pos, "x"
            ____k_pos_1[____x_2] = ____k_pos_1[____x_2] + k.vel.x * dt
            local ____k_pos_3, ____y_4 = k.pos, "y"
            ____k_pos_3[____y_4] = ____k_pos_3[____y_4] + k.vel.y * dt
            if k.pos.x < r then
                k.pos.x = r
                k.vel.x = math.abs(k.vel.x)
            elseif k.pos.x > s - r then
                k.pos.x = s - r
                k.vel.x = -math.abs(k.vel.x)
            end
            if k.pos.y < r then
                k.pos.y = r
                k.vel.y = math.abs(k.vel.y)
            elseif k.pos.y > s - r then
                k.pos.y = s - r
                k.vel.y = -math.abs(k.vel.y)
            end
            local want = dm.atan2(e.pos.y - k.pos.y, e.pos.x - k.pos.x)
            local diff = angleDiff(k.aim, want)
            k.aim = k.aim + clamp(diff, -BOW_TURN_RATE * dt, BOW_TURN_RATE * dt)
            if k.life <= 0 then
                goto __continue10
            end
            k.reload = k.reload - dt
            if k.reload <= 0 and e.alive and self.world.combatActive then
                k.reload = k.reload + ____exports.ARROW_INTERVAL
                self:fire(k, want)
            end
        end
        ::__continue10::
    end
    self.skeletons = kept
end
function NecromancerAbility.prototype.fire(self, k, angle)
    local cx = dm.cos(angle)
    local cy = dm.sin(angle)
    k.aim = angle
    local start = SKELETON_RADIUS * 0.5 + ARROW_LENGTH
    local ____self_arrows_5 = self.arrows
    ____self_arrows_5[#____self_arrows_5 + 1] = {pos = {x = k.pos.x + cx * start, y = k.pos.y + cy * start}, vel = {x = cx * ARROW_SPEED, y = cy * ARROW_SPEED}, age = 0}
    self.world:sound("throw", 0.2, 1.7)
end
function NecromancerAbility.prototype.updateArrows(self, dt)
    local s = self.world.size
    local e = self.enemy
    local reach = e.radius + ARROW_HIT_SLACK
    local kept = {}
    for ____, a in ipairs(self.arrows) do
        do
            a.age = a.age + dt
            local ____a_pos_6, ____x_7 = a.pos, "x"
            ____a_pos_6[____x_7] = ____a_pos_6[____x_7] + a.vel.x * dt
            local ____a_pos_8, ____y_9 = a.pos, "y"
            ____a_pos_8[____y_9] = ____a_pos_8[____y_9] + a.vel.y * dt
            if a.age >= ARROW_LIFE or a.pos.x < 0 or a.pos.x > s or a.pos.y < 0 or a.pos.y > s then
                goto __continue21
            end
            if e.alive and self.world.combatActive and distSq(a.pos, e.pos) < reach * reach then
                self.world:damage(e, ____exports.ARROW_DAMAGE, {kind = "arrow", source = self.owner, at = {x = a.pos.x, y = a.pos.y}})
                goto __continue21
            end
            kept[#kept + 1] = a
        end
        ::__continue21::
    end
    self.arrows = kept
end
function NecromancerAbility.prototype.renderOverBall(self, ctx)
    if self.presence < 0.1 then return end
    local o = self.owner
    local r = o.radius * o.drawScale
    local x, y = o.pos.x + r * 0.58, o.pos.y - r * 0.58
    ctx:disc(x, y, r * 0.32, 0xe8e5d9)
    ctx:segment(x - r * 0.22, y, x + r * 0.18, y, 0x37333f, 1)
end
function NecromancerAbility.prototype.renderFront(self, ctx)
    if self.presence < 0.1 then return end
    for _, arrow in ipairs(self.arrows) do
        local x, y = arrow.pos.x, arrow.pos.y
        local dx = arrow.vel.x * (ARROW_LENGTH / ARROW_SPEED)
        local dy = arrow.vel.y * (ARROW_LENGTH / ARROW_SPEED)
        ctx:segment(x - dx, y - dy, x, y, 0xe5e4dd, 1)
        ctx:segment(x - dx * 0.22, y - dy * 0.22, x, y, 0xffffff, 2)
    end
    for _, archer in ipairs(self.skeletons) do
        local x, y = archer.pos.x, archer.pos.y
        local r = SKELETON_RADIUS * clamp(archer.age / SPAWN_POP, 0.2, 1)
        local dx, dy = dm.cos(archer.aim) * r, dm.sin(archer.aim) * r
        ctx:disc(x, y, r, archer.life > 0 and 0xc6c5cb or 0x686673)
        -- The dark meter shrinks with the lifetime; the amber bow faces its target.
        local life = clamp(archer.life / ____exports.SKELETON_LIFE, 0, 1)
        if life > 0 then ctx:segment(x-r*0.5,y,x-r*0.5+r*life,y,0x34313b,1) end
        ctx:segment(x+dx-dy*0.65,y+dy+dx*0.65,x+dx*1.5,y+dy*1.5,0xefb86a,1)
        ctx:segment(x+dx*1.5,y+dy*1.5,x+dx+dy*0.65,y+dy-dx*0.65,0xefb86a,1)
    end
end
function ____exports.drawNecromancerPortrait(ctx, cx, cy, r, color)
    local s = r / BALL_RADIUS
    local target = {x = cx + r * 2.4, y = cy - r * 1.9}
    local archers = {{-1.75, -1.3, 3}, {1.8, 1.35, 2}, {-1.55, 1.6, 1}}
    local ax, ay = table.unpack(archers[1], 1, 2)
    local aim0 = dm.atan2(target.y - (cy + ay * r), target.x - (cx + ax * r))
    ____exports.drawArrow(
        ctx,
        cx + ax * r + dm.cos(aim0) * r * 2.1,
        cy + ay * r + dm.sin(aim0) * r * 2.1,
        aim0,
        ARROW_LENGTH * s
    )
    for ____, ____value in ipairs(archers) do
        local dx = ____value[1]
        local dy = ____value[2]
        local life = ____value[3]
        local x = cx + dx * r
        local y = cy + dy * r
        ____exports.drawSkeletonArcher(
            ctx,
            x,
            y,
            SKELETON_RADIUS * s,
            dm.atan2(target.y - y, target.x - x),
            life
        )
    end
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
    local a = -math.pi / 4
    ____exports.drawSkull(
        ctx,
        cx + dm.cos(a) * r * 0.75,
        cy + dm.sin(a) * r * 0.75,
        r * 0.65,
        0.25
    )
end
____exports.necromancerDef = {
    id = "necromancer",
    nameEn = "NECROMANCER",
    ruleValues = {
        summonIntervalStart = ____exports.SUMMON_INTERVAL_START,
        maxSkeletons = ____exports.MAX_SKELETONS,
        summonIntervalMin = ____exports.SUMMON_INTERVAL_MIN,
        skeletonLife = ____exports.SKELETON_LIFE,
        arrowInterval = ____exports.ARROW_INTERVAL,
        arrowDamage = ____exports.ARROW_DAMAGE
    },
    palette = {ball = "#3a2070", text = "#ffffff", accent = "#7a55c9"},
    mirrorPalette = {ball = "#1f2a5c", text = "#e0e7ff", accent = "#6d82e0"},
    create = function(w, b) return __TS__New(____exports.NecromancerAbility, w, b) end,
    drawPortrait = ____exports.drawNecromancerPortrait
}
return ____exports
