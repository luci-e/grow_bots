# Grow Bots — TODO

Working list. Decisions go to `ARCHITECTURE.md`; this file only tracks what's left.
Roughly in order within each section.

## Bugs (small, fix first)
- [ ] **Blend edge with nothing below is hard.** The quantity's default should act as the bottom layer, so a lone blend layer (the gravity well on `core:time_rate`) fades out. Add a test for the edge value. (§5.4)
- [ ] **`granted()` can report a stale or wrong amount.** The "taken from" record is only replaced when someone takes, and resolution also runs after every command. Keep it per requester and clear it each resolution. (§5.3)
- [ ] **Crop spacing ignores subtypes.** `plant.gd` uses `objects_of_type("core:crop_plant")`; a modded vine doesn't block planting. Check by trait or `is_a` instead.
- [ ] **Object-type settings are unvalidated.** Let object types (or their scripts) declare a schema for their extra fields (`mode`, `blend_m`, `radius_m`, `value`, ...), and reject unknown `mode` strings.

## Engine gaps (from the meta review; do with the bugs)
- [ ] **What's near:** generic place for objects (optional `position`, or `bounds()` for things with an extent) and `ctx.objects_near(pos, radius, trait_or_type)`, matching subtypes. Linear scan is fine for run sizes; a grid/BVH later behind the same call. Replaces `crop_near` (fixes the spacing bug). Needed for pollination, companion planting, robots finding work.
- [ ] **Quantity kinds:** `number` (now), `vector` (wind, water flow; replace/blend/add all work, blend = lerp), `category` (soil type, biome; replace only, no blend or add). `sample()` returns the quantity's kind.
- [ ] **Flow / transport between owners** (planter → ground, tank → channel → field): pattern = take this tick, add what was `granted()` next tick. Conserves water, 1-tick lag. Depends on the `granted()` fix. Movers give away at most ~¼ of the difference per tick (stability). Flow inside one grid is just the grid's own tick. A one-step "transfer" request only if the lag ever matters.

## Decisions needed
- [ ] **Physical space vs field exclusivity.** Who says "two things can't stand in the same spot"? Proposal: a space/occupancy check (later physics or the voxel grid) for placement; `exclusive` stays only for "this quantity can't be shared".
- [ ] **Requests into layers that store nothing.** Drop the formula/constant shares and recompute among storing layers, or keep "what you read is what you change"?
- [ ] **Restore on load** without the handover (needed before saving).
- [ ] **Light for crops:** replace `core:daylight` (the day's peak) with light accumulated over the local day?
- [ ] **What happens to a planter's water when it's removed:** lost (now) or handed back to the ground?
- [ ] **UI wording for the two kinds of day** (local growth days vs planet-day deadlines).

## Next features (§12)
- [ ] **Placement as actions:** `place()` / `land()` become actions with checks in `validate()`, rejection reasons and events.
- [ ] **Scenarios:** a JSON in a mod that lists the starting world (planet surface, farm zone, crates, seeds, orders). Replaces the hand-made setup in tests and the demo; checks there is exactly one planet.
- [ ] **Soil:** soil material (uses `default_soil` and `core:loam`, currently unused), temperature offset; probably as quantities from layers.
- [ ] **Orders:** order board object, `Deliver(crate, order)`, outcome tiers, deadlines in planet days.
- [ ] **Saving:** `to_dict()` / `from_dict()`, versioned JSON, round-trip test (save → load → save identical).
- [ ] **Headless runner:** scenario + timed command script, prints events and a summary.
- [ ] **Debug viewer:** top-down 2D plot, moisture as color, crops as dots, time-speed buttons.

## Performance (when it matters)
- [ ] Per-chunk layer index (now one flat list per quantity).
- [ ] Packed per-chunk grid storage.
- [ ] Cache `time_rate` / `day_length` per chunk or per tick; every crop and moisture point samples them each tick (demo: ~25 s for 3 days, 1 crop).

## Not yet built, designed
- [ ] Exclusive requests ("one robot grabs the crate"). (§5.3)
- [ ] Crop hook style: `static func` in a `behavior` script vs an object-type subclass.

## Later milestones (§12.9)
- [ ] Networking: host as client, snapshot on join, events, per-chunk state changes.
- [ ] Robots: node + state object, same commands, reach and durations.
- [ ] Real terrain with Voxel Tools (meshes, collision, navigation, headless, exports).

## Open design questions (`grow_bots.md`, §13)
- [ ] Voxel size, map size, vertical range per site.
- [ ] Where the shared save lives in player-hosted games.
- [ ] Max players (likely 4), drop-in/drop-out.
- [ ] Protecting manual content from datamining.
- [ ] Does the calendar advance only during runs? Long-term calendar?
