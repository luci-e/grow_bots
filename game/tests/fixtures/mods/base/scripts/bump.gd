extends Action
## Test action: adds "amount" to the counter. Refuses amounts over 100.


func validate(_ctx: SimContext, command: Command) -> String:
	return "too much" if command.params.get("amount", 0) > 100 else ""


func apply(ctx: SimContext, command: Command) -> void:
	var counter: SimObject = ctx.world.objects_of_type("base:counter")[0]
	var amount: int = int(command.params.get("amount", 1))
	counter.set("value", counter.get("value") + amount)
	ctx.emit("bumped", {"amount": amount, "total": counter.get("value")})
