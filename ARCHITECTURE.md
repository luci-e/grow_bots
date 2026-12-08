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
| Physics | Jolt (already set in the project) |
| Soil data | Our own sparse structure, near the surface, only in farmable areas, interpolated |

---

## 2. Principles

1. **The server is in charge, and every player is a client.** One server runs the real simulation. Every player, including whoever started the server, connects to it as a client, sends commands and receives results. **Single player is a server on your own machine with only you connected,** so multiplayer exists from day one.
2. **Data is the truth, scenes are the view.** Game rules and state live in plain data objects. Nodes and scenes display them, and handle what the engine is good at (physics, rendering, animation, input, UI).
3. **The game is a mod of itself.** The engine code (simulation framework, registry, networking, saving) contains no content at all. Every crop, creature, part, planet, client and manual page, and any behavior specific to them, lives in mods. Our own content is simply the first mod, called `core`. This guarantees the modding system can do everything the game does.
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
│                soil, crops, robots, items, orders, clock   │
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
- The **engine** is the framework: simulation, terrain, soil, navigation, networking, saving, UI shell. It knows *how* crops grow, not *which* crops exist.
- **All content is in mods.** Our own content is the base mod, **`core`**. It's loaded first, but otherwise it's an ordinary mod with no special powers.
- Other mods load after `core` in a defined order. They can **add** definitions, **override** existing ones by ID, and even replace `core` entirely (a total conversion).
- Same idea as Factorio (whose own content is the "base" mod) and RimWorld ("Core").
 
### 4.2 What a mod contains
```
mods/core/
  mod.json                 name, version, dependencies, load order
  content/                 JSON definitions, one folder per type
    elements/  gases/  crops/  creatures/  parts/  tools/
    machines/  structures/  planets/  locations/  clients/
  scripts/                 GDScript behaviors (optional)
  assets/                  models, textures, sounds, manual illustrations
  manual/                  manual page text
```
- **Data** (JSON): definitions with fields the engine understands.
- **Scripts** (GDScript, optional): behavior that data can't express. A definition points to its script, e.g. `"behavior": "core:scripts/crops/ember_vine.gd"`.
- A mod can be **data only**, **scripts only**, or both.
 
### 4.3 IDs and validation
- Every definition has a **namespaced ID**: `core:ember_vine`, `core:frame_m_hauler`, `mymod:glow_melon`.
- Every JSON file is **validated** on load (required fields, types, references to other IDs exist). Errors name the mod, file and field. A broken mod is reported, not a crash.
- Manual pages reference their definition by ID, so a modded plant brings its own manual entry.
 
### 4.4 Scripting API: extension points
Scripts plug into defined **extension points** instead of patching engine code, as **hooks**, **listeners** or whole new **systems** (§5.4, §5.5). *Candidates:*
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
- **All players need the same mods and versions.** The host checks this when someone joins.
- Simulation scripts **run on the host only** (host-authoritative), so they don't need to be deterministic.
- **Joining with different mods:** the server sends its **mod list**. For each mod the player is missing or has in a different version, the game shows the mod's self-description and where to get it, and the player chooses. Optionally the server can offer the mod files directly, but only after the player explicitly accepts.
- **Each mod describes itself** in `mod.json`: required name, ID and version; optional description, author, homepage, download link, checksum, dependencies.
- **Loader:** we use the community **Godot Mod Loader** instead of writing our own. Its manifest format becomes our `mod.json`. *(To verify: it supports Godot 4.7, and loading our own base content as a mod.)*
 
**Example definition (placeholder):**
```json
{
  "id": "core:crop_a",
  "type": "crop",
  "name": "Crop A",
  "metabolism": "oxygen_photosynthesis",
  "ranges": {
    "moisture_pct": [20, 40],
    "temperature_c": [10, 25],
    "light_klux": [30, 100]
  },
  "elements": { "N": "likes", "Na": "avoids" },
  "growth_days": 2,
  "processing": ["core:washer"],
  "behavior": null
}
```
 
---

## 5. Simulation

### 5.1 Structure
- A single **`Simulation` node** (on the server) owns all simulation objects and advances them.
- **State objects** are **`RefCounted`** classes with typed fields: plain data, no scene tree, no rendering. They don't emit signals and don't know who is listening.
- **Systems** hold the logic: `ClockSystem`, `EnvironmentSystem`, `SoilSystem`, `CropSystem`, `OrderSystem`, … Each tick, systems run in a **fixed order** (§5.5) and update the state.
- **Two tick rates:**
  - **Physics:** 60 Hz, handled by Godot and Jolt (robots, creatures). On the server, physics is one more source of commands (e.g. `Trample(crop)`).
  - **Simulation tick:** fixed **4 Hz**, for the clock, environment, soil, crops, orders, machines, energy bookkeeping. Every tick advances time by the same amount, so tests can run thousands of ticks instantly.
- The **game clock** (in-game days, seasons, order deadlines) is part of the simulation and saved with it.
- **Randomness:** one seeded random generator, stored in the world, so tests are repeatable. (Networking doesn't need determinism.)

### 5.2 Commands
- Every action is a **command object**: `Plant(point, crop)`, `Water(point, amount)`, `Harvest(crop)`, `Deliver(crate, order)`, later `UseTool(robot, hand, target)`, `Dig(position, radius)`, …
- A command has `validate(world) → error or null` and `apply(world)`. A rejected command produces a `command_rejected` event with the reason.
- **Sources:** player input, robots and helpers, mod listeners, physics, the server console, tests. All produce the same commands.
- Clients send commands to the server by RPC. The server **applies a command as soon as it arrives** (between ticks, on the main thread) and sends its events right away, so actions don't wait up to 250 ms for the next tick.
- Two commands on the same thing: first come, first served; the second is rejected.

### 5.3 Event flow
**Only the simulation emits events, and they only flow outward.** Listeners can read the state; the only way they can change it is by sending a command.

```
 SOURCES                              SIMULATION (server only)                LISTENERS (read only)
 player input   ─┐                   on arrival: apply command ──┐            presentation (3D, UI)
 robots/helpers ─┤                   each tick:                  │            network → clients
 mod listeners  ─┼─► commands ──────► systems in fixed order:    ├─► events ─► mod listeners
 physics        ─┤                      clock → environment →    │            tests, debug log
 console, tests ─┘                      soil → crops → orders ───┘                 │
        ▲                               (mod hooks called inside)                  │
        └──────────────── listeners may only send commands ◄───────────────────────┘
```

- **Events are plain data:** `{type: "crop_stage", crop: 42, stage: "mature", tick: 1830}`. The network, logs and tests all use the same format.
- **Kinds:** results of commands (`planted`, `watered`, `harvested`, `delivered`, `command_rejected`) and changes found by systems (`crop_stage`, `crop_withered`, `day_started`, `order_deadline`, `order_rated`).
- **Systems don't react to each other's events.** They read the state directly: `OrderSystem` reads the clock to find deadlines instead of waiting for a "new day" event. Chain effects (a withered crop poisons the soil, which hurts its neighbours) happen through state on the next tick. No event cascades, and the order of everything in a tick is clear.
- **Events are flushed at the end of each tick** (and after each command), so listeners always see a complete, consistent state. Their commands run afterwards: no recursion, a tick always finishes.
- **Continuous values** (moisture, growth %) are **not** events. Presentation reads them from the state; the network sends them as state changes (§9.1).
- Presentation listens to one **event source**: the local simulation on the server, or the network on a client. It can't tell the difference.

### 5.4 Mods: hooks and listeners
Mod scripts plug in at two points (the extension points of §4.4):

| | **Hooks** | **Listeners** |
|---|---|---|
| Run | **Inside** the tick, called by a system at a fixed point | **After** the tick, on the flushed events |
| Example | `crop.on_harvest(ctx) → yield`: a cursed crop refuses at night, a fertilizer doubles the yield | after `harvested`, a helper script replants |
| Can | Read the world, change the result of what the system is doing | Read the world, send commands |
| Can't | Send commands or emit events (the system emits them) | Change state directly |

Hooks must be fast: they run on the server for every crop, every tick where they apply.

### 5.5 Systems and their order
- Systems **register** with a position relative to others: `{"id": "mymod:sprinkler", "after": ["core:soil"], "before": ["core:crops"]}`.
- The registry sorts them once at load. If the constraints can't be satisfied, it reports an error naming the mods involved.
- `core`'s own systems register the same way, so a mod can add a step anywhere in the tick.

### 5.6 Entities and IDs
- Every simulation object gets a **unique integer ID** from the world.
- Objects refer to each other **by ID, never by direct reference.** Saving, networking and mod scripts need IDs anyway, and this avoids reference cycles between RefCounted objects.
- `WorldState` keeps a dictionary from ID to object, plus a lookup per type.

### 5.7 Main simulation objects
| Object | Holds |
|---|---|
| `WorldState` | Everything for the current run: terrain, soil, atmosphere, entities |
| `TerrainShape` | The authoritative terrain shape (§6) |
| `SoilField` | Sparse soil data near the surface (§7) |
| `Atmosphere` | Planet gas mix and pressure; season and time-of-day modifiers |
| `CropState` | One planted crop: definition ID, position, growth, quality, health |
| `RobotState` | Assembled parts, derived stats (weight, slots, energy use), batteries, held tools, cargo |
| `ItemState` | Any carryable thing: crate (with contents), tool, battery, tow cable |
| `StructureState` | Placed machines and structures, their inputs, outputs and effects |
| `CreatureState` | Fauna: species, behavior state, tameness |
| `OrderState` | Active order: client, requested crates, deadline, progress |
| `MetaState` | Shared save: reputation, money, unlocks, knowledge, calendar, fixed-location changes |

### 5.8 Robots and creatures: the hybrid case
Things that move with physics are split in two:
- a **node** (`CharacterBody3D` with Jolt) for movement and collision, which owns the position
- a **state object** (`RobotState`, `CreatureState`) for everything else

The node reports movement to the state ("moved 2 m"); the state computes the energy cost from total weight and locomotion. A robot's **controller** (player input or helper logic) decides what it does. Same robot, different brain.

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

- **Sparse:** soil data exists only **near the surface** (a thin layer), and only in **farmable areas**. Stored per chunk, created on demand.
- **Data points on a grid** (e.g. 1 m spacing). Any position is **interpolated** from the nearest points, so players can plant anywhere, not on tiles.
- **Per point:**
  - a **soil material ID** (from the parent rock: e.g. basalt loam, perchlorate dust, sulfur crust). The material defines base element amounts.
  - **dynamic values:** moisture, temperature offset, and **element deltas** (changes from the material's base: fertilizer added, contamination removed). Deltas are stored only where something changed.
- **Light** is not stored: it's computed from the sun's position, shade, and time of day/season.
- **Effects spread:** watering, fertilizing or a plant drawing nutrients affects nearby points with a falloff. Crowded plants naturally compete.
- **Reading conditions for a crop:** interpolated moisture, temperature, light, element amounts at its position, plus the planet atmosphere.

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
| **World edits** (terrain, soil changes) | **Sequenced operations.** The host numbers every edit; clients apply them in order to their own copy. Periodically, everyone computes a **checksum per chunk**; on a mismatch, the host resends that chunk's data. Small drifts get repaired, never "out of sync" game over. |
| **Moving things** (robots, creatures) | **Host state sync.** The host sends positions and state (Godot `MultiplayerSynchronizer`); clients interpolate. Jolt isn't deterministic across machines, so clients don't simulate these themselves. |
| **Slow simulation** (crops, machines, orders, clock) | **Host simulates, clients receive changes:** the events (§5.3), plus per-chunk state changes for continuous values (moisture, growth) a few times a second. Clients don't simulate. |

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
  game/                   the Godot project
    project.godot
    addons/               third-party plugins (e.g. GUT for tests)
    mods/core/            the base mod: JSON content, scripts, assets, manual (§4)
    src/                  the engine: no content in here
      registry/           mod loading, content registry, IDs, validation, mod API
      sim/                simulation objects and the Simulation node (§5)
      terrain/            terrain model, edit operations, Voxel Tools adapter (§6)
      soil/               soil field (§7)
      nav/                navigation baking (§8)
      net/                networking (§9)
      save/               saving and migrations (§10)
      presentation/       scenes and scripts that display the simulation
      ui/                 menus, HUD, the manual
    tests/                automated tests
```

- **Tests:** GUT (Godot Unit Test) for simulation code. Rules like "does this crop grow at 25 °C with low nitrogen" are tested without opening a 3D scene.
- **Naming:** Godot's GDScript style guide (snake_case files and functions, PascalCase classes).

---

## 12. Next step: the world simulation

The first code is the **simulation alone**: headless, no physics, no robots, no 3D. Commands act directly on world objects. Robots come later as one more source of the same commands. The terrain sits behind its interface (§6.3), so a flat stand-in is enough for now; Voxel Tools comes later (§12.9).

**Goal:** load `core` through Godot Mod Loader, set up a plot from a scenario, plant, water, let crops grow over in-game days, harvest into crates, deliver to an order, get it rated, save and load. All of it driven by tests and a command-line runner.

### 12.1 Mods and registry
- **Godot Mod Loader** loads `core` and any other mods (scripts, load order).
- Our **registry** reads each loaded mod's `content/` JSON, validates it (required fields, types, referenced IDs exist) and reports errors by mod, file and field.
- It also registers **systems** and sorts them (§5.5).
- **Minimal `core` content:** 2 crops with different ranges, 1 soil material, 1 planet (air temperature curve, light curve), 1 crate, 1 client, 1 test scenario.
- **To verify first:** Godot Mod Loader runs on 4.7, works headless, and loads `core` as an ordinary mod.

### 12.2 Time
- Fixed 4 Hz tick (§5.1).
- **One in-game day = 20 real minutes** (4,800 ticks). Tunable.
- Skipping time (tests, later sleeping or travel) just runs ticks without waiting.

### 12.3 Space and terrain
- Metres, Y up. **Chunks** of 16 × 16 m columns (soil storage now; navigation and sync later).
- **`FlatTerrain`** implements the terrain interface: constant height, one farmable rectangle, `apply_edit` does nothing yet.

### 12.4 Environment
- **Air temperature:** a daily curve from the planet JSON (cold at night, warm in the afternoon).
- **Light (klux):** zero at night, peak at noon, computed from the time of day.
- Not yet: seasons, weather, atmosphere effects.

### 12.5 Soil
- Points every **1 m**, interpolated. Per point: **soil material ID, moisture %, temperature offset.** Elements come later.
- **Watering** adds moisture to nearby points, with a falloff.
- **Evaporation:** each tick moisture drops, faster when hot.
- No spreading between points yet.
- Soil temperature = air temperature + the point's offset.

### 12.6 Crops
- **Fitness per condition:** 1 inside the crop's range, falling off smoothly outside it.
- **Overall fitness = the lowest** of the per-condition scores (Liebig's law of the minimum): realistic, easy to explain in the manual, and it tells the player what's holding the crop back.
- **Growth** per tick = fitness ÷ `growth_days`. Stages: **seed → sprout → growing → mature**, at fixed points of progress.
- **Quality** = running average of fitness while growing.
- **Health** drops while fitness is near 0 and recovers otherwise. At 0 the crop **withers**. Slow and clearly signposted, never a surprise.
- One crop per soil point (1 m spacing).
- Mod hook: `on_harvest` (and the crop's `behavior` script, if any).

### 12.7 Orders
- An order: **client, items** (crop, count, minimum quality), **deadline** in game days.
- `Deliver(crate, order)` counts the crate's contents towards the order.
- At completion or the deadline, `OrderSystem` gives an **outcome tier** (e.g. missed, partial, good, excellent) from count, quality and timing, as an `order_rated` event. Reputation comes later.

### 12.8 Saving, scenarios and tests
- **Saving:** every state class has `to_dict()` / `from_dict()`; the world is written as JSON with a `"version"` field. **Required test:** save → load → save gives identical files.
- **Scenario:** a JSON in a mod describing the starting world: plot, delivery point, items (crates, seeds), orders.
- **Headless runner:** loads mods and a scenario, runs a script of timed commands, prints events and a summary:
  `godot --headless -- --scenario=core:test_plot --script=plant_and_harvest.json`
- **GUT tests:** fitness math, evaporation, command validation, system ordering, save round-trip, and one full loop (plant → water → grow → harvest → deliver → rated).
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
