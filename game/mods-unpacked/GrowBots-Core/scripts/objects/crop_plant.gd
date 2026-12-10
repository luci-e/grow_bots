extends SimObject
## A planted crop. Its species (a "core:crop" definition) says what it likes.
## It knows nothing about soil or weather: it samples whatever quantities its
## species lists in "ranges", so a mod's new quantity (salinity, say) works
## with any crop that mentions it.
##
## Each tick:
## - fitness per quantity: 1 inside the species' range, falling off outside it
## - overall fitness = the lowest one (Liebig's law of the minimum); `limiting`
##   says which quantity is holding it back
## - days are local days (see local_time.gd): slower in a gravity well
## - growth += fitness / growth_days; quality = average fitness so far
## - health drops while fitness is very low and recovers otherwise; at 0 it withers
## - it takes what its species "consumes" (per day) from those quantities
##
## Traits: core:harvestable (harvest_problem, harvest_yield). After harvest it's
## removed (the default). The species' "behavior" script can define
## `static func on_harvest(ctx, crop, result: Dictionary)` to change the yield.

const LocalTime := preload("../local_time.gd")

## Size of a crop's box when its species has no "size_m".
const DEFAULT_SIZE_M := Vector3(0.75, 0.5, 0.75)
## Progress at which each stage starts.
const STAGES: Array[Array] = [["seed", 0.0], ["sprout", 0.1], ["growing", 0.4], ["mature", 1.0]]
## Below this fitness the crop is suffering and loses health.
const SUFFERING_FITNESS := 0.25
## Health lost per day at fitness 0 (a full day of hostile conditions kills it).
const HEALTH_LOSS_PER_DAY := 1.0
const HEALTH_GAIN_PER_DAY := 0.5

var species_id: String = ""
## 0 to 1; mature at 1.
var progress := 0.0
var stage := "seed"
## Average fitness while growing, 0 to 1.
var quality := 0.0
var health := 1.0
var withered := false
var fitness := 0.0
## The quantity holding it back most ("" when all are fine).
var limiting := ""

var _quality_sum := 0.0
var _quality_ticks := 0


func on_sim_tick(ctx: SimContext) -> void:
	if withered or stage == "mature":
		return
	var species := ctx.content.get_def(species_id)
	var dt := LocalTime.days_per_tick(ctx, position)

	fitness = 1.0
	limiting = ""
	for quantity: String in species.ranges:
		var score := condition_fitness(ctx.fields.sample(ctx, quantity, position), species.ranges[quantity])
		if score < fitness:
			fitness = score
			limiting = quantity

	progress = minf(1.0, progress + fitness * dt / species.growth_days)
	_quality_sum += fitness
	_quality_ticks += 1
	quality = _quality_sum / _quality_ticks

	if fitness < SUFFERING_FITNESS:
		health -= (SUFFERING_FITNESS - fitness) / SUFFERING_FITNESS * HEALTH_LOSS_PER_DAY * dt
	else:
		health = minf(1.0, health + HEALTH_GAIN_PER_DAY * dt)

	var consumes: Dictionary = species.get("consumes", {})
	for quantity: String in consumes:
		ctx.fields.take(ctx, quantity, position, consumes[quantity] * dt, id)

	if health <= 0.0:
		health = 0.0
		withered = true
		ctx.emit("crop_withered", {"crop": id, "species": species_id, "limiting": limiting})
		return
	var new_stage := stage_for(progress)
	if new_stage != stage:
		stage = new_stage
		ctx.emit("crop_stage", {"crop": id, "stage": stage})


# --- core:harvestable ----------------------------------------------------------

func harvest_problem(_ctx: SimContext) -> String:
	if withered:
		return "the crop has withered"
	if stage != "mature":
		return "the crop isn't ready yet"
	return ""


func harvest_yield(ctx: SimContext) -> Dictionary:
	var result := {"from": type_id, "species": species_id, "count": 1, "quality": quality}
	var species := ctx.content.get_def(species_id)
	if species.get("behavior") is String:
		var behavior: Variant = load(ctx.content.resolve_path(species_id, species.behavior))
		if behavior is GDScript and SimContext.script_has_method(behavior, "on_harvest"):
			behavior.call("on_harvest", ctx, self, result)
	return result


# --- growth rules ----------------------------------------------------------------

## 1 inside [min, max]; outside, falls off linearly to 0 over half the range's
## width (at least 1 unit), so a crop with a narrow range is also less tolerant.
## The box a crop of this species takes up (x, y, z in metres).
static func size_of(species: Dictionary) -> Vector3:
	var s: Variant = species.get("size_m")
	return Vector3(s[0], s[1], s[2]) if s is Array and s.size() == 3 else DEFAULT_SIZE_M


static func condition_fitness(value: float, range_minmax: Array) -> float:
	var low: float = range_minmax[0]
	var high: float = range_minmax[1]
	if value >= low and value <= high:
		return 1.0
	var tolerance := maxf((high - low) * 0.5, 1.0)
	var distance := low - value if value < low else value - high
	return maxf(0.0, 1.0 - distance / tolerance)


static func stage_for(p: float) -> String:
	var result: String = STAGES[0][0]
	for entry in STAGES:
		if p >= entry[1]:
			result = entry[0]
	return result
