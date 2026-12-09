extends SimObject
## A heater: adds warmth (an add layer, +5 °C) within "radius_m" of where it stands.

const ConstantLayer := preload("../layers/constant_layer.gd")

var heat_layer: int = 0


func place(ctx: SimContext, center: Vector3) -> String:
	var radius: float = definition.get("radius_m", 3.0)
	var layer: ConstantLayer = ctx.create("core:heat_layer", id)
	layer.radius = radius
	layer.bounds = AABB(center - Vector3.ONE * radius, Vector3.ONE * radius * 2.0)
	var problem := ctx.fields.add_layer(ctx, layer)
	if not problem.is_empty():
		ctx.remove(layer.id)
		return problem
	heat_layer = layer.id
	return ""
