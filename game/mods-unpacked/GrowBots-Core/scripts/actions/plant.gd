extends Action
## Plants a crop at a point of farmable soil.

const CropPlant := preload("../objects/crop_plant.gd")
const Moisture := preload("../objects/moisture.gd")


func validate(ctx: SimContext, command: Command) -> String:
	var moisture: Moisture = ctx.singleton("core:moisture")
	var p := moisture.point_of(command.target)
	if not moisture.has_point(p):
		return "not farmable soil"
	if crop_at(ctx, p) != null:
		return "something is already growing there"
	return ""


func apply(ctx: SimContext, command: Command) -> void:
	var moisture: Moisture = ctx.singleton("core:moisture")
	var crop: CropPlant = ctx.create("core:crop_plant")
	crop.species_id = command.params.species
	crop.point = moisture.point_of(command.target)
	ctx.emit("planted", {"crop": crop.id, "species": crop.species_id, "point": crop.point, "player": command.player_id})


static func crop_at(ctx: SimContext, p: Vector2i) -> CropPlant:
	for crop: CropPlant in ctx.world.objects_of_type("core:crop_plant"):
		if crop.point == p:
			return crop
	return null
