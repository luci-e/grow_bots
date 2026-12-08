extends SimObject
## Air temperature and sunlight from the planet definition and the time of day.
## No state of its own: everything is computed.

const Clock := preload("clock.gd")

## Coldest just before dawn, warmest mid-afternoon.
const COLDEST_HOUR := 4.0
const WARMEST_HOUR := 16.0
const SUNRISE_HOUR := 6.0
const SUNSET_HOUR := 18.0


func _planet(ctx: SimContext) -> Dictionary:
	return ctx.content.get_def(ctx.world.planet_id)


func air_temperature_c(ctx: SimContext) -> float:
	var planet := _planet(ctx)
	if planet.is_empty():
		return 20.0
	var clock: Clock = ctx.singleton("core:clock")
	var hour := clock.hour(ctx.world.tick)
	var low: float = planet.air_temperature_c[0]
	var high: float = planet.air_temperature_c[1]
	# Cosine from coldest (4:00) to warmest (16:00) and back.
	var phase := (hour - COLDEST_HOUR) / (WARMEST_HOUR - COLDEST_HOUR) * PI
	return lerpf(low, high, (1.0 - cos(phase)) * 0.5)


## Sunlight right now: zero at night, peak at noon.
func light_klux(ctx: SimContext) -> float:
	var clock: Clock = ctx.singleton("core:clock")
	var hour := clock.hour(ctx.world.tick)
	if hour <= SUNRISE_HOUR or hour >= SUNSET_HOUR:
		return 0.0
	return daylight_klux(ctx) * sin((hour - SUNRISE_HOUR) / (SUNSET_HOUR - SUNRISE_HOUR) * PI)


## The day's peak sunlight. Crops judge light by this, not by the current value,
## otherwise every night would look like a drought of light.
func daylight_klux(ctx: SimContext) -> float:
	return _planet(ctx).get("peak_light_klux", 0.0)
