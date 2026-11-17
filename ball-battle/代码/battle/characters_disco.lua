-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayFrom = ____lualib.__TS__ArrayFrom
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__ParseInt = ____lualib.__TS__ParseInt
local __TS__ArrayEntries = ____lualib.__TS__ArrayEntries
local __TS__Iterator = ____lualib.__TS__Iterator
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local circleOverlapsRect, hexToRgb, mix, rainbowAt, drawFloor, drawGlint, drawNote, CELL_FLASH, CELL_COLORS, RAINBOW
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local closestPointOnSegment = ____geometry.closestPointOnSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local distSq = ____vec.distSq
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____constants = require("engine.constants")
local BALL_RADIUS = ____constants.BALL_RADIUS
local ____draw = require("render.draw")
local PIXEL_FONT = ____draw.PIXEL_FONT
local roundRectPath = ____draw.roundRectPath
function circleOverlapsRect(c, r, x, y, w, h)
    local dx = c.x - clamp(c.x, x, x + w)
    local dy = c.y - clamp(c.y, y, y + h)
    return dx * dx + dy * dy < r * r
end
function hexToRgb(hex)
    local n = __TS__ParseInt(
        string.sub(hex, 2),
        16
    )
    return {(n) >> 16 & 255, (n) >> 8 & 255, n & 255}
end
function mix(a, b, t)
    local ca = hexToRgb(a)
    local cb = hexToRgb(b)
    local function ch(i)
        return math.floor(ca[i + 1] + (cb[i + 1] - ca[i + 1]) * t + 0.5)
    end
    return ((((("rgb(" .. tostring(ch(0))) .. ",") .. tostring(ch(1))) .. ",") .. tostring(ch(2))) .. ")"
end
function rainbowAt(phase)
    local n = #RAINBOW
    local p = (phase % 1 + 1) % 1 * n
    local i = math.floor(p)
    return mix(RAINBOW[i + 1], RAINBOW[(i + 1) % n + 1], p - i)
end
--- A glowing rainbow light bar whose front end is at `tip`.
function ____exports.drawBar(ctx, tip, angle, length, thickness, color)
    local h = thickness / 2
    ctx:save()
    ctx:translate(tip.x, tip.y)
    ctx:rotate(angle)
    ctx.shadowColor = color
    ctx.shadowBlur = 12
    ctx.fillStyle = color
    roundRectPath(
        ctx,
        -length,
        -h,
        length,
        thickness,
        h
    )
    ctx:fill()
    ctx.shadowBlur = 0
    ctx.fillStyle = "rgba(255,255,255,0.22)"
    roundRectPath(
        ctx,
        -length + h * 0.5,
        -h * 0.45,
        length - h,
        h * 0.9,
        h * 0.45
    )
    ctx:fill()
    ctx.strokeStyle = "rgba(255,255,255,0.9)"
    ctx.lineWidth = 1.6
    ctx:setLineDash({5, 4})
    ctx:beginPath()
    ctx:moveTo(-length + h, 0)
    ctx:lineTo(-h, 0)
    ctx:stroke()
    ctx:setLineDash({})
    ctx.shadowColor = "#ffffff"
    ctx.shadowBlur = 8
    ctx.fillStyle = "#ffffff"
    ctx:beginPath()
    ctx:arc(
        -h * 0.6,
        0,
        h * 0.62,
        0,
        math.pi * 2
    )
    ctx:fill()
    ctx:restore()
end
function drawFloor(ctx, f, cell, now, alpha)
    if alpha <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = alpha
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx.font = (("700 " .. tostring(math.floor(cell * 0.3 + 0.5))) .. "px ") .. PIXEL_FONT
    do
        local i = 0
        while i < #f.numbers do
            local x = i % ____exports.FLOOR_GRID * cell
            local y = math.floor(i / ____exports.FLOOR_GRID) * cell
            local base = CELL_COLORS[f.numbers[i + 1]]
            local light = mix(base, "#ffffff", 0.45)
            ctx.fillStyle = base
            ctx:fillRect(x, y, cell, cell)
            local inset = 6
            ctx.shadowColor = light
            ctx.shadowBlur = 12
            ctx.strokeStyle = light
            ctx.lineWidth = 2
            ctx:strokeRect(x + inset, y + inset, cell - inset * 2, cell - inset * 2)
            ctx.shadowBlur = 0
            ctx.strokeStyle = "rgba(0,0,0,0.45)"
            ctx.lineWidth = 2
            ctx:strokeRect(x, y, cell, cell)
            local flash = 1 - (now - f.flashAt[i + 1]) / CELL_FLASH
            if flash > 0 then
                ctx.fillStyle = ("rgba(235,250,255," .. tostring(0.8 * flash)) .. ")"
                ctx:fillRect(x, y, cell, cell)
            end
            local label = tostring(f.numbers[i + 1])
            ctx.fillStyle = "rgba(0,0,0,0.6)"
            ctx:fillText(label, x + cell / 2 + 4, y + cell / 2 + 5)
            ctx.fillStyle = "#ffffff"
            ctx:fillText(label, x + cell / 2, y + cell / 2 + 1)
            i = i + 1
        end
    end
    ctx:restore()
end
function drawGlint(ctx, x, y, size, color)
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:moveTo(x, y - size)
    ctx:quadraticCurveTo(x, y, x + size, y)
    ctx:quadraticCurveTo(x, y, x, y + size)
    ctx:quadraticCurveTo(x, y, x - size, y)
    ctx:quadraticCurveTo(x, y, x, y - size)
    ctx:fill()
end
--- Facets of a spinning mirror ball on top of the ball body, with twinkling glints.
function ____exports.drawMirrorBall(ctx, cx, cy, r, time)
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
    local shade = ctx:createRadialGradient(
        cx - r * 0.4,
        cy - r * 0.45,
        r * 0.1,
        cx,
        cy,
        r * 1.05
    )
    shade:addColorStop(0, "rgba(255,255,255,0.22)")
    shade:addColorStop(0.6, "rgba(255,255,255,0)")
    shade:addColorStop(1, "rgba(0,20,40,0.35)")
    ctx.fillStyle = shade
    ctx:fillRect(cx - r, cy - r, r * 2, r * 2)
    ctx.strokeStyle = "rgba(190,240,250,0.38)"
    ctx.lineWidth = 1
    ctx:beginPath()
    do
        local k = -3
        while k <= 3 do
            local phi = k * math.pi / 8
            local y = cy + r * dm.sin(phi)
            local hw = r * dm.cos(phi)
            ctx:moveTo(cx - hw, y)
            ctx:lineTo(cx + hw, y)
            k = k + 1
        end
    end
    ctx:stroke()
    local meridians = 14
    local spin = time * 0.7
    ctx:beginPath()
    do
        local k = 0
        while k < meridians do
            do
                local lon = spin + k * math.pi * 2 / meridians
                if dm.cos(lon) <= 0 then
                    goto __continue83
                end
                local rx = r * math.abs(dm.sin(lon))
                if rx < 0.5 then
                    ctx:moveTo(cx, cy - r)
                    ctx:lineTo(cx, cy + r)
                    goto __continue83
                end
                local right = dm.sin(lon) > 0
                ctx:moveTo(cx, cy - r)
                ctx:ellipse(
                    cx,
                    cy,
                    rx,
                    r,
                    0,
                    -math.pi / 2,
                    math.pi / 2,
                    not right
                )
            end
            ::__continue83::
            k = k + 1
        end
    end
    ctx:stroke()
    local spots = {
        {-0.42, -0.48, 0},
        {0.3, -0.62, 1.7},
        {-0.62, 0.12, 3.1},
        {0.5, 0.28, 4.4},
        {-0.1, 0.6, 5.6}
    }
    for ____, ____value in ipairs(spots) do
        local dx = ____value[1]
        local dy = ____value[2]
        local ph = ____value[3]
        do
            local tw = dm.sin(time * 4.2 + ph)
            if tw <= 0.1 then
                goto __continue86
            end
            ctx.globalAlpha = tw
            drawGlint(
                ctx,
                cx + dx * r,
                cy + dy * r,
                r * 0.17 * (0.6 + 0.4 * tw),
                "#ffffff"
            )
        end
        ::__continue86::
    end
    ctx:restore()
    ctx:save()
    ctx.strokeStyle = "rgba(225,250,255,0.85)"
    ctx.lineWidth = 1.5
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r - 0.75,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
function drawNote(ctx, x, y, s, tilt, color, double)
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(tilt)
    ctx:scale(s, s)
    ctx.fillStyle = color
    ctx.strokeStyle = color
    ctx.lineWidth = 1.8
    local heads = double and ({-4, 4}) or ({0})
    for ____, hx in ipairs(heads) do
        ctx:beginPath()
        ctx:ellipse(
            hx - 2.2,
            6,
            3.4,
            2.5,
            -0.4,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:beginPath()
        ctx:moveTo(hx + 0.9, 6)
        ctx:lineTo(hx + 0.9, -7)
        ctx:stroke()
    end
    ctx.lineWidth = 2.4
    ctx:beginPath()
    if double then
        ctx:moveTo(-3.1, -7)
        ctx:lineTo(4.9, -8.5)
    else
        ctx:moveTo(0.9, -7)
        ctx:quadraticCurveTo(5.5, -4, 4.5, 1)
    end
    ctx:stroke()
    ctx:restore()
end
local FIRST_BURST = 1.2
--- Time between bar bursts (s).
____exports.BURST_INTERVAL = 4
--- The ball glows this long before every burst / floor (s).
local TELEGRAPH_TIME = 0.5
____exports.BAR_COUNT = 5
local BAR_SPEED = 600
local BAR_LENGTH = BALL_RADIUS * 2.4
local BAR_THICKNESS = BALL_RADIUS * 0.35
--- Bar reach added to the enemy's radius.
local BAR_REACH = BALL_RADIUS * 0.45
____exports.BAR_DAMAGE = 2
--- Damage-over-time applied by bars and floor cells.
____exports.DOT_TICKS = 2
____exports.DOT_DAMAGE = 1
____exports.DOT_INTERVAL = 0.55
local FIRST_FLOOR = 4
--- Time between dance-floor events (s).
____exports.FLOOR_INTERVAL = 10.5
____exports.FLOOR_GRID = 3
____exports.FLOOR_MIN = 1
____exports.FLOOR_MAX = 5
local FLOOR_FADE_IN = 0.25
local FLOOR_HOLD = 1.9
local FLOOR_FADE_OUT = 0.4
local FLOOR_LIFETIME = FLOOR_FADE_IN + FLOOR_HOLD + FLOOR_FADE_OUT
--- Cells start reacting this long after the fade-in begins (s).
local FLOOR_ARM_DELAY = 0.2
--- Minimum gap between two triggers of the same cell (s).
local CELL_COOLDOWN = 0.3
CELL_FLASH = 0.3
CELL_COLORS = {
    "#592583",
    "#0d2e86",
    "#006688",
    "#006423",
    "#857318",
    "#8f460f",
    "#921812"
}
RAINBOW = {
    "#ff3b3b",
    "#ff9a1f",
    "#ffe14a",
    "#3ee07a",
    "#22d3ee",
    "#3b82f6",
    "#a855f7"
}
local HALO_COLOR = "200,240,255"
local MAX_NOTES = 40
--- 迪斯科 — Disco Ball: a spinning mirror ball. Every few seconds it flares up
-- and fires a ring of ten rainbow light bars that sting and leave a short
-- damage-over-time. Every 8.4 s the whole arena turns into a numbered 3×3
-- dance floor: each cell the enemy steps onto hits it for that cell's number.
____exports.DiscoAbility = __TS__Class()
local DiscoAbility = ____exports.DiscoAbility
DiscoAbility.name = "DiscoAbility"
__TS__ClassExtends(DiscoAbility, Ability)
function DiscoAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.burstTimer = FIRST_BURST
    self.floorTimer = FIRST_FLOOR
    self.bars = {}
    self.floor = nil
    self.dotTicks = 0
    self.dotTimer = 0
    self.notes = {}
end
function DiscoAbility.prototype.update(self, dt)
    if self.world.combatActive and not self.owner.disarmed then
        self.burstTimer = self.burstTimer - dt
        if self.burstTimer <= 0 then
            self.burstTimer = self.burstTimer + ____exports.BURST_INTERVAL
            self:burst()
        end
        self.floorTimer = self.floorTimer - dt
        if self.floorTimer <= 0 then
            self.floorTimer = self.floorTimer + ____exports.FLOOR_INTERVAL
            self:startFloor()
            self:burst()
        end
    end
    self:updateBars(dt)
    self:updateFloor(dt)
    self:updateDot(dt)
    self:updateNotes(dt)
end
function DiscoAbility.prototype.burst(self)
    local o = self.owner
    local offset = self.world.rng:range(0, math.pi * 2 / ____exports.BAR_COUNT)
    do
        local k = 0
        while k < ____exports.BAR_COUNT do
            local a = offset + k * math.pi * 2 / ____exports.BAR_COUNT
            local dir = {
                x = dm.cos(a),
                y = dm.sin(a)
            }
            local ____self_bars_0 = self.bars
            ____self_bars_0[#____self_bars_0 + 1] = {tip = {x = o.pos.x + dir.x * o.radius, y = o.pos.y + dir.y * o.radius}, dir = dir, hit = false, hue = k / ____exports.BAR_COUNT}
            k = k + 1
        end
    end
    self.world:sound("laser", 0.45, 1.4)
    self:confetti(o.pos)
end
function DiscoAbility.prototype.updateBars(self, dt)
    local s = self.world.size
    local e = self.enemy
    local live = e.alive and self.world.combatActive
    local reach = e.radius + BAR_REACH
    local kept = {}
    for ____, b in ipairs(self.bars) do
        do
            local ____b_tip_1, ____x_2 = b.tip, "x"
            ____b_tip_1[____x_2] = ____b_tip_1[____x_2] + b.dir.x * BAR_SPEED * dt
            local ____b_tip_3, ____y_4 = b.tip, "y"
            ____b_tip_3[____y_4] = ____b_tip_3[____y_4] + b.dir.y * BAR_SPEED * dt
            if b.tip.x < 0 or b.tip.x > s or b.tip.y < 0 or b.tip.y > s then
                local at = {
                    x = clamp(b.tip.x, 0, s),
                    y = clamp(b.tip.y, 0, s)
                }
                self.world.effects:burst(at, {
                    count = 3,
                    color = RAINBOW,
                    shape = "spark",
                    speed = {40, 140},
                    size = {1.5, 3},
                    life = {0.12, 0.25}
                })
                goto __continue10
            end
            kept[#kept + 1] = b
            if b.hit or not live then
                goto __continue10
            end
            local tail = {x = b.tip.x - b.dir.x * BAR_LENGTH, y = b.tip.y - b.dir.y * BAR_LENGTH}
            local p = closestPointOnSegment(e.pos, tail, b.tip)
            if distSq(p, e.pos) >= reach * reach then
                goto __continue10
            end
            b.hit = true
            local dealt = self.world:damage(e, ____exports.BAR_DAMAGE, {kind = "disco", source = self.owner, at = p})
            if dealt > 0 then
                self:applyDot()
            end
        end
        ::__continue10::
    end
    self.bars = kept
end
function DiscoAbility.prototype.applyDot(self)
    if self.dotTicks <= 0 then
        self.dotTimer = ____exports.DOT_INTERVAL
    end
    self.dotTicks = ____exports.DOT_TICKS
end
function DiscoAbility.prototype.updateDot(self, dt)
    if self.dotTicks <= 0 then
        return
    end
    local e = self.enemy
    if not e.alive then
        self.dotTicks = 0
        return
    end
    self.dotTimer = self.dotTimer - dt
    if self.dotTimer > 0 then
        return
    end
    self.dotTimer = self.dotTimer + ____exports.DOT_INTERVAL
    self.dotTicks = self.dotTicks - 1
    self.world:damage(e, ____exports.DOT_DAMAGE, {kind = "disco", source = self.owner, at = e.pos})
end
function DiscoAbility.prototype.startFloor(self)
    local n = ____exports.FLOOR_GRID * ____exports.FLOOR_GRID
    local rng = self.world.rng
    self.floor = {
        age = 0,
        numbers = __TS__ArrayFrom(
            {length = n},
            function() return rng:int(____exports.FLOOR_MIN, ____exports.FLOOR_MAX) end
        ),
        inside = __TS__ArrayFrom(
            {length = n},
            function() return false end
        ),
        lastTrigger = __TS__ArrayFrom(
            {length = n},
            function() return -math.huge end
        ),
        flashAt = __TS__ArrayFrom(
            {length = n},
            function() return -math.huge end
        )
    }
end
function DiscoAbility.prototype.updateFloor(self, dt)
    local f = self.floor
    if not f then
        return
    end
    f.age = f.age + dt
    if f.age >= FLOOR_LIFETIME then
        self.floor = nil
        return
    end
    if f.age < FLOOR_ARM_DELAY then
        return
    end
    local e = self.enemy
    local now = self.world.time
    local c = self.cellSize
    do
        local i = 0
        while i < #f.numbers do
            local cx = i % ____exports.FLOOR_GRID * c
            local cy = math.floor(i / ____exports.FLOOR_GRID) * c
            local over = e.alive and circleOverlapsRect(
                e.pos,
                e.radius,
                cx,
                cy,
                c,
                c
            )
            if over and not f.inside[i + 1] and now - f.lastTrigger[i + 1] >= CELL_COOLDOWN and self.world.combatActive then
                f.lastTrigger[i + 1] = now
                f.flashAt[i + 1] = now
                self:triggerCell(
                    e,
                    f.numbers[i + 1],
                    cx,
                    cy,
                    c
                )
            end
            f.inside[i + 1] = over
            i = i + 1
        end
    end
end
function DiscoAbility.prototype.triggerCell(self, e, value, x, y, size)
    local at = {
        x = clamp(e.pos.x, x, x + size),
        y = clamp(e.pos.y, y, y + size)
    }
    local dealt = self.world:damage(e, value, {kind = "disco", source = self.owner, at = at, shake = value >= 5 and 3 or 1})
    if dealt > 0 then
        self:applyDot()
    end
end
function DiscoAbility.prototype.floorAlpha(self, f)
    if f.age < FLOOR_FADE_IN then
        return f.age / FLOOR_FADE_IN
    end
    local out = f.age - FLOOR_FADE_IN - FLOOR_HOLD
    return out > 0 and clamp(1 - out / FLOOR_FADE_OUT, 0, 1) or 1
end
function DiscoAbility.prototype.confetti(self, at)
    local fx = self.world.effects
    fx:burst(at, {
        count = 22,
        color = RAINBOW,
        shape = "shard",
        speed = {90, 300},
        size = {2.5, 5},
        life = {0.5, 1},
        drag = 2.6,
        gravity = 120
    })
    if self.world.headless then
        return
    end
    do
        local i = 0
        while i < 4 do
            if #self.notes >= MAX_NOTES then
                table.remove(self.notes, 1)
            end
            local a = fx:random() * math.pi * 2
            local sp = 50 + fx:random() * 70
            local life = 0.8 + fx:random() * 0.5
            local ____self_notes_5 = self.notes
            ____self_notes_5[#____self_notes_5 + 1] = {
                pos = {
                    x = at.x + dm.cos(a) * self.owner.radius * 0.8,
                    y = at.y + dm.sin(a) * self.owner.radius * 0.8
                },
                vel = {
                    x = dm.cos(a) * sp,
                    y = dm.sin(a) * sp - 40
                },
                life = life,
                maxLife = life,
                color = RAINBOW[math.floor(fx:random() * #RAINBOW) + 1],
                tilt = (fx:random() - 0.5) * 0.6,
                double = fx:random() < 0.5
            }
            i = i + 1
        end
    end
end
function DiscoAbility.prototype.updateNotes(self, dt)
    if #self.notes == 0 then
        return
    end
    for ____, n in ipairs(self.notes) do
        n.life = n.life - dt
        local ____n_pos_6, ____x_7 = n.pos, "x"
        ____n_pos_6[____x_7] = ____n_pos_6[____x_7] + n.vel.x * dt
        local ____n_pos_8, ____y_9 = n.pos, "y"
        ____n_pos_8[____y_9] = ____n_pos_8[____y_9] + n.vel.y * dt
        local ____n_vel_10, ____x_11 = n.vel, "x"
        ____n_vel_10[____x_11] = ____n_vel_10[____x_11] * dm.exp(-1.5 * dt)
        n.vel.y = n.vel.y * dm.exp(-1.5 * dt) - 30 * dt
    end
    self.notes = __TS__ArrayFilter(
        self.notes,
        function(____, n) return n.life > 0 end
    )
end
local beamColors = {0xff5949,0xffa431,0xffe65a,0x47e790,0x35d9ee,0x6495ff,0xc370ff}
function DiscoAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade < 0.1 then return end
    local now, f = self.world.time, self.floor
    if f and self:floorAlpha(f) * fade >= 0.1 then
        local size, columns = self.cellSize, ____exports.FLOOR_GRID
        for i, number in ipairs(f.numbers) do
            local x = (i-1) % columns * size
            local y = math.floor((i-1) / columns) * size
            local flash = now - f.flashAt[i] < CELL_FLASH
            ctx.fillStyle = flash and "#d5effd" or CELL_COLORS[number]
            ctx:fillRect(x+2, y+2, size-4, size-4)
            ctx.fillStyle = flash and "#192432" or "#ffffff"
            ctx:fillText(tostring(number), x+size*0.5, y+size*0.5)
        end
    end
    for _, bar in ipairs(self.bars) do
        local col = beamColors[math.floor((bar.hue+now*1.6)%1 * #beamColors)+1]
        local x, y = bar.tip.x, bar.tip.y
        ctx:segment(x-bar.dir.x*BAR_LENGTH, y-bar.dir.y*BAR_LENGTH, x, y, col, 3)
        ctx:disc(x, y, BAR_THICKNESS*0.3, 0xffffff)
    end
end
function DiscoAbility.prototype.renderUnderBall(self, ctx)
    local u = self.telegraph
    if u <= 0 then return end
    local o = self.owner
    local r = o.radius * (1.6 + 0.35 * u)
    -- A single expanding halo shows the impending attack.
    ctx.strokeStyle = "#b5f2ff"
    ctx.lineWidth = 4
    ctx:beginPath();ctx:arc(o.pos.x,o.pos.y,r,0,math.pi*2);ctx:stroke()
end
function DiscoAbility.prototype.renderOverBall(self, ctx)
    local o = self.owner
    local x, y, r = o.pos.x, o.pos.y, o.radius * o.drawScale
    local phase = self.world.time * 4
    for row=-1,1 do
        local sweep = dm.sin(phase+row*0.8)*r*0.48
        local yy = y+row*r*0.48
        ctx:segment(x+sweep-r*0.22,yy,x+sweep+r*0.22,yy,
            row==0 and 0xf1ffff or 0xa9d7ef,2)
    end
end
function DiscoAbility.prototype.renderFront(self, ctx)
    if self.presence < 0.1 then return end
    local e, t = self.enemy, self.world.time
    if self.dotTicks > 0 and e.alive then
        local dx, dy = dm.cos(t*3)*e.radius*1.15, dm.sin(t*3)*e.radius*1.15
        ctx:disc(e.pos.x+dx,e.pos.y+dy,4,0x6fe6ff)
        ctx:disc(e.pos.x-dx,e.pos.y-dy,4,0xfc8aeb)
    end
    for _, note in ipairs(self.notes) do
        if note.life >= note.maxLife*0.04 then
            local x, y = note.pos.x, note.pos.y
            ctx.fillStyle = note.color
            ctx:fillRect(x-3,y,7,5)
            ctx:fillRect(x+2,y-7,3,9)
        end
    end
end
__TS__SetDescriptor(
    DiscoAbility.prototype,
    "cellSize",
    {get = function(self)
        return self.world.size / ____exports.FLOOR_GRID
    end},
    true
)
__TS__SetDescriptor(
    DiscoAbility.prototype,
    "telegraph",
    {get = function(self)
        if not self.world.combatActive or self.owner.disarmed then
            return 0
        end
        local t = math.min(self.burstTimer, self.floorTimer)
        return t < TELEGRAPH_TIME and 1 - t / TELEGRAPH_TIME or 0
    end},
    true
)
function ____exports.drawDiscoPortrait(ctx, cx, cy, r, color)
    local angles = {
        -2.6,
        -1.75,
        -0.55,
        0.35,
        1.3,
        2.25
    }
    for ____, ____value in __TS__Iterator(__TS__ArrayEntries(angles)) do
        local i = ____value[1]
        local a = ____value[2]
        local d = r * (1.55 + 0.35 * (i % 2))
        ____exports.drawBar(
            ctx,
            {
                x = cx + dm.cos(a) * (d + r * 0.6),
                y = cy + dm.sin(a) * (d + r * 0.6)
            },
            a,
            r * 1.15,
            r * 0.3,
            RAINBOW[i % #RAINBOW + 1]
        )
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy,
        r * 0.9,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawMirrorBall(
        ctx,
        cx,
        cy,
        r * 0.9,
        0.35
    )
    drawNote(
        ctx,
        cx + r * 1.35,
        cy - r * 1.55,
        r / 24,
        0.2,
        "#ffe14a",
        false
    )
    drawNote(
        ctx,
        cx - r * 1.5,
        cy + r * 1.45,
        r / 26,
        -0.25,
        "#22d3ee",
        true
    )
end
____exports.discoDef = {
    id = "disco",
    nameEn = "DISCO BALL",
    ruleValues = {
        burstInterval = ____exports.BURST_INTERVAL,
        barCount = ____exports.BAR_COUNT,
        barDamage = ____exports.BAR_DAMAGE,
        dotInterval = ____exports.DOT_INTERVAL,
        dotDamage = ____exports.DOT_DAMAGE,
        dotTicks = ____exports.DOT_TICKS,
        floorInterval = ____exports.FLOOR_INTERVAL,
        floorGrid = ____exports.FLOOR_GRID,
        floorMin = ____exports.FLOOR_MIN,
        floorMax = ____exports.FLOOR_MAX
    },
    palette = {ball = "#2a8fb0", text = "#ffffff", accent = "#90e0e8"},
    mirrorPalette = {ball = "#6d4bb0", text = "#f3e8ff", accent = "#c4b5fd"},
    create = function(w, b) return __TS__New(____exports.DiscoAbility, w, b) end,
    drawPortrait = ____exports.drawDiscoPortrait
}
return ____exports
