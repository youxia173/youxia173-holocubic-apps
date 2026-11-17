-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ArraySetLength = ____lualib.__TS__ArraySetLength
local __TS__ArrayPushArray = ____lualib.__TS__ArrayPushArray
local ____exports = {}
local dm = require("core.dmath")
local ____vec = require("core.vec")
local clamp = ____vec.clamp
--- Shared chase-and-stab behaviour for summoned minions.
____exports.Swarm = __TS__Class()
local Swarm = ____exports.Swarm
Swarm.name = "Swarm"
function Swarm.prototype.____constructor(self, config)
    self.minions = {}
    self.config = config
end
function Swarm.prototype.spawn(self, pos, radius, life, heading)
    local s = self.config.speed
    local ____self_minions_0 = self.minions
    ____self_minions_0[#____self_minions_0 + 1] = {
        pos = {x = pos.x, y = pos.y},
        vel = {
            x = dm.cos(heading) * s,
            y = dm.sin(heading) * s
        },
        radius = radius,
        life = life,
        maxLife = life,
        cooldown = self.config.spawnDelay,
        age = 0
    }
end
function Swarm.prototype.update(self, world, owner, target, dt)
    local c = self.config
    local size = world.size
    local kept = {}
    for ____, m in ipairs(self.minions) do
        do
            m.age = m.age + dt
            m.life = m.life - dt
            m.cooldown = math.max(0, m.cooldown - dt)
            if m.life <= 0 then
                goto __continue5
            end
            kept[#kept + 1] = m
            if m.age < c.spawnDelay then
                goto __continue5
            end
            if target.alive then
                local want = dm.atan2(target.pos.y - m.pos.y, target.pos.x - m.pos.x)
                local cur = dm.atan2(m.vel.y, m.vel.x)
                local diff = want - cur
                while diff > math.pi do
                    diff = diff - math.pi * 2
                end
                while diff < -math.pi do
                    diff = diff + math.pi * 2
                end
                local a = cur + clamp(diff, -c.turnRate * dt, c.turnRate * dt)
                m.vel = {
                    x = dm.cos(a) * c.speed,
                    y = dm.sin(a) * c.speed
                }
            end
            m.pos.x = clamp(m.pos.x + m.vel.x * dt, m.radius, size - m.radius)
            m.pos.y = clamp(m.pos.y + m.vel.y * dt, m.radius, size - m.radius)
            if not target.alive or not world.combatActive or m.cooldown > 0 then
                goto __continue5
            end
            local reach = target.radius + m.radius
            local dx = target.pos.x - m.pos.x
            local dy = target.pos.y - m.pos.y
            if dx * dx + dy * dy >= reach * reach then
                goto __continue5
            end
            m.cooldown = c.contactCooldown
            local d = dm.hypot(dx, dy) or 1
            local k = c.knock or 0
            world:damage(target, c.contactDamage, {kind = c.kind, source = owner, at = {x = m.pos.x + dx / d * m.radius, y = m.pos.y + dy / d * m.radius}, knock = k > 0 and ({x = dx / d * k, y = dy / d * k}) or nil})
            m.vel = {x = -dx / d * c.speed, y = -dy / d * c.speed}
        end
        ::__continue5::
    end
    __TS__ArraySetLength(self.minions, 0)
    __TS__ArrayPushArray(self.minions, kept)
end
return ____exports
