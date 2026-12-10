extends "planet_formula.gd"
## Sunlight in klux from the planet's peak light and the time of day.
## With "daily_peak": true in the definition, it gives the day's peak instead of
## the current value. Crops judge light by that; otherwise every night would
## count as a lack of light.

const SUNRISE_HOUR := 6.0
const SUNSET_HOUR := 18.0


static func settings() -> Dictionary:
	return {"daily_peak": {"kind": "bool", "optional": true}}


func value_at(ctx: SimContext, _pos: Vector3, tick: int) -> float:
	var peak: float = surface(ctx).planet.get("peak_light_klux", 0.0)
	if definition.get("daily_peak", false):
		return peak
	var hour := surface(ctx).hour(tick)
	if hour <= SUNRISE_HOUR or hour >= SUNSET_HOUR:
		return 0.0
	return peak * sin((hour - SUNRISE_HOUR) / (SUNSET_HOUR - SUNRISE_HOUR) * PI)
