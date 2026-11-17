-- Device Lua port of ball-battle 5c7988e.
local require = ...
local ____exports = {}
--- Logical arena size in world units. The renderer scales this to the canvas.
____exports.ARENA_SIZE = 600
____exports.BALL_RADIUS = 34
--- Cruise speed every ball returns to after being knocked around (units/s).
____exports.BASE_SPEED = 300
--- How fast a ball's speed relaxes back to BASE_SPEED (1/s).
____exports.SPEED_RECOVERY = 2.2
____exports.STARTING_HP = 100
--- Simulation runs on a fixed timestep for determinism.
____exports.FIXED_DT = 1 / 120
--- Frozen pause before the fight starts (seconds).
____exports.COUNTDOWN_DURATION = 1.1
--- Time the world keeps animating after a knockout before the result is final.
____exports.ENDING_DURATION = 1.6
--- After this much fight time the arena starts draining both balls.
____exports.OVERTIME_START = 90
____exports.OVERTIME_TICK = 0.5
return ____exports
