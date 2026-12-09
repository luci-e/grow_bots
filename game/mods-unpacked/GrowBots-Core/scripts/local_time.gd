extends RefCounted
## Converts rates given "per day" into amounts per tick at a place.
## A day here means a planet day as lived at that spot: it's stretched or
## squeezed by "core:time_rate" (a gravity well, a mod's time machine), so a
## crop in a slow-time zone grows slower although the sun moves as usual.


## How many local days one tick is at `pos`.
static func days_per_tick(ctx: SimContext, pos: Vector3) -> float:
	var minutes := ctx.fields.sample(ctx, "core:day_length", pos)
	if minutes <= 0.0:
		return 0.0
	var rate := ctx.fields.sample(ctx, "core:time_rate", pos)
	return rate / (minutes * 60.0 * SimCore.TICKS_PER_SECOND)
