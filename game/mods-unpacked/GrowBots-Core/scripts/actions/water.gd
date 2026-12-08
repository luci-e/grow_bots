extends Action
## Pours water at a point: the full amount there, half on the 4 neighbours.

const Moisture := preload("../objects/moisture.gd")
const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func validate(ctx: SimContext, command: Command) -> String:
	var moisture: Moisture = ctx.singleton("core:moisture")
	if not moisture.has_point(moisture.point_of(command.target)):
		return "not farmable soil"
	return ""


func apply(ctx: SimContext, command: Command) -> void:
	var moisture: Moisture = ctx.singleton("core:moisture")
	var p := moisture.point_of(command.target)
	var amount: float = command.params.amount
	moisture.add(ctx, p, amount)
	for offset in NEIGHBOURS:
		moisture.add(ctx, p + offset, amount * 0.5)
	ctx.emit("watered", {"point": p, "amount": amount, "player": command.player_id})
