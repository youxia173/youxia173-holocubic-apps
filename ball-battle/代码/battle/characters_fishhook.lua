-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
--- A J-shaped barbed fishhook: eye at the back, bend and point leading along +angle.
function ____exports.drawFishhook(ctx, x, y, angle, scale)
    if scale == nil then
        scale = 1
    end
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx:scale(scale, scale)
    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    local steel = ctx:createLinearGradient(-14, -6, 12, 10)
    steel:addColorStop(0, "#f4f4f5")
    steel:addColorStop(0.5, "#a1a1aa")
    steel:addColorStop(1, "#e4e4e7")
    local function path()
        ctx:beginPath()
        ctx:moveTo(-11, -3)
        ctx:lineTo(5, -3)
        ctx:arc(
            5,
            2.5,
            5.5,
            -math.pi / 2,
            math.pi / 2
        )
        ctx:lineTo(-1, 8)
    end
    ctx.strokeStyle = "#3f3f46"
    ctx.lineWidth = 4
    path()
    ctx:stroke()
    ctx.strokeStyle = steel
    ctx.lineWidth = 2.4
    path()
    ctx:stroke()
    ctx.fillStyle = "#d4d4d8"
    ctx.strokeStyle = "#3f3f46"
    ctx.lineWidth = 0.9
    ctx:beginPath()
    ctx:moveTo(-3.5, 8)
    ctx:lineTo(1.5, 4.6)
    ctx:lineTo(0.6, 8.6)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx.strokeStyle = "#a1a1aa"
    ctx.lineWidth = 1.8
    ctx:beginPath()
    ctx:arc(
        -13.5,
        -3,
        2.6,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
--- Hit radius of the hook itself.
local HOOK_RADIUS = 11
local HOOK_SCALE = 1.6
local HOOK_SPEED = 520
--- How fast a catch is reeled back along the line.
local REEL_SPEED = 300
____exports.REEL_TICK = 0.13
____exports.REEL_DAMAGE = 1
--- Time spent moving between reeling a catch in and casting again.
____exports.RECAST_DELAY = 5
--- Speed (× the enemy's base speed) the catch is flung away with once it reaches the angler.
local FLING = 1.3
--- Root applied to the catch while reeled, refreshed every step (so it lapses on its own if the angler dies).
local HOLD_ROOT = 0.2
local LINE_COLOR = "rgba(226,232,240,0.75)"
--- 鱼钩 — plants itself (stops moving, but can still be pushed or grabbed) and casts a hook on a fishing line. The hook flies like
-- a bullet and bounces off the walls at their mirror angle; the line is
-- pinned at every bounce, so it leaves the hook's whole path on the field.
-- The hook keeps bouncing until it snags the enemy, which is then reeled back
-- along the entire line to the angler, 1 damage per tick, and flung away.
____exports.FishhookAbility = __TS__Class()
local FishhookAbility = ____exports.FishhookAbility
FishhookAbility.name = "FishhookAbility"
__TS__ClassExtends(FishhookAbility, Ability)
function FishhookAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.state = "roaming"
    self.pos = {x = 0, y = 0}
    self.vel = {x = 0, y = 0}
    self.path = {}
    self.prey = nil
    self.tickTimer = 0
    self.recast = 0
    self.heading = 0
    self.cruiseSpeed = 0
end
function FishhookAbility.prototype.update(self, dt)
    if self.state == "casting" then
        self:fly(dt)
    elseif self.state == "reeling" then
        self:reel(dt)
    else
        self:roam(dt)
    end
end
function FishhookAbility.prototype.roam(self, dt)
    self.recast = math.max(0, self.recast - dt)
    local o = self.owner
    local e = self.enemy
    if self.recast > 0 or not self.world.combatActive or not e.alive or o.disarmed then
        return
    end
    if o.pinned or o.attachedTo or o.rooted then
        return
    end
    self:cast()
end
function FishhookAbility.prototype.cast(self)
    local o = self.owner
    local e = self.enemy
    self.heading = dm.atan2(o.vel.y, o.vel.x)
    self.cruiseSpeed = o.baseSpeed
    o.baseSpeed = 0
    o.vel = {x = 0, y = 0}
    local ax = e.pos.x + e.vel.x * 0.25 - o.pos.x
    local ay = e.pos.y + e.vel.y * 0.25 - o.pos.y
    local d = dm.hypot(ax, ay) or 1
    self.pos = {x = o.pos.x + ax / d * (o.radius + HOOK_RADIUS), y = o.pos.y + ay / d * (o.radius + HOOK_RADIUS)}
    self.vel = {x = ax / d * HOOK_SPEED, y = ay / d * HOOK_SPEED}
    self.path = {{x = o.pos.x, y = o.pos.y}}
    self.state = "casting"
    self.world:sound("whoosh", 0.6, 1.3)
end
function FishhookAbility.prototype.fly(self, dt)
    local ____self_pos_0, ____x_1 = self.pos, "x"
    ____self_pos_0[____x_1] = ____self_pos_0[____x_1] + self.vel.x * dt
    local ____self_pos_2, ____y_3 = self.pos, "y"
    ____self_pos_2[____y_3] = ____self_pos_2[____y_3] + self.vel.y * dt
    self:bounceWalls()
    self:tryCatch()
end
function FishhookAbility.prototype.bounceWalls(self)
    local s = self.world.size
    local r = HOOK_RADIUS
    local bounced = false
    if self.pos.x < r and self.vel.x < 0 then
        self.vel.x = -self.vel.x
        bounced = true
    elseif self.pos.x > s - r and self.vel.x > 0 then
        self.vel.x = -self.vel.x
        bounced = true
    end
    if self.pos.y < r and self.vel.y < 0 then
        self.vel.y = -self.vel.y
        bounced = true
    elseif self.pos.y > s - r and self.vel.y > 0 then
        self.vel.y = -self.vel.y
        bounced = true
    end
    if not bounced then
        return
    end
    self.pos.x = clamp(self.pos.x, r, s - r)
    self.pos.y = clamp(self.pos.y, r, s - r)
    local ____self_path_4 = self.path
    ____self_path_4[#____self_path_4 + 1] = {x = self.pos.x, y = self.pos.y}
    self.world.effects:burst(self.pos, {
        count = 4,
        color = {"#e2e8f0", "#ffffff"},
        shape = "spark",
        speed = {60, 180},
        size = {1.5, 2.5},
        life = {0.1, 0.25}
    })
    self.world:sound("clack", 0.25, 1.6)
end
function FishhookAbility.prototype.tryCatch(self)
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    local reach = e.radius + HOOK_RADIUS
    local dx = e.pos.x - self.pos.x
    local dy = e.pos.y - self.pos.y
    if dx * dx + dy * dy >= reach * reach then
        return
    end
    local free = not e.pinned and not e.attachedTo
    local dealt = free and self.world:damage(e, ____exports.REEL_DAMAGE, {kind = "fishhook", source = self.owner, at = {x = self.pos.x, y = self.pos.y}}) or 0
    if dealt == 0 or not e.alive then
        self:glance(e)
        return
    end
    e:applyRoot(HOLD_ROOT)
    e.vel = {x = 0, y = 0}
    e.attachedTo = self.owner
    self.prey = e
    self.tickTimer = ____exports.REEL_TICK
    self.state = "reeling"
    self.world:sound("hook", 0.7, 1.2)
end
function FishhookAbility.prototype.glance(self, e)
    local dx = self.pos.x - e.pos.x
    local dy = self.pos.y - e.pos.y
    local d = dm.hypot(dx, dy) or 1
    local nx = dx / d
    local ny = dy / d
    local vn = self.vel.x * nx + self.vel.y * ny
    if vn < 0 then
        local ____self_vel_5, ____x_6 = self.vel, "x"
        ____self_vel_5[____x_6] = ____self_vel_5[____x_6] - 2 * vn * nx
        local ____self_vel_7, ____y_8 = self.vel, "y"
        ____self_vel_7[____y_8] = ____self_vel_7[____y_8] - 2 * vn * ny
    end
    self.pos = {x = e.pos.x + nx * (e.radius + HOOK_RADIUS), y = e.pos.y + ny * (e.radius + HOOK_RADIUS)}
end
function FishhookAbility.prototype.holdValid(self, prey)
    return prey.alive and self.world.combatActive and prey.attachedTo == self.owner and not prey.pinned
end
function FishhookAbility.prototype.reel(self, dt)
    local e = self.prey
    if not self:holdValid(e) then
        self:finish(false)
        return
    end
    e:applyRoot(HOLD_ROOT)
    e.vel = {x = 0, y = 0}
    local o = self.owner
    local s = self.world.size
    local step = REEL_SPEED * dt
    while step > 0 and #self.path > 0 do
        local pin = self.path[#self.path]
        local target = #self.path > 1 and ({
            x = clamp(pin.x, e.radius, s - e.radius),
            y = clamp(pin.y, e.radius, s - e.radius)
        }) or o.pos
        local dx = target.x - e.pos.x
        local dy = target.y - e.pos.y
        local d = dm.hypot(dx, dy)
        if #self.path == 1 then
            local move = math.min(
                step,
                math.max(0, d - (o.radius + e.radius))
            )
            local ____e_pos_9, ____x_10 = e.pos, "x"
            ____e_pos_9[____x_10] = ____e_pos_9[____x_10] + dx / (d or 1) * move
            local ____e_pos_11, ____y_12 = e.pos, "y"
            ____e_pos_11[____y_12] = ____e_pos_11[____y_12] + dy / (d or 1) * move
            break
        end
        if d <= step then
            e.pos.x = target.x
            e.pos.y = target.y
            step = step - d
            table.remove(self.path)
        else
            local ____e_pos_13, ____x_14 = e.pos, "x"
            ____e_pos_13[____x_14] = ____e_pos_13[____x_14] + dx / d * step
            local ____e_pos_15, ____y_16 = e.pos, "y"
            ____e_pos_15[____y_16] = ____e_pos_15[____y_16] + dy / d * step
            step = 0
        end
    end
    self.tickTimer = self.tickTimer - dt
    if self.tickTimer <= 0 then
        self.tickTimer = self.tickTimer + ____exports.REEL_TICK
        self.world:damage(
            e,
            ____exports.REEL_DAMAGE,
            {
                kind = "fishhook",
                source = o,
                at = self:hookPoint()
            }
        )
        if not e.alive then
            self:finish(false)
            return
        end
    end
    if #self.path == 1 and dm.hypot(o.pos.x - e.pos.x, o.pos.y - e.pos.y) <= o.radius + e.radius + 1 then
        self:finish(true)
    end
end
function FishhookAbility.prototype.finish(self, fling)
    local o = self.owner
    local e = self.prey
    self.prey = nil
    self.path = {}
    self.state = "roaming"
    self.recast = ____exports.RECAST_DELAY
    if o.baseSpeed == 0 then
        o.baseSpeed = self.cruiseSpeed
    end
    if o.alive and o.movable and not o.attachedTo then
        o.vel = {
            x = dm.cos(self.heading) * o.baseSpeed,
            y = dm.sin(self.heading) * o.baseSpeed
        }
    end
    if not e then
        return
    end
    if e.attachedTo == o then
        e.attachedTo = nil
    end
    if not e.alive then
        return
    end
    e:endRoot()
    if fling then
        local dx = e.pos.x - o.pos.x
        local dy = e.pos.y - o.pos.y
        local d = dm.hypot(dx, dy) or 1
        e.vel = {x = dx / d * e.baseSpeed * FLING, y = dy / d * e.baseSpeed * FLING}
        self.world.effects:burst(
            self:hookPoint(e),
            {
                count = 8,
                color = {"#e2e8f0", "#ffffff"},
                shape = "spark",
                speed = {80, 220},
                size = {1.5, 3},
                life = {0.15, 0.35},
                direction = dm.atan2(dy, dx),
                spread = 0.7
            }
        )
        self.world:sound("whoosh", 0.5, 0.9)
    end
end
function FishhookAbility.prototype.hookPoint(self, prey)
    if prey == nil then
        prey = self.prey
    end
    local a = self.hookAngle
    if prey then
        return {
            x = prey.pos.x + dm.cos(a) * prey.radius * 0.75,
            y = prey.pos.y + dm.sin(a) * prey.radius * 0.75
        }
    end
    if self.state == "casting" then
        return self.pos
    end
    local o = self.owner
    return {
        x = o.pos.x + dm.cos(a) * (o.radius + 4),
        y = o.pos.y + dm.sin(a) * (o.radius + 4)
    }
end
function FishhookAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 or self.state == "roaming" or #self.path == 0 then
        return
    end
    local o = self.owner
    local ____end = self.lineEnd
    ctx:save()
    ctx.globalAlpha = fade
    ctx.strokeStyle = LINE_COLOR
    ctx.lineWidth = 1.4
    ctx.lineJoin = "round"
    ctx:beginPath()
    ctx:moveTo(o.pos.x, o.pos.y)
    do
        local i = 1
        while i < #self.path do
            ctx:lineTo(self.path[i + 1].x, self.path[i + 1].y)
            i = i + 1
        end
    end
    ctx:lineTo(____end.x, ____end.y)
    ctx:stroke()
    ctx.fillStyle = "#e2e8f0"
    do
        local i = 1
        while i < #self.path do
            ctx:beginPath()
            ctx:arc(
                self.path[i + 1].x,
                self.path[i + 1].y,
                2.6,
                0,
                math.pi * 2
            )
            ctx:fill()
            i = i + 1
        end
    end
    ctx:restore()
end
function FishhookAbility.prototype.renderFront(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local p = self:hookPoint()
    ctx:save()
    ctx.globalAlpha = fade
    ____exports.drawFishhook(
        ctx,
        p.x,
        p.y,
        self.hookAngle,
        self.state == "roaming" and HOOK_SCALE * 0.8 or HOOK_SCALE
    )
    ctx:restore()
end
__TS__SetDescriptor(
    FishhookAbility.prototype,
    "lineEnd",
    {get = function(self)
        return self.prey and self.prey.pos or self.pos
    end},
    true
)
__TS__SetDescriptor(
    FishhookAbility.prototype,
    "hookAngle",
    {get = function(self)
        if self.state == "casting" then
            return dm.atan2(self.vel.y, self.vel.x)
        end
        if self.state == "reeling" and self.prey then
            local next = #self.path > 1 and self.path[#self.path] or self.owner.pos
            return dm.atan2(next.y - self.prey.pos.y, next.x - self.prey.pos.x)
        end
        return dm.atan2(self.owner.vel.y, self.owner.vel.x)
    end},
    true
)
function ____exports.drawFishhookPortrait(ctx, cx, cy, r, color)
    local k = r / 34
    local pin = {x = cx + r * 1.7, y = cy - r * 2.1}
    local hook = {x = cx + r * 2.25, y = cy + r * 0.9}
    local angle = dm.atan2(hook.y - pin.y, hook.x - pin.x)
    ctx.strokeStyle = LINE_COLOR
    ctx.lineWidth = 1.6 * k
    ctx:beginPath()
    ctx:moveTo(cx, cy)
    ctx:lineTo(pin.x, pin.y)
    ctx:lineTo(
        hook.x - dm.cos(angle) * 14 * HOOK_SCALE * k,
        hook.y - dm.sin(angle) * 14 * HOOK_SCALE * k
    )
    ctx:stroke()
    ctx.fillStyle = "#e2e8f0"
    ctx:beginPath()
    ctx:arc(
        pin.x,
        pin.y,
        3 * k,
        0,
        math.pi * 2
    )
    ctx:fill()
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
    ____exports.drawFishhook(
        ctx,
        hook.x,
        hook.y,
        angle,
        HOOK_SCALE * k
    )
end
____exports.fishhookDef = {
    id = "fishhook",
    nameEn = "FISHHOOK",
    ruleValues = {reelTick = ____exports.REEL_TICK, reelDamage = ____exports.REEL_DAMAGE, recastDelay = ____exports.RECAST_DELAY},
    palette = {ball = "#11a89a", text = "#ffffff", accent = "#2dd4bf"},
    mirrorPalette = {ball = "#115e59", text = "#ccfbf1", accent = "#5eead4"},
    create = function(w, b) return __TS__New(____exports.FishhookAbility, w, b) end,
    drawPortrait = ____exports.drawFishhookPortrait
}
return ____exports
