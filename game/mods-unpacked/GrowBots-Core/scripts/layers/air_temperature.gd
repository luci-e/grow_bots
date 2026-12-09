extends "planet_formula.gd"
## Air temperature from the planet's daily range: coldest just before dawn,
## warmest mid-afternoon. Can answer for any tick (forecasts).

const COLDEST_HOUR := 4.0
const WARMEST_HOUR := 16.0


func value_at(ctx: SimContext, _pos: Vector3, tick: int) -> float:
	var planet := surface(ctx).planet
	var hour := surface(ctx).hour(tick)
	var low: float = planet.air_temperature_c[0]
	var high: float = planet.air_temperature_c[1]
	var phase := (hour - COLDEST_HOUR) / (WARMEST_HOUR - COLDEST_HOUR) * PI
	return lerpf(low, high, (1.0 - cos(phase)) * 0.5)
