extends SimObject
## Farmable soil: a farm zone on the ground, or a planter. It owns a soil-moisture
## layer over its area, which starts from whatever moisture was there before
## (or the layer's "initial" value) and goes away with it.

## Its soil-moisture layer's ID.
var moisture_layer: int = 0


## Sets the area and attaches its layer. Returns "" or why it can't be placed.
func place(ctx: SimContext, area: AABB) -> String:
	var layer: FieldLayer = ctx.create("core:soil_moisture_grid", id)
	layer.bounds = area
	var problem := ctx.fields.add_layer(ctx, layer)
	if not problem.is_empty():
		ctx.remove(layer.id)
		return problem
	moisture_layer = layer.id
	return ""
