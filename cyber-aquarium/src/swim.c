/* SPDX-License-Identifier: GPL-3.0-only */
typedef struct {
    float vx, vy, face, cycle;
} SwimState;

static float limit(float x, float lo, float hi)
{
    return x < lo ? lo : (x > hi ? hi : x);
}

/* face sweeps from -1 (left profile) to +1 (right profile). The fish
 * steers through a shallow arc while the tail drives a short power stroke. */
void swim_advance(SwimState *s, float goal_x, float goal_y, float cruise,
                  float agility, float arc, float dt)
{
    float dir = goal_x > 2 ? 1 : (goal_x < -2 ? -1 : s->face);
    float yaw_step = dt * (2.7f + 3.3f * agility);
    s->face += limit(dir - s->face, -yaw_step, yaw_step);
    float broadside = s->face * s->face;
    float speed = limit(__builtin_fabsf(s->vx) / cruise, 0, 2);
    float effort = limit(__builtin_fabsf(goal_x - s->vx) / cruise, 0, 1);
    s->cycle += dt * (.42f + .54f * agility + speed * (.55f + .65f * agility) + effort);
    s->cycle -= (int)s->cycle;
    float thrust = 1 - __builtin_fabsf(4 * s->cycle - 1);
    thrust = limit(thrust, 0, 1);
    float drive = goal_x * (.90f + .40f * thrust) * (.55f + .45f * broadside);
    s->vx += (drive - s->vx) * limit(dt * (2.7f + 2.2f * agility), 0, 1);
    s->vy += (goal_y + arc * (1 - broadside) - s->vy) * limit(dt * 3.8f, 0, 1);
}

#ifndef SWIM_DESKTOP
#include "module_abi.h"

/* The loader gives each module image its own data segment. This module owns
 * no tasks, Lua references, heap allocations or hardware resources. */
static module_lua_api_t api;
static const module_manifest_t manifest = {
    MODULE_MANIFEST_MAGIC, MODULE_SDK_VERSION, sizeof(module_manifest_t),
    "swim", "1.0", "Neon aquarium swimming motion", 0, MODULE_BOOTSTRAP_ABI_VERSION
};
#define EXPORT __attribute__((visibility("default")))

static int advance_lua(lua_State *L)
{
    SwimState s;
    s.vx = api.checknumber(L, 1);
    s.vy = api.checknumber(L, 2);
    s.face = api.checknumber(L, 3);
    s.cycle = api.checknumber(L, 4);
    swim_advance(&s, api.checknumber(L, 5), api.checknumber(L, 6),
                 api.checknumber(L, 7), api.checknumber(L, 8),
                 api.checknumber(L, 9), api.checknumber(L, 10));
    api.pushnumber(L, s.vx);
    api.pushnumber(L, s.vy);
    api.pushnumber(L, s.face);
    api.pushnumber(L, s.cycle);
    return 4;
}

EXPORT const module_manifest_t *module_query_v1(void) { return &manifest; }

EXPORT int32_t module_create_v2(module_host_resolve_v2_fn resolve, void *ctx,
                                const module_open_info_t *info, void **instance)
{
    (void)info;
    if (!instance) return MODULE_ERR_INVALID_ARG;
    *instance = NULL;
#define BIND(field, id) do { \
    int32_t rc = module_sdk_resolve_required_v2(resolve, ctx, id, (void **)&api.field); \
    if (rc != MODULE_OK) return rc; \
} while (0)
    BIND(checknumber, MODULE_PROC_LUA_CHECKNUMBER_V1);
    BIND(pushnumber, MODULE_PROC_LUA_PUSHNUMBER_V1);
    BIND(newtable, MODULE_PROC_LUA_NEWTABLE_V1);
    BIND(pushcfunction, MODULE_PROC_LUA_PUSHCFUNCTION_V1);
    BIND(setfield, MODULE_PROC_LUA_SETFIELD_V1);
    *instance = &api;
    return MODULE_OK;
}

EXPORT int32_t module_luaopen_v1(void *instance, lua_State *L)
{
    if (instance != &api || !L) return MODULE_ERR_INVALID_ARG;
    api.newtable(L);
    api.pushcfunction(L, advance_lua);
    api.setfield(L, -2, "advance");
    return MODULE_OK;
}

EXPORT void module_destroy_v1(void *instance) { (void)instance; }
#endif
