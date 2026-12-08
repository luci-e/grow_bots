extends GridField
## Soil moisture, in % (0 = dust dry, 100 = waterlogged).
## Evaporates every tick, faster when hot. Evaporation is a take, so it competes
## fairly with thirsty crops and never drives the soil below 0.

const Clock := preload("clock.gd")
const Env := preload("environment.gd")


func on_sim_tick(ctx: SimContext) -> void:
	var clock: Clock = ctx.singleton("core:clock")
	var environment: Env = ctx.singleton("core:environment")
	var temperature := environment.air_temperature_c(ctx)
	var per_day: float = definition.get("evaporation_pct_per_day", 0.0)
	var change_per_c: float = definition.get("evaporation_change_per_c", 0.0)
	var amount := per_day * maxf(0.2, 1.0 + change_per_c * (temperature - 20.0)) * clock.days_per_tick()
	for p in points():
		take(ctx, p, amount)
