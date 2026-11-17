-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawGlint, drawMirrorSheen, BEAM_GLOW
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____laser = require("characters.laser")
local drawBeam = ____laser.drawBeam
function drawGlint(ctx, x, y, size, rot)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(rot)
    ctx.fillStyle = "#ffffff"
    ctx.shadowColor = BEAM_GLOW
    ctx.shadowBlur = 10
    ctx:beginPath()
    do
        local i = 0
        while i < 8 do
            local a = i / 8 * math.pi * 2
            local r = i % 2 == 0 and size or size * 0.22
            local px = dm.cos(a) * r
            local py = dm.sin(a) * r
            if i == 0 then
                ctx:moveTo(px, py)
            else
                ctx:lineTo(px, py)
            end
            i = i + 1
        end
    end
    ctx:closePath()
    ctx:fill()
    ctx:restore()
end
function drawMirrorSheen(ctx, cx, cy, r, time)
    ctx:save()
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r,
        0,
        math.pi * 2
    )
    ctx:clip()
    local g = ctx:createLinearGradient(cx - r, cy - r, cx + r, cy + r)
    g:addColorStop(0, "rgba(255,255,255,0.35)")
    g:addColorStop(0.5, "rgba(255,255,255,0)")
    g:addColorStop(1, "rgba(15,23,42,0.22)")
    ctx.fillStyle = g
    ctx:fillRect(cx - r, cy - r, r * 2, r * 2)
    ctx:translate(cx, cy)
    ctx:rotate(-math.pi / 4)
    ctx.fillStyle = "rgba(255,255,255,0.5)"
    ctx:fillRect(-r * 0.62, -r * 1.2, r * 0.22, r * 2.4)
    ctx:fillRect(-r * 0.3, -r * 1.2, r * 0.09, r * 2.4)
    local phase = time % 2.6 / 0.55
    if phase < 1 then
        local x = -r * 1.3 + phase * r * 2.6
        local sweep = ctx:createLinearGradient(x - r * 0.3, 0, x + r * 0.3, 0)
        sweep:addColorStop(0, "rgba(255,255,255,0)")
        sweep:addColorStop(0.5, "rgba(255,255,255,0.75)")
        sweep:addColorStop(1, "rgba(255,255,255,0)")
        ctx.fillStyle = sweep
        ctx:fillRect(x - r * 0.3, -r * 1.2, r * 0.6, r * 2.4)
    end
    ctx:restore()
    ctx:save()
    ctx.strokeStyle = "rgba(255,255,255,0.9)"
    ctx.lineWidth = 2
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r - 1,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
--- Share of every credited hit the mirror takes that is bounced back at the attacker.
____exports.REFLECT_RATIO = 0.5
--- Damage of the banked light beam.
____exports.BEAM_DAMAGE = 6
--- Time between two beams (s), counted from the previous shot.
____exports.BEAM_INTERVAL = 3
--- Delay before the very first beam (s).
local FIRST_BEAM = 1.6
--- Aiming time: the bank path is shown and follows the enemy (s).
local CHARGE_TIME = 0.6
--- Final part of the charge during which the aim no longer moves (s).
local LOCK_TIME = 0.16
local BEAM_HALF_WIDTH = 6
--- How long a fired beam stays on screen (s).
local BEAM_SHOW = 0.24
--- How long a reflection streak stays on screen (s).
local REFLECT_SHOW = 0.32
--- Beams re-try this soon after a disarm cancelled the charge (s).
local RETRY_DELAY = 0.4
BEAM_GLOW = "#7dd3fc"
local BEAM_CORE = "#ffffff"
--- 镜子 — a polished mirror ball. Part of every hit it takes is reflected
-- straight back at the attacker; on its own it periodically banks a beam of
-- light off the nearest wall into the enemy.
____exports.MirrorAbility = __TS__Class()
local MirrorAbility = ____exports.MirrorAbility
MirrorAbility.name = "MirrorAbility"
__TS__ClassExtends(MirrorAbility, Ability)
function MirrorAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.phase = "idle"
    self.timer = FIRST_BEAM
    self.aim = {x = 0, y = 0}
    self.shot = nil
    self.fired = nil
    self.firedAt = -math.huge
    self.carry = 0
    self.streaks = {}
    self.lastReflect = -math.huge
    self.pendingTarget = nil
end
function MirrorAbility.prototype.onOwnerDamaged(self, amount, opts)
    local o = self.owner
    local src = opts.source
    if not src or src.team == o.team or opts.noCredit or opts.kind == "overtime" or opts.kind == "reflect" then
        return
    end
    if o.hp <= 0 then
        return
    end
    self.carry = self.carry + amount * ____exports.REFLECT_RATIO
    self.pendingTarget = src
end
function MirrorAbility.prototype.payReflection(self)
    local src = self.pendingTarget
    if not src then
        return
    end
    local n = math.floor(self.carry)
    if n < 1 then
        return
    end
    if not src.alive then
        self.carry = 0
        self.pendingTarget = nil
        return
    end
    if src.invulnerable then
        return
    end
    self.carry = self.carry - n
    self.pendingTarget = nil
    local o = self.owner
    local d = dm.hypot(src.pos.x - o.pos.x, src.pos.y - o.pos.y) or 1
    local ux = (src.pos.x - o.pos.x) / d
    local uy = (src.pos.y - o.pos.y) / d
    local from = {x = o.pos.x + ux * o.radius, y = o.pos.y + uy * o.radius}
    local at = {x = src.pos.x - ux * src.radius, y = src.pos.y - uy * src.radius}
    self.world:damage(src, n, {kind = "reflect", source = o, at = at})
    self.lastReflect = self.world.time
    local ____self_streaks_0 = self.streaks
    ____self_streaks_0[#____self_streaks_0 + 1] = {from = from, to = at, born = self.world.time}
    if #self.streaks > 6 then
        table.remove(self.streaks, 1)
    end
    self.world.effects:burst(
        from,
        {
            count = 6,
            color = {"#ffffff", "#e0f2fe", BEAM_GLOW},
            shape = "spark",
            speed = {60, 200},
            size = {1.5, 3},
            life = {0.15, 0.3},
            direction = dm.atan2(uy, ux),
            spread = 0.9
        }
    )
end
function MirrorAbility.prototype.update(self, dt)
    local o = self.owner
    local e = self.enemy
    local now = self.world.time
    self.streaks = __TS__ArrayFilter(
        self.streaks,
        function(____, s) return now - s.born < REFLECT_SHOW end
    )
    if self.world.combatActive then
        self:payReflection()
    end
    if not self.world.combatActive or not e.alive then
        self.phase = "idle"
        self.shot = nil
        return
    end
    self.timer = self.timer - dt
    if self.phase == "idle" then
        if self.timer > 0 or o.disarmed then
            return
        end
        self.phase = "charge"
        self.timer = CHARGE_TIME
        self.aim = {x = e.pos.x, y = e.pos.y}
        self.shot = self:bankShot(self.aim)
        self.world:sound("laser", 0.18, 2.2)
        return
    end
    if o.disarmed then
        self.phase = "idle"
        self.shot = nil
        self.timer = RETRY_DELAY
        return
    end
    if self.timer > LOCK_TIME then
        self.aim = {x = e.pos.x, y = e.pos.y}
    end
    self.shot = self:bankShot(self.aim)
    if self.timer > 0 then
        return
    end
    self:fire(self.shot)
    self.phase = "idle"
    self.shot = nil
    self.timer = ____exports.BEAM_INTERVAL - CHARGE_TIME
end
function MirrorAbility.prototype.fire(self, shot)
    local e = self.enemy
    self.fired = shot
    self.firedAt = self.world.time
    self.world:sound("laser", 0.45, 1.6)
    self.world.effects:burst(shot.bounce, {
        count = 10,
        color = {"#ffffff", "#e0f2fe", BEAM_GLOW},
        shape = "spark",
        speed = {80, 260},
        size = {1.5, 3.5},
        life = {0.15, 0.35}
    })
    local reach = e.radius + BEAM_HALF_WIDTH
    local hit = nil
    for ____, ____value in ipairs({{shot.from, shot.bounce}, {shot.bounce, shot["end"]}}) do
        local a = ____value[1]
        local b = ____value[2]
        local p = closestPointOnSegment(e.pos, a, b)
        if distSq(p, e.pos) < reach * reach then
            hit = p
            break
        end
    end
    if hit then
        self.world:damage(e, ____exports.BEAM_DAMAGE, {kind = "reflect", source = self.owner, at = hit, shake = 2})
    end
end
function MirrorAbility.prototype.bankShot(self, target)
    local m = self.owner.pos
    local s = self.world.size
    local images = {{x = -target.x, y = target.y}, {x = 2 * s - target.x, y = target.y}, {x = target.x, y = -target.y}, {x = target.x, y = 2 * s - target.y}}
    local best = images[1]
    local bestD = math.huge
    for ____, img in ipairs(images) do
        local d = distSq(m, img)
        if d < bestD then
            bestD = d
            best = img
        end
    end
    local t
    if best.x < 0 then
        t = m.x / (m.x - best.x)
    elseif best.x > s then
        t = (s - m.x) / (best.x - m.x)
    elseif best.y < 0 then
        t = m.y / (m.y - best.y)
    else
        t = (s - m.y) / (best.y - m.y)
    end
    t = clamp(t, 0, 1)
    local bounce = {x = m.x + (best.x - m.x) * t, y = m.y + (best.y - m.y) * t}
    local dx = target.x - bounce.x
    local dy = target.y - bounce.y
    local l = dm.hypot(dx, dy) or 1
    dx = dx / l
    dy = dy / l
    local tx = dx > 1e-9 and (s - bounce.x) / dx or (dx < -1e-9 and -bounce.x / dx or math.huge)
    local ty = dy > 1e-9 and (s - bounce.y) / dy or (dy < -1e-9 and -bounce.y / dy or math.huge)
    local run = math.max(
        l,
        math.min(tx, ty)
    )
    return {from = {x = m.x, y = m.y}, bounce = bounce, ["end"] = {x = bounce.x + dx * run, y = bounce.y + dy * run}}
end
function MirrorAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    if self.phase == "charge" and self.shot and self.owner.alive then
        local p = 1 - clamp(self.timer / CHARGE_TIME, 0, 1)
        local locked = self.timer <= LOCK_TIME
        local shot = self.shot
        local function path()
            ctx:beginPath()
            ctx:moveTo(shot.from.x, shot.from.y)
            ctx:lineTo(shot.bounce.x, shot.bounce.y)
            ctx:lineTo(shot["end"].x, shot["end"].y)
        end
        ctx.lineJoin = "round"
        ctx.globalAlpha = fade * (0.12 + 0.2 * p)
        ctx.strokeStyle = BEAM_GLOW
        ctx.lineWidth = 7
        path()
        ctx:stroke()
        ctx.globalAlpha = fade * (0.5 + 0.5 * p)
        ctx.strokeStyle = locked and "#ffffff" or "#bae6fd"
        ctx.lineWidth = locked and 2.6 or 1.8
        ctx:setLineDash({8, 6})
        ctx.lineDashOffset = -now * 60
        path()
        ctx:stroke()
        ctx:setLineDash({})
        ctx.globalAlpha = fade * (0.4 + 0.6 * p)
        drawGlint(
            ctx,
            self.shot.bounce.x,
            self.shot.bounce.y,
            7 + 9 * p,
            now * 3
        )
    end
    local age = now - self.firedAt
    if self.fired and age < BEAM_SHOW then
        local k = 1 - age / BEAM_SHOW
        ctx.globalAlpha = fade * k
        local grow = clamp(age / 0.05, 0, 1)
        drawBeam(
            ctx,
            self.fired.from,
            self.fired.bounce,
            BEAM_GLOW,
            BEAM_CORE,
            3 + 4 * k
        )
        if grow > 0 then
            drawBeam(
                ctx,
                self.fired.bounce,
                self.fired["end"],
                BEAM_GLOW,
                BEAM_CORE,
                3 + 4 * k,
                grow
            )
        end
        drawGlint(
            ctx,
            self.fired.bounce.x,
            self.fired.bounce.y,
            14 * k + 4,
            0
        )
    end
    ctx:restore()
end
function MirrorAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local now = self.world.time
    drawMirrorSheen(
        ctx,
        o.pos.x,
        o.pos.y,
        o.radius,
        now
    )
    local k = 1 - clamp((now - self.lastReflect) / 0.25, 0, 1)
    if k > 0 then
        ctx:save()
        ctx.strokeStyle = "#ffffff"
        ctx.shadowColor = BEAM_GLOW
        ctx.shadowBlur = 12
        ctx.globalAlpha = k
        ctx.lineWidth = 3
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            o.radius + 1.5,
            0,
            math.pi * 2
        )
        ctx:stroke()
        ctx:restore()
    end
end
function MirrorAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.streaks == 0 then
        return
    end
    local now = self.world.time
    ctx:save()
    for ____, s in ipairs(self.streaks) do
        do
            local k = 1 - (now - s.born) / REFLECT_SHOW
            if k <= 0 then
                goto __continue43
            end
            ctx.globalAlpha = fade * k
            drawBeam(
                ctx,
                s.from,
                s.to,
                BEAM_GLOW,
                BEAM_CORE,
                2 + 3 * k,
                clamp((now - s.born) / 0.06, 0, 1)
            )
        end
        ::__continue43::
    end
    ctx:restore()
end
function ____exports.drawMirrorPortrait(ctx, cx, cy, r, color)
    local hit = {x = cx - r * 0.72, y = cy - r * 0.7}
    drawBeam(
        ctx,
        {x = cx - r * 2.4, y = cy + r * 0.2},
        hit,
        "#fca5a5",
        "#fff1f2",
        3.5
    )
    drawBeam(
        ctx,
        hit,
        {x = cx - r * 0.4, y = cy - r * 2.4},
        BEAM_GLOW,
        BEAM_CORE,
        4.5
    )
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
    drawMirrorSheen(
        ctx,
        cx,
        cy,
        r,
        0.2
    )
    drawGlint(
        ctx,
        hit.x,
        hit.y,
        r * 0.42,
        0.3
    )
    drawGlint(
        ctx,
        cx + r * 0.95,
        cy + r * 1.05,
        r * 0.2,
        0
    )
end
____exports.mirrorDef = {
    id = "mirror",
    nameEn = "MIRROR",
    ruleValues = {
        reflectPercent = math.floor(____exports.REFLECT_RATIO * 100 + 0.5),
        beamInterval = ____exports.BEAM_INTERVAL,
        beamDamage = ____exports.BEAM_DAMAGE
    },
    palette = {ball = "#cbd5e1", text = "#0f172a", accent = "#e2e8f0"},
    mirrorPalette = {ball = "#64748b", text = "#f8fafc", accent = "#94a3b8"},
    create = function(w, b) return __TS__New(____exports.MirrorAbility, w, b) end,
    drawPortrait = ____exports.drawMirrorPortrait
}
return ____exports
