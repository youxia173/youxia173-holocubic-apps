-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__ArrayReverse = ____lualib.__TS__ArrayReverse
local __TS__ArrayPush = ____lualib.__TS__ArrayPush
local __TS__SetDescriptor = ____lualib.__TS__SetDescriptor
local __TS__New = ____lualib.__TS__New
local ____exports = {}
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local distanceToSegment = ____geometry.distanceToSegment
local ____vec = require("core.vec")
local clamp = ____vec.clamp
local cube = ____vec.cube
local dist = ____vec.dist
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____predict = require("engine.predict")
local predictPosition = ____predict.predictPosition
--- A flat gold piece standing with its base at (x, baseY), `h` tall.
function ____exports.drawChessPiece(ctx, piece, x, baseY, h)
    local w = h * 0.62
    ctx:save()
    ctx:translate(x, baseY)
    ctx.fillStyle = piece == "knight" and "#f8b040" or (piece == "rook" and "#e8b068" or "#ddb070")
    ctx.strokeStyle = "#7c4a12"
    ctx.lineWidth = 1.5
    ctx.lineJoin = "round"
    ctx:beginPath()
    ctx:moveTo(-w / 2, 0)
    ctx:lineTo(w / 2, 0)
    ctx:lineTo(w * 0.42, -h * 0.12)
    if piece == "rook" then
        ctx:lineTo(w * 0.3, -h * 0.2)
        ctx:lineTo(w * 0.3, -h * 0.72)
        ctx:lineTo(w * 0.42, -h * 0.78)
        ctx:lineTo(w * 0.42, -h)
        ctx:lineTo(w * 0.22, -h)
        ctx:lineTo(w * 0.22, -h * 0.9)
        ctx:lineTo(w * 0.07, -h * 0.9)
        ctx:lineTo(w * 0.07, -h)
        ctx:lineTo(-w * 0.07, -h)
        ctx:lineTo(-w * 0.07, -h * 0.9)
        ctx:lineTo(-w * 0.22, -h * 0.9)
        ctx:lineTo(-w * 0.22, -h)
        ctx:lineTo(-w * 0.42, -h)
        ctx:lineTo(-w * 0.42, -h * 0.78)
        ctx:lineTo(-w * 0.3, -h * 0.72)
        ctx:lineTo(-w * 0.3, -h * 0.2)
    elseif piece == "bishop" then
        ctx:lineTo(w * 0.2, -h * 0.22)
        ctx:quadraticCurveTo(w * 0.42, -h * 0.55, w * 0.12, -h * 0.82)
        ctx:quadraticCurveTo(0, -h * 0.9, -w * 0.12, -h * 0.82)
        ctx:quadraticCurveTo(-w * 0.42, -h * 0.55, -w * 0.2, -h * 0.22)
    else
        ctx:lineTo(w * 0.3, -h * 0.2)
        ctx:quadraticCurveTo(w * 0.4, -h * 0.65, w * 0.05, -h * 0.95)
        ctx:lineTo(-w * 0.12, -h * 0.88)
        ctx:lineTo(-w * 0.45, -h * 0.6)
        ctx:lineTo(-w * 0.38, -h * 0.5)
        ctx:lineTo(-w * 0.1, -h * 0.58)
        ctx:lineTo(-w * 0.32, -h * 0.2)
    end
    ctx:lineTo(-w * 0.42, -h * 0.12)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    if piece == "bishop" then
        ctx:beginPath()
        ctx:arc(
            0,
            -h * 0.94,
            h * 0.06,
            0,
            math.pi * 2
        )
        ctx:fill()
        ctx:stroke()
        ctx:beginPath()
        ctx:moveTo(w * 0.1, -h * 0.66)
        ctx:lineTo(-w * 0.04, -h * 0.5)
        ctx:stroke()
    end
    if piece == "knight" then
        ctx.fillStyle = "#7c4a12"
        ctx:beginPath()
        ctx:arc(
            -w * 0.08,
            -h * 0.74,
            h * 0.03,
            0,
            math.pi * 2
        )
        ctx:fill()
    end
    ctx:restore()
end
local BOARD_CELLS = 5
local FIRST_MODE_DELAY = 3.5
--- Pause between the end of one chess mode and the start of the next (s).
____exports.MODE_COOLDOWN = 3.5
local GATHER_TIME = 0.7
--- Strikes begin this long after the mode starts.
local STRIKE_START = 1.4
local BOARD_FADE = 0.5
local HOLD_TIME = 0.45
local DASH_SPEED = 1600
local KNIGHT_PAUSE = 0.1
____exports.CHESS_DAMAGE = 10
local KNOCK = 520
local PIECES = {"rook", "bishop", "knight"}
--- 象棋 — every few seconds a chessboard covers the arena. The ball glides
-- to the centre square, picks the piece whose moves best cover the enemy
-- and strikes along that
-- piece's moves (rook: straight lines, bishop: diagonals, knight: four L
-- hops), dashing out and back; every pass that connects deals damage. The
-- ball is shielded (blue halo) while it strikes.
____exports.ChessAbility = __TS__Class()
local ChessAbility = ____exports.ChessAbility
ChessAbility.name = "ChessAbility"
__TS__ClassExtends(ChessAbility, Ability)
function ChessAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.cooldown = FIRST_MODE_DELAY
    self.mode = nil
end
function ChessAbility.prototype.cellCenter(self, col, row)
    return {x = (col + 0.5) * self.cell, y = (row + 0.5) * self.cell}
end
function ChessAbility.prototype.update(self, dt)
    if self.mode then
        self:updateMode(self.mode, dt)
        return
    end
    self.cooldown = self.cooldown - dt
    if self.cooldown <= 0 and self.world.combatActive and not self.owner.disarmed then
        self:begin()
    end
end
function ChessAbility.prototype.choosePiece(self)
    local target = predictPosition(self.enemy, STRIKE_START, self.world.size)
    local center = self:cellCenter(2, 2)
    local options = self.world.rng:next() < 0.5 and PIECES or __TS__ArrayReverse({table.unpack(PIECES)})
    local best = nil
    for ____, piece in ipairs(options) do
        local legs = self:planLegs(piece)
        local score = math.huge
        local from = center
        for ____, leg in ipairs(legs) do
            score = math.min(
                score,
                distanceToSegment(target, from, leg.to)
            )
            from = leg.to
        end
        if not best or score < best.score then
            best = {piece = piece, legs = legs, score = score}
        end
    end
    return best
end
function ChessAbility.prototype.begin(self)
    local ____temp_0 = self:choosePiece()
    local piece = ____temp_0.piece
    local legs = ____temp_0.legs
    self.mode = {
        piece = piece,
        phase = "gather",
        t = 0,
        phaseT = 0,
        gatherFrom = {x = self.owner.pos.x, y = self.owner.pos.y},
        legs = legs,
        legIndex = 0,
        legHit = false,
        pause = 0
    }
    self.owner.pinned = true
    self.owner.vel = {x = 0, y = 0}
    self.world:sound("chess", 0.6, 0.8)
end
function ChessAbility.prototype.planLegs(self, piece)
    local c = 2
    local center = self:cellCenter(c, c)
    local legs = {}
    local function outAndBack(col, row)
        __TS__ArrayPush(
            legs,
            {
                to = self:cellCenter(col, row),
                pauseAfter = 0
            },
            {to = center, pauseAfter = 0}
        )
    end
    if piece == "rook" then
        outAndBack(c, 0)
        outAndBack(c, 4)
        outAndBack(0, c)
        outAndBack(4, c)
    elseif piece == "bishop" then
        outAndBack(0, 0)
        outAndBack(4, 4)
        outAndBack(4, 0)
        outAndBack(0, 4)
    else
        local rng = self.world.rng
        local mirror = rng:sign()
        local start = rng:int(0, 3)
        for ____, k in ipairs({0, 2, 1, 3}) do
            local dx = -1 * mirror
            local dy = -2
            do
                local r = 0
                while r < (start + k) % 4 do
                    dx, dy = -dy, dx
                    r = r + 1
                end
            end
            local longFirst = math.abs(dx) == 2 and ({col = c + dx, row = c}) or ({col = c, row = c + dy})
            local elbow = self:cellCenter(longFirst.col, longFirst.row)
            local dest = self:cellCenter(c + dx, c + dy)
            __TS__ArrayPush(
                legs,
                {to = elbow, pauseAfter = KNIGHT_PAUSE},
                {to = dest, pauseAfter = KNIGHT_PAUSE},
                {to = elbow, pauseAfter = KNIGHT_PAUSE},
                {to = center, pauseAfter = KNIGHT_PAUSE}
            )
        end
    end
    return legs
end
function ChessAbility.prototype.setPhase(self, m, phase)
    m.phase = phase
    m.phaseT = 0
end
function ChessAbility.prototype.updateMode(self, m, dt)
    local o = self.owner
    m.t = m.t + dt
    m.phaseT = m.phaseT + dt
    local center = self:cellCenter(2, 2)
    repeat
        local ____switch24 = m.phase
        local ____cond24 = ____switch24 == "gather"
        if ____cond24 then
            do
                local u = clamp(m.phaseT / GATHER_TIME, 0, 1)
                local k = 1 - cube(1 - u)
                o.pos = {x = m.gatherFrom.x + (center.x - m.gatherFrom.x) * k, y = m.gatherFrom.y + (center.y - m.gatherFrom.y) * k}
                if u >= 1 then
                    self:setPhase(m, "aim")
                end
                break
            end
        end
        ____cond24 = ____cond24 or ____switch24 == "aim"
        if ____cond24 then
            o.pos = {x = center.x, y = center.y}
            if m.t >= STRIKE_START then
                self:setPhase(m, "strike")
                o.invulnerable = true
            end
            break
        end
        ____cond24 = ____cond24 or ____switch24 == "strike"
        if ____cond24 then
            self:updateStrike(m, dt)
            break
        end
        ____cond24 = ____cond24 or ____switch24 == "hold"
        if ____cond24 then
            o.vel = {x = 0, y = 0}
            if m.phaseT >= HOLD_TIME then
                self:setPhase(m, "fade")
            end
            break
        end
        ____cond24 = ____cond24 or ____switch24 == "fade"
        if ____cond24 then
            if m.phaseT >= BOARD_FADE then
                self["end"](self)
            end
            break
        end
    until true
end
function ChessAbility.prototype.updateStrike(self, m, dt)
    local o = self.owner
    if m.pause > 0 then
        m.pause = m.pause - dt
        o.vel = {x = 0, y = 0}
        return
    end
    local leg = m.legs[m.legIndex + 1]
    local dx = leg.to.x - o.pos.x
    local dy = leg.to.y - o.pos.y
    local d = dm.hypot(dx, dy)
    local step = DASH_SPEED * dt
    local dir = d > 0.000001 and ({x = dx / d, y = dy / d}) or ({x = 0, y = 0})
    if d <= step then
        o.pos = {x = leg.to.x, y = leg.to.y}
    else
        o.pos = {x = o.pos.x + dir.x * step, y = o.pos.y + dir.y * step}
    end
    o.vel = {x = dir.x * DASH_SPEED, y = dir.y * DASH_SPEED}
    self:checkHit(m, dir)
    if d <= step then
        m.legIndex = m.legIndex + 1
        m.legHit = false
        m.pause = leg.pauseAfter
        if m.legIndex >= #m.legs then
            o.vel = {x = 0, y = 0}
            self:setPhase(m, "hold")
        end
        if m.legIndex % 2 == 0 or m.piece == "knight" then
            self.world:sound("chess", 0.35, 1.3)
        end
    end
end
function ChessAbility.prototype.checkHit(self, m, dir)
    if m.legHit then
        return
    end
    local e = self.enemy
    if not e.alive or not self.world.combatActive then
        return
    end
    if dist(e.pos, self.owner.pos) > e.radius + self.owner.radius + 2 then
        return
    end
    m.legHit = true
    local at = {x = (e.pos.x + self.owner.pos.x) / 2, y = (e.pos.y + self.owner.pos.y) / 2}
    self.world:damage(e, ____exports.CHESS_DAMAGE, {
        kind = "chess",
        source = self.owner,
        at = at,
        knock = {x = dir.x * KNOCK, y = dir.y * KNOCK},
        shake = 3
    })
end
ChessAbility.prototype["end"] = function(self)
    local o = self.owner
    self.mode = nil
    self.cooldown = ____exports.MODE_COOLDOWN
    o.pinned = false
    o.invulnerable = false
    local a = self.world.rng:int(0, 3) * (math.pi / 2) + math.pi / 4 + self.world.rng:range(-0.3, 0.3)
    o.vel = {
        x = dm.cos(a) * o.baseSpeed * 0.3,
        y = dm.sin(a) * o.baseSpeed * 0.3
    }
end
function ChessAbility.prototype.boardAlpha(self, m)
    if m.phase == "fade" then
        return clamp(1 - m.phaseT / BOARD_FADE, 0, 1)
    end
    return clamp(m.t / BOARD_FADE, 0, 1)
end
function ChessAbility.prototype.renderOverlay(self, ctx)
    local m = self.mode
    if not m or self.presence <= 0 then
        return
    end
    local a = self:boardAlpha(m) * self.presence
    local cell = self.cell
    ctx:save()
    ctx.globalAlpha = a * 0.92
    ctx.fillStyle = "#afabb0"
    do
        local row = 0
        while row < BOARD_CELLS do
            do
                local col = 0
                while col < BOARD_CELLS do
                    if (row + col) % 2 == 0 then
                        ctx:fillRect(col * cell, row * cell, cell, cell)
                    end
                    col = col + 1
                end
            end
            row = row + 1
        end
    end
    local lineAlpha = m.phase == "gather" and 0 or (m.phase == "aim" and clamp((m.t - 0.9) / 0.5, 0, 1) or 1)
    if lineAlpha > 0 and m.legIndex < #m.legs then
        ctx.globalAlpha = a * lineAlpha * 0.85
        ctx.strokeStyle = "#d03030"
        ctx.lineWidth = 2.5
        ctx.lineJoin = "round"
        ctx:beginPath()
        local start = m.phase == "strike" and self.owner.pos or self:cellCenter(2, 2)
        ctx:moveTo(start.x, start.y)
        do
            local i = m.legIndex
            while i < #m.legs do
                ctx:lineTo(m.legs[i + 1].to.x, m.legs[i + 1].to.y)
                i = i + 1
            end
        end
        ctx:stroke()
    end
    ctx:restore()
end
function ChessAbility.prototype.renderOverBall(self, ctx)
    local m = self.mode
    if not m then
        return
    end
    local o = self.owner
    if not o.invulnerable then
        return
    end
    local a = m.phase == "fade" and self:boardAlpha(m) or 1
    ctx:save()
    ctx.globalAlpha = a
    ctx.strokeStyle = "rgba(191,219,254,0.9)"
    ctx.lineWidth = 2.5
    ctx.shadowColor = "#93c5fd"
    ctx.shadowBlur = 10
    ctx:beginPath()
    ctx:arc(
        o.pos.x,
        o.pos.y,
        o.radius + 3,
        0,
        math.pi * 2
    )
    ctx:stroke()
    ctx:restore()
end
function ChessAbility.prototype.renderFront(self, ctx)
    local m = self.mode
    if not m then
        return
    end
    local o = self.owner
    local a = clamp((m.t - 0.5) / 0.3, 0, 1) * (m.phase == "fade" and self:boardAlpha(m) or 1) * self.presence
    if a <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = a
    ____exports.drawChessPiece(
        ctx,
        m.piece,
        o.pos.x,
        o.pos.y - o.radius - 2,
        o.radius * 2.1
    )
    ctx:restore()
end
__TS__SetDescriptor(
    ChessAbility.prototype,
    "cell",
    {get = function(self)
        return self.world.size / BOARD_CELLS
    end},
    true
)
function ____exports.drawChessPortrait(ctx, cx, cy, r, color)
    local cell = r * 1.25
    ctx.fillStyle = "#afabb0"
    do
        local row = -2
        while row <= 2 do
            do
                local col = -2
                while col <= 2 do
                    if (row + col) % 2 == 0 then
                        ctx:fillRect(cx + (col - 0.5) * cell, cy + (row - 0.5) * cell + r * 0.4, cell, cell)
                    end
                    col = col + 1
                end
            end
            row = row + 1
        end
    end
    ctx.fillStyle = color
    ctx:beginPath()
    ctx:arc(
        cx,
        cy + r * 0.4,
        r * 0.8,
        0,
        math.pi * 2
    )
    ctx:fill()
    ____exports.drawChessPiece(
        ctx,
        "knight",
        cx,
        cy + r * 0.4 - r * 0.8,
        r * 1.5
    )
end
____exports.chessDef = {
    id = "chess",
    nameEn = "CHESS",
    ruleValues = {chessDamage = ____exports.CHESS_DAMAGE, modeCooldown = ____exports.MODE_COOLDOWN},
    palette = {ball = "#c69b5c", text = "#ffffff", accent = "#c9a36e"},
    mirrorPalette = {ball = "#7c2d12", text = "#ffedd5", accent = "#ea580c"},
    create = function(w, b) return __TS__New(____exports.ChessAbility, w, b) end,
    drawPortrait = ____exports.drawChessPortrait
}
return ____exports
