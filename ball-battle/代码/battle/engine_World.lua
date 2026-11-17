-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__New = ____lualib.__TS__New
local __TS__ArrayIncludes = ____lualib.__TS__ArrayIncludes
local __TS__MathSign = ____lualib.__TS__MathSign
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local ____exports = {}
local dm = require("core.dmath")
local ____rng = require("core.rng")
local Rng = ____rng.Rng
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local damp = ____vec.damp
local fromAngle = ____vec.fromAngle
local len = ____vec.len
local ____Ball = require("engine.Ball")
local Ball = ____Ball.Ball
local ____constants = require("engine.constants")
local ARENA_SIZE = ____constants.ARENA_SIZE
local COUNTDOWN_DURATION = ____constants.COUNTDOWN_DURATION
local ENDING_DURATION = ____constants.ENDING_DURATION
local OVERTIME_START = ____constants.OVERTIME_START
local OVERTIME_TICK = ____constants.OVERTIME_TICK
local SPEED_RECOVERY = ____constants.SPEED_RECOVERY
local ____effects = require("engine.effects")
local Effects = ____effects.Effects
local function emptyStats()
    return {damageDealt = 0, healing = 0, hits = 0, biggestHit = 0}
end
--- Minimum fraction of speed on each axis, so balls never get stuck bouncing in a straight line.
local MIN_AXIS_RATIO = 0.22
____exports.World = __TS__Class()
local World = ____exports.World
World.name = "World"
function World.prototype.____constructor(self, opts)
    self.size = ARENA_SIZE
    self.stats = {
        emptyStats(),
        emptyStats()
    }
    self.time = 0
    self.fightTime = 0
    self.phase = "countdown"
    self.winner = nil
    self.shake = 0
    self.overtime = false
    self.events = {}
    self.countdown = COUNTDOWN_DURATION
    self.endingTimer = 0
    self.overtimeTimer = 0
    self.deferKills = false
    self.pendingKills = {}
    self.damageCarry = {0, 0}
    self.seed = opts.seed
    self.rng = __TS__New(Rng, opts.seed)
    local ____opts_headless_0 = opts.headless
    if ____opts_headless_0 == nil then
        ____opts_headless_0 = false
    end
    self.headless = ____opts_headless_0
    self.effects = __TS__New(Effects, opts.seed)
    self.effects.enabled = not self.headless
    local s = self.size
    local function makeBall(team, setup)
        local quadrant = self.rng:int(0, 3)
        local angle = quadrant * (math.pi / 2) + self.rng:range(0.35, math.pi / 2 - 0.35)
        return __TS__New(
            Ball,
            {
                id = team + 1,
                team = team,
                charId = setup.charId,
                color = setup.color,
                textColor = setup.textColor,
                pos = {x = team == 0 and s * 0.25 or s * 0.75, y = s * 0.5},
                vel = fromAngle(angle, 1)
            }
        )
    end
    local b0 = makeBall(0, opts.fighters[1])
    local b1 = makeBall(1, opts.fighters[2])
    for ____, b in ipairs({b0, b1}) do
        b.vel = fromAngle(
            dm.atan2(b.vel.y, b.vel.x),
            b.baseSpeed
        )
    end
    self.balls = {b0, b1}
    self.abilities = {
        opts.fighters[1].createAbility(self, b0),
        opts.fighters[2].createAbility(self, b1)
    }
end
function World.prototype.opponentOf(self, ball)
    return self.balls[(ball.team == 0 and 1 or 0) + 1]
end
function World.prototype.abilityOf(self, ball)
    return self.abilities[ball.team + 1]
end
function World.prototype.drainEvents(self)
    local e = self.events
    self.events = {}
    return e
end
function World.prototype.sound(self, sound, volume, pitch)
    if volume == nil then
        volume = 1
    end
    if pitch == nil then
        pitch = 1
    end
    if self.headless then
        return
    end
    local ____self_events_1 = self.events
    ____self_events_1[#____self_events_1 + 1] = {type = "sound", sound = sound, volume = volume, pitch = pitch}
end
function World.prototype.addShake(self, amount)
    self.shake = math.min(14, self.shake + amount)
end
function World.prototype.damage(self, target, amount, opts)
    if not target.alive or not self.combatActive then
        return 0
    end
    if target.invulnerable and opts.kind ~= "overtime" then
        self.effects:burst(opts.at or target.pos, {
            count = 4,
            color = {"#bfdbfe", "#ffffff"},
            shape = "spark",
            speed = {80, 200},
            size = {1.5, 3},
            life = {0.15, 0.3}
        })
        return 0
    end
    local dmg = self:scaledDamage(amount, opts.source)
    target.hp = target.hp - dmg
    target.flash = math.max(target.flash, opts.kind == "poison" and 0.06 or 0.12)
    local ____opts_source_3
    if opts.source then
        ____opts_source_3 = opts.source.team
    else
        local ____temp_2
        if opts.noCredit or opts.kind == "overtime" then
            ____temp_2 = nil
        else
            ____temp_2 = target.team == 0 and 1 or 0
        end
        ____opts_source_3 = ____temp_2
    end
    local attackerTeam = ____opts_source_3
    if attackerTeam ~= nil then
        local st = self.stats[attackerTeam + 1]
        st.damageDealt = st.damageDealt + dmg
        st.hits = st.hits + 1
        st.biggestHit = math.max(st.biggestHit, dmg)
    end
    if opts.knock and target.movable then
        local ____target_vel_4, ____x_5 = target.vel, "x"
        ____target_vel_4[____x_5] = ____target_vel_4[____x_5] + opts.knock.x
        local ____target_vel_6, ____y_7 = target.vel, "y"
        ____target_vel_6[____y_7] = ____target_vel_6[____y_7] + opts.knock.y
    end
    if opts.shake then
        self:addShake(opts.shake)
    end
    if self.reportHit then
        self.reportHit(
            target,
            math.min(
                dmg,
                math.max(0, target.hp + dmg)
            )
        )
    end
    self:abilityOf(target):onOwnerDamaged(dmg, opts)
    if target.hp <= 0 then
        if not self.deferKills then
            self:kill(target)
        elseif not __TS__ArrayIncludes(self.pendingKills, target) then
            local ____self_pendingKills_8 = self.pendingKills
            ____self_pendingKills_8[#____self_pendingKills_8 + 1] = target
        end
    end
    return dmg
end
function World.prototype.scaledDamage(self, amount, source)
    local scale = source and self:abilityOf(source).outgoingDamageScale or 1
    if not source or scale == 1 then
        return math.max(
            1,
            math.floor(amount + 0.5)
        )
    end
    local raw = amount * scale + self.damageCarry[source.team + 1]
    local dmg = math.max(
        1,
        math.floor(raw + 0.5)
    )
    self.damageCarry[source.team + 1] = raw - dmg
    return dmg
end
function World.prototype.heal(self, target, amount)
    if not target.alive or not self.combatActive then
        return
    end
    local value = math.floor(amount + 0.5)
    target.hp = target.hp + value
    local ____self_stats_index_9, ____healing_10 = self.stats[target.team + 1], "healing"
    ____self_stats_index_9[____healing_10] = ____self_stats_index_9[____healing_10] + value
    local e = self.effects
    e:text(
        "+" .. tostring(value),
        {x = target.pos.x - 18, y = target.pos.y - target.radius - 14},
        "#4ade80"
    )
end
function World.prototype.step(self, dt)
    self.time = self.time + dt
    if not self.headless then self.effects:update(dt) end
    self.shake = math.max(0, self.shake - self.shake * 9 * dt - 2 * dt)
    for ____, b in ipairs(self.balls) do
        b.flash = math.max(0, b.flash - dt)
    end
    if self.phase == "finished" then
        return
    end
    if self.phase == "countdown" then
        self.countdown = self.countdown - dt
        if self.countdown <= 0 then
            self.phase = "fight"
            self:sound("start")
        end
        return
    end
    if self.phase == "fight" then
        self.fightTime = self.fightTime + dt
    end
    local a0, a1 = table.unpack(self.abilities, 1, 2)
    if a0.owner.alive then
        a0:prePhysics(dt)
    end
    if a1.owner.alive then
        a1:prePhysics(dt)
    end
    self:integrate(dt)
    self:collideWalls()
    self:collideBalls()
    if a0.owner.alive then
        a0:update(dt)
    end
    if a1.owner.alive then
        a1:update(dt)
    end
    self:updateStatuses(dt)
    self:updateOvertime(dt)
    if self.phase == "ending" then
        self.endingTimer = self.endingTimer - dt
        if self.endingTimer <= 0 then
            self.phase = "finished"
            local ____self_events_11 = self.events
            ____self_events_11[#____self_events_11 + 1] = {type = "finished", winner = self.winner}
            self:sound("win")
        end
    end
end
local lastDt, speedBlend, axisBlend
function World.prototype.integrate(self, dt)
    if dt ~= lastDt then
        lastDt, speedBlend, axisBlend = dt, damp(SPEED_RECOVERY, dt), damp(3, dt)
    end
    local k = speedBlend
    for ____, b in ipairs(self.balls) do
        do
            if not b.alive or not b.movable then
                goto __continue41
            end
            local target = b.baseSpeed * b.speedFactor
            local speed = len(b.vel)
            if speed < 0.001 then
                if target < 0.001 then
                    goto __continue41
                end
                b.vel = fromAngle(
                    self.rng:range(0, math.pi * 2),
                    target
                )
                speed = target
            end
            local newSpeed = speed + (target - speed) * k
            local vx = b.vel.x / speed * newSpeed
            local vy = b.vel.y / speed * newSpeed
            local minAxis = newSpeed * MIN_AXIS_RATIO
            if math.abs(vx) < minAxis then
                vx = vx + __TS__MathSign(vx or 1) * (minAxis - math.abs(vx)) * axisBlend
            end
            if math.abs(vy) < minAxis then
                vy = vy + __TS__MathSign(vy or 1) * (minAxis - math.abs(vy)) * axisBlend
            end
            b.vel.x = vx
            b.vel.y = vy
            local ____b_pos_12, ____x_13 = b.pos, "x"
            ____b_pos_12[____x_13] = ____b_pos_12[____x_13] + vx * dt
            local ____b_pos_14, ____y_15 = b.pos, "y"
            ____b_pos_14[____y_15] = ____b_pos_14[____y_15] + vy * dt
        end
        ::__continue41::
    end
end
local function bounce(self, b, wall, point, normal, impactSpeed)
    if not b.movable then
        return
    end
    local e = {
        ball = b,
        wall = wall,
        point = point,
        normal = normal,
        impactSpeed = impactSpeed
    }
    self:abilityOf(b):onWallBounce(e)
    self:sound(
        "bounce",
        clamp(impactSpeed / 600, 0.15, 0.6)
    )
end
function World.prototype.collideWalls(self)
    local s = self.size
    for ____, b in ipairs(self.balls) do
        do
            if not b.alive then
                goto __continue49
            end
            local r = b.radius
            if b.pos.x < r then
                b.pos.x = r
                if b.vel.x < 0 then
                    local imp = -b.vel.x
                    b.vel.x = imp
                    bounce(self, b, "left", {x = 0, y = b.pos.y}, {x = 1, y = 0}, imp)
                end
            elseif b.pos.x > s - r then
                b.pos.x = s - r
                if b.vel.x > 0 then
                    local imp = b.vel.x
                    b.vel.x = -imp
                    bounce(self, b, "right", {x = s, y = b.pos.y}, {x = -1, y = 0}, imp)
                end
            end
            if b.pos.y < r then
                b.pos.y = r
                if b.vel.y < 0 then
                    local imp = -b.vel.y
                    b.vel.y = imp
                    bounce(self, b, "top", {x = b.pos.x, y = 0}, {x = 0, y = 1}, imp)
                end
            elseif b.pos.y > s - r then
                b.pos.y = s - r
                if b.vel.y > 0 then
                    local imp = b.vel.y
                    b.vel.y = -imp
                    bounce(self, b, "bottom", {x = b.pos.x, y = s}, {x = 0, y = -1}, imp)
                end
            end
        end
        ::__continue49::
    end
end
function World.prototype.collideBalls(self)
    local a, b = table.unpack(self.balls, 1, 2)
    if not a.alive or not b.alive then
        return
    end
    if a.attachedTo == b or b.attachedTo == a then
        return
    end
    local aa = self:abilityOf(a)
    local ab = self:abilityOf(b)
    if not aa:collidesWith(b) or not ab:collidesWith(a) then
        return
    end
    local dx = b.pos.x - a.pos.x
    local dy = b.pos.y - a.pos.y
    local minD = a.radius + b.radius
    local d2 = dx * dx + dy * dy
    if d2 >= minD * minD then
        return
    end
    local d = math.sqrt(d2) or 0.000001
    local nx = dx / d
    local ny = dy / d
    local invA = a.movable and 1 / a.mass or 0
    local invB = b.movable and 1 / b.mass or 0
    local invSum = invA + invB
    if invSum == 0 then
        return
    end
    local overlap = minD - d
    local ____a_pos_16, ____x_17 = a.pos, "x"
    ____a_pos_16[____x_17] = ____a_pos_16[____x_17] - nx * overlap * (invA / invSum)
    local ____a_pos_18, ____y_19 = a.pos, "y"
    ____a_pos_18[____y_19] = ____a_pos_18[____y_19] - ny * overlap * (invA / invSum)
    local ____b_pos_20, ____x_21 = b.pos, "x"
    ____b_pos_20[____x_21] = ____b_pos_20[____x_21] + nx * overlap * (invB / invSum)
    local ____b_pos_22, ____y_23 = b.pos, "y"
    ____b_pos_22[____y_23] = ____b_pos_22[____y_23] + ny * overlap * (invB / invSum)
    local rel = (b.vel.x - a.vel.x) * nx + (b.vel.y - a.vel.y) * ny
    local closing = math.max(0, -rel)
    if rel < 0 then
        local j = -2 * rel / invSum
        local ____a_vel_24, ____x_25 = a.vel, "x"
        ____a_vel_24[____x_25] = ____a_vel_24[____x_25] - nx * j * invA
        local ____a_vel_26, ____y_27 = a.vel, "y"
        ____a_vel_26[____y_27] = ____a_vel_26[____y_27] - ny * j * invA
        local ____b_vel_28, ____x_29 = b.vel, "x"
        ____b_vel_28[____x_29] = ____b_vel_28[____x_29] + nx * j * invB
        local ____b_vel_30, ____y_31 = b.vel, "y"
        ____b_vel_30[____y_31] = ____b_vel_30[____y_31] + ny * j * invB
        self:sound(
            "clack",
            clamp(closing / 700, 0.2, 0.8)
        )
    end
    local point = {x = a.pos.x + nx * a.radius, y = a.pos.y + ny * a.radius}
    local ca = {other = b, point = point, normal = {x = nx, y = ny}, closingSpeed = closing}
    local cb = {other = a, point = point, normal = {x = -nx, y = -ny}, closingSpeed = closing}
    aa:onBallContact(ca)
    ab:onBallContact(cb)
end
function World.prototype.updateStatuses(self, dt)
    for ____, b in ipairs(self.balls) do
        do
            if not b.alive then
                goto __continue70
            end
            if b.slowTimer > 0 then
                b.slowTimer = math.max(0, b.slowTimer - dt)
            end
            b:tickRoot(dt)
            if b.disarmTimer > 0 then
                b.disarmTimer = math.max(0, b.disarmTimer - dt)
            end
            if #b.poison == 0 then
                goto __continue70
            end
            local expired = false
            for ____, p in ipairs(b.poison) do
                p.timer = p.timer - dt
                if p.timer <= 0 and b.alive then
                    p.timer = p.timer + 1
                    p.ticksLeft = p.ticksLeft - 1
                    if p.ticksLeft <= 0 then expired = true end
                    self:damage(b, 1, {kind = "poison", source = p.source or nil})
                end
            end
            if expired then
                for i = #b.poison, 1, -1 do
                    if b.poison[i].ticksLeft <= 0 then table.remove(b.poison, i) end
                end
            end
        end
        ::__continue70::
    end
end
function World.prototype.updateOvertime(self, dt)
    if self.phase ~= "fight" or self.fightTime < OVERTIME_START then
        return
    end
    if not self.overtime then
        self.overtime = true
        self:sound("trainHorn", 0.6, 0.7)
    end
    self.overtimeTimer = self.overtimeTimer - dt
    if self.overtimeTimer > 0 then
        return
    end
    self.overtimeTimer = self.overtimeTimer + OVERTIME_TICK
    local extra = math.floor((self.fightTime - OVERTIME_START) / 15)
    self.deferKills = true
    for ____, b in ipairs(self.balls) do
        self:damage(b, 1 + extra, {kind = "overtime"})
    end
    self.deferKills = false
    for ____, b in ipairs(self.pendingKills) do
        self:kill(b)
    end
    self.pendingKills = {}
end
function World.prototype.kill(self, ball)
    ball.hp = 0
    ball.alive = false
    ball.deathTime = self.time
    ball.pinned = false
    ball.attachedTo = nil
    for ____, other in ipairs(self.balls) do
        if other.attachedTo == ball then
            other.attachedTo = nil
        end
    end
    self.effects:burst(ball.pos, {
        count = 46,
        color = {ball.color, ball.color, "#ffffff"},
        speed = {120, 520},
        size = {3, 9},
        life = {0.5, 1.2},
        drag = 2.6
    })
    self.effects:burst(ball.pos, {
        count = 14,
        color = "#9ca3af",
        shape = "smoke",
        speed = {20, 120},
        size = {10, 22},
        life = {0.7, 1.4},
        endScale = 2.2,
        drag = 2
    })
    self.effects:burst(ball.pos, {
        count = 1,
        color = "#ffffff",
        shape = "ring",
        speed = {0, 0},
        size = {ball.radius, ball.radius},
        life = {0.5, 0.5},
        endScale = 4
    })
    self:addShake(12)
    self:sound("death")
    local ____self_events_32 = self.events
    ____self_events_32[#____self_events_32 + 1] = {type = "ko", loser = ball.team}
    if self.phase == "fight" then
        self.phase = "ending"
        self.endingTimer = ENDING_DURATION
    end
    local survivors = __TS__ArrayFilter(
        self.balls,
        function(____, b) return b.alive end
    )
    self.winner = #survivors == 1 and survivors[1].team or nil
end
__TS__SetDescriptor(
    World.prototype,
    "finished",
    {get = function(self)
        return self.phase == "finished"
    end},
    true
)
__TS__SetDescriptor(
    World.prototype,
    "combatActive",
    {get = function(self)
        return self.phase == "fight"
    end},
    true
)
return ____exports
