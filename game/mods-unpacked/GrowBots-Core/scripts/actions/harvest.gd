extends Action
## Harvesting, the default way. Works on anything with the core:harvestable trait.
##
## The object answers through hooks:
##   harvest_problem(ctx) -> String     required: "" if it can be harvested now, else why not
##   harvest_yield(ctx) -> Dictionary   optional: what goes into the crate.
##                                      Default: {"from": its type, "count": definition
##                                      "harvest_count" (1), "quality": 1.0}
##   after_harvest(ctx) -> void         optional: what happens to it afterwards.
##                                      Default: it's removed from the world.

const Crate := preload("../objects/crate.gd")


func validate(ctx: SimContext, command: Command) -> String:
	return ctx.world.get_object(command.target).call("harvest_problem", ctx)


func apply(ctx: SimContext, command: Command) -> void:
	var target := ctx.world.get_object(command.target)
	var item: Dictionary
	if target.has_method("harvest_yield"):
		item = target.call("harvest_yield", ctx)
	else:
		item = {"from": target.type_id, "count": int(target.definition.get("harvest_count", 1)), "quality": 1.0}
	var crate: Crate = ctx.create("core:crate")
	crate.contents.append(item)
	if target.has_method("after_harvest"):
		target.call("after_harvest", ctx)
	else:
		ctx.world.remove(target.id)
	ctx.emit("harvested", {"target": target.id, "crate": crate.id, "item": item, "player": command.player_id})
