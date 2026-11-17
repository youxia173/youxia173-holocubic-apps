-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____lualib = require("lualib_bundle")
local __TS__Class = ____lualib.__TS__Class
local __TS__ClassExtends = ____lualib.__TS__ClassExtends
local __TS__New = ____lualib.__TS__New
local Set = ____lualib.Set
local __TS__ArrayFilter = ____lualib.__TS__ArrayFilter
local __TS__SparseArrayNew = ____lualib.__TS__SparseArrayNew
local __TS__SparseArrayPush = ____lualib.__TS__SparseArrayPush
local __TS__SparseArraySpread = ____lualib.__TS__SparseArraySpread
local ____exports = {}
local dm = require("core.dmath")
local ____geometry = require("core.geometry")
local Polyline = ____geometry.Polyline
local circleBoxContact = ____geometry.circleBoxContact
local ____vec = require("core.vec")
local copy = ____vec.copy
local dist = ____vec.dist
local normalize = ____vec.normalize
local sub = ____vec.sub
local ____Ability = require("engine.Ability")
local Ability = ____Ability.Ability
local ____draw = require("render.draw")
local drawEngine = ____draw.drawEngine
local drawTrack = ____draw.drawTrack
local drawWagon = ____draw.drawWagon
--- Wall bounces recorded into one track after the starting bounce.
____exports.TRACK_BOUNCES = 3
--- Minimum spacing between recorded track points.
local POINT_SPACING = 9
local TRAIN_DELAY = 0.25
local TRAIN_SPEED = 820
local ENGINE_LENGTH = 46
local WAGON_LENGTH = 34
local CAR_GAP = 6
local CAR_HALF_WIDTH = 12
____exports.BASE_WAGONS = 8
____exports.WAGONS_PER_RUN = 3
local MAX_WAGONS = 24
____exports.ENGINE_DAMAGE = 15
____exports.WAGON_DAMAGE = 10
--- Each car can hit the enemy at most once per run, and a run lands at most this many hits.
____exports.MAX_HITS_PER_RUN = 3
--- Knockback away from the track, plus a smaller push along the direction of travel.
local KNOCK_SIDE = 200
local KNOCK_FORWARD = 240
local FADE_DURATION = 0.5
--- 列车长 — lays railway track along its own path, wall to wall. Once a
-- track is complete a train thunders down it while the conductor already
-- starts laying the next one. Every train has more wagons, but a single
-- train can only land a limited number of hits, so longer trains are
-- harder to dodge rather than deadlier.
____exports.ConductorAbility = __TS__Class()
local ConductorAbility = ____exports.ConductorAbility
ConductorAbility.name = "ConductorAbility"
__TS__ClassExtends(ConductorAbility, Ability)
function ConductorAbility.prototype.____constructor(self, ...)
    Ability.prototype.____constructor(self, ...)
    self.laying = nil
    self.runs = {}
    self.runCount = 0
end
function ConductorAbility.prototype.onWallBounce(self, e)
    local lay = self.laying
    if not lay then
        if self.owner.disarmed then
            return
        end
        self.laying = {
            points = {
                copy(e.point),
                copy(self.owner.pos)
            },
            bounces = 0
        }
        self.world:sound("place", 0.5, 0.7)
        return
    end
    local ____lay_points_0 = lay.points
    ____lay_points_0[#____lay_points_0 + 1] = copy(self.owner.pos)
    lay.bounces = lay.bounces + 1
    if lay.bounces < ____exports.TRACK_BOUNCES then
        return
    end
    local ____lay_points_1 = lay.points
    ____lay_points_1[#____lay_points_1 + 1] = copy(e.point)
    local ____self_runs_2 = self.runs
    ____self_runs_2[#____self_runs_2 + 1] = {
        track = __TS__New(Polyline, lay.points),
        head = 0,
        wait = TRAIN_DELAY,
        wagons = math.min(MAX_WAGONS, ____exports.BASE_WAGONS + ____exports.WAGONS_PER_RUN * self.runCount),
        hitCars = __TS__New(Set),
        alpha = 1
    }
    self.runCount = self.runCount + 1
    self.laying = nil
    self.world:sound("trainHorn", 0.8)
end
function ConductorAbility.prototype.update(self, dt)
    local lay = self.laying
    if lay then
        local last = lay.points[#lay.points]
        if dist(last, self.owner.pos) >= POINT_SPACING then
            local ____lay_points_3 = lay.points
            ____lay_points_3[#____lay_points_3 + 1] = copy(self.owner.pos)
        end
    end
    for ____, run in ipairs(self.runs) do
        do
            if run.wait > 0 then
                run.wait = run.wait - dt
                goto __continue9
            end
            if run.head - self:trainLength(run.wagons) > run.track.length + 10 then
                run.alpha = run.alpha - dt / FADE_DURATION
                goto __continue9
            end
            run.head = run.head + TRAIN_SPEED * dt
            self:checkTrainHits(run)
        end
        ::__continue9::
    end
    self.runs = __TS__ArrayFilter(
        self.runs,
        function(____, r) return r.alpha > 0 end
    )
end
function ConductorAbility.prototype.trainLength(self, wagons)
    return ENGINE_LENGTH + wagons * (WAGON_LENGTH + CAR_GAP)
end
function ConductorAbility.prototype.cars(self, run)
    local ____run_4 = run
    local track = ____run_4.track
    local head = ____run_4.head
    local wagons = ____run_4.wagons
    local cars = {}
    local function place(centerD, length, engine)
        local half = length / 2
        local front = track:sample(centerD + half).pos
        local back = track:sample(centerD - half).pos
        cars[#cars + 1] = {
            engine = engine,
            box = {
                center = {x = (front.x + back.x) / 2, y = (front.y + back.y) / 2},
                angle = dm.atan2(front.y - back.y, front.x - back.x),
                halfLength = half,
                halfWidth = CAR_HALF_WIDTH
            }
        }
    end
    place(head - ENGINE_LENGTH / 2, ENGINE_LENGTH, true)
    local d = head - ENGINE_LENGTH - CAR_GAP
    do
        local i = 0
        while i < wagons do
            place(d - WAGON_LENGTH / 2, WAGON_LENGTH, false)
            d = d - (WAGON_LENGTH + CAR_GAP)
            i = i + 1
        end
    end
    return cars
end
function ConductorAbility.prototype.checkTrainHits(self, run)
    local enemy = self.enemy
    if not enemy.alive or run.hitCars.size >= ____exports.MAX_HITS_PER_RUN then
        return
    end
    local cars = self:cars(run)
    do
        local i = 0
        while i < #cars do
            do
                if run.hitCars:has(i) then
                    goto __continue22
                end
                local car = cars[i + 1]
                local contact = circleBoxContact(enemy.pos, enemy.radius, car.box)
                if not contact then
                    goto __continue22
                end
                local away = normalize(sub(enemy.pos, contact))
                if away.x == 0 and away.y == 0 then
                    away = {
                        x = -dm.sin(car.box.angle),
                        y = dm.cos(car.box.angle)
                    }
                end
                local fwd = {
                    x = dm.cos(car.box.angle),
                    y = dm.sin(car.box.angle)
                }
                self.world:damage(enemy, car.engine and ____exports.ENGINE_DAMAGE or ____exports.WAGON_DAMAGE, {
                    kind = "train",
                    source = self.owner,
                    at = contact,
                    knock = {x = away.x * KNOCK_SIDE + fwd.x * KNOCK_FORWARD, y = away.y * KNOCK_SIDE + fwd.y * KNOCK_FORWARD},
                    shake = car.engine and 6 or 3
                })
                run.hitCars:add(i)
                break
            end
            ::__continue22::
            i = i + 1
        end
    end
end
function ConductorAbility.prototype.renderBack(self, ctx)
    local fade = self.presence
    if fade <= 0 then
        return
    end
    for ____, run in ipairs(self.runs) do
        drawTrack(ctx, run.track.points, run.alpha * fade)
    end
    if self.laying then
        local ____drawTrack_7 = drawTrack
        local ____ctx_6 = ctx
        local ____array_5 = __TS__SparseArrayNew(table.unpack(self.laying.points))
        __TS__SparseArrayPush(____array_5, self.owner.pos)
        ____drawTrack_7(
            ____ctx_6,
            {__TS__SparseArraySpread(____array_5)},
            fade
        )
    end
    ctx:save()
    ctx.globalAlpha = fade
    for ____, run in ipairs(self.runs) do
        do
            if run.wait > 0 or run.alpha < 1 then
                goto __continue31
            end
            local cars = self:cars(run)
            do
                local i = #cars - 1
                while i >= 0 do
                    local c = cars[i + 1]
                    if c.engine then
                        drawEngine(ctx, c.box, self.world.time)
                    else
                        drawWagon(ctx, c.box)
                    end
                    i = i - 1
                end
            end
        end
        ::__continue31::
    end
    ctx:restore()
end
function ____exports.drawConductorPortrait(ctx, cx, cy, r, color)
    local pts = {{x = cx - r * 2.2, y = cy + r * 1.3}, {x = cx - r * 0.2, y = cy - r * 0.6}, {x = cx + r * 2.2, y = cy + r * 1.1}}
    drawTrack(ctx, pts, 0.9)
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
end
____exports.conductorDef = {
    id = "conductor",
    nameEn = "CONDUCTOR",
    ruleValues = {
        trackBounces = ____exports.TRACK_BOUNCES,
        engineDamage = ____exports.ENGINE_DAMAGE,
        wagonDamage = ____exports.WAGON_DAMAGE,
        maxHitsPerRun = ____exports.MAX_HITS_PER_RUN,
        baseWagons = ____exports.BASE_WAGONS,
        wagonsPerRun = ____exports.WAGONS_PER_RUN
    },
    palette = {ball = "#8b5cf6", text = "#ffffff", accent = "#8b5cf6"},
    mirrorPalette = {ball = "#4338ca", text = "#e0e7ff", accent = "#6366f1"},
    create = function(w, b) return __TS__New(____exports.ConductorAbility, w, b) end,
    drawPortrait = ____exports.drawConductorPortrait
}
return ____exports
