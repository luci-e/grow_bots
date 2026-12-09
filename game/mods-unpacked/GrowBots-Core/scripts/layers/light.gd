extends "global_formula.gd"
## Sunlight in klux from the planet's peak light and the time of day.
## With "daily_peak": true in the definition, it gives the day's peak instead of
## the current value. Crops judge light by that; otherwise every night would
## count as a lack of light.

const Clock := preload("../objects/clock.gd")
const SUNRISE_HOUR := 6.0
const SUNSET_HOUR := 18.0


func value_at(ctx: SimContext, _pos: Vector3, tick: int) -> float:
	var peak: float = ctx.content.get_def(ctx.world.planet_id).get("peak_light_klux", 0.0)
	if definition.get("daily_peak", false):
		return peak
	var clock: Clock = ctx.singleton("core:clock")
	var hour := clock.hour(tick)
	if hour <= SUNRISE_HOUR or hour >= SUNSET_HOUR:
		return 0.0
	return peak * sin((hour - SUNRISE_HOUR) / (SUNSET_HOUR - SUNRISE_HOUR) * PI)
