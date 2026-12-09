extends "planet_formula.gd"
## The length of a planet day in real minutes, everywhere on the planet.


func value_at(ctx: SimContext, _pos: Vector3, _tick: int) -> float:
	return surface(ctx).planet.get("day_length_minutes", 20.0)
