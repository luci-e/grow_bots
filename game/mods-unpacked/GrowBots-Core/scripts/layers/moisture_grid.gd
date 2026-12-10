extends "grid_layer.gd"
## Stored soil moisture (%). Evaporates every tick, faster when hot.
## Evaporation is a take, so it competes fairly with thirsty crops and never
## drives the soil below 0.

const LocalTime := preload("../local_time.gd")


static func settings() -> Dictionary:
	return {
		"evaporation_pct_per_day": {"kind": "number", "min": 0, "optional": true},
		"evaporation_change_per_c": {"kind": "number", "optional": true},
	}


func on_sim_tick(ctx: SimContext) -> void:
	var per_day: float = definition.get("evaporation_pct_per_day", 0.0)
	var change_per_c: float = definition.get("evaporation_change_per_c", 0.0)
	for i in point_count():
		var pos := point_position(i)
		var temperature := ctx.fields.sample(ctx, "core:air_temperature", pos)
		take_at_point(ctx, i, per_day * LocalTime.days_per_tick(ctx, pos) * maxf(0.2, 1.0 + change_per_c * (temperature - 20.0)))
