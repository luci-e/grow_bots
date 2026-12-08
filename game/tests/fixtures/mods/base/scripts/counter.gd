extends SimObject
## Test object: counts ticks and bumps.

var ticks := 0
var value := 0


func on_sim_tick(ctx: SimContext) -> void:
	ticks += 1
	ctx.emit("ticked", {"ticks": ticks})
