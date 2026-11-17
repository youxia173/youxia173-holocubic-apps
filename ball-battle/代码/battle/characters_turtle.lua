-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawTurtleLimbs, drawTurtleHead, drawShellPattern, R, HEAD_RADIUS, SKIN, SKIN_DARK, SCUTE_LINE, SCUTE_FILL
local dm = require("core.dmath")
local ____vec = require("core.vec")
local angleDiff = ____vec.angleDiff
local clamp = ____vec.clamp
local damp = ____vec.damp
local lerpAngle = ____vec.lerpAngle
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local BASE_SPEED = ____constants.BASE_SPEED
function drawTurtleLimbs(ctx, cx, cy, r, look, paddle, out)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(look)
    ctx.fillStyle = SKIN
    ctx.strokeStyle = SKIN_DARK
    ctx.lineWidth = 1.5
    local limbs = {{0.85, 1, 0.62, 0}, {-0.85, -1, 0.62, math.pi}, {2.35, 1, 0.42, math.pi}, {-2.35, -1, 0.42, 0}}
    for ____, ____value in ipairs(limbs) do
        local base = ____value[1]
        local side = ____value[2]
        local len = ____value[3]
        local phase = ____value[4]
        local swing = 0.32 * dm.sin(paddle * 2 + phase) * side
        local a = base + swing
        local l = r * len * out
        local px = dm.cos(a) * r * 0.82
        local py = dm.sin(a) * r * 0.82
        ctx:save()
        ctx:translate(px, py)
        ctx:rotate(a - side * 0.35)
        ctx:beginPath()
        ctx:ellipse(
            l * 0.55,
            0,
            l * 0.75 + 1,
            r * 0.2 * out + 1,
            0,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:stroke()
        ctx:restore()
    end
    local tl = r * 0.36 * out
    ctx:beginPath()
    ctx:moveTo(-r * 0.85, -r * 0.13)
    ctx:quadraticCurveTo(
        -r * 0.9 - tl,
        dm.sin(paddle * 2) * r * 0.08,
        -r * 0.85 - tl * 1.15,
        0
    )
    ctx:quadraticCurveTo(-r * 0.9 - tl, r * 0.05, -r * 0.85, r * 0.13)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx:restore()
end
function drawTurtleHead(ctx, cx, cy, r, angle, out, reach, jaw)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(angle)
    local hr = HEAD_RADIUS * (r / R) * (0.4 + 0.6 * out)
    local hx = (r * 0.82 + hr * 0.9) * (0.3 + 0.7 * out) + reach
    ctx.fillStyle = SKIN
    ctx.strokeStyle = SKIN_DARK
    ctx.lineWidth = 1.5
    local nw = hr * 0.62
    ctx:beginPath()
    ctx:moveTo(r * 0.6, -nw)
    ctx:lineTo(hx, -nw * 0.9)
    ctx:lineTo(hx, nw * 0.9)
    ctx:lineTo(r * 0.6, nw)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    local open = jaw * 0.9
    ctx:beginPath()
    if open > 0.05 then
        ctx:ellipse(
            hx,
            0,
            hr * 1.12,
            hr * 0.92,
            0,
            open * 0.5,
            math.pi * 2 - open * 0.5
        )
        ctx:lineTo(hx, 0)
        ctx:closePath()
    else
        ctx:ellipse(
            hx,
            0,
            hr * 1.12,
            hr * 0.92,
            0,
            0,
            math.pi * 2
        )
    end
    ctx:fill()
    ctx:stroke()
    if open > 0.05 then
        ctx.fillStyle = "#7f1d1d"
        ctx:beginPath()
        ctx:moveTo(hx, 0)
        ctx:arc(
            hx,
            0,
            hr * 0.85,
            -open * 0.5,
            open * 0.5
        )
        ctx:closePath()
        ctx:fill()
    else
        ctx.strokeStyle = SKIN_DARK
        ctx.lineWidth = 1.2
        ctx:beginPath()
        ctx:moveTo(hx + hr * 0.15, hr * 0.12)
        ctx:lineTo(hx + hr * 1.05, hr * 0.05)
        ctx:stroke()
    end
    ctx.fillStyle = "#111827"
    for ____, s in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:arc(
            hx + hr * 0.4,
            s * hr * 0.45,
            math.max(1.2, hr * 0.17),
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx.fillStyle = "#ffffff"
    for ____, s in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:arc(
            hx + hr * 0.45,
            s * hr * 0.45 - hr * 0.06,
            math.max(0.5, hr * 0.06),
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
function drawShellPattern(ctx, cx, cy, r, rot, tuck)
    ctx:save()
    ctx:translate(cx, cy)
    ctx:rotate(rot)
    local hex = r * 0.42
    local inner = r * 0.8
    ctx.fillStyle = SCUTE_FILL
    ctx:beginPath()
    do
        local i = 0
        while i < 6 do
            local a = i / 6 * math.pi * 2
            local x = dm.cos(a) * hex
            local y = dm.sin(a) * hex
            if i == 0 then
                ctx:moveTo(x, y)
            else
                ctx:lineTo(x, y)
            end
            i = i + 1
        end
    end
    ctx:closePath()
    ctx:fill()
    ctx.strokeStyle = SCUTE_LINE
    ctx.lineWidth = math.max(1.2, r * 0.06)
    ctx.lineJoin = "round"
    ctx:stroke()
    ctx:beginPath()
    do
        local i = 0
        while i < 6 do
            local a = i / 6 * math.pi * 2
            ctx:moveTo(
                dm.cos(a) * hex,
                dm.sin(a) * hex
            )
            ctx:lineTo(
                dm.cos(a) * inner,
                dm.sin(a) * inner
            )
            i = i + 1
        end
    end
    ctx:stroke()
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        inner,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.lineWidth = math.max(1, r * 0.045)
    ctx:beginPath()
    do
        local i = 0
        while i < 12 do
            local a = (i + 0.5) / 12 * math.pi * 2
            ctx:moveTo(
                dm.cos(a) * inner,
                dm.sin(a) * inner
            )
            ctx:lineTo(
                dm.cos(a) * r,
                dm.sin(a) * r
            )
            i = i + 1
        end
    end
    ctx:stroke()
    ctx.strokeStyle = ("rgba(30,70,30," .. tostring(0.55 + 0.35 * tuck)) .. ")"
    ctx.lineWidth = 2 + 1.5 * tuck
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        r - 1,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx.strokeStyle = "rgba(255,255,255,0.28)"
    ctx.lineWidth = math.max(1, r * 0.07)
    ctx.lineCap = "round"
    ctx:beginPath()
    ctx:arc(
        0,
        0,
        r * 0.62,
        math.pi * 1.1 - rot,
        math.pi * 1.45 - rot
    )
    ctx:stroke()
    ctx:restore()
end
R = BALL_RADIUS
--- Out of its shell the turtle plods along a little slower than other balls.
local WALK_SPEED = BASE_SPEED * 0.9
____exports.BITE_DAMAGE = 5
--- Time between two bites (s).
____exports.BITE_COOLDOWN = 0.9
--- The neck snaps out when the gap between both balls is at most this many ball radii.
____exports.NECK_REACH_R = 1.5
local NECK_REACH = R * ____exports.NECK_REACH_R
local BITE_EXTEND = 0.12
local BITE_RETRACT = 0.18
--- The bite connects if the enemy is still within reach and roughly ahead when the jaws close.
local BITE_SLACK = R * 0.35
local BITE_CONE = 0.75
local BITE_KNOCK = 120
HEAD_RADIUS = R * 0.34
--- Damage taken (outside the shell, off cooldown) that makes the turtle withdraw.
____exports.SHELL_TRIGGER = 14
--- Time spent inside the shell (s).
____exports.SHELL_TIME = 2.6
--- Wait after popping out before damage starts counting towards the next withdrawal (s).
____exports.SHELL_COOLDOWN = 4
--- Shell speed as a multiple of the normal ball speed.
____exports.SHELL_SPEED_X = 2
local SHELL_SPEED = BASE_SPEED * ____exports.SHELL_SPEED_X
____exports.SHELL_DAMAGE = 9
--- Minimum gap between two shell hits on the enemy (s).
____exports.SHELL_HIT_COOLDOWN = 0.5
local SHELL_KNOCK = 420
--- Cosmetic spin of the shell (rad/s).
local SHELL_SPIN = 16
--- Cosmetic: limbs pull in / pop out over this long (s).
local TUCK_TIME = 0.14
local AFTERIMAGE_SPAN = 0.14
SKIN = "#a3cf6e"
SKIN_DARK = "#3d6b25"
SCUTE_LINE = "rgba(22,66,32,0.75)"
SCUTE_FILL = "rgba(126,200,120,0.28)"
--- 乌龟 TURTLE — plods around and snaps its neck out to bite enemies that
-- come close. Once it has taken enough damage it withdraws into its shell:
-- invulnerable, the shell spins and shoots off towards the enemy at double
-- speed, ricocheting around the arena and slamming anything it hits, until
-- the turtle pops back out a few seconds later.
____exports.TurtleAbility = __TS__Class()
local TurtleAbility = ____exports.TurtleAbility
TurtleAbility.name = "TurtleAbility"
__TS__ClassExtends(TurtleAbility, Ability)
function TurtleAbility.prototype.____constructor(self, world, owner)
    Ability.prototype.____constructor(self, world, owner)
    self.shellLeft = 0
    self.shellCooldown = 0
    self.hurt = 0
    self.lastShellHit = -math.huge
    self.bite = "idle"
    self.biteT = 0
    self.biteCooldown = 0.6
    self.biteAim = 0
    self.biteHit = false
    self.paddle = 0
    self.spin = 0
    self.tuck = 0
    self.trail = {}
    owner.baseSpeed = WALK_SPEED
    self.look = dm.atan2(owner.vel.y, owner.vel.x)
end
function TurtleAbility.prototype.prePhysics(self, _dt)
    if not self.inShell then
        return
    end
    local o = self.owner
    if not o.movable or o.attachedTo then
        return
    end
    local speed = dm.hypot(o.vel.x, o.vel.y)
    if speed < 1 then
        return
    end
    local target = o.baseSpeed * o.speedFactor
    o.vel.x = o.vel.x / speed * target
    o.vel.y = o.vel.y / speed * target
end
function TurtleAbility.prototype.update(self, dt)
    local o = self.owner
    local now = self.world.time
    if self.inShell then
        self.shellLeft = self.shellLeft - dt
        if self.shellLeft <= 0 then
            self:popOut()
        end
    else
        self.shellCooldown = math.max(0, self.shellCooldown - dt)
        if self.shellCooldown <= 0 and self.hurt >= ____exports.SHELL_TRIGGER and self.world.combatActive then
            self:withdraw()
        end
    end
    if not self.inShell then
        self:updateBite(dt)
    end
    self.tuck = clamp(self.tuck + (self.inShell and dt or -dt) / TUCK_TIME, 0, 1)
    local speed = dm.hypot(o.vel.x, o.vel.y)
    if self.inShell then
        self.spin = self.spin + SHELL_SPIN * dt
    else
        if speed > 1 then
            self.look = lerpAngle(
                self.look,
                dm.atan2(o.vel.y, o.vel.x),
                damp(6, dt)
            )
        end
        self.paddle = self.paddle + dt * (4 + speed * 0.012)
    end
    if not self.world.headless then
        if self.inShell then
            local ____self_trail_0 = self.trail
            ____self_trail_0[#____self_trail_0 + 1] = {x = o.pos.x, y = o.pos.y, t = now}
        end
        while #self.trail > 0 and now - self.trail[1].t > AFTERIMAGE_SPAN do
            table.remove(self.trail, 1)
        end
    end
end
function TurtleAbility.prototype.onOwnerDamaged(self, amount, _opts)
    local o = self.owner
    if o.hp <= 0 then
        if self.inShell then
            self.shellLeft = 0
            o.invulnerable = false
        end
        return
    end
    if self.inShell or self.shellCooldown > 0 then
        return
    end
    self.hurt = self.hurt + amount
    if self.hurt >= ____exports.SHELL_TRIGGER then
        self:withdraw()
    end
end
function TurtleAbility.prototype.onBallContact(self, c)
    if not self.inShell or c.other ~= self.enemy then
        return
    end
    local w = self.world
    if not w.combatActive or self.owner.disarmed then
        return
    end
    if w.time - self.lastShellHit < ____exports.SHELL_HIT_COOLDOWN then
        return
    end
    local dealt = w:damage(c.other, ____exports.SHELL_DAMAGE, {
        kind = "turtleShell",
        source = self.owner,
        at = c.point,
        knock = {x = c.normal.x * SHELL_KNOCK, y = c.normal.y * SHELL_KNOCK},
        shake = 4
    })
    if dealt > 0 then
        self.lastShellHit = w.time
    end
end
function TurtleAbility.prototype.onWallBounce(self, e)
    if not self.inShell then
        return
    end
    self:aimAtEnemy()
    self.world.effects:burst(
        e.point,
        {
            count = 8,
            color = {"#ffffff", "#d9f99d", "#86efac"},
            shape = "spark",
            direction = dm.atan2(e.normal.y, e.normal.x),
            spread = 1.2,
            speed = {140, 340},
            size = {1.5, 3},
            life = {0.12, 0.26},
            drag = 5
        }
    )
    self.world:sound("clack", 0.35, 0.7)
end
function TurtleAbility.prototype.withdraw(self)
    local o = self.owner
    self.shellLeft = ____exports.SHELL_TIME
    self.hurt = 0
    self.bite = "idle"
    self.biteT = 0
    o.invulnerable = true
    o.baseSpeed = SHELL_SPEED
    self:aimAtEnemy()
    self.world:sound("clack", 0.8, 0.55)
    self.world:sound("whoosh", 0.5, 0.8)
    self.world.effects:burst(o.pos, {
        count = 14,
        color = {"#6fcf7a", "#3f8f4a", "#d9f99d", "#ffffff"},
        shape = "shard",
        speed = {80, 240},
        size = {2, 4.5},
        life = {0.25, 0.5},
        jitter = o.radius * 0.5
    })
end
function TurtleAbility.prototype.aimAtEnemy(self)
    local o = self.owner
    local e = self.enemy
    if not o.movable or o.attachedTo or not e.alive then
        return
    end
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local d = dm.hypot(dx, dy)
    if d < 0.000001 then
        return
    end
    local speed = o.baseSpeed * o.speedFactor
    o.vel.x = dx / d * speed
    o.vel.y = dy / d * speed
end
function TurtleAbility.prototype.popOut(self)
    local o = self.owner
    self.shellLeft = 0
    self.shellCooldown = ____exports.SHELL_COOLDOWN
    self.hurt = 0
    o.invulnerable = false
    o.baseSpeed = WALK_SPEED
    self.biteCooldown = math.min(self.biteCooldown, 0.3)
    self.world:sound("place", 0.5, 1.4)
    self.world.effects:burst(o.pos, {
        count = 10,
        color = {SKIN, "#ffffff"},
        speed = {60, 180},
        size = {1.5, 3.5},
        life = {0.2, 0.4},
        jitter = o.radius * 0.6
    })
end
function TurtleAbility.prototype.updateBite(self, dt)
    local o = self.owner
    local e = self.enemy
    local toEnemy = dm.atan2(e.pos.y - o.pos.y, e.pos.x - o.pos.x)
    repeat
        local ____switch37 = self.bite
        local ____cond37 = ____switch37 == "idle"
        if ____cond37 then
            do
                if self.world.combatActive then
                    self.biteCooldown = math.max(0, self.biteCooldown - dt)
                end
                if self.biteCooldown > 0 or o.disarmed or not e.alive or not self.world.combatActive then
                    return
                end
                local gap = dm.hypot(e.pos.x - o.pos.x, e.pos.y - o.pos.y) - o.radius - e.radius
                if gap > NECK_REACH then
                    return
                end
                self.bite = "extend"
                self.biteT = 0
                self.biteAim = toEnemy
                self.biteHit = false
                self.world:sound("whoosh", 0.3, 1.8)
                return
            end
        end
        ____cond37 = ____cond37 or ____switch37 == "extend"
        if ____cond37 then
            do
                self.biteT = self.biteT + dt
                self.biteAim = lerpAngle(
                    self.biteAim,
                    toEnemy,
                    damp(10, dt)
                )
                if self.biteT >= BITE_EXTEND then
                    self:closeJaws()
                end
                return
            end
        end
        ____cond37 = ____cond37 or ____switch37 == "retract"
        if ____cond37 then
            self.biteT = self.biteT + dt
            if self.biteT >= BITE_RETRACT then
                self.bite = "idle"
                self.biteT = 0
            end
            return
        end
    until true
end
function TurtleAbility.prototype.closeJaws(self)
    local o = self.owner
    local e = self.enemy
    self.bite = "retract"
    self.biteT = 0
    self.biteCooldown = ____exports.BITE_COOLDOWN
    if not e.alive or not self.world.combatActive then
        return
    end
    local dx = e.pos.x - o.pos.x
    local dy = e.pos.y - o.pos.y
    local d = dm.hypot(dx, dy)
    local gap = d - o.radius - e.radius
    if gap > NECK_REACH + BITE_SLACK then
        return
    end
    if math.abs(angleDiff(
        self.biteAim,
        dm.atan2(dy, dx)
    )) > BITE_CONE then
        return
    end
    local nx = d > 0.000001 and dx / d or 1
    local ny = d > 0.000001 and dy / d or 0
    local at = {x = e.pos.x - nx * e.radius, y = e.pos.y - ny * e.radius}
    local dealt = self.world:damage(e, ____exports.BITE_DAMAGE, {
        kind = "turtleShell",
        source = o,
        at = at,
        knock = {x = nx * BITE_KNOCK, y = ny * BITE_KNOCK},
        shake = 2
    })
    if dealt > 0 then
        self.biteHit = true
        self.world:sound("bite", 0.6, 1.2)
        self.world.effects:burst(at, {
            count = 8,
            color = {"#dc2626", "#f87171", "#ffffff"},
            speed = {60, 200},
            size = {1.5, 3.5},
            life = {0.2, 0.45},
            gravity = 120
        })
    end
end
function TurtleAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or #self.trail < 2 then
        return
    end
    local now = self.world.time
    local o = self.owner
    ctx:save()
    do
        local i = 0
        while i < #self.trail do
            local p = self.trail[i + 1]
            local k = 1 - (now - p.t) / AFTERIMAGE_SPAN
            ctx.globalAlpha = fade * 0.28 * k
            ctx.fillStyle = o.color
            ctx:beginPath()
            ctx:arc(
                p.x,
                p.y,
                o.radius * (0.75 + 0.25 * k),
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 3
        end
    end
    ctx:restore()
end
function TurtleAbility.prototype.renderUnderBall(self, ctx)
    local o = self.owner
    local out = 1 - self.tuck
    if out <= 0 then
        return
    end
    local r = o.radius * o.drawScale
    local neck = self.neckOut
    local headAngle = neck > 0 and self.biteAim or self.look
    local jaw = self.bite == "extend" and 0.55 * neck or (self.bite == "retract" and (self.biteHit and 0 or 0.35 * neck) or 0.08)
    drawTurtleLimbs(
        ctx,
        o.pos.x,
        o.pos.y,
        r,
        self.look,
        self.paddle,
        out
    )
    drawTurtleHead(
        ctx,
        o.pos.x,
        o.pos.y,
        r,
        headAngle,
        out,
        neck * NECK_REACH * o.drawScale,
        jaw
    )
end
function TurtleAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local r = o.radius * o.drawScale
    local rot = (self.inShell or self.tuck > 0) and self.look + self.spin or self.look
    drawShellPattern(
        ctx,
        o.pos.x,
        o.pos.y,
        r,
        rot,
        self.tuck
    )
    if self.inShell then
        ctx:save()
        ctx.strokeStyle = "rgba(255,255,255,0.6)"
        ctx.lineWidth = 2
        ctx.lineCap = "round"
        do
            local i = 0
            while i < 3 do
                local a = self.spin * 1.3 + i * math.pi * 2 / 3
                ctx:beginPath()
                ctx:arc(
                    o.pos.x,
                    o.pos.y,
                    r * 0.8,
                    a,
                    a + 0.9
                )
                ctx:stroke()
                i = i + 1
            end
        end
        local pulse = 0.6 + 0.4 * dm.sin(self.world.time * 10)
        ctx.strokeStyle = ("rgba(191,219,254," .. tostring(0.55 + 0.35 * pulse)) .. ")"
        ctx.lineWidth = 2.5
        ctx.shadowColor = "#93c5fd"
        ctx.shadowBlur = 10
        ctx:beginPath()
        ctx:arc(
            o.pos.x,
            o.pos.y,
            r + 3,
            0,
            math.pi * 2
        )
        ctx:stroke()
        ctx:restore()
    end
end
__TS__SetDescriptor(
    TurtleAbility.prototype,
    "inShell",
    {get = function(self)
        return self.shellLeft > 0
    end},
    true
)
__TS__SetDescriptor(
    TurtleAbility.prototype,
    "neckOut",
    {get = function(self)
        if self.bite == "extend" then
            return clamp(self.biteT / BITE_EXTEND, 0, 1)
        end
        if self.bite == "retract" then
            return 1 - clamp(self.biteT / BITE_RETRACT, 0, 1)
        end
        return 0
    end},
    true
)
function ____exports.drawTurtlePortrait(ctx, cx, cy, r, color)
    local br = r * 0.95
    local x = cx - r * 0.25
    local y = cy + r * 0.2
    local look = -0.6
    drawTurtleLimbs(
        ctx,
        x,
        y,
        br,
        look,
        0.5,
        1
    )
    drawTurtleHead(
        ctx,
        x,
        y,
        br,
        look,
        1,
        br * 0.25,
        0.4
    )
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
    drawShellPattern(
        ctx,
        x,
        y,
        br,
        look,
        0
    )
end
____exports.turtleDef = {
    id = "turtle",
    nameEn = "TURTLE",
    ruleValues = {
        biteDamage = ____exports.BITE_DAMAGE,
        biteCooldown = ____exports.BITE_COOLDOWN,
        shellTrigger = ____exports.SHELL_TRIGGER,
        shellTime = ____exports.SHELL_TIME,
        shellSpeed = ____exports.SHELL_SPEED_X,
        shellDamage = ____exports.SHELL_DAMAGE,
        shellHitCooldown = ____exports.SHELL_HIT_COOLDOWN,
        shellCooldown = ____exports.SHELL_COOLDOWN
    },
    palette = {ball = "#3f8f4a", text = "#ffffff", accent = "#6fcf7a"},
    mirrorPalette = {ball = "#14532d", text = "#dcfce7", accent = "#86efac"},
    create = function(w, b) return __TS__New(____exports.TurtleAbility, w, b) end,
    drawPortrait = ____exports.drawTurtlePortrait
}
return ____exports
