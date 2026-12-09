# Grow Bots — Design Notes
 
*Status: v0.1, first brain dump. Each section gets expanded later.*
 
---
 
## 1. Pitch
 
Small farming robots are sent to alien planets to grow crops. Each planet has its own terrain, its own plants, and local fauna that gets in the way. Each run is an order from a client, with a delivery date. How well you fill it decides the outcome and builds your reputation. Players can play co-op online with friends, and there is no violence in the game.
 
## 2. Core pillars
 
- **Short sessions:** one run takes about 30–60 minutes.
- **Consistent world, two ways to play:** fixed, persistent locations where your work has lasting effects, and procedurally generated landing sites for roguelike runs (§6).
- **Meta-progression:** some things carry over between runs.
- **Automation:** a must. Hybrid: you control one robot, helper bots and structures take over repetitive work (see §8).
- **Non-violent:** fauna is deterred and never harmed.
- **Cozy, no fail state:** a chill, cute, relaxing game. A run can go better or worse, but it can't be lost.
- **Online multiplayer:** co-op over the internet.
- **Easy to succeed, deep to master:** basic tools and rules are always enough to complete an order. Deeper layers (better instruments, more detailed soil chemistry, picky crops) are optional, unlocked gradually, and only raise the quality ceiling.
- **Discovery and learning:** the in-game manual (§12) is a core part of the game. Players learn real science (soil chemistry, plant biology) and discover alien plants and creatures through research.
- **Relaxing, not a chore, not a competition:** time well spent with friends. No pressure to optimize, and no competing against other players.
 
## 3. Tech
 
- **Engine:** Godot 4.7.2 (stable). The project lives in `game/`.
- **3D**, Forward+ renderer, Jolt physics
- **Networking:** **self-hosted servers, Minecraft style.** We run no official servers. A player can start a server from the game and play on it (friends join), or run a standalone headless server on any machine so it's always online. Every player, host included, is a client of the server. Uses Godot's built-in high-level multiplayer. Details in `ARCHITECTURE.md`.
  - **Shared save files:** the save (reputation, unlocks, company progress) belongs to the group, not just to the host.
  - *(TBD: max players, likely 4; drop-in/drop-out mid-run; whether any member of the group can host the shared save; Steam integration later)*
- **Data-driven content:** crops, creatures, parts and manual pages are defined as data files, not hard-coded. This makes adding content easy and makes the game naturally moddable.
- **Camera:** two modes you can switch between.
  - **Over-the-shoulder:** third-person behind your robot, for hands-on work.
  - **Drone view:** a high top-down view, for planning, placing structures and giving helper bots orders. In the fiction, it could be an actual camera drone your robot launches.
 
## 4. Setting & story
 
- **The players are a group of friends who remotely operate farming robots.** Most planets can't support life, so nobody goes there in person. The robots go instead, and the friends drive them from close by. It's a little meta: the player characters are the players themselves.
- **The spaceship lands and is the hub of every run.** The friends live and work inside it and operate the robots from there. The ship is:
  - the power source: a nuclear generator, so effectively infinite energy at the ship (see Energy in §8)
  - the cargo hold: finished crates are loaded into the ship, which carries them to the client
  - the place where robots are built, repaired and recharged
- **The crew can step outside in an emergency.** If a robot gets wrecked or runs out of power, a friend can come out in a little spacesuit to fix it. The humans are playable during these moments.
  - It should be rare, and fun because humans are slow and clumsy in their suits. No oxygen timer or danger, just comic awkwardness.
  - *(TBD: what humans can do besides repairs and bringing batteries)*
- **The ship is also home between runs.** The friends hang out there between orders. It holds the order board, the market and the garage where robots are assembled and painted. *(TBD: can the ship be decorated or upgraded?)*
  - Remote control also explains things for free. A robot getting stuck or wrecked is no tragedy (it's a machine), the drone view is just another remote camera, and there's no boss, only a crew of friends.
- **Why travel to other planets?** Because that's where the crops are:
  1. **Native crops only grow where they evolved.** They need their own air, light, temperature, and especially their own **soil microbes** (real plants depend on partner fungi and bacteria; you can't easily move a whole ecosystem).
  2. **Greenhouses at home don't scale.** A few plants in a sealed lab chamber isn't a harvest. Growing them where conditions are free is the efficient choice.
  3. **Some jobs are tied to places:** cleaning up a mine, restoring a site, collecting samples.
  4. **Research:** the unknown plants are out there, not at home.
- **Who the clients are** *(proposal)*: mostly people and businesses on the **home planet** (restaurants, festivals, pharmacies, zoos, universities, a kid's birthday), with the harvest carried home in the ship's cargo hold. Plus small **outposts** of the home planet on other worlds (research stations, mines, weather stations) that need deliveries on the spot. **No intelligent aliens:** native life is plants and creatures, which is why nobody has catalogued it yet.
- **There's no one in charge.** Orders are posted on a bulletin board, and the friends pick which ones to take.
- The robots are sent from planet to planet to farm. Each planet is a level with its own biome.
- **Tone:** a mix of WALL-E, Animal Crossing, Astroneer and Hitchhiker's Guide-style humor. Cute, warm, a little absurd.
- **Standardized crates:** everything that moves around (between the ship, the fields, the market and the client) travels in one standard container. That covers seeds, tools, deterrents, spare parts and harvested crops. Robots carry, stack, open and fill crates. Crates are loaded into the ship's cargo hold, and market purchases could arrive mid-run by drop-pod *(TBD)*. It fits a space-logistics setting and gives the whole game one shared physical object.
  - *Inspiration:* the Scuzzer service droids and crate deliveries in StarTopia (2001). We take the idea and the feel (small, charming utility robots that haul standard boxes), not their look.
  - *To explore:* crates as the inventory and economy unit (a harvest quota is "N crates of X"); handing crates between co-op players; conveyor or drone automation that moves crates; fauna that raids crates left lying around; crate types or sizes as upgrades.
- **Orders from clients:** the robots work for a delivery service that grows crops to order. Every run starts with an order from a client: what they want, how many crates, and when it's due. The due date is the run's time limit, and it's the in-world reason for one.
  - Clients and their stories are a big part of the charm. Examples: a colony that needs a harvest-festival feast, a picky alien chef, a kid who wants flowers for a parent's birthday, a zoo that needs food for a new creature.
  - Each order comes with its own small story, and each outcome tier ends that story differently (see §11).
- *(TBD: what the friends' group or business is called, where they operate from (a garage, a station?), writing voice)*
 
## 5. Game loop
 
**Run loop (one session):**
1. Take an order from a client (crops, amounts, due date)
2. Land on the planet: at a fixed location, or at a procedurally generated site
3. Scout the terrain and find where each crop can grow
4. Plant, tend and automate (helper bots, structures)
5. Keep the local fauna away from the crops
6. Process and pack the harvest into crates, then load them into the ship's cargo hold
7. The due date arrives and the order is delivered → outcome, client's reaction, reputation
 
**Meta loop (between sessions):**
- **Order board:** a bulletin board lists the available orders. The friends pick one to take.
- **Orders expire in planet days** (the sun, not local time). If nobody takes an order before its expiry date, it disappears, and new ones get posted. *(TBD: does the clock only advance when you play a run? Is there a long-term calendar?)*
- Every delivered order earns **reputation** and **money**, plus the reward for the outcome tier reached.
- Higher reputation unlocks more prestigious clients, harder orders and better rewards.
- Money is spent at the **market** on parts and other upgrades.
 
## 6. Planets, terrain & crops
 
### The solar system
- The game takes place in **one solar system** with a fixed set of planets and moons *(about 5–7)*.
- **Planets are consistent:** each always has the same flora, fauna, chemistry, climate and seasons. Learning a planet pays off, and its manual pages fill up over time.
- **Two kinds of landing site** (hybrid):
  - **Fixed locations (scenarios):** specific, named places on a planet, always the same map, and **saved**. What you do there has lasting effects: cleaning up radioactive ground stays clean, and the place remembers you. They suit story orders and long-term projects (e.g. restoring an old mining site over several orders).
  - **Procedural sites:** "anywhere else" on the planet. The map is generated fresh from the planet's rules (terrain mix, flora, fauna, chemistry) and is not kept after the run. Classic roguelike runs.
  - Both kinds follow the same planet rules, so the world always feels consistent. A whole planet holds many missions.
  - **What persists at a fixed location:** the **soil state** (chemistry, cleanup, long-term changes) and **landmarks** (e.g. a plaque from a grateful client, a restored spring, a special structure an order leaves behind).
  - **Everything else is cleaned up after each run:** the crew packs structures, fences and machines back into crates and takes them along ("leave no trace" is part of the job). This also means structures are the crew's own equipment, carried from run to run. *(TBD: is packing up shown, or does it happen off-screen?)*
  - *(TBD: are fixed locations hand-made, or generated once from a fixed seed, hand-tuned and saved as files?)*
- **Physics hold together:** planets closer to the star are brighter and hotter, further ones dim and cold. Light and temperature follow from orbits, seasons from each planet's orbit and tilt.
- **Home planet:** breathable air and the easiest conditions; the tutorial and starting area. Robots do the farming here too (why do the hard work if you have robots?), but the crew can walk outside without spacesuits.
- **Other planets and moons,** each with its own identity, unlocked with reputation. *Examples:* a hot bright inner planet, a frozen outer moon, a volcanic sulfur world, a tidally locked planet with day and night sides, an old mined-out planet for cleanup orders.
- **Travel takes in-game time,** but not much: it's the future and the ship is fast. It's a light scheduling layer between runs (a far planet means slightly less time for other orders), never fiddly.
- **Later:** more star systems could come with updates, mods (planets are data too) or an endgame.
 
### Orders and maps
- The level objective comes from the client's order: a number of crates per crop type.
- **Every order can be fulfilled:** when a procedural site is generated, the generator checks there's enough reachable ground suited to each ordered crop, and adjusts or rerolls the map if not.
- **Orders fit the planets:** a client who wants a sulfur-loving crop sends you to the volcanic world. Orders and planets reinforce each other.
- Each planet has several terrain types that look visibly different (e.g. red clay, dark loam, pale sand, volcanic ash, spongy moss).
 
### Growing conditions: real units
Every spot of ground is described by a few variables measured in **real units**. Inspired by StarTopia, where humidity and temperature were enough to make every kind of terrain. Real units keep it grounded, and make room for weird crops, like extremophiles that grow at 90 °C or in near-darkness.
 
| Variable | Unit | How players can tell without tools |
|---|---|---|
| **Soil moisture** | % water content (roughly 0–60%) | Looks: dry and cracked vs damp and dark |
| **Temperature** | °C | Robot's built-in thermometer; looks (frost, heat haze) |
| **Light** | klux, thousands of lux (Earth's full sun ≈ 100 klux) | Shade from cliffs and trees; day/night zones |
| **Elements** | amounts per element (see Soil chemistry) | Partly visible (soil color), detail with the soil analyzer |
 
- **Crops grow within ranges,** e.g. moisture 20–40%, temperature 10–25 °C.
  - **Starter crops are very permissive:** wide ranges, they grow almost anywhere.
  - **Advanced crops are picky:** narrow ranges, so finding the right spot needs the **soil analyzer** (the soil probe attachment, §9), which reads every variable.
  - **Extremophiles:** exotic crops that only grow in extreme conditions (scalding vents, frozen ground, deep shade, salt flats). A reason to visit strange places.
- **Quality:** every harvested crop has a quality level *(e.g. 1–3 stars)*.
  - In the middle of its ranges and well cared for → high quality.
  - Near the edges of a range, or somewhat neglected → lower quality.
  - Way outside its ranges, or badly neglected → it doesn't grow at all.
  - Low quality still counts: delivering poor produce is better than delivering nothing (see §11).
 
### Why soils differ
Rocky planets are built from broadly the same material (mostly oxygen, silicon, magnesium, iron, aluminium, calcium), but **surface soil** varies enormously. Real soil science describes soil as the product of five factors:
1. **Climate:** water and temperature break down rock and move elements around.
2. **Organisms:** life adds organic matter and nitrogen, changes acidity and builds structure.
3. **Relief:** slopes lose soil; valleys collect water and nutrients.
4. **Parent rock:** basalt, granite or limestone give very different soils.
5. **Time:** young soils are raw, old soils deeply weathered.
 
The **atmosphere** also decides surface chemistry: in oxygen-rich air iron rusts and sulfur becomes sulfates; in oxygen-poor air iron stays unrusted and sulfur forms sulfides.
 
So **each planet's conditions produce its typical soils,** plus lots of local variation from slopes, rocks and vents. Some soils only exist on certain planets, for real reasons. Real examples:
- **Mars:** rusty iron oxides, no organic matter, toxic **perchlorate** salts (oxidizing, dry, irradiated).
- **The Moon:** sharp glassy dust, no nitrogen, no organics (no air, no water, no life).
- **Venus:** basalt baked at 465 °C under sulfuric clouds.
- **Titan:** "sand" made of organic molecules fallen from the haze; bedrock of water ice.
- **Io:** sulfur and sulfur compounds everywhere.
 
### Metabolism types
Life needs a flow of electrons: something that gives them away (a donor) and something that takes them (an acceptor). Oxygen is Earth's favorite acceptor, but not the only one, so plants on different worlds can live in very different ways. Every plant has a **metabolism type**, shown in its manual entry:
 
| Type | Needs | Gives off | Real-world basis | Where it fits |
|---|---|---|---|---|
| **Oxygen photosynthesizer** | light, CO₂, water | O₂ | Plants, algae | Home planet; oxygen-rich and CO₂-rich worlds |
| **Sulfur photosynthesizer** | light, H₂S | sulfur (yellow deposits) | Green and purple sulfur bacteria | Volcanic and sulfurous worlds |
| **Chemosynthesizer** | a chemical source (vents, H₂, H₂S, dissolved iron), **no light** | depends on the source (e.g. sulfur, rust deposits) | Deep-sea vent ecosystems | Dark, dim or underground places; around vents |
| **Methane maker** | H₂, CO₂ | CH₄ | Methanogens (swamps, cow stomachs) | Cold, hazy, oxygen-poor worlds |
 
- **Grounded limit:** metabolisms without oxygen release much less energy, so those plants grow **slower and smaller**, unless the spot is especially rich (e.g. right next to a vent).
- **Plants change their surroundings** *(optional depth)*: oxygen crops slowly enrich the air in a greenhouse; sulfur crops leave deposits; methane makers add to the haze.
- A planet's atmosphere and geology decide which metabolism types can live there (see Appendix A).
- *(Speculative real science: life on Titan has been proposed that would "breathe" hydrogen and eat acetylene, producing methane. Unproven, but great inspiration.)*
 
### Soil chemistry: the elements
The game simulates real soil chemistry: every spot of ground has amounts of many elements. Each crop only cares about a few of them, and players uncover the details gradually.
 
**Not tracked:** C, H, O (plants get them from air and water); noble gases; synthetic and ultra-short-lived elements.
 
**Tracked, in order of importance:**
1. **Primary nutrients:** nitrogen (N, leaves and growth), phosphorus (P, roots, flowers, seeds), potassium (K, fruit and water control). The numbers on real fertilizer bags.
2. **Secondary nutrients:** calcium (Ca, cell walls; chalky soils), magnesium (Mg, center of chlorophyll), sulfur (S, proteins and flavors; volcanic vents).
3. **Micronutrients:** iron, manganese, zinc, copper, boron, molybdenum, chlorine, nickel. Needed in tiny amounts; too much is toxic. Good for picky crops and for soil color (iron = rusty red, copper = green-blue).
4. **Beneficial:** silicon (tougher grasses, pest resistance), sodium (salt-loving plants), cobalt (needed by the bacteria that let legumes add nitrogen), selenium (some plants pile it up and become toxic to grazers: a non-violent deterrent), aluminium (toxic to most plants, but tea loves it).
5. **Toxic:** lead, arsenic, cadmium, mercury, chromium. Harmful to most crops, but some real plants absorb them (e.g. the Chinese brake fern and arsenic).
6. **Radioactive:** uranium, thorium, radium; caesium-137 and strontium-90 (fallout; plants take them up by mistake because they behave like K and Ca). Melanin-rich fungi found growing in the Chernobyl reactor suggest radiation-loving alien crops.
7. **Exotic and valuable:** gold (eucalyptus trees pull traces of it into their leaves), nickel and rare earths (phytomining: plants grown to harvest metal).
- **pH** *(advanced layer)*: in real soil, acidity controls which nutrients plants can actually take up.
 
**Layers, revealed through progression:**
1. **Beginner:** a simple "poor / okay / rich for this crop" reading, and **compost**, which raises everything a bit. Enough to grow anything decently.
2. **NPK:** a better analyzer shows N, P and K; **specific fertilizers** (nitrogen-rich, phosphate, potash) work better than compost. Real rules of thumb: leafy crops love N, roots and flowers love P, fruit loves K.
3. **Secondary and micronutrients,** pH: for picky, prestigious crops and top quality.
4. **Toxic and radioactive soils:** special orders and extremophile crops.
- *Optional depth:* legumes add nitrogen to the soil, so planting them first improves the field (real crop rotation).
 
**Special orders this enables:**
- **Cleanup (phytoremediation):** grow plants that pull toxic or radioactive elements out of polluted ground (old mines, industrial sites). The harvest is the contamination itself, packed safely in crates.
- **Phytomining:** clients want the metal, not the food. Grow metal-accumulating plants and deliver the harvest.
 
### Seasons
- Each planet (or landing site) is in a particular season when you arrive. The season doesn't change during a run.
  - *Justification:* you don't farm the whole planet. Each order comes with a fixed plot near a landing site, and the season is whatever it is there at that time. Some orders send you there precisely because a crop is in season.
- **Seasons shift the conditions,** they are not a separate rule. A season moves temperature and light across the whole map (and maybe moisture, e.g. a rainy season). A crop "only grows in summer" simply because it needs warmth and light that only summer gives.
- Planets can have strange seasons as flavor: no seasons, a tidally locked planet with permanent day and night zones, very long or very short years.
 
### Adjusting conditions
Players can nudge the conditions of a spot, each in a simple, grounded way:
 
| Variable | Raise | Lower |
|---|---|---|
| Soil moisture | watering, sprinklers | drainage, covers |
| Temperature | greenhouse, heater | shade *(maybe fans)* |
| Light | lamps | shade nets |
| Nutrients | compost, specific fertilizers | some plants pull elements out (e.g. phytoremediation) |
 
- **Local and limited:** adjustments only move a spot a little (e.g. +10–20% moisture, +5–10 °C). Some wear off over time (water dries out, fertilizer gets used up). You can tune a spot to fit a crop, not turn a desert into a swamp.
- **Greenhouses:** some advanced crops can only be grown inside a greenhouse, which also controls temperature (and maybe moisture).
- Watering is not a separate stat: it raises soil moisture.
 
### Hazards
- Crops can be damaged by **infestations** (fungi, insects) and **weather** (e.g. storms).
- **Prevention and treatment are natural:** e.g. releasing beneficial insects that eat the pests (biological control), covers and nets against storms, greenhouses for fragile crops. No poisons, in keeping with the non-violent tone.
- **Forecast in advance** (e.g. "storm in 2 days"), so hazards are something to plan for, not sudden punishments.
- Hazards and neglect lower quality, or ruin a crop if ignored.
 
### Crop entries in the manual
- Every crop has an entry in the **manual** (§12): a cute description, a picture, and what it likes. E.g. growing ranges, the elements it loves or hates, growth time, processing steps.
- Native alien plants start unknown and are discovered through research (§12).
- *(TBD: how many planets or biomes, the crop list)*
 
## 7. Fauna
 
- Each planet has its own native creatures.
- Fauna interferes with crops by eating, trampling or digging them, etc.
- **No harming:** creatures are only deterred, redirected or kept out.
- **Taming:** some creatures can be tamed and then help, e.g. a creature that guards a field, eats pests, or carries things. The best way to deal with a pest is to make it a friend. *(TBD: which creatures, how taming works)*
- *Ideas to explore:* fences and barriers, scarecrow-style deterrents, light and sound, sprinklers, decoy or lure crops, relocating creatures.
 
## 8. Gameplay direction — DECIDED: Hybrid
 
Each player directly controls one robot. Helper bots and structures take over the repetitive work.
 
**Design rule: every manual action should feel meaningful.** If a task becomes repetitive, it should be something you can hand to a helper or a structure. The player's hands are for decisions, emergencies and the first time something is done.
 
**Your robot (direct control)**
- Third-person, works on controller and on keyboard and mouse.
- **Assembled from parts (core mechanic):** frame, locomotion, modules, plus the farming equipment it carries. Every choice is a trade-off. Inspired by the Scuzzers in StarTopia (idea, not look). Full details in §9.
- **Energy and batteries:**
  - **Batteries are physical objects** in the world. You can buy extra ones, carry spares, and stash them around the farm.
  - **Swap or charge?** A robot with a low battery can swap in a spare (fast, if you have one), or go back to a charging station and wait (free, but costs time).
  - **No power means no power.** An empty robot stops completely. Then someone has to help: another player's robot brings a battery or tows it, or a human comes out in a spacesuit. Rescuing each other is part of the fun of co-op.
  - *(TBD: in solo play, the human rescue is always the fallback.)*
  - The ship has a nuclear generator and a charging station, an unlimited power source.
  - Players can build more charging stations out in the field, and either wire them to the ship or power them with small independent sources (e.g. solar panels, which run out at night or charge slowly).
  - *Watch out:* keep wiring simple (a few cables, not a power grid puzzle) so it stays cozy and doesn't turn into Factorio.
- **Cosmetics:** keep it simple at first, a paint job only.
- Moves, plants, carries crates, places structures, and deals with fauna in person.
- Co-op means each player has their own robot.
 
**Helper bots (automation)**
- Built during the run, at the ship, from crates of parts.
- Given orders, not programs: one well-defined action on a target, chosen from a short menu. It must be quick to do with a controller.
- Example orders:
  - *Haul:* move crates from A to B (e.g. field → washer → ship).
  - *Tend:* water or harvest everything in a zone.
  - *Patrol:* walk an area or a fence line and shoo off fauna.
  - *Operate:* keep a structure supplied (feed the washer, empty the packer).
- **Built from the same parts as player robots,** so the parts system covers both. E.g. a slow hauler with treads and big racks, or a small fast patroller.
- *(TBD: are orders single jobs or a short list? How do you point at targets and zones with a controller?)*
 
**Structures**
Structures do two jobs:
- **Defense:** fences, lights, sprinklers, decoy plots and other deterrents that keep fauna out on their own (see §7).
- **Light processing:** some crops must be prepared before they can be packed into crates. This fits the logistics theme. A harvest becomes a small production chain (field → processing → packing → ship), and that chain is the natural thing to automate.
  - **5 standard machines:**
    - **Washer:** removes dirt (root vegetables, leafy greens).
    - **Thresher:** separates grain from stalks (grains).
    - **Dryer:** removes moisture so the crop keeps (grains, beans, herbs).
    - **Sheller:** removes shells, pods and husks (peas, beans, nuts, corn).
    - **Chiller:** keeps fragile crops fresh (berries, flowers, soft fruit).
  - Each crop needs **0–2 steps**, then packing (always last, not counted). E.g. leafy greens: wash; berries: chill; grain: thresh → dry; beans: shell → dry.
  - Alien crops look and behave strangely, but use these same machines. Players learn the machines once; each new crop is a new combination.
  - *Maybe later / special orders:* sorter, press.
 
**Shape of a run**
Early on you do everything by hand. By mid-run you have a few helpers and a small processing line. Late in the run you manage the operation and fix what breaks (a burrower gets in, a helper is stuck, the washer backs up).
 
## 9. Robot parts
 
Every robot, player or helper, is assembled in the ship's garage from the same parts. Every part comes in several variants.
 
### Weight and energy
Energy use follows two simple rules:
- **Moving costs energy by weight.** The game keeps track of the robot's total weight at all times: frame + locomotion + attachments + equipment + batteries + everything it's carrying. Locomotion turns that weight into energy use per distance. A full XL robot on jets burns through batteries; an empty XS on legs sips power.
- **Using equipment costs energy per action.** Every piece of farming equipment uses energy when used, even simple hand tools, because something has to swing them. Bigger equipment does more per action and costs more.
- Powered attachments (e.g. headlights) draw energy while switched on.
- Because carried crates add weight, a robot gets hungrier as it fills up. Hauling a full load back to the ship costs more than the trip out.
 
### Frame
The frame is the robot's body. It decides:
- **Weight:** bigger frames are heavier.
- **Cargo slots:** how many crate-sized things the robot can carry (crates, and carried items like the tow hitch).
- **Battery slots:** from 1 (XS) to 5 (XL).
- **Attachment points:** how many attachments (including manipulators) can be mounted.
- **Maximum manipulator size:** a frame can mount arms up to its own size.
 
| Size | Batteries | Cargo slots *(example)* | Attachment points *(example)* | Arms up to |
|------|-----------|-------------------------|-------------------------------|-----------------|
| XS   | 1         | 1                       | 1                             | XS              |
| S    | 2         | 2                       | 2                             | S               |
| M    | 3         | 4                       | 2                             | M               |
| L    | 4         | 6                       | 3                             | L               |
| XL   | 5         | 8                       | 4                             | XL              |
 
- **Variants within a size** *(proposal)*: e.g. a *hauler* variant (more cargo slots, fewer attachment points), a *worker* variant (more attachment points, fewer cargo slots), and a *light* variant (lower weight, less of both).
- *(Maybe: extra batteries can be carried in a cargo slot, trading cargo for range.)*
 
### Locomotion
Three types, each with several variants. Energy use is per distance and multiplied by the robot's total weight.
 
| Type   | Terrain      | Speed  | Energy per distance (× weight) |
|--------|--------------|--------|--------------------------------|
| Legs   | All terrain  | Slow   | Low                            |
| Tracks | Most terrain | Medium | Medium                         |
| Jets   | All terrain  | Fast   | Very high                      |
 
- *Variant ideas:*
  - Legs: two-legged walker (nimble), four-legged (stable, carries heavy loads), six-legged (climbs steep slopes).
  - Tracks: light tracks (faster), wide tracks (don't sink in mud or sand), heavy tracks (for big frames).
  - Jets: hover skirt (low, glides over water and crops), thruster pack (can hop over fences and gaps).
- *(TBD: which terrain do tracks fail on: deep water, cliffs, ice? Do locomotion parts have a maximum weight they can move?)*
 
### Manipulators (arms)
- Every robot has **at most 2 manipulators**, used like a left and a right hand (on a controller: the two triggers). More arms would need more buttons and get confusing.
- Manipulators are **attachments**: they use attachment points, so they compete with headlights, probes and the rest.
- **Arm size decides which tools it can hold.** Arms come in sizes XS–XL, and a frame can mount arms up to its own size.
- **Mixed arms are allowed.** E.g. an XL frame with one heavy arm for the harvester and one small arm for seeds. Smaller arms are lighter, so they cost less energy.
- **Taking tools in hand:** a robot can take a tool it's carrying (in a cargo slot) into a free hand. No quick-swap menu: the tool has to physically be on the robot.
- **Two-handed tools** need both arms, and **both arms must be at least the tool's size.** Sizes never add up: two S arms can't hold an L tool. Most two-handed tools are L or XL (e.g. harvester, big planter).
  - *(Maybe: small but awkward things that need two hands, like carrying a sleeping critter to relocate it.)*
 
### Farming equipment
Equipment is used in one of two ways:
- **Hand tools** are held by a manipulator. Every hand tool has a **size**, and only an arm of that size or bigger can hold it.
- **Towed gear** is pulled behind the robot from a **tow hitch**: e.g. a plow, a seed drill, a cart of crates. It does big field work without needing big arms, and because of weight, pulling a full cart is expensive.
- Every piece of equipment adds weight and uses **energy per action** (towed gear: while working).
- *Example hand tool ladder (to refine):*
  - XS: seed pouch, watering can, hand trowel
  - S: sprayer, pruning shears, small harvesting basket
  - M: tiller, seed spreader
  - L: water tank with sprinkler boom, harvesting arm *(two-handed?)*
  - XL: multi-row planter, harvester *(two-handed)*
 
### Add-ons: attachments and carried items
**No generic upgrades** like "+10% speed." Every add-on is a grounded, physical piece of hardware with a concrete use. Add-ons come in two kinds.
 
**Attachments** are mounted on an attachment point:
- **Manipulators** (see above).
- **Tow hitch:** pull towed gear, carts, or a dead robot.
- **Headlights:** work at night, and some nocturnal fauna avoid light.
- **Horn or speaker:** shoo fauna away with sound.
- **Soil probe:** reads terrain type and moisture, showing what will grow where. Useful for scouting.
- **Small solar panel:** a slow trickle charge while working in daylight.
- **Radio antenna:** longer control range (see Range below).
- **Weatherproofing** (dust filters, waterproofing, heaters): needed on harsh planets.
- **Ballast or ground anchor:** stay put on windy or low-gravity planets.
 
**Carried items** take up a cargo slot, like a crate:
- **Tow cable / strap:** hook a dead robot to your tow hitch and pull it back to the ship.
- **Jumper cable kit:** share charge with a stranded robot.
- **Spare batteries / battery rack:** hand out batteries to other robots.
 
Carried items compete with crates for space. A rescue robot carries a tow cable and spares, and a hauler carries crops.
 
### Range *(optional mechanic)*
- Robots are controlled by radio from the ship, with a limited range.
- **On normal maps range never matters.** It only comes into play on big maps or in harder scenarios.
- Ways to go further:
  - **Robots act as relays:** a robot within range extends the signal to robots further out. In co-op, the team naturally forms a chain.
  - **Antennas:** the radio antenna attachment, or relay towers built as structures.
- **Three zones of signal:**
  - **Green (in range):** normal control.
  - **Yellow (weak signal):** the link drops to a slower, more robust mode, like a real radio trading bandwidth for reliability. The robot still works, but **commands take effect after a fixed delay** (e.g. 1–2 seconds). Driving gets awkward, but you can always recover.
  - **Red (hard limit):** the robot refuses to drive further out and stops at the edge. It never gets lost.
- Relays and antennas push all three zones further out.
 
## 10. Progression & upgrades
 
- **Reputation** is the main meta-progression. It goes up with every order, more for better outcomes. It unlocks:
  - more prestigious clients and orders (bigger, stranger, better paid)
  - new planets, crops, tools, helpers and structures *(to define)*
- **Reputation can go up and down, with stakes scaled by the order.** Every order has a *prestige* level. A strong delivery on a prestigious order earns a lot, and a weak one loses a lot. Small orders move reputation only a little either way. So a high-reputation team that botches a tiny order barely notices, but letting down an important client really hurts.
  - Similar in spirit to Elo, with one difference: in Elo, losing to a weaker opponent costs *more*. Here a small order costs *less*.
  - Possible formula: `change = prestige × tier_value`, where tier values run e.g. −1 / 0 / +1 / +1.5 from worst to best. To make small orders less rewarding at high reputation, scale gains down when the order's prestige is far below your reputation.
  - Keeping it cozy: players choose which orders to take, so the stakes are opted into. Small orders are always a safe way to rebuild.
- **Getting parts:**
  - a **market** where parts are bought with money from orders
  - **order rewards:** each outcome tier of an order unlocks a different reward, often a specific part
- *(TBD: what can be upgraded, e.g. robot stats, new tools, new deterrents, starting kit, new planets or crops; how much meta-progression vs. per-run power)*
 
## 11. Difficulty & scoring
 
- **No fail state.** The order is always delivered on the due date with whatever was packed.
- **Tiered outcomes (inspired by Hanabi's scoring):** the delivery is graded on how well it filled the order. Each tier has its own result: a different client reaction, story ending and reward. Each tier unlocks a different reward, so better deliveries earn better or rarer parts.
  - Example tiers: *Barely anything* → *Partial* → *Complete* → *Above and beyond*.
  - Grading counts **quantity and quality** (see §6), and maybe bonus requests from the client later.
  - **Demanding clients care more about quality.** Small clients are happy with anything that arrives; prestigious clients weigh quality heavily.
  - Delivering poor-quality crops is always better than delivering nothing.
- **Difficulty** comes from the order itself: more crops, bigger amounts, tighter due dates, tougher planets and fauna. Reputation unlocks harder orders, so players pick their own challenge.
- *(TBD: the exact tiers and scoring formula; can players deliver early once the order is complete?)*
 
## 12. The manual & research
 
The manual is a **core part of the game**, not just a help screen. Discovering and learning things is part of the fun.
 
**Format: like a flight manual.** A thick, well-worn binder that lives in the ship (and on a tablet during runs), organized into **color-coded sections** like an aircraft operating handbook. *Possible sections:*
- **General** (white): the crew, how to read the manual.
- **Robots & instruments** (blue): frames, locomotion, arms, attachments, how to read the analyzer.
- **Machines & structures** (grey): washer, thresher, dryer, sheller, chiller, greenhouses, deterrents.
- **Flora** (green): one entry per crop or native plant.
- **Fauna** (orange): creatures, their habits, what deters them, how to tame them.
- **Soil & chemistry** (yellow): the elements, fertilizers, pH.
- **Planets & field notes** (purple): biomes, seasons, notes from past runs.
- **Emergency procedures** (red): dead battery, wrecked robot, storm, infestation. Written like real flight-manual checklists, which is cute in a cozy game.
 
**Entries are written to be charming:** made-up plant and creature descriptions with personality, real science mixed in, and little notes in the margins from the crew.
 
**Research: discovering native plants and creatures.**
- Native plants and creatures start as **"Unknown specimen"** pages.
- **Four ways to fill the manual,** from free to paid:
  1. **Observe (free, in the field):** scanning a wild plant reveals its appearance and the conditions where it was found; watching creatures shows what eats it. A wild plant grows where conditions suit it, so scanning the soil around it is a grounded clue.
  2. **Experiment (by playing):** the manual **automatically records what happens in your own fields** ("grew well at 18–25 °C, struggled at 10 °C, sulked in sandy soil"). Every time you grow a plant, its ranges on the page get more precise.
  3. **Lab (costs money, samples and time):** the ship's lab, or paying a university, gives **exact facts** (precise ranges, element needs, processing steps) and the official description. A shortcut for players who don't want to experiment.
  4. **Crew notes (written by players):** each page has a margin for the players' own notes, stickers and favorites. Shared with co-op friends through the shared save.
- **Research institutes can be clients:** e.g. "bring us 3 samples of an unknown plant from the frozen moon." Discovery becomes paid work.
- **A page's journey:** "Unknown specimen" silhouette → sketch and where it was found (observe) → measured ranges that sharpen over time (experiment) → exact values and official description (lab) → **completion stamp** when fully researched.
- Fully researched native plants can become **new crops**, and clients may start ordering them.
- **Research carries across runs.** The manual is the crew's long-term collection.
 
**Moddability:** manual pages come from the same data files as crops, creatures and parts (§3), so a modded plant comes with its own manual entry.
 
## 13. Development roadmap
 
**Now: design first.** Expand lore and mechanics in this doc before building.
 
**Then: prototype the core loop** using placeholder art (cubes and capsules) and a controller from day one:
0. Learn Godot basics (official "Your first 3D game" tutorial).
1. One robot on flat ground: walk, plant, grow, harvest into a crate, carry it to a pad. Both camera modes.
2. Two-player co-op (player-hosted). Done early because it's hard to add later.
3. One creature and one deterrent.
4. One helper bot with one order (haul).
5. One client order with a due date and an outcome screen → the full loop, tiny. Playtest with friends.
 
---
 
## Open questions (master list)
 
- [x] Branch A vs B vs hybrid (§8): **hybrid**
- [ ] Helper bot orders: the full list, and how they're given with a controller
- [x] Growing conditions: **soil moisture (%), temperature (°C), light (klux?), minerals; real units; crops have ranges** (§6)
- [x] Processing machines: **washer, thresher, dryer, sheller, chiller; 0–2 steps per crop** (§8)
- [x] Watering: **raises soil moisture**; other variables adjustable locally and a little, with fertilizer, lamps, shade, greenhouses (§6)
- [x] Outside a crop's range: **quality drops near the edges, no growth far outside** (§6)
- [x] Hazards: **infestations and weather, forecast in advance, treated naturally (e.g. beneficial insects)** (§6)
- [x] Range: **green / yellow (command lag) / red (hard stop)** (§9)
- [x] Seasons: **shift temperature and light (maybe moisture); no season line on packets** (§6)
- [x] Soil chemistry: **real elements in tiers, revealed in layers; cleanup and phytomining orders** (§6)
- [x] Manual: **core feature, flight-manual style with colored sections; research to discover native plants and creatures** (§12)
- [x] Research: **observe, experiment (auto-recorded), lab (paid), crew notes; research institutes as clients** (§12)
- [ ] Protecting manual content from datamining. *Discussed, not decided:* no per-save variation ("a plant is a plant"); simulation numbers can only be obscured; manual content could be encrypted per entry with keys built from discovered facts; Godot package encryption as a first layer; an authoritative server would solve it but is unwanted
- [x] Light unit: **klux**
- [ ] Taming: which creatures, how it works
- [ ] First crop list (manual entries)
- [x] Fail state: **none**, the game is cozy (§2)
- [x] What ends a run: **the client order's due date** (§4, §11)
- [ ] Clients and order stories: a first list, and how many outcome tiers
- [x] Robot part categories: **frame (XS–XL), locomotion (legs/tracks/jets), farming equipment, modules** (§9)
- [ ] Frame variants and exact numbers (weight, cargo slots, attachment points)
- [x] Energy model: **total weight drives movement cost, equipment costs energy per action** (§9)
- [x] Add-ons: **attachments on attachment points, carried items in cargo slots** (§9)
- [ ] Locomotion variants and terrain limits
- [x] Manipulators: **max 2 per robot, mixed sizes up to frame size, arm size limits tools, two-handed tools need both arms ≥ tool size** (§9)
- [x] Equipment: **hand tools (held) and towed gear (tow hitch)**; tow hitch is an attachment, tow cable is carried (§9)
- [ ] Equipment list and sizes
- [x] Energy: **swappable batteries, charging at the ship, more stations wired or solar** (§8)
- [x] Where parts come from: **market + order tier rewards** (§10)
- [x] The hub during a run: **the landed spaceship** (§4)
- [x] Between runs: **the ship is home** (hangout, order board, market, garage) (§4)
- [ ] Fuel for take-off: gathering it as part of a run, or not?
- [x] Humans: **playable, rare, slow and clumsy, no oxygen timer** (§4)
- [x] Networking model: **self-hosted servers (from the game or standalone headless), no official servers; shared save files** (§3)
- [ ] Max player count, drop-in/drop-out
- [x] Camera: **over-the-shoulder + drone view** (§3)
- [ ] Meta-progression: what reputation unlocks, market prices, upgrade tree
- [ ] Scoring formula and outcome tiers
- [x] Game world: **one solar system, fixed planets (home planet + ~5–7), procedural landing sites; travel takes a little time** (§6)
- [x] World structure: **hybrid: fixed, saved locations (scenarios, lasting effects) + procedural sites (roguelike runs)** (§6)
- [x] Fixed locations persist: **soil state and landmarks; everything else is packed up after each run** (§6)
- [ ] Fixed locations: hand-made or generated-then-saved
- [x] Metabolism types: **oxygen photosynthesis, sulfur photosynthesis, chemosynthesis, methane makers** (§6)
- [ ] Procedural sites: generation details
- [ ] The planets: a first list with identities
- [ ] Who lives in the solar system: who the clients are (proposal in §4)
- [ ] Who the home planet's people are. *Options:* humans with no explanation; humanoids; a home world where several intelligent species evolved (freedom for players' characters and lore). Native life on other planets stays non-intelligent either way
- [ ] Planet, biome and crop list
- [ ] Fauna behaviours and deterrent toolkit
- [ ] Art style
  
---
 
## Appendix A: Real atmospheres (reference)
 
A recap of real atmospheres, as inspiration and a sanity check for our fictional planets. Values are approximate.
 
### Rocky planets
| Body | Main gases | Surface pressure | Surface temperature | Notes |
|---|---|---|---|---|
| **Venus** | CO₂ 96.5%, N₂ 3.5%, traces of SO₂ | ~92 bar | ~465 °C | Sulfuric acid clouds; runaway greenhouse effect |
| **Earth** | N₂ 78%, O₂ 21%, Ar 0.9%, CO₂ ~0.04%, water vapor 0–4% | 1 bar | ~15 °C average | The only atmosphere with lots of free oxygen, made by life |
| **Mars** | CO₂ 95%, N₂ ~3%, Ar ~2%, trace O₂ and CO | ~0.006 bar | ~−60 °C average | Thin, cold, dusty; planet-wide dust storms |
| **Mercury, the Moon** | essentially none | – | – | Only a faint exosphere of stray atoms (Na, K, He, Ar) |
 
### Gas and ice giants
| Body | Main gases | Notes |
|---|---|---|
| **Jupiter** | H₂ ~90%, He ~10% | Traces of methane and ammonia; clouds of ammonia ice, ammonium hydrosulfide and water |
| **Saturn** | H₂ ~96%, He ~3% | Similar to Jupiter, ammonia clouds |
| **Uranus** | H₂ ~83%, He ~15%, CH₄ ~2% | Methane gives the blue-green color |
| **Neptune** | H₂ ~80%, He ~19%, CH₄ ~1.5% | Fastest winds in the Solar System |
 
### Moons and dwarf planets
| Body | Atmosphere | Notes |
|---|---|---|
| **Titan** (Saturn) | N₂ ~95%, CH₄ ~5% near the surface | 1.5 bar at −179 °C. Methane rain, rivers and lakes; orange organic haze |
| **Io** (Jupiter) | very thin SO₂ | The most volcanic body in the Solar System |
| **Europa, Ganymede** (Jupiter) | very thin O₂ | Oxygen split off from surface ice by radiation; oceans under the ice |
| **Enceladus** (Saturn) | water vapor plumes | Geysers carrying salts, ammonia, methane, CO₂, hydrogen and organics from a subsurface ocean |
| **Triton** (Neptune) | thin N₂, traces of CH₄ | Nitrogen geysers |
| **Pluto** | thin N₂, CH₄, CO | Blue hazes; the atmosphere freezes out as Pluto moves away from the Sun |
 
### Exoplanets
| Planet | Detected | Notes |
|---|---|---|
| **Hot Jupiters** (e.g. HD 209458 b) | H₂/He with Na, K, H₂O, CO, CO₂ | Some are losing their atmosphere to space |
| **WASP-39 b** | CO₂, H₂O, SO₂ | SO₂ made by starlight-driven chemistry (JWST) |
| **WASP-76 b** | iron vapor | Probably iron rain on the night side |
| **HD 189733 b** | silicate clouds, H₂S | Glass rain blown sideways |
| **WASP-107 b** | SO₂, water, silicate "sand" clouds | |
| **K2-18 b** | CH₄, CO₂ | Possibly hydrogen over a water ocean ("Hycean"); claims of signs of life are disputed |
| **55 Cancri e** | possibly CO/CO₂ | Over a lava ocean; tentative |
 
### Rules of thumb
- **Small, warm rocky planets lose hydrogen and helium** to space. Only giants and cold or massive rocky planets keep them.
- **Methane and ammonia survive where it's cold and oxygen-poor** ("reducing" atmospheres): Titan, the giants.
- **Free oxygen basically means life.** Without life constantly producing it, oxygen ends up locked in rocks.
- **Volcanic worlds emit sulfur gases** (SO₂, H₂S): Io, Venus.
- **Thick and CO₂-heavy means hot** (Venus).
- **Gases worth modeling for our planets:** N₂, O₂, CO₂, CH₄, NH₃, H₂, He, Ar, SO₂, H₂S, water vapor, plus pressure.
