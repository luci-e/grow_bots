extends SimObject
## In-game time. One in-game day lasts "day_length_minutes" real minutes.

var ticks_per_day: int = 1


func on_created(_ctx: SimContext) -> void:
	ticks_per_day = int(definition.get("day_length_minutes", 20) * 60 * SimCore.TICKS_PER_SECOND)


func on_sim_tick(ctx: SimContext) -> void:
	if ctx.world.tick % ticks_per_day == 0:
		ctx.emit("day_started", {"day": day(ctx.world.tick)})


## Day number, starting at 0.
func day(tick: int) -> int:
	return tick / ticks_per_day


## Fraction of the day: 0.0 is midnight, 0.5 is noon.
func time_of_day(tick: int) -> float:
	return float(tick % ticks_per_day) / ticks_per_day


## In-game hour, 0.0 to just under 24.0.
func hour(tick: int) -> float:
	return time_of_day(tick) * 24.0


## How much of a day one tick is, for rates given "per day".
func days_per_tick() -> float:
	return 1.0 / ticks_per_day
