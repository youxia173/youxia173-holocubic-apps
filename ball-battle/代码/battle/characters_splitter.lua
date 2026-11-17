-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArraySplice = ____lualib.__TS__ArraySplice
local __TS__ArrayIncludes = ____lualib.__TS__ArrayIncludes
local __TS__ArraySlice = ____lualib.__TS__ArraySlice
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__MathSign = ____lualib.__TS__MathSign
local __TS__NumberToFixed = ____lualib.__TS__NumberToFixed
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local steerOffAxis, drawShare, PIECE_SPEED, SPIKES, SPIKE_REACH, MIN_AXIS_RATIO, SPIKE_EDGE
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local sq = ____vec.sq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local PIXEL_FONT = ____draw.PIXEL_FONT
function steerOffAxis(v, dt)
    local min = PIECE_SPEED * MIN_AXIS_RATIO
    local k = 1 - dm.exp(-3 * dt)
    if math.abs(v.x) < min then
        v.x = v.x + __TS__MathSign(v.x or 1) * (min - math.abs(v.x)) * k
    end
    if math.abs(v.y) < min then
        v.y = v.y + __TS__MathSign(v.y or 1) * (min - math.abs(v.y)) * k
    end
    local sp = dm.hypot(v.x, v.y) or 1
    v.x = v.x / sp * PIECE_SPEED
    v.y = v.y / sp * PIECE_SPEED
end
--- A ring of thin triangular spikes reaching SPIKE_REACH × r (body drawn separately).
function ____exports.drawSpikes(ctx, x, y, r, color, rot)
    local half = math.pi / SPIKES * 0.38
    local tip = r * SPIKE_REACH
    local base = r * 0.9
    ctx:save()
    ctx.fillStyle = color
    ctx.strokeStyle = SPIKE_EDGE
    ctx.lineWidth = 1
    ctx.lineJoin = "miter"
    ctx:beginPath()
    do
        local i = 0
        while i < SPIKES do
            local a = rot + i / SPIKES * math.pi * 2
            ctx:moveTo(
                x + dm.cos(a - half) * base,
                y + dm.sin(a - half) * base
            )
            ctx:lineTo(
                x + dm.cos(a) * tip,
                y + dm.sin(a) * tip
            )
            ctx:lineTo(
                x + dm.cos(a + half) * base,
                y + dm.sin(a + half) * base
            )
            ctx:closePath()
            i = i + 1
        end
    end
    ctx:fill()
    ctx:stroke()
    ctx:restore()
end
function drawShare(ctx, x, y, value, scale)
    local size = math.floor((value >= 100 and 21 or 23) * scale + 0.5)
    ctx:save()
    ctx.font = (("700 " .. tostring(size)) .. "px ") .. PIXEL_FONT
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx.lineJoin = "round"
    ctx.strokeStyle = "rgba(8,20,48,0.85)"
    ctx.lineWidth = 3.5
    ctx:strokeText(
        tostring(value),
        x,
        y + 1
    )
    ctx.fillStyle = "#ffffff"
    ctx:fillText(
        tostring(value),
        x,
        y + 1
    )
    ctx:restore()
end
--- Damage dealt by any piece touching the enemy.
____exports.SPLIT_DAMAGE = 5
--- Per-piece gap between two contact hits (s).
____exports.HIT_COOLDOWN = 0.4
--- Pieces may re-merge once both are at least this old since their last split (s).
____exports.MERGE_DELAY = 1
--- Cap on pieces besides the primary (the owner ball itself).
____exports.MAX_EXTRA_PIECES = 6
PIECE_SPEED = 300
local PIECE_RADIUS = BALL_RADIUS
SPIKES = 12
SPIKE_REACH = 1.15
MIN_AXIS_RATIO = 0.22
local POP_TIME = 0.14
local HIDDEN_LABEL = "rgba(0,0,0,0)"
SPIKE_EDGE = "rgba(8,28,80,0.55)"
local BUBBLES = {"#bfdbfe", "#ffffff", "#93c5fd", "#e0f2fe"}
--- 裂变 SPLITTER — a spiky blue ball that splits on every hit. Each time a
-- piece touches the enemy it deals a small hit and divides in two, sharing
-- its HP; pieces that bump into each other a while after splitting fuse back
-- together. The owner ball is the "primary" piece and its HP is the total of
-- all pieces, so the side only falls once every piece is spent.
____exports.SplitterAbility = __TS__Class()
local SplitterAbility = ____exports.SplitterAbility
SplitterAbility.name = "SplitterAbility"
__TS__ClassExtends(SplitterAbility, Ability)
function SplitterAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.extras = {}
    self.primaryBorn = 0
    self.primaryCooldown = 0
    owner.textColor = HIDDEN_LABEL
end
function SplitterAbility.prototype.update(self, dt)
    self:rebalance()
    self.primaryCooldown = math.max(0, self.primaryCooldown - dt)
    self:moveExtras(dt)
    self:extraContacts()
    self:mergePieces()
end
function SplitterAbility.prototype.onBallContact(self, c)
    if c.other ~= self.enemy or self.primaryCooldown > 0 then
        return
    end
    if not self.world.combatActive or self.owner.disarmed then
        return
    end
    self.primaryCooldown = ____exports.HIT_COOLDOWN
    self:strike(nil, c.normal, c.point)
end
function SplitterAbility.prototype.onOwnerDamaged(self, _amount, _opts)
    if self.owner.hp <= 0 then
        for ____, p in ipairs(self.extras) do
            self:pop(p.pos, 1.4)
        end
        self.extras = {}
        return
    end
    self:rebalance()
end
function SplitterAbility.prototype.rebalance(self)
    if self.owner.hp <= 0 then
        return
    end
    local deficit = math.ceil(1 - self.primaryShare)
    while deficit > 0 and #self.extras > 0 do
        local big = 0
        do
            local i = 1
            while i < #self.extras do
                if self.extras[i + 1].share > self.extras[big + 1].share then
                    big = i
                end
                i = i + 1
            end
        end
        local p = self.extras[big + 1]
        if p.share > 1 then
            local take = math.min(deficit, p.share - 1)
            p.share = p.share - take
            deficit = deficit - take
        else
            __TS__ArraySplice(self.extras, big, 1)
            self:pop(p.pos, 1)
            deficit = deficit - p.share
        end
    end
end
function SplitterAbility.prototype.moveExtras(self, dt)
    local s = self.world.size
    local r = PIECE_RADIUS
    for ____, p in ipairs(self.extras) do
        p.hitCooldown = math.max(0, p.hitCooldown - dt)
        steerOffAxis(p.vel, dt)
        local ____p_pos_0, ____x_1 = p.pos, "x"
        ____p_pos_0[____x_1] = ____p_pos_0[____x_1] + p.vel.x * dt
        local ____p_pos_2, ____y_3 = p.pos, "y"
        ____p_pos_2[____y_3] = ____p_pos_2[____y_3] + p.vel.y * dt
        if p.pos.x < r then
            p.pos.x = r
            p.vel.x = math.abs(p.vel.x)
        elseif p.pos.x > s - r then
            p.pos.x = s - r
            p.vel.x = -math.abs(p.vel.x)
        end
        if p.pos.y < r then
            p.pos.y = r
            p.vel.y = math.abs(p.vel.y)
        elseif p.pos.y > s - r then
            p.pos.y = s - r
            p.vel.y = -math.abs(p.vel.y)
        end
    end
end
function SplitterAbility.prototype.extraContacts(self)
    local e = self.enemy
    if not self.world.combatActive or self.owner.disarmed or not e.alive then
        return
    end
    local reach = PIECE_RADIUS + e.radius
    for ____, p in ipairs(__TS__ArraySlice(self.extras)) do
        do
            if p.hitCooldown > 0 or not __TS__ArrayIncludes(self.extras, p) then
                goto __continue28
            end
            local dx = e.pos.x - p.pos.x
            local dy = e.pos.y - p.pos.y
            local d2 = dx * dx + dy * dy
            if d2 >= reach * reach then
                goto __continue28
            end
            local d = math.sqrt(d2) or 0.000001
            local n = {x = dx / d, y = dy / d}
            p.hitCooldown = ____exports.HIT_COOLDOWN
            self:strike(p, n, {x = p.pos.x + n.x * PIECE_RADIUS, y = p.pos.y + n.y * PIECE_RADIUS})
            if not self.owner.alive then
                return
            end
        end
        ::__continue28::
    end
end
function SplitterAbility.prototype.strike(self, piece, n, at)
    local o = self.owner
    self.world:damage(self.enemy, ____exports.SPLIT_DAMAGE, {kind = "split", source = o, at = at})
    if not o.alive or piece and not __TS__ArrayIncludes(self.extras, piece) then
        return
    end
    local share = piece and piece.share or self.primaryShare
    if share < 2 or #self.extras >= ____exports.MAX_EXTRA_PIECES then
        return
    end
    local now = self.world.time
    local tx = -n.y
    local ty = n.x
    local k = 0.7071067811865476
    local dirA = {x = (-n.x + tx) * k, y = (-n.y + ty) * k}
    local dirB = {x = (-n.x - tx) * k, y = (-n.y - ty) * k}
    local vel = piece and piece.vel or o.vel
    local keepA = vel.x * tx + vel.y * ty >= 0
    local keep = keepA and dirA or dirB
    local other = keepA and dirB or dirA
    local from = piece and piece.pos or o.pos
    if piece then
        piece.share = piece.share - math.floor(share / 2)
        piece.vel = {x = keep.x * PIECE_SPEED, y = keep.y * PIECE_SPEED}
        piece.born = now
    else
        if o.movable then
            local sp = dm.hypot(o.vel.x, o.vel.y) or o.baseSpeed
            o.vel = {x = keep.x * sp, y = keep.y * sp}
        end
        self.primaryBorn = now
    end
    local s = self.world.size
    local r = PIECE_RADIUS
    local ____self_extras_4 = self.extras
    ____self_extras_4[#____self_extras_4 + 1] = {
        pos = {
            x = clamp(from.x + other.x * 4, r, s - r),
            y = clamp(from.y + other.y * 4, r, s - r)
        },
        vel = {x = other.x * PIECE_SPEED, y = other.y * PIECE_SPEED},
        share = math.floor(share / 2),
        born = now,
        spawned = now,
        hitCooldown = ____exports.HIT_COOLDOWN,
        spin = self.world.effects:random() * math.pi * 2
    }
    self:pop(from, 1)
    self.world:sound("place", 0.4, 1.5)
end
function SplitterAbility.prototype.mergePieces(self)
    local now = self.world.time
    local function ready(born)
        return now - born >= ____exports.MERGE_DELAY
    end
    local o = self.owner
    local function touch(a, ra, b)
        return distSq(a, b) < sq(ra + PIECE_RADIUS)
    end
    if ready(self.primaryBorn) then
        do
            local i = #self.extras - 1
            while i >= 0 do
                do
                    local p = self.extras[i + 1]
                    if not ready(p.born) or not touch(o.pos, o.radius, p.pos) then
                        goto __continue44
                    end
                    __TS__ArraySplice(self.extras, i, 1)
                    self:merged(o.pos, p.pos)
                end
                ::__continue44::
                i = i - 1
            end
        end
    end
    local fused = true
    while fused do
        fused = false
        do
            local i = 0
            while i < #self.extras and not fused do
                do
                    local a = self.extras[i + 1]
                    if not ready(a.born) then
                        goto __continue48
                    end
                    do
                        local j = i + 1
                        while j < #self.extras do
                            do
                                local b = self.extras[j + 1]
                                if not ready(b.born) or not touch(a.pos, PIECE_RADIUS, b.pos) then
                                    goto __continue51
                                end
                                local keep, gone, idx = table.unpack(b.born < a.born and ({b, a, i}) or ({a, b, j}), 1, 3)
                                keep.share = keep.share + gone.share
                                __TS__ArraySplice(self.extras, idx, 1)
                                self:merged(keep.pos, gone.pos)
                                fused = true
                                break
                            end
                            ::__continue51::
                            j = j + 1
                        end
                    end
                end
                ::__continue48::
                i = i + 1
            end
        end
    end
end
function SplitterAbility.prototype.merged(self, into, from)
    self:pop({x = (into.x + from.x) / 2, y = (into.y + from.y) / 2}, 0.8)
    self.world:sound("clack", 0.35, 1.4)
end
function SplitterAbility.prototype.pop(self, at, strength)
    local fx = self.world.effects
    fx:burst(
        at,
        {
            count = math.floor(10 * strength + 0.5),
            color = BUBBLES,
            speed = {50, 200 * strength},
            size = {2, 5},
            life = {0.3, 0.6},
            drag = 3.5
        }
    )
    fx:burst(
        at,
        {
            count = math.floor(4 * strength + 0.5),
            color = {"#ffffff", "#bfdbfe"},
            shape = "ring",
            speed = {30, 110},
            size = {3, 6},
            life = {0.3, 0.55},
            endScale = 1.8,
            jitter = PIECE_RADIUS * 0.4
        }
    )
end
function SplitterAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    ____exports.drawSpikes(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius * o.drawScale,
        o.color,
        self.world.time * 0.5
    )
end
function SplitterAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    drawShare(
        ctx,
        o.pos.x,
        o.pos.y,
        math.max(
            0,
            math.ceil(self.primaryShare)
        ),
        1
    )
end
function SplitterAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.extras == 0 then
        return
    end
    local now = self.world.time
    local color = self.owner.color
    ctx:save()
    ctx.globalAlpha = fade
    for ____, p in ipairs(self.extras) do
        local pop = clamp((now - p.spawned) / POP_TIME, 0, 1)
        local k = 0.55 + 0.45 * pop
        local r = PIECE_RADIUS * k
        ____exports.drawSpikes(
            ctx,
            p.pos.x,
            p.pos.y,
            r,
            color,
            now * 0.5 + p.spin
        )
        ctx.fillStyle = color
        ctx:beginPath()
        ctx:arc(
            p.pos.x,
            p.pos.y,
            r,
            0,
            math.pi * 2
        )
        ctx:fill()
        drawShare(
            ctx,
            p.pos.x,
            p.pos.y,
            p.share,
            k
        )
    end
    ctx:restore()
end
__TS__SetDescriptor(
    SplitterAbility.prototype,
    "primaryShare",
    {get = function(self)
        local sum = 0
        for ____, p in ipairs(self.extras) do
            sum = sum + p.share
        end
        return self.owner.hp - sum
    end},
    true
)
function ____exports.drawSplitterPortrait(ctx, cx, cy, r, color)
    local pr = r * 0.8
    local pieces = {{-0.75, 0.55, 0.2}, {1.25, -0.95, 1.1}, {1.15, 1.35, 2.3}}
    ctx:save()
    ctx.strokeStyle = "rgba(147,197,253,0.55)"
    ctx.lineWidth = 2
    ctx:setLineDash({4, 5})
    ctx.lineCap = "round"
    for ____, ____value in ipairs(__TS__ArraySlice(pieces, 1)) do
        local dx = ____value[1]
        local dy = ____value[2]
        ctx:beginPath()
        ctx:moveTo(cx + r * 0.2, cy + r * 0.2)
        ctx:lineTo(cx + dx * r * 0.75, cy + dy * r * 0.75)
        ctx:stroke()
    end
    ctx:setLineDash({})
    ctx.fillStyle = "rgba(191,219,254,0.85)"
    for ____, ____value in ipairs({{0.3, 0.1, 0.09}, {0.45, 0.45, 0.06}, {0.1, -0.25, 0.05}, {0.6, -0.05, 0.05}}) do
        local bx = ____value[1]
        local by = ____value[2]
        local br = ____value[3]
        ctx:beginPath()
        ctx:arc(
            cx + bx * r,
            cy + by * r,
            br * r,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
    for ____, ____value in ipairs(pieces) do
        local dx = ____value[1]
        local dy = ____value[2]
        local rot = ____value[3]
        local x = cx + dx * r
        local y = cy + dy * r
        ____exports.drawSpikes(
            ctx,
            x,
            y,
            pr,
            color,
            rot
        )
        ctx.fillStyle = color
        ctx:beginPath()
        ctx:arc(
            x,
            y,
            pr,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
end
____exports.splitterDef = {
    id = "splitter",
    nameEn = "SPLITTER",
    ruleValues = {
        splitDamage = ____exports.SPLIT_DAMAGE,
        maxPieces = ____exports.MAX_EXTRA_PIECES + 1,
        mergeDelay = __TS__NumberToFixed(____exports.MERGE_DELAY, 1)
    },
    palette = {ball = "#1e6eef", text = "#ffffff", accent = "#2b66d0"},
    mirrorPalette = {ball = "#1e3a8a", text = "#dbeafe", accent = "#60a5fa"},
    create = function(w, b) return __TS__New(____exports.SplitterAbility, w, b) end,
    drawPortrait = ____exports.drawSplitterPortrait
}
return ____exports
