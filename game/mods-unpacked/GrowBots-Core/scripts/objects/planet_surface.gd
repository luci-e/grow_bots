extends SimObject
## The planet this world is on: its day and night, weather and sunlight.
## Create one and call land() with a "core:planet" definition. It owns the
## world-wide formula layers (air temperature, light, daylight, day length),
## which read the planet's settings from it, their owner. Nothing looks it up
## by name: anything that needs to know the time of day or how long a day is
## samples a quantity (see local_time.gd).
##
## Planet time (the sun) is the same everywhere. How fast things happen in a
## place is the separate "core:time_rate" quantity.

const LAYERS: Array[String] = [
	"core:day_length_formula",
	"core:air_temperature_formula",
	"core:light_formula",
	"core:daylight_formula",
]

var planet_id: String = ""
## The "core:planet" definition.
var planet: Dictionary = {}


func land(ctx: SimContext, p_planet_id: String) -> String:
	var def := ctx.content.get_def(p_planet_id)
	if def.get("type") != "core:planet":
		return "%s is not a planet" % p_planet_id
	planet_id = p_planet_id
	planet = def
	for type_id in LAYERS:
		ctx.create(type_id, id)
	return ""


## Simulation ticks in one planet day.
func ticks_per_day() -> int:
	return ticks_per_day_of(planet)


## Hour of the planet day at this tick, 0.0 to just under 24.0.
func hour(tick: int) -> float:
	return float(tick % ticks_per_day()) / ticks_per_day() * 24.0


## Planet day number at this tick, starting at 0.
func day(tick: int) -> int:
	return tick / ticks_per_day()


static func ticks_per_day_of(planet_def: Dictionary) -> int:
	return maxi(1, roundi(planet_def.get("day_length_minutes", 20.0) * 60.0 * SimCore.TICKS_PER_SECOND))
