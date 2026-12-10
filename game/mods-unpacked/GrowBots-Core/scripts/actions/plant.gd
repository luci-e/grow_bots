extends Action
## Plants a crop on farmable soil (anywhere soil moisture is provided). The
## crop's body (a box of its species' "size_m") must not overlap anything else
## placed there: another crop (or crop subtype), a heater, ...

const CropPlant := preload("../objects/crop_plant.gd")


func validate(ctx: SimContext, command: Command) -> String:
	var pos: Vector3 = command.target
	if not ctx.fields.is_provided("core:soil_moisture", pos):
		return "not farmable soil"
	var blocking := ctx.overlapping(_shape(ctx, command), pos)
	if not blocking.is_empty():
		if ctx.is_a(blocking[0], "core:crop_plant"):
			return "something is already growing there"
		return "blocked by %s" % blocking[0].type_id
	return ""


func apply(ctx: SimContext, command: Command) -> void:
	var crop: CropPlant = ctx.create("core:crop_plant")
	crop.species_id = command.params.species
	var problem := ctx.place(crop, command.target, _shape(ctx, command))
	assert(problem.is_empty(), problem)
	ctx.emit("planted", {"crop": crop.id, "species": crop.species_id, "position": crop.position, "player": command.player_id})


func _shape(ctx: SimContext, command: Command) -> Dictionary:
	var size := CropPlant.size_of(ctx.content.get_def(command.params.species))
	return {"box": [size.x, size.y, size.z]}
