extends SimObject
## A gravity well: time runs slower within "radius_m" (a blend layer for
## "core:time_rate", half speed by default). The sun doesn't care.

const ConstantLayer := preload("../layers/constant_layer.gd")

var time_layer: int = 0


static func settings() -> Dictionary:
	return {"radius_m": {"kind": "number", "min_exclusive": 0, "optional": true}}


func place(ctx: SimContext, center: Vector3) -> String:
	var radius: float = definition.get("radius_m", 3.0)
	var layer: ConstantLayer = ctx.create("core:time_dilation_layer", id)
	layer.bounds = AABB(center - Vector3.ONE * radius, Vector3.ONE * radius * 2.0)
	var problem := ctx.fields.add_layer(ctx, layer)
	if not problem.is_empty():
		ctx.remove(layer.id)
		return problem
	time_layer = layer.id
	return ""
