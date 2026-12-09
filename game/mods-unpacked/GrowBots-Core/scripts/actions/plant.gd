extends Action
## Plants a crop on farmable soil (anywhere soil moisture is provided), at
## least MIN_SPACING_M away from other crops.

const CropPlant := preload("../objects/crop_plant.gd")
const MIN_SPACING_M := 0.75


func validate(ctx: SimContext, command: Command) -> String:
	var pos: Vector3 = command.target
	if not ctx.fields.is_provided("core:soil_moisture", pos):
		return "not farmable soil"
	if crop_near(ctx, pos, MIN_SPACING_M) != null:
		return "something is already growing there"
	return ""


func apply(ctx: SimContext, command: Command) -> void:
	var crop: CropPlant = ctx.create("core:crop_plant")
	crop.species_id = command.params.species
	crop.position = command.target
	ctx.emit("planted", {"crop": crop.id, "species": crop.species_id, "position": crop.position, "player": command.player_id})


static func crop_near(ctx: SimContext, pos: Vector3, distance: float) -> CropPlant:
	for crop: CropPlant in ctx.world.objects_of_type("core:crop_plant"):
		if crop.position.distance_to(pos) < distance:
			return crop
	return null
