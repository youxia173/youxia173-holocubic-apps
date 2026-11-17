-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____exports = {}
--- Solid arena floor. Track rails rely on painting this color between them.
____exports.ARENA_BG = "#050507"
____exports.PIXEL_FONT = "\"Silkscreen\", \"Press Start 2P\", ui-monospace, monospace"
function ____exports.roundRectPath(ctx, x, y, w, h, r)
    local rr = math.min(r, w / 2, h / 2)
    ctx:beginPath()
    ctx:moveTo(x + rr, y)
    ctx:arcTo(
        x + w,
        y,
        x + w,
        y + h,
        rr
    )
    ctx:arcTo(
        x + w,
        y + h,
        x,
        y + h,
        rr
    )
    ctx:arcTo(
        x,
        y + h,
        x,
        y,
        rr
    )
    ctx:arcTo(
        x,
        y,
        x + w,
        y,
        rr
    )
    ctx:closePath()
end
function ____exports.polylinePath(ctx, pts)
    ctx:beginPath()
    ctx:moveTo(pts[1].x, pts[1].y)
    do
        local i = 1
        while i < #pts do
            ctx:lineTo(pts[i + 1].x, pts[i + 1].y)
            i = i + 1
        end
    end
end
--- Two white fangs on the ball rim, centred on `angle`.
function ____exports.drawFangs(ctx, cx, cy, radius, angle, length)
    if length == nil then
        length = 10
    end
    ctx.fillStyle = "#f8fafc"
    for ____, offset in ipairs({-0.36, 0.36}) do
        local a = angle + offset
        local ca = math.cos(a)
        local sa = math.sin(a)
        local baseR = radius - 2
        local bx = cx + ca * baseR
        local by = cy + sa * baseR
        local px = -sa * 3.6
        local py = ca * 3.6
        ctx:beginPath()
        ctx:moveTo(bx + px, by + py)
        ctx:lineTo(bx - px, by - py)
        ctx:lineTo(
            cx + math.cos(a) * (radius + length),
            cy + math.sin(a) * (radius + length)
        )
        ctx:closePath()
        ctx:fill()
    end
end
function ____exports.drawTrack(ctx, pts, alpha)
    if alpha == nil then
        alpha = 1
    end
    if #pts < 2 or alpha <= 0 then
        return
    end
    ctx:save()
    ctx.globalAlpha = alpha
    ctx.lineJoin = "round"
    ctx.lineCap = "butt"
    ____exports.polylinePath(ctx, pts)
    ctx:setLineDash({4, 7})
    ctx.strokeStyle = "#6b4423"
    ctx.lineWidth = 27
    ctx:stroke()
    ctx:setLineDash({})
    ctx.strokeStyle = "#e7e5e4"
    ctx.lineWidth = 16
    ctx:stroke()
    ctx.strokeStyle = ____exports.ARENA_BG
    ctx.lineWidth = 11
    ctx:stroke()
    ctx:restore()
end
local function withBox(ctx, box, draw)
    ctx:save()
    ctx:translate(box.center.x, box.center.y)
    ctx:rotate(box.angle)
    draw()
    ctx:restore()
end
function ____exports.drawWagon(ctx, box)
    local l = box.halfLength
    local w = box.halfWidth
    withBox(
        ctx,
        box,
        function()
            ctx.fillStyle = "#2b1608"
            ____exports.roundRectPath(
                ctx,
                -l,
                -w,
                l * 2,
                w * 2,
                3
            )
            ctx:fill()
            ctx.fillStyle = "#7a3e19"
            ____exports.roundRectPath(
                ctx,
                -l + 2,
                -w + 2,
                l * 2 - 4,
                w * 2 - 4,
                2
            )
            ctx:fill()
            ctx.fillStyle = "#9a5428"
            ctx:fillRect(-l + 5, -w + 5, l * 2 - 10, w * 2 - 10)
            ctx.strokeStyle = "rgba(43,22,8,0.55)"
            ctx.lineWidth = 1
            ctx:beginPath()
            do
                local x = -l + 10
                while x < l - 6 do
                    ctx:moveTo(x, -w + 5)
                    ctx:lineTo(x, w - 5)
                    x = x + 7
                end
            end
            ctx:stroke()
            ctx.fillStyle = "#a8a29e"
            ctx:fillRect(-l - 4, -1.5, 4, 3)
        end
    )
end
function ____exports.drawEngine(ctx, box, time)
    local l = box.halfLength
    local w = box.halfWidth
    withBox(
        ctx,
        box,
        function()
            ctx.fillStyle = "#0a0a0a"
            ____exports.roundRectPath(
                ctx,
                -l,
                -w,
                l * 2,
                w * 2,
                5
            )
            ctx:fill()
            ctx.strokeStyle = "#3f3f46"
            ctx.lineWidth = 1.5
            ctx:stroke()
            ctx.fillStyle = "#dc2626"
            ____exports.roundRectPath(
                ctx,
                -l,
                -w,
                10,
                w * 2,
                3
            )
            ctx:fill()
            ctx:beginPath()
            ctx:moveTo(l - 7, -w + 1)
            ctx:quadraticCurveTo(l + 5, 0, l - 7, w - 1)
            ctx:closePath()
            ctx:fill()
            ctx.fillStyle = "#ca8a04"
            ctx:fillRect(-l + 13, -w + 2, 2.5, w * 2 - 4)
            ctx:fillRect(l - 12, -w + 2, 2.5, w * 2 - 4)
            local blink = 0.65 + 0.35 * math.sin(time * 14)
            ctx.fillStyle = ("rgba(250,204,21," .. tostring(blink)) .. ")"
            for ____, x in ipairs({-l + 20, -l + 27, -l + 34}) do
                ctx:beginPath()
                ctx:arc(
                    x,
                    0,
                    2.2,
                    0,
                    math.pi * 2
                )
                ctx:fill()
            end
            ctx.fillStyle = "#27272a"
            ctx:beginPath()
            ctx:arc(
                l - 18,
                0,
                4.5,
                0,
                math.pi * 2
            )
            ctx:fill()
            ctx.strokeStyle = "#ca8a04"
            ctx.lineWidth = 1.2
            ctx:stroke()
        end
    )
end
function ____exports.drawSpikeShape(ctx, tip, left, right, alpha)
    if alpha == nil then
        alpha = 1
    end
    ctx:save()
    ctx.globalAlpha = alpha
    ctx:beginPath()
    ctx:moveTo(left.x, left.y)
    ctx:lineTo(tip.x, tip.y)
    ctx:lineTo(right.x, right.y)
    ctx:closePath()
    ctx.fillStyle = "#3f7a1c"
    ctx:fill()
    local midX = (left.x + right.x) / 2
    local midY = (left.y + right.y) / 2
    ctx:beginPath()
    ctx:moveTo(left.x, left.y)
    ctx:lineTo(tip.x, tip.y)
    ctx:lineTo(midX, midY)
    ctx:closePath()
    ctx.fillStyle = "#6cc33a"
    ctx:fill()
    ctx.strokeStyle = "#1f3d0e"
    ctx.lineWidth = 1
    ctx:beginPath()
    ctx:moveTo(left.x, left.y)
    ctx:lineTo(tip.x, tip.y)
    ctx:lineTo(right.x, right.y)
    ctx:stroke()
    ctx:restore()
end
--- A two-pronged barbed anchor pointing along +angle, ring at the back.
function ____exports.drawAnchor(ctx, x, y, angle, scale)
    if scale == nil then
        scale = 1
    end
    ctx:save()
    ctx:translate(x, y)
    ctx:rotate(angle)
    ctx:scale(scale, scale)
    ctx.lineJoin = "round"
    ctx.strokeStyle = "#a1a1aa"
    ctx.lineWidth = 2.6
    ctx:beginPath()
    ctx:arc(
        -15,
        0,
        4,
        0,
        math.pi * 2
    )
    ctx:stroke()
    local metal = ctx:createLinearGradient(0, -16, 0, 16)
    metal:addColorStop(0, "#f4f4f5")
    metal:addColorStop(0.5, "#a1a1aa")
    metal:addColorStop(1, "#e4e4e7")
    ctx.fillStyle = metal
    ctx.strokeStyle = "#3f3f46"
    ctx.lineWidth = 1.2
    ____exports.roundRectPath(
        ctx,
        -11,
        -2.6,
        20,
        5.2,
        2
    )
    ctx:fill()
    ctx:stroke()
    for ____, s in ipairs({-1, 1}) do
        ctx:beginPath()
        ctx:moveTo(6, -2 * s)
        ctx:quadraticCurveTo(13, -11 * s, 2, -17 * s)
        ctx:lineTo(-4, -18 * s)
        ctx:lineTo(1, -13 * s)
        ctx:quadraticCurveTo(6, -8 * s, 2, -2.5 * s)
        ctx:closePath()
        ctx:fill()
        ctx:stroke()
    end
    ctx:beginPath()
    ctx:moveTo(6, -3.4)
    ctx:lineTo(21, 0)
    ctx:lineTo(6, 3.4)
    ctx:closePath()
    ctx:fill()
    ctx:stroke()
    ctx:restore()
end
--- A chain of small links between two points.
function ____exports.drawChain(ctx, from, to, slack)
    if slack == nil then
        slack = 0
    end
    local dx = to.x - from.x
    local dy = to.y - from.y
    local length = math.sqrt(dx * dx + dy * dy)
    if length < 2 then
        return
    end
    local angle = math.atan(dy, dx)
    local step = 7
    local n = math.max(
        1,
        math.floor(length / step)
    )
    ctx:save()
    ctx.strokeStyle = "#d4d4d8"
    ctx.lineWidth = 1.6
    do
        local i = 0
        while i <= n do
            local t = i / n
            local sag = math.sin(t * math.pi) * slack
            local x = from.x + dx * t - math.sin(angle) * sag
            local y = from.y + dy * t + math.cos(angle) * sag
            ctx:beginPath()
            if i % 2 == 0 then
                ctx:ellipse(
                    x,
                    y,
                    3.6,
                    1.9,
                    angle,
                    0,
                    math.pi * 2
                )
            else
                ctx:ellipse(
                    x,
                    y,
                    3.2,
                    1.2,
                    angle + math.pi / 2,
                    0,
                    math.pi * 2
                )
            end
            ctx:stroke()
            i = i + 1
        end
    end
    ctx:restore()
end
return ____exports
