# Grow Bots — Code tour

How the code is laid out and what runs when something happens. `ARCHITECTURE.md`
says *why*; this says *where*. Function names, not line numbers. Synced by hand,
now and then: if something here is wrong, the code wins and this gets fixed.

## Map

Dependencies point down: each part only knows the parts below it.

```
main.gd / Simulation (real time)          drive a run
        │
GrowBots-Core mod (scripts + JSON)        all the game: crops, soil, planet, actions
        │
SimCore ─ SimContext ─ FieldIndex         the engine: no game nouns
        │         └─── SimSpace ── Jolt (PhysicsServer3D)
WorldState, SimObject, FieldLayer, Action, Command
        │
ContentRegistry ← ModContent ← Godot Mod Loader      definitions from JSON
```

### Engine — `game/src/`

| File | What it is | Key functions |
|---|---|---|
| `game.gd` | Autoload `Game`: loads all content once at startup | `_ready` |
| `main.gd` | Placeholder scene: plants, waters, harvests one crop headless | `_ready` |
| `registry/mod_content.gd` | Bridge from Mod Loader to the registry | `build_from_mod_loader` |
| `registry/content_registry.gd` | Every definition from mods' JSON; schemas and checks | `load_mod`, `finish`, `get_def`, `ids_of_type`, `check_value`, `is_presentation`, `provider_of`, `gameplay_fingerprint` |
| `sim/sim_core.gd` | The tick and commands, no real-time timing | `step`, `submit`, `run_ticks`, `_apply`, `settings_of` |
| `sim/simulation.gd` | Node that calls `step()` 4×/s × `speed` | `_process` |
| `sim/sim_context.gd` | What objects and actions use: create, remove, place, move, queries, events | `create`, `remove`, `place`, `move`, `objects_at/in/near`, `overlapping`, `emit`, `is_a` |
| `sim/world_state.gd` | All objects, by id and type; tick count; rng. What gets saved | `add`, `remove`, `get_object`, `objects_of_type`, `tickers` |
| `sim/sim_object.gd` | Base of every object; rules for ticking | `on_created`, `on_sim_tick` (optional), `resolve_requests`, `settings` |
| `sim/field_layer.gd` | Base of a field layer: one quantity in a region | `covers`, `weight`, `value_at`, `receive_add/take`, `granted` |
| `sim/field_index.gd` | Stacks layers at a point; splits requests by share | `sample`, `add`, `take`, `granted`, `contributions`, `conflicts` |
| `sim/sim_space.gd` | Physics bodies of placed objects; spatial queries | `set_body`, `move_body`, `remove_body`, `ids_*` |
| `sim/action.gd` | Base of an action script | `validate`, `apply` |
| `sim/command.gd` | A request to perform an action, plain data | `make` |

### Core mod — `game/mods-unpacked/GrowBots-Core/`

`content/` holds JSON definitions, `scripts/` the code they point to.

| Area | Scripts | Does |
|---|---|---|
| Planet and time | `objects/planet_surface.gd`, `local_time.gd`, `layers/planet_formula.gd` (+ `day_length`, `air_temperature`, `light`) | Ticks → hours and days; owns the world-wide formula layers. `LocalTime.days_per_tick` = per-day rates at a place |
| Soil | `objects/soil_area.gd` (farm zone, planter), `layers/grid_layer.gd`, `layers/moisture_grid.gd` | Owns a stored moisture grid; evaporation; fair takes |
| Climate | `objects/greenhouse.gd`, `objects/heater.gd`, `objects/gravity_well.gd`, `layers/constant_layer.gd` | Own replace/blend/add layers (temperature, time rate) |
| Crops | `objects/crop_plant.gd` | Samples its species' quantities each tick, grows, drinks |
| Storage | `objects/crate.gd` | Holds produce |
| Actions | `actions/plant.gd`, `water.gd`, `harvest.gd` | The player's verbs |

### Tests — `game/tests/unit/`

| File | Covers |
|---|---|
| `test_content_registry.gd` | Loading, schemas, overrides, errors |
| `test_sim_core.gd` | Tick order, commands, settings checks |
| `test_fields.gd` | Stacking, blending, request splitting |
| `test_space.gd` | Bodies, queries, filters, moves |
| `test_core_grid_layer.gd` | Grid storage, fair takes, `granted()` |
| `test_core_farming.gd` | The game: planting, growth, time, gravity wells |

Fixture mods for engine tests are in `tests/fixtures/mods/`.

## Trace: planting a seed

`core.submit(Command.make("core:plant", Vector3(2, 0, 2), {"species": "core:crop_a"}))`

1. **`SimCore.submit`** queues the command. If no tick is running it's applied
   now (`_drain`); during a tick it waits until the tick's flush.
2. **`SimCore._apply`**, the engine's checks, from `content/actions/plant.json`:
   - the action exists;
   - `_target_problem`: `"target": "point"`, so the target must be a `Vector3`;
   - `_params_problem`: `species` must be a `ref` to a `core:crop` definition.
3. **`plant.gd` `validate`**, the game's checks (must not change the world):
   - `ctx.fields.is_provided("core:soil_moisture", pos)`: is any soil layer here?
     Farmable soil is wherever a farm zone or planter attached a moisture layer.
     Soil areas have no physics body; they exist only as field layers.
   - `ctx.overlapping(box, pos)` → `SimSpace.ids_overlapping` → Jolt shape
     query, shrunk 1 mm so touching doesn't count. The box comes from the
     species' `size_m` (`CropPlant.size_of`).
   - Any blocker refuses: a crop → "something is already growing there",
     anything else → "blocked by <type>". The policy is here, not in SimSpace.
4. **Rejected?** `_apply` emits `command_rejected` with the reason and stops.
5. **`plant.gd` `apply`**:
   - `ctx.create("core:crop_plant")`: loads the type's script, sets
     `type_id`/`definition`, `WorldState.add` gives it an id (and lists it as a
     ticker, since it has `on_sim_tick`), then `on_created`;
   - sets `species_id`;
   - `ctx.place(crop, pos, box)` → `SimSpace.set_body`, sets `crop.position`
     and `placed`. **Immediate**, unlike `move()` (see TODO: placement as actions);
   - `ctx.emit("planted", ...)`.
6. **`ctx.resolve_requests()`**: owners that got requests during `apply` resolve
   them (none for planting), then queued moves apply.
7. **`SimCore._flush`** sends the events to `events_flushed` listeners.
8. From the next `step()`, the crop ticks: see the next trace (to write: *a crop drinks*).

## Traces still to write
- Boot: Mod Loader → `ModContent` → `ContentRegistry.finish` → `SimCore._init` checks.
- One tick: `SimCore.step` → tickers → `resolve_requests` → moves → flush.
- A crop drinks: `crop_plant.on_sim_tick` → `fields.take` → `grid_layer` resolution → `granted()`.

## Names that are easy to mix up
- `ctx.place(obj, pos, shape)` (engine: give a body) vs `soil_area.place(ctx, area)`,
  `heater.place(ctx, center)` etc. (game: set up the object and its layers; heater's
  then calls `ctx.place`).
- `exclusive` on a layer (field overlap rule) vs physical overlap (`ctx.overlapping`).
- Planet day (the sun, `planet_surface.day`) vs local day (`LocalTime.days_per_tick`).
