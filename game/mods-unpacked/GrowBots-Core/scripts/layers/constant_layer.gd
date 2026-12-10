extends FieldLayer
## A layer with one fixed value: a greenhouse's climate (replace/blend), a
## heater's warmth (add). "value" comes from the definition; the owner can change it.
## `radius` > 0 narrows the shape to a sphere around the bounds' centre.

static func settings() -> Dictionary:
	return {"value": {"kind": "number", "optional": true}}


var value := 0.0
var radius := 0.0


func on_created(ctx: SimContext) -> void:
	super(ctx)
	value = definition.get("value", 0.0)


func covers(pos: Vector3) -> bool:
	if not bounds.has_point(pos):
		return false
	return radius <= 0.0 or pos.distance_to(bounds.get_center()) <= radius


func value_at(_ctx: SimContext, _pos: Vector3, _tick: int) -> float:
	return value
