-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local drawGrid, GRID, NUMBER_SIZE
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____draw = require("render.draw")
local PIXEL_FONT = ____draw.PIXEL_FONT
function drawGrid(ctx, x, y, size, values, fontSize, lineWidth)
    if fontSize == nil then
        fontSize = NUMBER_SIZE
    end
    if lineWidth == nil then
        lineWidth = 2
    end
    local cell = size / GRID
    ctx:save()
    ctx.strokeStyle = "#2a60ff"
    ctx.lineWidth = lineWidth
    ctx.shadowColor = "#2a60ff"
    ctx.shadowBlur = 10
    ctx:beginPath()
    do
        local i = 0
        while i <= GRID do
            local p = clamp(i * cell, lineWidth / 2, size - lineWidth / 2)
            ctx:moveTo(x + p, y)
            ctx:lineTo(x + p, y + size)
            ctx:moveTo(x, y + p)
            ctx:lineTo(x + size, y + p)
            i = i + 1
        end
    end
    ctx:stroke()
    ctx.shadowBlur = 0
    ctx.globalAlpha = ctx.globalAlpha * 0.82
    ctx.fillStyle = "#6088d0"
    ctx.font = (("700 " .. tostring(fontSize)) .. "px ") .. PIXEL_FONT
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    do
        local row = 0
        while row < GRID do
            do
                local col = 0
                while col < GRID do
                    do
                        local v = values[row * GRID + col + 1]
                        if v == nil then
                            goto __continue32
                        end
                        ctx:fillText(
                            tostring(v),
                            x + (col + 0.5) * cell,
                            y + (row + 0.5) * cell + fontSize * 0.04
                        )
                    end
                    ::__continue32::
                    col = col + 1
                end
            end
            row = row + 1
        end
    end
    ctx:restore()
end
local FIRST_REVEAL = 2
--- Time between two grid reveals (s).
____exports.CYCLE_INTERVAL = 9.6
--- How long each grid stays on the arena (s).
____exports.GRID_DURATION = 4.7
local FADE_IN = 0.5
local FADE_OUT = 0.4
--- Strike times after the reveal (s).
local STRIKE_TIMES = {0.9, 2, 3.1}
____exports.STRIKES = #STRIKE_TIMES
GRID = 3
--- Most cells roll a small number…
____exports.SMALL_MIN = 1
____exports.SMALL_MAX = 9
--- …but a few always hold a big one.
____exports.BIG_CELLS = 2
____exports.BIG_MIN = 14
____exports.BIG_MAX = 26
local STRIKE_FLASH = 0.6
NUMBER_SIZE = 40
--- WDC — every few seconds lays a numbered 3×3 grid over the whole arena.
-- Three times during each grid it strikes the cell containing the midpoint
-- between itself and the enemy, dealing that cell's number to the enemy
-- wherever it is. Most numbers are small, but two cells always hide a big one.
____exports.WdcAbility = __TS__Class()
local WdcAbility = ____exports.WdcAbility
WdcAbility.name = "WdcAbility"
__TS__ClassExtends(WdcAbility, Ability)
function WdcAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.timer = FIRST_REVEAL
    self.gridAge = -1
    self.values = {}
    self.strikesDone = 0
    self.strikes = {}
end
function WdcAbility.prototype.update(self, dt)
    for ____, s in ipairs(self.strikes) do
        s.age = s.age + dt
    end
    self.strikes = __TS__ArrayFilter(
        self.strikes,
        function(____, s) return s.age < STRIKE_FLASH end
    )
    if self.gridAge >= 0 then
        self.gridAge = self.gridAge + dt
        while self.strikesDone < ____exports.STRIKES and self.gridAge >= STRIKE_TIMES[self.strikesDone + 1] do
            self.strikesDone = self.strikesDone + 1
            self:strike()
        end
        if self.gridAge >= ____exports.GRID_DURATION then
            self.gridAge = -1
        end
    end
    if not self.world.combatActive or self.owner.disarmed then
        return
    end
    self.timer = self.timer - dt
    if self.timer <= 0 then
        self.timer = self.timer + ____exports.CYCLE_INTERVAL
        self:reveal()
    end
end
function WdcAbility.prototype.midpoint(self)
    local a = self.owner.pos
    local b = self.enemy.pos
    return {x = (a.x + b.x) / 2, y = (a.y + b.y) / 2}
end
function WdcAbility.prototype.reveal(self)
    local rng = self.world.rng
    local vals = {}
    do
        local i = 0
        while i < GRID * GRID - ____exports.BIG_CELLS do
            vals[#vals + 1] = rng:int(____exports.SMALL_MIN, ____exports.SMALL_MAX)
            i = i + 1
        end
    end
    do
        local i = 0
        while i < ____exports.BIG_CELLS do
            vals[#vals + 1] = rng:int(____exports.BIG_MIN, ____exports.BIG_MAX)
            i = i + 1
        end
    end
    do
        local i = #vals - 1
        while i > 0 do
            local j = rng:int(0, i)
            local t = vals[i + 1]
            vals[i + 1] = vals[j + 1]
            vals[j + 1] = t
            i = i - 1
        end
    end
    self.values = vals
    self.gridAge = 0
    self.strikesDone = 0
    local m = self:midpoint()
    self.world.effects:burst(m, {
        count = 18,
        color = {"#2a60ff", "#60a5fa", "#ffffff"},
        speed = {60, 260},
        size = {1.5, 3.5},
        life = {0.3, 0.7}
    })
    self.world.effects:burst(m, {
        count = 8,
        color = "#ffffff",
        shape = "spark",
        speed = {160, 380},
        size = {1.5, 3},
        life = {0.2, 0.4}
    })
    self.world:sound("chess", 0.6, 1.2)
end
function WdcAbility.prototype.strike(self)
    local cell = self.world.size / GRID
    local m = self:midpoint()
    local col = clamp(
        math.floor(m.x / cell),
        0,
        GRID - 1
    )
    local row = clamp(
        math.floor(m.y / cell),
        0,
        GRID - 1
    )
    local ____self_strikes_0 = self.strikes
    ____self_strikes_0[#____self_strikes_0 + 1] = {col = col, row = row, age = 0}
    local dmg = self.values[row * GRID + col + 1]
    local e = self.enemy
    if not e.alive then
        return
    end
    self.world:damage(
        e,
        dmg,
        {
            kind = "wdc",
            source = self.owner,
            at = {x = e.pos.x, y = e.pos.y},
            shake = math.min(10, dmg / 3)
        }
    )
end
function WdcAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    local size = self.world.size
    local cell = size / GRID
    ctx:save()
    for ____, s in ipairs(self.strikes) do
        local u = 1 - s.age / STRIKE_FLASH
        ctx.globalAlpha = fade * u
        ctx.fillStyle = "rgba(10,32,120,0.55)"
        ctx:fillRect(s.col * cell, s.row * cell, cell, cell)
        ctx.strokeStyle = "#7da2ff"
        ctx.lineWidth = 3
        ctx.shadowColor = "#2a60ff"
        ctx.shadowBlur = 12
        ctx:strokeRect(s.col * cell + 1.5, s.row * cell + 1.5, cell - 3, cell - 3)
        ctx.shadowBlur = 0
    end
    if self.gridAge >= 0 then
        local t = self.gridAge
        local alpha = math.min(
            clamp(t / FADE_IN, 0, 1),
            clamp((____exports.GRID_DURATION - t) / FADE_OUT, 0, 1)
        )
        ctx.globalAlpha = fade * alpha
        drawGrid(
            ctx,
            0,
            0,
            size,
            self.values
        )
    end
    ctx:restore()
end
function ____exports.drawWdcPortrait(ctx, cx, cy, r, color)
    local size = r * 4.4
    local x0 = cx - size / 2
    local y0 = cy - size / 2
    local cell = size / GRID
    ctx.fillStyle = "rgba(10,32,120,0.55)"
    ctx:fillRect(x0 + cell * 2, y0 + cell * 2, cell, cell)
    drawGrid(
        ctx,
        x0,
        y0,
        size,
        {
            7,
            3,
            12,
            38,
            1,
            9,
            5,
            14,
            27
        },
        r * 0.5,
        1.5
    )
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        x0 + cell * 2.5,
        y0 + cell * 2.5,
        r * 0.62,
        0,
        math.pi * 2
    )
    ctx:fill()
end
____exports.wdcDef = {
    id = "wdc",
    nameEn = "WDC",
    ruleValues = {
        cycleInterval = ____exports.CYCLE_INTERVAL,
        gridDuration = ____exports.GRID_DURATION,
        smallMin = ____exports.SMALL_MIN,
        smallMax = ____exports.SMALL_MAX,
        bigCells = ____exports.BIG_CELLS,
        bigMin = ____exports.BIG_MIN,
        bigMax = ____exports.BIG_MAX,
        strikes = ____exports.STRIKES
    },
    palette = {ball = "#0048f8", text = "#ffffff", accent = "#3b6bff"},
    mirrorPalette = {ball = "#1e3a8a", text = "#dbeafe", accent = "#60a5fa"},
    create = function(w, b) return __TS__New(____exports.WdcAbility, w, b) end,
    drawPortrait = ____exports.drawWdcPortrait
}
return ____exports
