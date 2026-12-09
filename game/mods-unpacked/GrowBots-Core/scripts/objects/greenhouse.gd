extends SimObject
## A greenhouse: keeps its own climate inside (an exclusive, blended air-temperature
## layer: 22 °C, fading to the outside temperature within 1 m of the walls).

var climate_layer: int = 0


## Returns "" or why it can't be placed here (e.g. overlapping another greenhouse).
func place(ctx: SimContext, area: AABB) -> String:
	var blocking := ctx.fields.conflicts("core:air_temperature", area, true)
	if not blocking.is_empty():
		return "overlaps another climate-controlled space"
	var layer: FieldLayer = ctx.create("core:climate_layer", id)
	layer.bounds = area
	var problem := ctx.fields.add_layer(ctx, layer)
	if not problem.is_empty():
		ctx.remove(layer.id)
		return problem
	climate_layer = layer.id
	return ""
