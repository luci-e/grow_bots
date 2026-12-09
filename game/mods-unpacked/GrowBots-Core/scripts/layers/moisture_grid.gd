extends "grid_layer.gd"
## Stored soil moisture (%). Evaporates every tick, faster when hot.
## Evaporation is a take, so it competes fairly with thirsty crops and never
## drives the soil below 0.

const Clock := preload("../objects/clock.gd")


func on_sim_tick(ctx: SimContext) -> void:
	var clock: Clock = ctx.singleton("core:clock")
	var per_day: float = definition.get("evaporation_pct_per_day", 0.0) * clock.days_per_tick()
	var change_per_c: float = definition.get("evaporation_change_per_c", 0.0)
	for i in point_count():
		var temperature := ctx.fields.sample(ctx, "core:air_temperature", point_position(i))
		take_at_point(ctx, i, per_day * maxf(0.2, 1.0 + change_per_c * (temperature - 20.0)))
