# Grow Bots — Architecture

*Status: draft. The world simulation (§12) is the first thing to build; the terrain choice is confirmed later (§12.9).*

This document describes how the game is built. For what the game *is*, see `grow_bots.md`.

---

## 1. Decisions so far

| Topic | Decision |
|---|---|
| Engine | Godot 4.7.2: Voxel Tools' custom build, with Voxel Tools as a **C++ module** (confirmed when real terrain is built, §12.9). The GDExtension version is a possible later switch, once it matures |
| Language | GDScript, with static typing everywhere |
| Content format | JSON files for data, GDScript files for behavior, loaded into a content registry |
| Modding | The game itself is a mod: `core` is the base mod. Mods can contain data and scripts. Loaded with Godot Mod Loader |
| Networking | Server-authoritative, Godot high-level multiplayer (ENet). **All servers are self-hosted** (Minecraft style): started from the game by a player, or run headless on any machine. We run no official servers |
| Terrain | Our own data model is the truth; Voxel Tools only builds meshes and collision from it (to confirm, §12.9) |
| Navigation | Godot's NavigationServer, baked at runtime per chunk, one navigation map per locomotion type |
| Physics | Jolt (already set in the project). **Physics is the authority on space:** the simulation asks it where things are (§5.8); tests use real Jolt in a private, never-stepped space |
| Soil data | Our own sparse structure, near the surface, only in farmable areas, interpolated. Each soil property is a **quantity** declared by `core`, provided by field layers (§5.4, §7) |
| Simulation | Engine knows no game nouns; mods declare content types, object types, traits and actions. 4 Hz tick; objects change only their own state, shared state through requests resolved by its owner (§5) |
| Tests | GUT 9.7.1, headless |

---

## 2. Principles

1. **The server is in charge, and every player is a client.** One server runs the real simulation. Every player, including whoever started the server, connects to it as a client, sends commands and receives results. **Single player is a server on your own machine with only you connected,** so multiplayer exists from day one.
2. **Data is the truth, scenes are the view.** Game rules and state live in plain data objects. Nodes and scenes display them, and handle what the engine is good at (physics, rendering, animation, input, UI).
3. **The game is a mod of itself.** The engine code (simulation framework, registry, networking, saving) contains no content and no game rules at all: it doesn't even know what a crop or soil is (§5.1). Every crop, creature, part, planet, client and manual page, and any behavior specific to them, lives in mods. Our own content is simply the first mod, called `core`. This guarantees the modding system can do everything the game does.
4. **Third-party tools sit behind our own interfaces.** The rest of the game never talks to Voxel Tools directly, so it can be replaced.
5. **Separate where it pays off, use Godot the normal way everywhere else.** No separation for its own sake.

---

## 3. Layers

```
┌───────────────────────────────────────────────────────────┐
│ Presentation   scenes & nodes: meshes, animation, UI,     │
│                cameras, sound. Reads state, sends commands │
├───────────────────────────────────────────────────────────┤
│ Simulation     plain data objects (RefCounted): world,    │
│                soil, crops, robots, items, orders, planet  │
├───────────────────────────────────────────────────────────┤
│ Content        read-only definitions from JSON            │
│                (content registry)                          │
└───────────────────────────────────────────────────────────┘
     Networking and Saving work on the Simulation layer.
```

- **Content** is loaded once at startup and never changes during play.
- **Simulation** holds everything that changes. It's what gets saved, synced and tested.
- **Presentation** observes the simulation and turns player input into commands.

---

## 4. Mods and the content registry

### 4.1 Everything is a mod
- The **engine** is the framework: the simulation's building blocks (§5.1), terrain, navigation, networking, saving, UI shell. It doesn't know what a crop or soil is: even *how* crops grow is `core`'s rules.
- **All content is in mods.** Our own content is the base mod, **`core`**. It's loaded first, but otherwise it's an ordinary mod with no special powers.
- Other mods load after `core` in a defined order. They can **add** definitions, **override** existing ones by ID, and even replace `core` entirely (a total conversion).
- Same idea as Factorio (whose own content is the "base" mod) and RimWorld ("Core").
 
### 4.2 What a mod contains
Godot Mod Loader's layout: one folder per mod, named `Namespace-Name`.
```
mods-unpacked/GrowBots-Core/
  manifest.json            Godot Mod Loader manifest: name, version, dependencies, description, link
  mod_main.gd              entry script Godot Mod Loader requires (can be empty)
  content/                 JSON definitions, one file each, one folder per type (folders are for humans)
    types/  objects/  actions/  crops/  planets/  soil_materials/  ...
  scripts/                 GDScript: object types, actions, behaviors (hooks)
  data/                    heavy gameplay files entries point at: heightmaps, collision hulls
  assets/                  models, textures, sounds, manual illustrations
  manual/                  manual page text
```
The folders are conventions: what matters is each entry's type (§4.6). A mod can ship only some of them, e.g. `GrowBots-CoreVisuals` with `content/` (visual entries) and `assets/`.
- **Data** (JSON): definitions, each with a `type`. The engine knows five types (`content_type`, `quantity`, `object_type`, `trait`, `action`); every other type, e.g. `core:crop`, is a `content_type` a mod declares with its **schema**. Extra fields are kept, for the mod's own scripts.
- **Scripts** (GDScript): object types, actions and behaviors. A definition points to its script with a path relative to the mod folder (`"script": "scripts/objects/crop_plant.gd"`) or a `res://` path. A mod brings all its own code: `core`'s scripts live in its own folder, not in the engine.
- A mod can be **data only**, **scripts only**, or both.
- **Content namespace:** the prefix of the mod's IDs, set in `manifest.json` under `extra.grow_bots.content_namespace` (`"core"` for the base mod). Defaults to the mod's name in lowercase.
- **Load order** comes from Godot Mod Loader (dependencies). Every mod should list `GrowBots-Core` as a dependency so it loads after `core`.
 
### 4.3 IDs and validation
- Every definition has a **namespaced ID**: `core:ember_vine`, `core:frame_m_hauler`, `mymod:glow_melon`.
- Every JSON file is **validated** on load against its type's schema (required fields, types, references to other IDs exist). Errors name the mod, file and field. A broken mod is reported, not a crash.
- **Schema field kinds:** `string`, `number`, `bool`, `dict`, `array`, `color`, `range` (`[min, max]`), `range_set` (a dict of ranges), `vector3` (`[x, y, z]`), `ref` / `ref_list` (IDs of definitions of a given type), `map` (keys are IDs of a given type, values follow another spec: e.g. crop ranges keyed by quantity); options `optional`, `min`, `min_exclusive`, `one_of`. The same kinds check action parameters and object-type settings.
- A mod can only create IDs in its own namespace. Reusing an existing ID from any namespace **overrides** it (the whole definition is replaced).
- Manual pages reference their definition by ID, so a modded plant brings its own manual entry.
 
### 4.4 Scripting API: extension points
Scripts plug into the simulation as **object types**, **actions**, **hooks** and **listeners** (§5), instead of patching engine code. *Candidates:*
- **Crops:** custom growth rules, effects on surrounding soil, special harvest results.
- **Creatures:** behaviors (wander, eat, flee, tame) and new ones.
- **Machines and structures:** custom processing and effects.
- **Tools and attachments:** what happens when used.
- **Orders and clients:** order generators, special conditions, story outcomes.
- **Planets and sites:** terrain and soil generators, hazards and weather events.
- **Events:** react to simulation signals (harvest, delivery, new day).
 
The engine exposes a documented, versioned **mod API** to scripts (query the world, issue commands, read definitions). Keeping it stable is a commitment: breaking it breaks mods.
 
### 4.5 Safety and multiplayer
- **Scripts can do anything** GDScript can, including reading and writing files. That's normal for modding (Minecraft, RimWorld, Factorio all run mod code), but:
  - the game shows clearly which mods contain scripts, and asks before enabling them the first time
  - joining a game **never downloads and runs scripts automatically**. Players must already have the same mods installed (or explicitly accept a download).
- **All players need the same game:** the same gameplay mods and versions (§4.6). Presentation-only mods (visuals, sounds, translations) are each player's choice. The host checks the gameplay fingerprint when someone joins.
- Simulation scripts **run on the host only** (host-authoritative), so they don't need to be deterministic.
- **Joining with different mods:** the server sends its **mod list**. For each mod the player is missing or has in a different version, the game shows the mod's self-description and where to get it, and the player chooses. Optionally the server can offer the mod files directly, but only after the player explicitly accepts.
- **Each mod describes itself** in its `manifest.json`: required name, namespace, version, description, link and dependencies; optional authors, tags, longer description.
- **Loader:** we use the community **Godot Mod Loader** (v7.0.1, in `addons/`) instead of writing our own. Its `manifest.json` is our mod description. *Verified: it runs on Godot 4.7 headless and loads `core` as an ordinary mod.* Its game version check uses `0.1.0`, set in its option profiles.
 
**Example definition (placeholder):**
```json
{
  "id": "core:crop_a",
  "type": "core:crop",
  "name": "Crop A",
  "metabolism": "oxygen_photosynthesis",
  "ranges": {
    "core:soil_moisture": [20, 40],
    "core:air_temperature": [10, 25],
    "core:daylight": [30, 100]
  },
  "consumes": {"core:soil_moisture": 5},
  "growth_days": 2,
  "behavior": "scripts/crops/crop_a.gd"
}
```
Planned later: `"elements": {"N": "likes", "Na": "avoids"}`, `"processing": ["core:washer"]`.

### 4.6 Gameplay and presentation
Mods are the only kind of package. A mod that only has visuals is still a mod, so big assets can be a separate download (`GrowBots-CoreVisuals`, an HD or low-detail variant, a fan retexture) without making versions of the mod that uses them. The same goes for a mod that only adds scenarios or orders.

**The rule:** *if two players had different versions of it, would they disagree about the world?* Then it's **gameplay** and everyone must have the same. Otherwise it's **presentation** and each player chooses.

- **Decided per type.** A `content_type` with `"presentation": true` makes all its entries presentation: optional, never read by the simulation, never compared with the server. Everything else is gameplay, including the five built-in types. An entry can't be half of each: a crop's display name will move to a text type.
- **Two kinds of link, both by ID:**
  - *is a*: the `type` field. `ids_of_type("core:crop")` finds every crop from every mod. Visuals, maps, orders and scenarios are just more types; the engine needs nothing new per kind.
  - *provides for*: a presentation entry's `for` field (kind `ref_any`: an ID of any definition). `providers_of("core:crop_a", "core:visual")` lists who provides a visual for crop A; `provider_of` picks one: **the last loaded wins**, like overrides. Alternative packs (low detail, HD) are enabled one at a time.
- **Missing presentation is a warning, never an error:** presentation shows a placeholder (a box the size of the collider). The headless server and the tests run with no assets at all.
- **Colliders are gameplay.** They stay in the mod's entries (`"shape"`, a crop's `size_m`); complex shapes become files in `data/`. A collider "built from the mesh" is made by an editor tool at authoring time and saved into the mod, never computed at load time. The client warns when a mesh is far off its collider.
- **Gameplay fingerprint:** a hash of every gameplay entry, the files they point at and every mod's scripts. A mod with scripts always counts as gameplay, even if it only has presentation entries (scripts can do anything). A joining client must match the server's fingerprint; otherwise the join is refused with what differs (§4.5).
- **Presentation reads the simulation, never changes it:** a `Visuals` node follows simulation events and asks the registry for each object's visual (a crop by its species).

*Built:* the `presentation` flag, `ref_any`, `providers_of` / `provider_of`, the fingerprint, `core:visual`. *Not yet:* the `Visuals` node (with the demo); reloading (a new registry is built and checked, then swapped: presentation any time, gameplay only in single player or dev, scripts never); maps, orders and scenarios as types; packs declaring which versions of a mod they're for.
 
---

## 5. Simulation

### 5.1 Building blocks
The engine knows **no game nouns**: no crops, no soil, no water. It provides a few generic building blocks, and every mod, `core` included, declares its things with them:

| Building block | What it is | Declared in a mod as |
|---|---|---|
| **Content type** | A kind of definition and its schema: crop species, planets, soil materials | `"type": "content_type"` + `schema` |
| **Quantity** | Something measurable over space: soil moisture, air temperature | `"type": "quantity"` + name, unit, default |
| **Object type** | Things in the world with an ID: a crop, a crate, the planet surface, and field layers (§5.4) | `"type": "object_type"` + `script` (extends `SimObject`); optional `shape`; other fields only if declared as settings |
| **Trait** | What an object *affords*: a contract listing the hooks it must (and may) provide | `"type": "trait"` + `required` / `optional` hook names; object types list their `traits` |
| **Action** | A verb: plant, water, harvest. Exists on its own, with a default procedure | `"type": "action"` + `script` (extends `Action`) + `target` + `params` |
| **Hook** | A method an object (or definition script) provides, called by a verb's procedure to fill in or change a step | `harvest_problem`, `harvest_yield`, `after_harvest`; a species' `on_harvest` |
| **Event** | Plain-data notice of something that happened | emitted by objects and actions |

- **Verbs, affordances, details.** A verb (action) exists on its own: name, icon, network message, rules, and the *default* way it happens. An object is subject to it by having a trait. The object fills in only the steps where it differs, through hooks, and most objects answer with data. So `core:harvest` is written once; an ordinary crop has no harvest code of its own; a mushroom log that isn't a crop at all can still be harvested (and stays in the world afterwards). A mod can also add a new verb to things it didn't make, by targeting an existing trait.
- **Traits are checked at startup:** an object type missing a required hook is reported, naming its mod.
- **Settings are checked at startup too.** An object type's JSON may only contain fields its script declares (`static func settings()`, each script only its own; base scripts' are added) or its traits declare (`"settings"` in the trait). So `"mode": "blnd"` or a misspelt `"blnd_m"` is an error naming the mod, not a silent default.
- **Inheritance:** an object type whose script extends another's inherits its traits and matches `object:<that type>` targets.
- **No singletons, no lookups by name.** A world starts empty; whoever sets it up (a scenario, a test, the server) creates its objects, e.g. a `core:planet_surface` that lands on a planet. Code asks for *what* it needs (a quantity at a position), or follows an ID it was given (a layer asks its owner), never for a specific object by type. The engine knows no planet, clock or day.
- Objects refer to each other **by ID, never by holding them**. Saving, networking and mod scripts all need IDs anyway.
- **Mods interact through shared names, not shared code.** A mod's sprinkler adds to `core:soil_moisture` the same way `core:water` does; a mod's crop reads it the same way core's crops do. Quantity, trait and object names are therefore part of the **mod API**: renaming or rescaling one is a breaking change.

### 5.2 The tick
A **`Simulation` node** (on the server only) drives a **`SimCore`** at a fixed **4 Hz**. Every tick advances time by the same amount, so tests run thousands of ticks instantly.

```
tick N:  1. every object with on_sim_tick() ticks:
            - reads the world as it was at the start of tick N
            - changes only its own state
            - changes shared state only through requests to its owner (§5.3)
         2. every owner resolves the requests it received
         3. the tick's events are flushed to listeners
         ──── consistent state for tick N+1 ────
```

- **Order doesn't matter within a tick:** everyone reads the same starting state, and requests are resolved by their owner. A mod never has to think about where it runs. *Test aid:* `SimCore.shuffle_tick_order` ticks objects in random order; results must not change.
- **Physics is not part of the tick.** The 60 Hz work belongs to physics nodes (§5.7); simulation objects only have `on_sim_tick`.
- **The engine only counts ticks.** The tick is the *t* in xyzt: one global time everything is measured against. Days are `core`'s business, and there are two kinds:
  - **Planet time** (where the sun is) is the same everywhere on a planet. The planet definition sets `day_length_minutes` (20 = 4,800 ticks); the `core:planet_surface` object turns ticks into hours and days and owns the formula layers that use them (temperature, light).
  - **Local time** (how fast things happen here) is a quantity, `core:time_rate` (1 = normal). A gravity well is a layer that sets it to 0.5, and a mod's chrono-greenhouse could set it to 2. Anything with rates "per day" (growth, thirst, evaporation) converts them with `local_time.gd`, which samples `core:time_rate` and `core:day_length` at the spot. A crop in a gravity well grows at half speed but sees the same sun.
  - The hour is *not* a quantity: it wraps around, so blending 23:00 and 01:00 would give noon.
- **Randomness:** one seeded generator in the world, so tests are repeatable.

### 5.3 Shared state: requests and owners
**The owner of a piece of state resolves conflicts over it, not the objects asking.** Requests come in three kinds:

| Kind | Example | Resolved by |
|---|---|---|
| **Add** | sprinkler +3, crop shade on a light field | summing: order never matters |
| **Take** from a limited supply | evaporation, crops drinking, two crops wanting the same nitrogen | if there's enough, everyone gets what they asked; otherwise everyone gets the same share of what's there. Never below zero. Takers can read what they got (`granted()`) on the next tick |
| **Exclusive** | two helpers grab the same crate | one wins (lowest ID), the other gets "denied" *(not built yet)* |

- **Anything that removes from a limited quantity is a take**, not a negative add (so evaporation can't drive soil below zero).
- Additions made this tick are available to takes in the same tick.
- Objects learn what they actually received on the next tick (250 ms later). Crops grow from the *condition* at their spot (moisture %), not from what they drank, so they don't need it sooner. If something ever does, an optional `on_resolved` step can be added after resolution.

### 5.4 Fields
A **field** is a quantity spread over space: soil moisture, air temperature, light, a mod's salinity. The engine only defines **the question** ("what is quantity Q at position (x, y, z), at tick t?") and the plumbing that answers it. Every implementation lives in mods.

**Quantities** are definitions (`"type": "quantity"`) with a name, unit, default (the value where nothing provides it) and optional min/max. `core` declares `core:soil_moisture` (%), `core:air_temperature` (°C), `core:light` and `core:daylight` (klux), `core:time_rate` (×) and `core:day_length` (real minutes).

**Field layers** provide a quantity inside a region. A layer is an object (extending the engine's `FieldLayer` interface), and **objects that affect a field own layers rather than being one**: a planter owns a soil-moisture layer, a greenhouse a climate layer, a heater a heat layer. Removing the owner removes its layers. Layer implementations in `core`:
- **stored grid** (`grid_layer.gd`; soil moisture adds evaporation): values every 1 m, interpolated; resolves add/take requests (§5.3)
- **world-wide formulas** (air temperature from the planet's daily curve, light, day length): owned by the `core:planet_surface`, which they read the planet from; computed, can answer for any tick, ignore requests
- **constant** (a greenhouse's 22 °C, a heater's +5 °C, a gravity well's 0.5 time rate), optionally narrowed to a sphere

**How layers combine at a position**, like layers in an image editor:

| Mode | Meaning | Examples |
|---|---|---|
| **Replace** | Inside my region the value is mine; what's below doesn't matter there | planter soil, farm zone soil |
| **Blend** | Like replace, but my edges fade into what's below over `blend_m` | greenhouse climate near the walls, a biome border |
| **Add** | I adjust whatever the stack below gives (negative allowed) | heater, lamp, shade cloth, rain |

1. The quantity's **default is the bottom** of every stack (what you get where nothing provides it).
2. Replace and blend layers covering the position **stack by size, smallest on top** (more local = more deliberate). Each mixes in with its weight (replace: 1, hiding everything below; blend: fading at its edges into what's below, the default included, so a lone gravity well still has a soft edge).
3. Add layers are added on top, so their order never matters.

So a planter straddling the farm zone's edge simply keeps its own soil inside its shape; it doesn't care where the zone ends.

- **`exclusive`:** "this space is mine". No other replace/blend layer of the same quantity may overlap it, **except the ones it sits on** (those that fully enclose it). Two greenhouses can't intersect, nor can a smaller climate layer go inside one, but a greenhouse can stand on open ground, and a zone can be drawn around it. Placement checks `fields.conflicts()` first and refuses with a clear reason; touching edges don't overlap.
- **Same-size overlaps** (neither exclusive) are resolved deterministically (the newer on top) with a warning naming both layers: we can't foresee every mod, so conflicts are made visible rather than impossible.
- **Requests follow contribution:** an add or take at a position is split between the replace/blend layers by their share of the value there (100 % to a planter inside its shape; 70/30 at a blended edge). Add layers receive no requests: you can't drink from a heater, and the default's share goes nowhere. What you read is what you change.
- **Handover:** a new stored layer starts from the value of the layers it covers (a planter starts with the ground's moisture), or from its `"initial"` value where nothing was there.
- **Time:** formula layers answer for any tick (forecasts); stored layers only know the present. No history is kept; logging values over time could be a feature later.
- **Mods add quantities freely:** crops sample whatever their species lists in `ranges`, so a mod's `mymod:salinity` plus a layer providing it is enough for any crop that mentions it to care.
- *Later:* a per-chunk index of layers for large maps, and packed per-chunk storage for big grids; both hidden inside the plumbing and `core`'s grid layer.

### 5.5 Actions and commands
- A **command** is plain data: `{action, target, params, player}`, e.g. `Command.make("core:water", Vector3(3, 0, 4), {"amount": 10})`. It can travel over the network as is.
- **Action vs command** = a function vs one call to it. The action is the verb's code, one per kind, living on the server in its mod. A command is one request to perform it. Keeping them apart means the network only carries data, the server only runs its own code (a tampered client can send bad requests but can't change what "harvest" does), clients don't need mod scripts to ask for things, and commands can be logged and replayed.
- An action's **target** is `"point"` (a position), `"object[<trait>]"` (any object with that trait), `"object:<type>"` (that type or its subtypes) or `"none"`. Its **params** are checked against the schema kinds of §4.3. Conditions ("is it ripe?") are not part of the target: the object's hooks answer them, with a reason.
- The engine checks target and params, then the action's `validate()` (which usually asks the object's hooks); if anything fails, a `command_rejected` event says why. Otherwise `apply()` runs, requests are resolved and events flushed.
- **Commands apply as soon as they arrive** (between ticks), so players don't wait for the next tick. Two commands on the same thing: first come, first served.
- **"What can I do with this?"**: `SimCore.actions_for(target)` lists the actions whose target matches. Menus are built from that, so a mod's new action shows up automatically.
- **Sources:** player input, robots and helpers, mod listeners, physics (e.g. `Trample(crop)`), the server console, tests. All produce the same commands.

### 5.6 Events and listeners
**Only the simulation emits events, and they only flow outward.** Listeners can read the state; the only way they can change it is by sending a command.

```
 SOURCES                                 SIMULATION (server only)              LISTENERS (read only)
 player input   ─┐                      on arrival: action ──────┐             presentation (3D, UI)
 robots/helpers ─┤                      each tick:               │             network → clients
 mod listeners  ─┼─► commands ─────────► 1. objects tick         ├─► events ─► mod listeners
 physics        ─┤                       2. owners resolve       │             tests, debug log
 console, tests ─┘                         (hooks called inside) ┘                  │
        ▲                                                                           │
        └──────────────────── listeners may only send commands ◄────────────────────┘
```

- **Events are plain data:** `{type: "crop_stage", crop: 42, stage: "mature", tick: 1830}`. The network, logs and tests all use them.
- **Flushed after every tick and every command**, so listeners always see a consistent state. Commands they send are queued and applied afterwards: no recursion, a tick always finishes. A runaway loop of listeners is stopped after 10,000 commands in a row.
- **Continuous values** (moisture, growth %) are **not** events: presentation reads them from the state; the network sends them as state changes (§9.1).
- Presentation listens to one **event source**: the local simulation on the server, or the network on a client.
- **Hooks vs listeners:** hooks run *inside* the tick or action and can change its result (a golden crop doubling its harvest); they can't send commands. Listeners run *after* and can only send commands.

### 5.7 Robots and creatures: the hybrid case
Things that move with physics are split in two:
- a **node** (`CharacterBody3D` with Jolt) for movement and collision at 60 Hz
- an **object** (`RobotState`, `CreatureState`) for everything else, ticking at 4 Hz

The node records movement ("moved 2 m"); on its next tick the object charges the energy cost from total weight and locomotion. A robot's **controller** (player input or helper logic) decides what it does by sending commands. Same robot, different brain.

### 5.8 Space: physics is the authority
**Where things are is the physics engine's business, not the simulation's.** A simulation without physics would be a stub, so the sim depends on physics (Jolt through `PhysicsServer3D`) and exposes pass-through queries for convenience. Verified by a spike: headless, no nodes, results immediately after creating, moving or removing a body, without a physics step; ~0.5 µs per point query, ~3 µs per radius query.

- **Placing:** `ctx.place(obj, position, shape)` gives an object a static body. Shapes are `{"box": [x, y, z]}` or `{"sphere": r}` (from the object type's `"shape"` or given when placing), standing on the position (bottom at the position, centred in x/z). Objects without a place (the planet surface, an order board) have no body.
- **Asking:** `objects_at(point)`, `objects_in(box)`, `objects_near(point, radius)`, `overlapping(shape, position)`, each with an optional **filter**: a trait or an object type (subtypes included). Results are sorted by ID. Touching isn't overlapping.
- **Moving:** `ctx.move(obj, position)` is a request, applied at the end of the tick, so during a tick everyone sees where things were when it started (§5.2).
- **Removing** an object frees its body (and its owned objects' bodies).
- **Each simulation has its own private space** unless the game passes the world's, so tests run on real Jolt without stepping and never see each other. *Requires* `physics/3d/run_on_separate_thread = false`.
- **Precision:** the sim's rules use simple shapes (biology is fuzzy). Exact shapes (a model's collision shape) can be added as another shape kind when placement against terrain needs them; the sim still only gets "fits" or "doesn't, because of X".
- **Field layers are not in physics:** they're data, not things, and sampled very often; they stay in `FieldIndex`.

---

## 6. Terrain

### 6.1 Our model is the truth
- **`TerrainShape`** stores the terrain as a **density field** in sparse chunks. Only chunks that contain terrain surface are stored.
- All edits go through it as **edit operations**: `dig_sphere(center, radius)`, `add_sphere(...)`, `flatten(area, height)`, …
- Edit operations are what gets synced and saved, not meshes.

### 6.2 Voxel Tools is the presentation
- Voxel Tools (smooth terrain, Transvoxel) reads `TerrainShape` and builds **meshes and collision** per chunk.
- After an edit, only affected chunks are rebuilt.
- Collision is built from the authoritative shape, so robots drive on the same terrain on every machine.

### 6.3 The terrain interface
Everything else in the game uses only this interface:
- `height_at(x, z)` / `surface_normal_at(...)` (nearest surface, for placement)
- `raycast(from, to)`
- `apply_edit(operation)`
- `soil_material_at(position)`
- `is_farmable(position)`

If Voxel Tools ever has to go, only the code behind this interface changes. Fallback: a heightmap renderer plus placed rock models.

### 6.4 Open points
- **Voxel size:** the terrain voxel size and the soil grid spacing are independent. Terrain may need a finer resolution (e.g. 0.5 m) for nice ditches and raised beds.
- **Map size and vertical range** per landing site.

---

## 7. Soil

- **Soil is not an engine concept:** each soil property is a **quantity** (§5.4) declared by `core`, provided by layers that farm zones and planters own. A mod adds a property (salinity, say) by declaring another quantity and something that provides it.
- **Sparse:** soil data exists only **near the surface** (a thin layer), and only in **farmable areas**. Created on demand.
- **Data points on a grid** (1 m spacing). Any position is **interpolated** from the nearest points, so players can plant anywhere, not on tiles.
- **Fields planned in `core`:**
  - `core:soil_moisture` (%) ✅ *built*
  - **soil material** (from the parent rock: e.g. basalt loam, perchlorate dust, sulfur crust); the material defines base element amounts
  - **temperature offset** from the air temperature
  - **element deltas** (changes from the material's base: fertilizer added, contamination removed), stored only where something changed
- **Light** is computed from the sun, time of day and season, not stored. Shade would be an add layer with a negative value.
- **Effects spread:** watering, fertilizing or a plant drawing nutrients affects nearby points with a falloff, through add and take requests. Crowded plants compete fairly, because takes are shared (§5.3).
- **Reading conditions for a crop:** the field values at its position, the environment (temperature, light), plus the planet atmosphere.

---

## 8. Navigation

- Uses **Godot's NavigationServer**. We don't write our own pathfinding.
- **One navigation region per terrain chunk.** After an edit, only affected chunks are re-baked, in the background.
- **One navigation map per locomotion type** (legs, tracks, jets), each baked with its own agent settings (max slope, step height, radius).
- **Bake inputs** come from our data: the terrain shape, plus movement properties (water, mud, ice, fences, structures).
- Navigation meshes are fully 3D, so caves and stacked floors work.
- **To verify with real terrain (§12.9):** re-baking a chunk after an edit is fast enough. Fallback: Godot's built-in A* classes on a grid.

---

## 9. Networking

Godot's high-level multiplayer (ENet). The **server** is authoritative (§9.2 covers who runs it). Three kinds of data, each synced the way that suits it:
 
### 9.1 Syncing

| Data | How it's synced |
|---|---|
| **World edits** (terrain shape) | **Sequenced operations.** The host numbers every edit; clients apply them in order to their own copy. Periodically, everyone computes a **checksum per chunk**; on a mismatch, the host resends that chunk's data. Small drifts get repaired, never "out of sync" game over. |
| **Moving things** (robots, creatures) | **Host state sync.** The host sends positions and state (Godot `MultiplayerSynchronizer`); clients interpolate. Jolt isn't deterministic across machines, so clients don't simulate these themselves. |
| **Slow simulation** (crops, machines, orders, planet time) | **Host simulates, clients receive changes:** the events (§5.6), plus per-chunk state changes for continuous values (field values such as moisture, crop growth) a few times a second. Clients don't simulate. |

- **Commands** from clients go to the host by RPC, are validated, then applied.
- **Joining mid-run:** the host sends a snapshot of the world state, then the client follows the normal update stream.
- No determinism is required anywhere. Checksums detect drift; resending repairs it.
 
### 9.2 Who runs the server
**We, the creators, run no servers.** Every server is **self-hosted** by players, Minecraft style. Same server code, two ways to run it:
 
| | Player-hosted | Standalone (headless) server |
|---|---|---|
| Runs on | A player's own machine, started from the game. The player then connects to it like everyone else | Any machine: a home server, a spare PC, a rented machine |
| Graphics, sound, UI | Yes (for the local player) | **None:** Godot's headless mode and a "dedicated server" export that strips visual assets |
| Shared save lives | On the host's machine *(open: copied to members?)* | **On the server.** This also answers the shared-save question for groups that use one |
| Online when | The host is playing | Always, so any friend can play when they like |
 
**Rules that make this work, from day one:**
- **The server never assumes a local player exists.** In a player-hosted game, the player who started it is a client like any other (connected through a local loopback): same commands, same validation, same updates.
- **Nothing on the server depends on presentation.** Simulation, physics, terrain collision and navigation must all run headless. (Already true by design, see §3, but to verify for Voxel Tools collision, §12.9.)
- **Time when nobody is online:** by default the server **pauses** when no players are connected, so orders don't expire while everyone's asleep. Configurable.
- **Finding a server:** no official server list. Players join by **address** (IP or hostname), plus optional **LAN discovery** for games on the same network.
- **Connecting across the internet** is up to the players (port forwarding, Tailscale, ZeroTier, …), as with Minecraft. *(Later, maybe: look into Steam networking, which connects players through Steam without router setup.)*
- **Server administration:** a config file (name, password, max players, autosave interval, pause-when-empty), the server's own `mods/` folder, and a few console commands (save, kick, list players). Script mods run on the server like any other host.

---

## 10. Saving

Two layers, both stored as **versioned JSON**:

1. **Shared save (meta):** reputation, money, unlocks, the crew's knowledge (manual), calendar, robot designs, owned equipment, and **changes at fixed locations**.
2. **Run save:** the current run's world state, so a run can be resumed.

- **Fixed locations** are saved as **differences from their base map**: terrain edit operations and soil deltas, plus landmarks. Saves stay small, and an updated base map still works with old saves.
- **Procedural sites** save the **seed** plus the differences, only while the run is in progress.
- Every save file has a **format version**. Loading an older version runs migration steps.
- **Where the shared save lives:** on a standalone server, it's the server's. For player-hosted games: *(open: on the host only, or copied to every member so anyone can host next time.)*

---

## 11. Project layout

```
grow_bots/
  grow_bots.md            design document
  ARCHITECTURE.md         this file
  TODO.md                 working list of bugs, decisions and next steps
  game/                   the Godot project
    project.godot
    .gutconfig.json       test settings
    addons/               third-party: mod_loader + JSON_Schema_Validator (Godot Mod Loader), gut (tests)
    mods-unpacked/
      GrowBots-Core/      the base mod: JSON content, scripts, assets, manual (§4)
    src/                  the engine: no content in here
      game.gd             autoload "Game": builds the content registry at startup
      main.tscn/.gd       placeholder main scene
      registry/           content registry and validation, Mod Loader bridge
      sim/                simulation framework (§5): SimCore, WorldState, SimObject, SimSpace, FieldLayer, FieldIndex, Action, Command
      terrain/            (planned) terrain model, edit operations, Voxel Tools adapter (§6)
      nav/                (planned) navigation baking (§8)
      net/                (planned) networking (§9)
      save/               (planned) saving and migrations (§10)
      presentation/       (planned) scenes and scripts that display the simulation
      ui/                 (planned) menus, HUD, the manual
    tests/
      unit/               GUT tests
      fixtures/mods/      small test mods: base, addon (overrides), broken, hooks (golden crop, mushroom log, vine)
```

- **Autoload order:** `ModLoaderStore`, `ModLoader` (must be first, Godot Mod Loader checks), then `Game`.
- **All rules live in mods.** The planet surface, the quantities and their layers (moisture grid, temperature, light and day-length formulas, climate, heat, time dilation), farm zones, planters, greenhouses, heaters, crops, crates, the `harvestable` trait and the plant/water/harvest actions are scripts in `GrowBots-Core/scripts/`, declared by its JSON. A mod can override any of them by ID.
- **Tests:** GUT (Godot Unit Test) for simulation code. Rules like "does this crop grow at 25 °C with low nitrogen" are tested without opening a 3D scene.
- **Naming:** Godot's GDScript style guide (snake_case files and functions, PascalCase classes).

**Running it** (from `grow_bots/`, with the Voxel Tools editor binary):
```
./godot.linuxbsd.editor.x86_64 --headless --path game --import                      # first time, or after adding classes
./godot.linuxbsd.editor.x86_64 --headless --path game -s addons/gut/gut_cmdln.gd    # all tests
./godot.linuxbsd.editor.x86_64 --headless --path game                               # main scene: list content, grow and harvest one crop
```

---

## 12. Next step: the world simulation

The first code is the **simulation alone**: headless, no physics, no robots, no 3D. Commands act directly on world objects. Robots come later as one more source of the same commands. The terrain sits behind its interface (§6.3), so a flat stand-in is enough for now; Voxel Tools comes later (§12.9).

**Status:** ✅ mods, registry, simulation framework (§5) with fields and layers, space through physics (§5.8), checked object settings, planet time and local time rate, temperature and light, soil moisture, farm zones, planters, greenhouses, heaters, crops, crates, and the plant / water / harvest actions, with tests. ⏳ soil material and temperature, orders, saving, scenarios, the runner, the debug viewer.

**Goal:** load `core` through Godot Mod Loader, set up a plot from a scenario, plant, water, let crops grow over in-game days, harvest into crates, deliver to an order, get it rated, save and load. All of it driven by tests and a command-line runner.

### 12.1 Mods and registry
- **Godot Mod Loader** loads `core` and any other mods (scripts, load order). ✅ *Done.*
- Our **registry** reads each loaded mod's `content/` JSON, validates it (required fields, types, referenced IDs exist) and reports errors by mod, file and field.
- The engine knows only `content_type`, `quantity`, `object_type`, `trait` and `action`; every other type and its schema is declared by `core`. ✅ *Done.*
- **Minimal `core` content:** 2 crops with different ranges, 1 soil material (declared, not used yet), 1 planet (air temperature curve, light curve), 1 crate ✅; 1 client, 1 test scenario ⏳.
- ✅ *Verified:* Godot Mod Loader runs on 4.7, works headless, and loads `core` as an ordinary mod.

### 12.2 Time
- Fixed 4 Hz tick (§5.2). ✅ *Planet time from the planet definition, local time from `core:time_rate`; there is no clock object.*
- **One in-game day = 20 real minutes** (4,800 ticks) on the test planet. Set per planet.
- Skipping time (tests, later sleeping or travel) just runs ticks without waiting.

### 12.3 Space and terrain
- Metres, Y up. **Chunks** of 16 × 16 m columns, planned for layer lookup, storage, navigation and sync. ⏳ *Not built: layers are kept in one list per quantity.*
- **`FlatTerrain`** implements the terrain interface: constant height, one farmable rectangle, `apply_edit` does nothing yet. ⏳ *For now the farmable area is wherever soil moisture is provided: a farm zone or a planter.*

### 12.4 Environment
- **Air temperature:** a daily curve from the planet JSON (cold at night, warm in the afternoon).
- **Light (klux):** zero at night, peak at noon, computed from the time of day.
- Not yet: seasons, weather, atmosphere effects.
- ✅ *Done as world-wide formula layers* (`core:air_temperature`, `core:light`, `core:daylight`). Crops judge light by `core:daylight`, the **day's peak**, not the current value; otherwise every night would count as a lack of light. *A stopgap:* noon shade and dusk shade count the same, and it ignores the local time rate. Better: crops add up the light they get over the day.

### 12.5 Soil
- Points every **1 m**, interpolated. Per point: **soil material ID, moisture %, temperature offset.** Elements come later.
- **Watering** adds moisture to nearby points, with a falloff.
- **Evaporation:** each tick moisture drops, faster when hot.
- No spreading between points yet.
- Soil temperature = air temperature + the point's offset.
- ✅ *Moisture done as `core:soil_moisture`, a stored grid layer owned by a farm zone or planter:* starts at 30 %, evaporates 15 %/day at 20 °C (5 % more per °C above, as a take), watering adds the amount at the point and half to the 4 neighbours. ⏳ Soil material and temperature offset.

### 12.6 Crops
- **Fitness per condition:** 1 inside the crop's range, falling off smoothly outside it.
- **Overall fitness = the lowest** of the per-condition scores (Liebig's law of the minimum): realistic, easy to explain in the manual, and it tells the player what's holding the crop back.
- **Growth** per tick = fitness × (local days per tick) ÷ `growth_days` (§5.2). Stages: **seed → sprout → growing → mature**, at fixed points of progress.
- **Quality** = running average of fitness while growing.
- **Health** drops while fitness is near 0 and recovers otherwise. At 0 the crop **withers**. Slow and clearly signposted, never a surprise.
- **Crops take up space:** a crop's body is a box of its species' `size_m` (crop A and B: 0.75 × 0.5 × 0.75 m). Planting refuses a spot where it would overlap anything placed (another crop or crop subtype, a heater); touching is fine. Neighbours often share soil points and compete through fair takes. *Later:* a plant taxonomy (strata such as ground cover, shrub, canopy; bounds that grow; trees shading through light layers).
- Mod hook: `on_harvest` (and the crop's `behavior` script, if any).
- ✅ *Done as `core:crop_plant`, which is `core:harvestable`.* Falloff outside a range: linear to 0 over half the range's width (at least 1 unit), so narrow-range crops are also less tolerant. Suffering below fitness 0.25; a full day of fitness 0 kills. Crops take what their species `consumes` per day (crop A: 5 %/day of moisture); `ranges` and `consumes` are keyed by quantity. The species' `behavior` script can define `static func on_harvest(ctx, crop, result)`.

### 12.7 Orders
- An order: **client, items** (crop, count, minimum quality), **deadline** in planet days (contracts follow the sun, not the local time rate).
- `Deliver(crate, order)` counts the crate's contents towards the order.
- At completion or the deadline, the order board (an object the world is set up with) gives an **outcome tier** (e.g. missed, partial, good, excellent) from count, quality and timing, as an `order_rated` event. Reputation comes later.

### 12.8 Saving, scenarios and tests
- **Saving:** every state class has `to_dict()` / `from_dict()`; the world is written as JSON with a `"version"` field. **Required test:** save → load → save gives identical files.
- **Scenario:** a JSON in a mod describing the starting world: plot, delivery point, items (crates, seeds), orders.
- **Headless runner:** loads mods and a scenario, runs a script of timed commands, prints events and a summary:
  `godot --headless -- --scenario=core:test_plot --script=plant_and_harvest.json`
- **GUT tests:** fitness math, fields (adds, fair takes, never negative), command validation, tick order not changing results, save round-trip, and one full loop (plant → water → grow → harvest → deliver → rated).
- **Debug viewer:** a top-down 2D view of the plot: soil moisture as color, crops as dots, time-speed buttons. For tuning numbers by eye. Reads the event source like any presentation.

### 12.9 Later milestones
In rough order, each building on the previous one:
1. **Networking:** server and clients, host as client; snapshot on join, events, per-chunk state changes (§9.1).
2. **Robots:** a robot is a node plus a state object, sending the same commands, with reach and action durations.
3. **Real terrain**, checking:
   - Voxel Tools builds meshes and collision from **our own** shape data, and updates chunks after edits.
   - A Jolt `CharacterBody3D` robot drives correctly on it, before and after edits.
   - Navigation: a chunk is re-baked after an edit and an agent finds a path across it, fast enough.
   - Performance while editing and driving.
   - Export for Linux and Windows with Voxel Tools' export templates.
   - Headless: collision and navigation on a standalone server, without rendering.
   - *Optional:* the same with the GDExtension on official Godot, to know whether switching later is viable.

   If something fundamental fails, use the fallback (heightmap plus placed rock models). The terrain interface keeps the rest unchanged.

**Why the module for now:** it's the author's main, most tested version, and feature-complete. Its drawbacks (custom editor and export templates, waiting for their release to upgrade Godot) are acceptable, and switching to the GDExtension later is cheap: same classes, and the terrain interface (§6.3) isolates the rest of the game. If we ever compile our own export templates (e.g. for Godot's built-in encryption), adding the module to that build costs almost nothing.

---

## 13. Open technical questions

- Terrain voxel size, map size and vertical range per landing site.
- Where the shared save lives in player-hosted multiplayer.
- Simulation tick rate (4 Hz is a starting value) and day length (20 real minutes).
- Maximum number of players (likely 4) and drop-in/drop-out handling.
- Protecting manual content from datamining (see `grow_bots.md`, open questions).
- Exclusive requests (§5.3): designed, not built until something needs them.
- Per-chunk layer index and packed grid storage, once maps get large (§5.4).
- Placing things (planters, greenhouses) is a method on the object for now; it should become actions with the placement checks in `validate()`.
- Hook script for crop species: currently a `static func` in a `behavior` script; may become an object-type subclass instead.
- **Extensibility gaps** (meta review, see `TODO.md`): quantities are numbers only (no vectors such as wind, no categories such as soil type); moving stuff between owners (flow) needs the take-now, add-granted-next-tick pattern to conserve amounts.
- **Physical space vs field exclusivity:** two greenhouses can't overlap only because their temperature layers are exclusive. "Two things can't occupy the same spot" now has a home (§5.8): greenhouses, planters and farm zones should get bodies, with rules for what blocks what (a crop stands *inside* a planter; a planter may not cut through a greenhouse wall). Then `exclusive` stays only for "this quantity can't be shared".
- **Requests into layers that store nothing are lost:** a take or add is split by share, and the part going to a formula or constant layer vanishes. Should only storing layers receive requests, with shares recomputed among them?
- **Saving vs handover:** re-attaching a stored layer on load would reset it to the values below. Loading needs a restore path that skips the handover (§12.8).
- **Two kinds of day** (§5.2): `growth_days` counts local days, order deadlines count planet days. The UI must say which one it means ("matures in about 2 days at current conditions").
- Per-tick cost: every crop and moisture point samples `core:time_rate` and `core:day_length` each tick. Fine at test sizes; cache per chunk if it shows up in profiles.
