-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__New = ____lualib.__TS__New
local __TS__ArraySetLength = ____lualib.__TS__ArraySetLength
local ____exports = {}
local dm = require("core.dmath")
local ____rng = require("core.rng")
local Rng = ____rng.Rng
local MAX_PARTICLES = 900
local MAX_TEXTS = 80
--- Purely cosmetic particles and floating numbers. Uses its own RNG so that
-- toggling effects (e.g. in headless simulations) never changes outcomes.
____exports.Effects = __TS__Class()
local Effects = ____exports.Effects
Effects.name = "Effects"
function Effects.prototype.____constructor(self, seed)
    self.enabled = true
    self.particles = {}
    self.texts = {}
    self.rng = __TS__New(Rng, seed ~ 1540483477)
end
function Effects.prototype.burst(self, at, o)
    if not self.enabled then
        return
    end
    local r = self.rng
    do
        local i = 0
        while i < o.count do
            if #self.particles >= MAX_PARTICLES then
                table.remove(self.particles, 1)
            end
            local dir = o.direction == nil and r:range(0, math.pi * 2) or o.direction + r:range(-(o.spread or math.pi), o.spread or math.pi)
            local speed = r:range(o.speed[1], o.speed[2])
            local life = r:range(o.life[1], o.life[2])
            local color = type(o.color) == "string" and o.color or r:pick(o.color)
            local j = o.jitter or 0
            local ____self_particles_14 = self.particles
            local ____temp_1 = at.x + r:range(-j, j)
            local ____temp_2 = at.y + r:range(-j, j)
            local ____temp_3 = dm.cos(dir) * speed
            local ____temp_4 = dm.sin(dir) * speed
            local ____life_5 = life
            local ____temp_6 = r:range(o.size[1], o.size[2])
            local ____temp_7 = o.endScale or 0.2
            local ____color_8 = color
            local ____temp_9 = o.shape or "dot"
            local ____temp_10 = o.drag or 3
            local ____temp_11 = o.gravity or 0
            local ____temp_12 = r:range(0, math.pi * 2)
            local ____temp_13 = r:range(-8, 8)
            local ____o_front_0 = o.front
            if ____o_front_0 == nil then
                ____o_front_0 = true
            end
            ____self_particles_14[#____self_particles_14 + 1] = {
                x = ____temp_1,
                y = ____temp_2,
                vx = ____temp_3,
                vy = ____temp_4,
                life = ____life_5,
                maxLife = life,
                size = ____temp_6,
                endScale = ____temp_7,
                color = ____color_8,
                shape = ____temp_9,
                drag = ____temp_10,
                gravity = ____temp_11,
                rotation = ____temp_12,
                spin = ____temp_13,
                front = ____o_front_0
            }
            i = i + 1
        end
    end
end
function Effects.prototype.text(self, text, at, color, size)
    if size == nil then
        size = 26
    end
    if not self.enabled then
        return
    end
    if #self.texts >= MAX_TEXTS then
        table.remove(self.texts, 1)
    end
    local y = at.y
    for ____, t in ipairs(self.texts) do
        if t.maxLife - t.life < 0.25 and math.abs(t.x - at.x) < 50 and math.abs(t.y - y) < size * 0.8 then
            y = t.y - size * 0.8
        end
    end
    local life = 0.95
    local ____self_texts_15 = self.texts
    ____self_texts_15[#____self_texts_15 + 1] = {
        text = text,
        x = at.x + self.rng:range(-14, 14),
        y = y,
        vy = -38,
        life = life,
        maxLife = life,
        color = color,
        size = size
    }
end
function Effects.prototype.random(self)
    return self.rng:next()
end
function Effects.prototype.update(self, dt)
    local ps = self.particles
    local w = 0
    do
        local i = 0
        while i < #ps do
            do
                local p = ps[i + 1]
                p.life = p.life - dt
                if p.life <= 0 then
                    goto __continue17
                end
                local k = dm.exp(-p.drag * dt)
                p.vx = p.vx * k
                p.vy = p.vy * k + p.gravity * dt
                p.x = p.x + p.vx * dt
                p.y = p.y + p.vy * dt
                p.rotation = p.rotation + p.spin * dt
                local ____w_16 = w
                w = ____w_16 + 1
                ps[____w_16 + 1] = p
            end
            ::__continue17::
            i = i + 1
        end
    end
    __TS__ArraySetLength(ps, w)
    local ts = self.texts
    w = 0
    do
        local i = 0
        while i < #ts do
            do
                local t = ts[i + 1]
                t.life = t.life - dt
                if t.life <= 0 then
                    goto __continue20
                end
                t.y = t.y + t.vy * dt
                t.vy = t.vy * dm.exp(-2.5 * dt)
                local ____w_17 = w
                w = ____w_17 + 1
                ts[____w_17 + 1] = t
            end
            ::__continue20::
            i = i + 1
        end
    end
    __TS__ArraySetLength(ts, w)
end
return ____exports
