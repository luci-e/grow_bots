extends Action
## Pours water: the full amount at the spot, half 1 m away in each direction.
## It goes to whatever soil is there (ground or planter), through the field.

const SPLASH: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]


func validate(ctx: SimContext, command: Command) -> String:
	if not ctx.fields.is_provided("core:soil_moisture", command.target):
		return "not farmable soil"
	return ""


func apply(ctx: SimContext, command: Command) -> void:
	var pos: Vector3 = command.target
	var amount: float = command.params.amount
	ctx.fields.add(ctx, "core:soil_moisture", pos, amount)
	for offset in SPLASH:
		ctx.fields.add(ctx, "core:soil_moisture", pos + offset, amount * 0.5)
	ctx.emit("watered", {"position": pos, "amount": amount, "player": command.player_id})
