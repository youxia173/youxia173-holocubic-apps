-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawSpines, drawFlower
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
local spineTips = {{-0.71,-0.31},{-0.44,0.61},{0.53,0.49},{0.08,-0.74}}
function drawSpines(ctx, cx, cy, r)
    for _,tip in ipairs(spineTips) do
        ctx:segment(cx+tip[1]*r,cy+tip[2]*r,cx+tip[1]*r*0.78,cy+tip[2]*r*0.78,0xffffff,1)
    end
end
function drawFlower(ctx, x, y, size)
    ctx:disc(x-size*0.21,y+size*0.11,size*0.34,0xf472b6)
    ctx:disc(x+size*0.21,y+size*0.11,size*0.34,0xf472b6)
    ctx:disc(x,y-size*0.24,size*0.29,0xe960b0)
    ctx:disc(x,y,size*0.12,0xfde047)
end
--- A cartoon saguaro (body + two arms), `h` tall and 0.6·h wide, centred on (x, y).
function ____exports.drawSaguaro(ctx, x, y, h)
    -- Planted cacti stand about 15 screen pixels tall. The main stem and
    -- two bent arms remain distinct even while all eight seedlings grow.
    local width = math.max(1, math.floor(h * 0.24 * 0.32 + 0.5))
    local ax, bx = x - h * 0.20, x + h * 0.20
    ctx:segment(x, y+h*0.42, x, y-h*0.44, 0x429c53, width)
    ctx:segment(ax, y-h*0.20, ax, y+h*0.08, 0x429c53, width)
    ctx:segment(ax, y+h*0.08, x, y+h*0.08, 0x429c53, width)
    ctx:segment(bx, y-h*0.32, bx, y-h*0.07, 0x58b863, width)
    ctx:segment(bx, y-h*0.07, x, y-h*0.07, 0x58b863, width)
end
____exports.CONTACT_DAMAGE = 3
--- Minimum gap between two body hits on the enemy (s).
____exports.CONTACT_COOLDOWN = 0.7
--- A contact hit may trigger a seed burst at most this often (s).
____exports.BURST_COOLDOWN = 6
--- Without a contact-triggered burst for BURST_COOLDOWN seconds, the cactus bursts on its own.
local FIRST_AUTO_BURST = 3
--- Delay between the triggering contact and the burst (s).
local BURST_DELAY = 0.25
____exports.SEEDS = 8
local SEED_MIN_DISTANCE = 120
local SEED_MAX_DISTANCE = 330
local SEED_FLIGHT = 0.5
--- Steepness of the seeds' exponential ease-out.
local SEED_EASE = 5
local SEED_RADIUS = BALL_RADIUS * 0.15
--- Planted cacti last this long (s).
____exports.CACTUS_LIFETIME = 6
____exports.CACTUS_DAMAGE = 3
--- Per-cactus gap between two hits on the enemy (s).
____exports.CACTUS_HIT_COOLDOWN = 0.5
--- A cactus hits when the enemy centre is within enemy.radius + this.
local CACTUS_REACH = BALL_RADIUS * 0.55
local CACTUS_HEIGHT = BALL_RADIUS * 1.5
local SPROUT_TIME = 0.3
local VANISH_TIME = 0.3
--- 仙人掌 CACTUS — a spiky ball that pricks the enemy on contact. Landing a
-- prick (or simply waiting long enough) makes it burst eight seeds across
-- the arena; each seed grows into a small saguaro that stabs the enemy
-- whenever it brushes past, until the whole batch withers away.
____exports.CactusAbility = __TS__Class()
local CactusAbility = ____exports.CactusAbility
CactusAbility.name = "CactusAbility"
__TS__ClassExtends(CactusAbility, Ability)
function CactusAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.contactCooldown = 0
    self.burstCooldown = 0
    self.autoTimer = FIRST_AUTO_BURST
    self.pendingBurst = -1
    self.seeds = {}
    self.cacti = {}
end
function CactusAbility.prototype.onBallContact(self, c)
    local e = self.enemy
    if c.other ~= e or not self.world.combatActive or self.owner.disarmed then
        return
    end
    if self.contactCooldown > 0 then
        return
    end
    self.contactCooldown = ____exports.CONTACT_COOLDOWN
    local dealt = self.world:damage(e, ____exports.CONTACT_DAMAGE, {kind = "thorn", source = self.owner, at = c.point})
    if dealt > 0 and self.burstCooldown <= 0 and self.pendingBurst < 0 then
        self.burstCooldown = ____exports.BURST_COOLDOWN
        self.pendingBurst = BURST_DELAY
    end
end
function CactusAbility.prototype.update(self, dt)
    self.contactCooldown = math.max(0, self.contactCooldown - dt)
    self.burstCooldown = math.max(0, self.burstCooldown - dt)
    if self.world.combatActive then
        if self.pendingBurst >= 0 then
            self.pendingBurst = self.pendingBurst - dt
            if self.pendingBurst <= 0 then
                self.pendingBurst = -1
                self:burst()
            end
        elseif not self.owner.disarmed then
            self.autoTimer = self.autoTimer - dt
            if self.autoTimer <= 0 then
                self:burst()
            end
        end
    end
    self:updateSeeds(dt)
    self:updateCacti(dt)
end
function CactusAbility.prototype.burst(self)
    self.autoTimer = ____exports.BURST_COOLDOWN
    local rng = self.world.rng
    local s = self.world.size
    local margin = BALL_RADIUS * 0.5
    local o = self.owner.pos
    do
        local i = 0
        while i < ____exports.SEEDS do
            local a = rng:range(0, math.pi * 2)
            local d = rng:range(SEED_MIN_DISTANCE, SEED_MAX_DISTANCE)
            local ____self_seeds_0 = self.seeds
            ____self_seeds_0[#____self_seeds_0 + 1] = {
                from = {x = o.x, y = o.y},
                to = {
                    x = clamp(
                        o.x + dm.cos(a) * d,
                        margin,
                        s - margin
                    ),
                    y = clamp(
                        o.y + dm.sin(a) * d,
                        margin,
                        s - margin
                    )
                },
                age = 0
            }
            i = i + 1
        end
    end
    self.world.effects:burst(o, {
        count = 12,
        color = {"#1e8a30", "#4ade80", "#bbf7d0"},
        speed = {80, 260},
        size = {2, 4},
        life = {0.25, 0.5}
    })
    self.world:sound("throw", 0.55, 0.8)
end
function CactusAbility.prototype.updateSeeds(self, dt)
    local kept = {}
    for ____, sd in ipairs(self.seeds) do
        do
            sd.age = sd.age + dt
            if sd.age < SEED_FLIGHT then
                kept[#kept + 1] = sd
                goto __continue16
            end
            local ____self_cacti_1 = self.cacti
            ____self_cacti_1[#____self_cacti_1 + 1] = {pos = sd.to, age = 0, lastHit = -math.huge}
            self.world.effects:burst(sd.to, {
                count = 8,
                color = {"#ffffff", "#bbf7d0", "#4ade80"},
                shape = "spark",
                speed = {40, 140},
                size = {1.2, 2.5},
                life = {0.2, 0.35}
            })
        end
        ::__continue16::
    end
    if #kept < #self.seeds then
        self.world:sound("place", 0.35, 1.3)
    end
    self.seeds = kept
end
function CactusAbility.prototype.updateCacti(self, dt)
    local now = self.world.time
    local e = self.enemy
    local kept = {}
    for ____, c in ipairs(self.cacti) do
        do
            c.age = c.age + dt
            if c.age >= ____exports.CACTUS_LIFETIME then
                goto __continue21
            end
            kept[#kept + 1] = c
            if not e.alive or now - c.lastHit < ____exports.CACTUS_HIT_COOLDOWN then
                goto __continue21
            end
            local reach = e.radius + CACTUS_REACH
            if distSq(e.pos, c.pos) >= reach * reach then
                goto __continue21
            end
            c.lastHit = now
            local dx = e.pos.x - c.pos.x
            local dy = e.pos.y - c.pos.y
            local d = dm.hypot(dx, dy) or 1
            local at = {x = c.pos.x + dx / d * CACTUS_REACH, y = c.pos.y + dy / d * CACTUS_REACH}
            self.world:damage(e, ____exports.CACTUS_DAMAGE, {kind = "thorn", source = self.owner, at = at})
        end
        ::__continue21::
    end
    self.cacti = kept
end
function CactusAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    ctx:save()
    for ____, c in ipairs(self.cacti) do
        local grow = clamp(c.age / SPROUT_TIME, 0, 1)
        local g = 1 + 2.2 * cube(grow - 1) + 1.2 * sq(grow - 1)
        local vanish = clamp((____exports.CACTUS_LIFETIME - c.age) / VANISH_TIME, 0, 1)
        ctx.globalAlpha = fade * vanish
        if grow < 1 then
            -- A bright patch announces germination at the seed position.
            ctx:disc(c.pos.x, c.pos.y, BALL_RADIUS * (0.16 + 0.20 * grow), 0xc6e59a)
        end
        ____exports.drawSaguaro(ctx,c.pos.x,c.pos.y,CACTUS_HEIGHT * math.max(0.05,g))
    end
    ctx:restore()
end
function CactusAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.seeds == 0 then
        return
    end
    local norm = 1 - dm.exp(-SEED_EASE)
    ctx:save()
    ctx.globalAlpha = fade
    for _,sd in ipairs(self.seeds) do
        local u = clamp(sd.age / SEED_FLIGHT, 0, 1)
        local k = (1 - dm.exp(-SEED_EASE * u)) / norm
        ctx:disc(sd.from.x + (sd.to.x - sd.from.x) * k,
                 sd.from.y + (sd.to.y - sd.from.y) * k, SEED_RADIUS, 0x74be63)
    end
    ctx:restore()
end
function CactusAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    drawSpines(ctx, o.pos.x, o.pos.y, o.radius)
    drawFlower(ctx, o.pos.x + o.radius * 0.62, o.pos.y - o.radius * 0.62, o.radius * 0.4)
end
function ____exports.drawCactusPortrait(ctx, cx, cy, r, color)
    ____exports.drawSaguaro(ctx, cx + r * 1.55, cy - r * 1.05, r * 1.5)
    ____exports.drawSaguaro(ctx, cx - r * 1.6, cy - r * 1.35, r * 1.2)
    ____exports.drawSaguaro(ctx, cx + r * 1.7, cy + r * 1.35, r * 1.1)
    local bx = cx - r * 0.2
    local by = cy + r * 0.5
    local br = r * 0.9
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        bx,
        by,
        br,
        0,
        math.pi * 2
    )
    ctx:fill()
    drawSpines(ctx, bx, by, br)
    drawFlower(ctx, bx + br * 0.62, by - br * 0.62, br * 0.4)
end
____exports.cactusDef = {
    id = "cactus",
    nameEn = "CACTUS",
    ruleValues = {
        contactDamage = ____exports.CONTACT_DAMAGE,
        contactCooldown = ____exports.CONTACT_COOLDOWN,
        seeds = ____exports.SEEDS,
        burstCooldown = ____exports.BURST_COOLDOWN,
        cactusDamage = ____exports.CACTUS_DAMAGE,
        cactusHitCooldown = ____exports.CACTUS_HIT_COOLDOWN,
        cactusLifetime = ____exports.CACTUS_LIFETIME
    },
    palette = {ball = "#619242", text = "#ffffff", accent = "#609040"},
    mirrorPalette = {ball = "#3f6212", text = "#ecfccb", accent = "#84cc16"},
    create = function(w, b) return __TS__New(____exports.CactusAbility, w, b) end,
    drawPortrait = ____exports.drawCactusPortrait
}
return ____exports
