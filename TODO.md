# Grow Bots — TODO

Working list. Decisions go to `ARCHITECTURE.md`; this file only tracks what's left.
Roughly in order within each section.

## Done
- [x] Blend edge with nothing below: the default is now the bottom of every stack.
- [x] `granted()` keeps each requester's answer until it takes again.
- [x] Crop spacing: crops are boxes in physics; subtypes and other things (heaters) block planting.
- [x] Object-type settings are declared by scripts and traits and checked at startup.
- [x] What's near: space through physics (§5.8): `objects_at / in / near`, `overlapping`, filters by trait or type.
- [x] Gameplay and presentation (§4.6): `presentation` types, `providers_of` / `provider_of`, `ref_any`, gameplay fingerprint, `core:visual`.

## Engine gaps (from the meta review)
- [ ] **Quantity kinds:** `number` (now), `vector` (wind, water flow; replace/blend/add all work, blend = lerp), `category` (soil type, biome; replace only, no blend or add). `sample()` returns the quantity's kind.
- [ ] **Flow / transport between owners** (planter → ground, tank → channel → field): pattern = take this tick, add what was `granted()` next tick. Conserves water, 1-tick lag. Depends on the `granted()` fix. Movers give away at most ~¼ of the difference per tick (stability). Flow inside one grid is just the grid's own tick. A one-step "transfer" request only if the lag ever matters.

## Decisions needed
- [ ] **Physical space vs field exclusivity.** Space now exists (§5.8). Give greenhouses, planters, farm zones bodies, and decide what blocks what (collision layers: a crop stands inside a planter; a planter can't cut through a greenhouse wall). Then `exclusive` is only for "this quantity can't be shared".
- [ ] **Plant taxonomy:** strata (ground cover, shrub, canopy...), bounds that grow with the crop, trees shading through light add layers, maybe several boxes per plant (trunk + crown).
- [ ] **Requests into layers that store nothing.** Drop the formula/constant shares and recompute among storing layers, or keep "what you read is what you change"?
- [ ] **Restore on load** without the handover (needed before saving).
- [ ] **Light for crops:** replace `core:daylight` (the day's peak) with light accumulated over the local day?
- [ ] **What happens to a planter's water when it's removed:** lost (now) or handed back to the ground?
- [ ] **UI wording for the two kinds of day** (local growth days vs planet-day deadlines).

## Next features (§12)
- [ ] **Playable demo:** flat terrain, placeholder visuals through a `Visuals` node (§4.6), a driven robot, plant / water / harvest / deliver, one order, HUD (time, deadline, crop inspect with its limiting factor), moisture shown on the ground.
- [ ] **Content reload:** build a new registry, check, swap (presentation any time; gameplay in single player / dev; scripts never).
- [ ] **Maps, orders, scenarios as core types**; order text as a presentation type (also translations); packs declaring the mod versions they're for.
- [ ] **Voxel Tools spike:** Jolt collision in private spaces, headless server collision, exports with the custom build, edit cost.
- [ ] **Placement as actions:** `place()` / `land()` become actions with checks in `validate()`, rejection reasons and events.
- [ ] **Scenarios:** a JSON in a mod that lists the starting world (planet surface, farm zone, crates, seeds, orders). Replaces the hand-made setup in tests and the demo; checks there is exactly one planet.
- [ ] **Soil:** soil material (uses `default_soil` and `core:loam`, currently unused), temperature offset; probably as quantities from layers.
- [ ] **Orders:** order board object, `Deliver(crate, order)`, outcome tiers, deadlines in planet days.
- [ ] **Saving:** `to_dict()` / `from_dict()`, versioned JSON, round-trip test (save → load → save identical).
- [ ] **Headless runner:** scenario + timed command script, prints events and a summary.
- [ ] **Debug viewer:** top-down 2D plot, moisture as color, crops as dots, time-speed buttons.

## Performance (when it matters)
- [ ] Per-chunk layer index (now one flat list per quantity). Or put layers in physics as areas: point queries cost ~0.5 µs.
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
