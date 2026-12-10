class_name FieldLayer
extends SimObject
## One layer of a field: provides one quantity inside a region.
## This is the engine's interface only; implementations (stored grids, formulas,
## constants) live in mods. Objects that affect a field *own* layers (a planter
## owns a soil-moisture layer) rather than being one.
##
## How layers combine at a position (see FieldIndex, ARCHITECTURE.md §5.4):
##   REPLACE  inside my region the value is mine
##   BLEND    like REPLACE, but my edges fade into what's below over blend_m metres
##   ADD      I adjust whatever the layers below give (negative allowed)
## REPLACE and BLEND layers stack by size, smallest on top. ADD layers apply last.
## exclusive: no other REPLACE/BLEND layer of my quantity may overlap me, except
## the ones I sit on (that fully enclose me).
##
## Settings can come from the object type's JSON: "quantity", "mode"
## ("replace", "blend", "add"), "blend_m", "exclusive". The owner can change them
## (and must set `bounds`) before attaching the layer with ctx.fields.add_layer().

enum Mode { REPLACE, BLEND, ADD }

const MODES: Array[String] = ["replace", "blend", "add"]

var quantity: String = ""
var mode: Mode = Mode.REPLACE
## The region, used for overlaps and stacking. covers() can narrow the exact shape.
var bounds := AABB()
var blend_m := 0.0
var exclusive := false


static func settings() -> Dictionary:
	return {
		"quantity": {"kind": "ref", "ref": "quantity"},
		"mode": {"kind": "string", "one_of": MODES, "optional": true},
		"blend_m": {"kind": "number", "min": 0, "optional": true},
		"exclusive": {"kind": "bool", "optional": true},
	}


func on_created(_ctx: SimContext) -> void:
	quantity = definition.get("quantity", "")
	mode = mode_from_string(definition.get("mode", "replace"))
	blend_m = definition.get("blend_m", 0.0)
	exclusive = definition.get("exclusive", false)


## Whether this layer applies at a position. Default: inside the bounds.
func covers(pos: Vector3) -> bool:
	return bounds.has_point(pos)


## How strongly this layer applies at a position, 0..1.
## Default: 1 inside, fading to 0 at the bounds' edge (x/z) over blend_m.
## REPLACE layers always count fully.
func weight(pos: Vector3) -> float:
	if mode == Mode.REPLACE or blend_m <= 0.0:
		return 1.0
	var inside := minf(minf(pos.x - bounds.position.x, bounds.end.x - pos.x),
		minf(pos.z - bounds.position.z, bounds.end.z - pos.z))
	return clampf(inside / blend_m, 0.0, 1.0)


## The value this layer provides at a position and tick. Override.
func value_at(_ctx: SimContext, _pos: Vector3, _tick: int) -> float:
	return 0.0


## Called just before the layer is attached. The layers below are still
## visible through ctx.fields, so a stored layer can start from their values.
func on_attach(_ctx: SimContext) -> void:
	pass


## A request to add to this layer at a position (amount already scaled by this
## layer's share). Layers that can't store anything ignore it (default).
func receive_add(_ctx: SimContext, _pos: Vector3, _amount: float) -> void:
	pass


## A request to take from this layer at a position. Default: ignored.
func receive_take(_ctx: SimContext, _pos: Vector3, _amount: float, _requester: int) -> void:
	pass


## What a requester received from this layer at the last resolution.
func granted(_requester: int) -> float:
	return 0.0


static func mode_from_string(text: String) -> Mode:
	match text:
		"blend":
			return Mode.BLEND
		"add":
			return Mode.ADD
	return Mode.REPLACE
