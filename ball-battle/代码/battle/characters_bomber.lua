-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local easeOutBack, drawStick
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local cube = ____vec.cube
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local roundRectPath = ____draw.roundRectPath
function easeOutBack(t)
    local c1 = 1.70158
    local c3 = c1 + 1
    return 1 + c3 * cube(t - 1) + c1 * sq(t - 1)
end
function drawStick(ctx, x0, y, len, h, outward)
    local x = outward < 0 and x0 - len or x0
    roundRectPath(
        ctx,
        x,
        y - h / 2,
        len,
        h,
        h * 0.4
    )
    ctx.fillStyle = "#d02020"
    ctx:fill()
    ctx.strokeStyle = "#7f1010"
    ctx.lineWidth = 1
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,140,140,0.6)"
    ctx:beginPath()
    ctx:moveTo(x + h * 0.4, y - h * 0.22)
    ctx:lineTo(x + len - h * 0.4, y - h * 0.22)
    ctx:stroke()
    ctx.fillStyle = "#e8c48a"
    local capX = outward < 0 and x + h * 0.12 or x + len - h * 0.12
    ctx:beginPath()
    ctx:ellipse(
        capX,
        y,
        h * 0.16,
        h * 0.38,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
end
--- A time bomb centred on (x, y), `w` wide: metal box with a clock dial,
-- two terminal posts joined by a wire, and dynamite strapped to each side.
function ____exports.drawBomb(ctx, x, y, w, hand, warn)
    local h = w * (1.4 / 2.1)
    local bw = w * 0.62
    local bh = h * 0.78
    local boxY = h * 0.08
    local top = boxY - bh / 2
    ctx:save()
    ctx:translate(x, y)
    ctx.fillStyle = "rgba(0,0,0,0.35)"
    ctx:beginPath()
    ctx:ellipse(
        0,
        h * 0.5,
        w * 0.48,
        h * 0.14,
        0,
        0,
        math.pi * 2
    )
    ctx:fill()
    local len = w * 0.3
    local sh = h * 0.26
    for ____, side in ipairs({-1, 1}) do
        local inner = side * (bw / 2 - w * 0.11)
        do
            local i = -1
            while i <= 1 do
                drawStick(
                    ctx,
                    inner,
                    boxY + i * sh * 1.02,
                    len,
                    sh,
                    side
                )
                i = i + 1
            end
        end
    end
    local px = bw * 0.28
    local postH = h * 0.16
    local postW = w * 0.06
    ctx.strokeStyle = "#1f2937"
    ctx.lineWidth = math.max(1.2, w * 0.03)
    ctx:beginPath()
    ctx:moveTo(-px, top - postH)
    ctx:bezierCurveTo(
        -px,
        top - postH - h * 0.32,
        px,
        top - postH - h * 0.32,
        px,
        top - postH
    )
    ctx:stroke()
    ctx.fillStyle = "#a1a1aa"
    ctx.strokeStyle = "#52525b"
    ctx.lineWidth = 1
    for ____, sx in ipairs({-px, px}) do
        ctx:fillRect(sx - postW / 2, top - postH, postW, postH + 1)
        ctx:strokeRect(sx - postW / 2, top - postH, postW, postH + 1)
    end
    local g = ctx:createLinearGradient(0, top, 0, top + bh)
    g:addColorStop(0, "#b4b9c2")
    g:addColorStop(1, "#6b7280")
    roundRectPath(
        ctx,
        -bw / 2,
        top,
        bw,
        bh,
        bh * 0.2
    )
    ctx.fillStyle = g
    ctx:fill()
    ctx.strokeStyle = warn and "#ef4444" or "#3f4650"
    ctx.lineWidth = warn and 2.5 or 1.5
    ctx:stroke()
    ctx.fillStyle = "#4b5563"
    for ____, ____value in ipairs({{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}) do
        local rx = ____value[1]
        local ry = ____value[2]
        ctx:beginPath()
        ctx:arc(
            rx * (bw / 2 - bh * 0.14),
            boxY + ry * (bh / 2 - bh * 0.14),
            math.max(0.8, bh * 0.045),
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    local dr = bh * 0.34
    ctx.fillStyle = warn and "#fecaca" or "#ffffff"
    ctx.strokeStyle = "#374151"
    ctx.lineWidth = 1.2
    ctx:beginPath()
    ctx:arc(
        0,
        boxY,
        dr,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:stroke()
    ctx:beginPath()
    do
        local k = 0
        while k < 4 do
            local a = k * math.pi / 2
            ctx:moveTo(
                dm.cos(a) * dr * 0.72,
                boxY + dm.sin(a) * dr * 0.72
            )
            ctx:lineTo(
                dm.cos(a) * dr * 0.92,
                boxY + dm.sin(a) * dr * 0.92
            )
            k = k + 1
        end
    end
    ctx:stroke()
    ctx.strokeStyle = "#111827"
    ctx.lineWidth = math.max(1.2, dr * 0.14)
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:moveTo(0, boxY)
    ctx:lineTo(
        dm.cos(hand) * dr * 0.78,
        boxY + dm.sin(hand) * dr * 0.78
    )
    ctx:stroke()
    ctx.fillStyle = "#d02020"
    ctx:beginPath()
    ctx:arc(
        0,
        boxY,
        math.max(1, dr * 0.12),
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
--- Free time (not rooted / pinned / disarmed) before the first bomb.
local FIRST_PLANT = 4
____exports.PLANT_COOLDOWN = 3
____exports.FUSE_TIME = 4
____exports.MAX_BOMBS = 2
____exports.MAX_DAMAGE = 30
____exports.MIN_DAMAGE = 6
--- Damage lost per ball radius of distance between bomb and enemy centre.
____exports.DAMAGE_FALLOFF = 3.5
local DAMAGE_JITTER = 3
local KNOCK = 250
local SHAKE = 6
local POP_TIME = 0.5
local POP_START = 0.15
local BOMB_WIDTH = BALL_RADIUS * 2.1
--- The bomb's last second is flagged with a red pulse.
local WARN_TIME = 1
local FLASH_TIME = 0.25
local RING_TIME = 0.5
local BLAST_SHOW = math.max(FLASH_TIME, RING_TIME)
--- 爆破者 (Bomber) — while free to act, plants a time bomb at its own centre
-- every few seconds. Each bomb ticks for a few seconds and then blasts the
-- whole arena: the closer the enemy is, the harder it hits. The bomber is
-- immune to its own bombs.
____exports.BomberAbility = __TS__Class()
local BomberAbility = ____exports.BomberAbility
BomberAbility.name = "BomberAbility"
__TS__ClassExtends(BomberAbility, Ability)
function BomberAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.timer = FIRST_PLANT
    self.bombs = {}
    self.blasts = {}
end
function BomberAbility.prototype.update(self, dt)
    for ____, b in ipairs(self.blasts) do
        b.age = b.age + dt
    end
    self.blasts = __TS__ArrayFilter(
        self.blasts,
        function(____, b) return b.age < BLAST_SHOW end
    )
    self:updateBombs(dt)
    if not self.world.combatActive then
        return
    end
    local o = self.owner
    if o.rooted or o.pinned or o.disarmed then
        return
    end
    self.timer = self.timer - dt
    if self.timer <= 0 then
        if #self.bombs < ____exports.MAX_BOMBS then
            self:plant()
            self.timer = self.timer + ____exports.PLANT_COOLDOWN
        else
            self.timer = 0
        end
    end
end
function BomberAbility.prototype.plant(self)
    local ____self_bombs_0 = self.bombs
    ____self_bombs_0[#____self_bombs_0 + 1] = {pos = {x = self.owner.pos.x, y = self.owner.pos.y}, age = 0}
    self.world:sound("place", 0.6, 0.7)
end
function BomberAbility.prototype.updateBombs(self, dt)
    local kept = {}
    for ____, b in ipairs(self.bombs) do
        do
            local before = b.age
            b.age = b.age + dt
            if b.age >= ____exports.FUSE_TIME then
                self:detonate(b.pos)
                goto __continue13
            end
            if math.floor(b.age) > math.floor(before) then
                self.world:sound("clack", 0.12, 2.2)
            end
            kept[#kept + 1] = b
        end
        ::__continue13::
    end
    self.bombs = kept
end
function BomberAbility.prototype.detonate(self, pos)
    local fx = self.world.effects
    local ____self_blasts_1 = self.blasts
    ____self_blasts_1[#____self_blasts_1 + 1] = {pos = {x = pos.x, y = pos.y}, age = 0}
    fx:burst(pos, {
        count = 36,
        color = {"#ffffff", "#f3f4f6", "#d1d5db", "#9ca3af"},
        shape = "smoke",
        speed = {40, 420},
        size = {10, 20},
        life = {1, 1.5},
        endScale = 2.2,
        drag = 2.6
    })
    fx:burst(pos, {
        count = 14,
        color = {"#fffbe6", "#fde047", "#fb923c"},
        shape = "spark",
        speed = {200, 520},
        size = {2, 4},
        life = {0.15, 0.35}
    })
    self.world:addShake(SHAKE)
    self.world:sound("explosion", 1, 0.85)
    local e = self.enemy
    if not e.alive then
        return
    end
    local rng = self.world.rng
    local dx = e.pos.x - pos.x
    local dy = e.pos.y - pos.y
    local d = dm.hypot(dx, dy)
    local base = clamp(____exports.MAX_DAMAGE - ____exports.DAMAGE_FALLOFF * d / BALL_RADIUS, ____exports.MIN_DAMAGE, ____exports.MAX_DAMAGE)
    local dmg = math.floor(base + rng:range(-DAMAGE_JITTER, DAMAGE_JITTER) + 0.5)
    local nx
    local ny
    if d > 0.001 then
        nx = dx / d
        ny = dy / d
    else
        local a = rng:range(0, math.pi * 2)
        nx = dm.cos(a)
        ny = dm.sin(a)
    end
    self.world:damage(e, dmg, {kind = "bomb", source = self.owner, at = {x = e.pos.x, y = e.pos.y}, knock = {x = nx * KNOCK, y = ny * KNOCK}})
end
function BomberAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.bombs == 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = fade
    local time = self.world.time
    for ____, b in ipairs(self.bombs) do
        local u = clamp(b.age / POP_TIME, 0, 1)
        local s = POP_START + (1 - POP_START) * easeOutBack(u)
        local ticks = math.floor(b.age * 4)
        local hand = -math.pi / 2 + ticks / (____exports.FUSE_TIME * 4) * math.pi * 2
        local warn = ____exports.FUSE_TIME - b.age < WARN_TIME and dm.sin(time * 30) > 0
        ____exports.drawBomb(
            ctx,
            b.pos.x,
            b.pos.y,
            BOMB_WIDTH * s,
            hand,
            warn
        )
    end
    ctx:restore()
end
function BomberAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.blasts == 0 then
        return
    end
    ctx:save()
    for ____, b in ipairs(self.blasts) do
        local f = b.age / FLASH_TIME
        if f < 1 then
            local rad = BALL_RADIUS * 2.4 * (0.6 + 0.4 * f)
            local a = (1 - f) * fade
            local g = ctx:createRadialGradient(
                b.pos.x,
                b.pos.y,
                0,
                b.pos.x,
                b.pos.y,
                rad
            )
            g:addColorStop(
                0,
                ("rgba(255,255,255," .. tostring(a)) .. ")"
            )
            g:addColorStop(
                0.45,
                ("rgba(255,240,160," .. tostring(a * 0.85)) .. ")"
            )
            g:addColorStop(1, "rgba(255,220,120,0)")
            ctx.fillStyle = g
            ctx:beginPath()
            ctx:arc(
                b.pos.x,
                b.pos.y,
                rad,
                0,
                math.pi * 2
            )
            ctx:fill()
        end
        local t = b.age / RING_TIME
        if t < 1 then
            ctx.strokeStyle = ("rgba(255,255,255," .. tostring(0.75 * (1 - t) * fade)) .. ")"
            ctx.lineWidth = 4 * (1 - t) + 1
            ctx:beginPath()
            ctx:arc(
                b.pos.x,
                b.pos.y,
                BALL_RADIUS * (0.6 + 4.2 * t),
                0,
                math.pi * 2
            )
            ctx:stroke()
        end
    end
    ctx:restore()
end
function ____exports.drawBomberPortrait(ctx, cx, cy, r, color)
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx - r * 0.85,
        cy - r * 0.45,
        r * 0.95,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawBomb(
        ctx,
        cx + r * 1.1,
        cy + r * 0.75,
        r * 2.1,
        -math.pi / 2 + 2.1,
        false
    )
end
____exports.bomberDef = {
    id = "bomber",
    nameEn = "BOMBER",
    ruleValues = {
        plantCooldown = ____exports.PLANT_COOLDOWN,
        fuseTime = ____exports.FUSE_TIME,
        maxBombs = ____exports.MAX_BOMBS,
        maxDamage = ____exports.MAX_DAMAGE,
        minDamage = ____exports.MIN_DAMAGE
    },
    palette = {ball = "#0c4424", text = "#ffffff", accent = "#1f7a45"},
    mirrorPalette = {ball = "#4d7c0f", text = "#ecfccb", accent = "#84cc16"},
    create = function(w, b) return __TS__New(____exports.BomberAbility, w, b) end,
    drawPortrait = ____exports.drawBomberPortrait
}
return ____exports
