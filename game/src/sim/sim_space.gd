class_name SimSpace
extends RefCounted
## Where objects are, backed by the physics engine (Jolt, through PhysicsServer3D).
## Physics is the authority on space: the simulation asks it "what's here?",
## "what's near?", "does this fit?" (ARCHITECTURE.md §5.8).
##
## Each simulation gets its own private physics space, never stepped: queries
## see bodies as soon as they're created, moved or removed, so tests use the
## real engine. The game can pass the world's space instead, so robots and
## crops share one physics world.
##
## Shapes (from an object type's "shape", or given when placing):
##   {"box": [x, y, z]}   size in metres
##   {"sphere": r}        radius in metres
## An object's position is where it stands: the shape sits on it (its bottom
## is at the position, centred in x and z).
##
## Touching isn't overlapping: overlap queries shrink their shape by TOUCH_M.
##
## Requires physics/3d/run_on_separate_thread = false (queries outside physics frames).

## Collision layer of simulation bodies, so robots' physics can tell them apart.
const LAYER := 1 << 9
const TOUCH_M := 0.001
const MAX_RESULTS := 4096

var _space: RID
var _owns_space := false
var _bodies: Dictionary[int, RID] = {}
var _shapes: Dictionary[int, RID] = {}
var _ids: Dictionary[RID, int] = {}
var _body_shapes: Dictionary[int, Dictionary] = {}
var _query_box: RID
var _query_sphere: RID


func _init(space := RID()) -> void:
	_owns_space = not space.is_valid()
	_space = PhysicsServer3D.space_create() if _owns_space else space
	_query_box = PhysicsServer3D.box_shape_create()
	_query_sphere = PhysicsServer3D.sphere_shape_create()


func _notification(what: int) -> void:
	# Physics resources aren't freed automatically. During PREDELETE the
	# object's own methods can't be called any more, so free them inline.
	if what == NOTIFICATION_PREDELETE:
		for body: RID in _bodies.values():
			PhysicsServer3D.free_rid(body)
		for shape: RID in _shapes.values():
			PhysicsServer3D.free_rid(shape)
		PhysicsServer3D.free_rid(_query_box)
		PhysicsServer3D.free_rid(_query_sphere)
		if _owns_space:
			PhysicsServer3D.free_rid(_space)


## "" if a shape definition is usable, else what's wrong with it.
static func shape_problem(shape: Variant) -> String:
	if not shape is Dictionary or shape.size() != 1:
		return "a shape must be {\"box\": [x, y, z]} or {\"sphere\": r}"
	if shape.has("box"):
		var s: Variant = shape.box
		if not s is Array or s.size() != 3 or not s.all(func(v: Variant) -> bool: return (v is float or v is int) and v > 0):
			return "a box needs three sizes above 0"
		return ""
	if shape.has("sphere"):
		var r: Variant = shape.sphere
		if not (r is float or r is int) or r <= 0:
			return "a sphere needs a radius above 0"
		return ""
	return "a shape must be {\"box\": [x, y, z]} or {\"sphere\": r}"


## The box a shape standing at `position` occupies.
static func shape_aabb(shape: Dictionary, position: Vector3) -> AABB:
	var size := _shape_size(shape)
	return AABB(position - Vector3(size.x * 0.5, 0, size.z * 0.5), size)


## Creates (or replaces) the body of object `id`.
func set_body(id: int, shape: Dictionary, position: Vector3) -> void:
	remove_body(id)
	var shape_rid := _make_shape(shape, 0.0)
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(body, shape_rid)
	PhysicsServer3D.body_set_collision_layer(body, LAYER)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_set_space(body, _space)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, _transform(shape, position))
	_bodies[id] = body
	_shapes[id] = shape_rid
	_ids[body] = id
	_body_shapes[id] = shape


func move_body(id: int, position: Vector3) -> void:
	if _bodies.has(id):
		PhysicsServer3D.body_set_state(_bodies[id], PhysicsServer3D.BODY_STATE_TRANSFORM, _transform(_body_shapes[id], position))


func remove_body(id: int) -> void:
	if not _bodies.has(id):
		return
	_ids.erase(_bodies[id])
	PhysicsServer3D.free_rid(_bodies[id])
	PhysicsServer3D.free_rid(_shapes[id])
	_bodies.erase(id)
	_shapes.erase(id)
	_body_shapes.erase(id)


func has_body(id: int) -> bool:
	return _bodies.has(id)


func body_count() -> int:
	return _bodies.size()


## IDs of objects whose shape contains the point.
func ids_at(point: Vector3) -> Array[int]:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = point
	q.collision_mask = LAYER
	return _to_ids(_state().intersect_point(q, MAX_RESULTS))


## IDs of objects overlapping a box (touching doesn't count).
func ids_in(box: AABB) -> Array[int]:
	PhysicsServer3D.shape_set_data(_query_box, (box.size * 0.5 - Vector3.ONE * TOUCH_M).max(Vector3.ONE * TOUCH_M))
	return _query(_query_box, Transform3D(Basis(), box.get_center()))


## IDs of objects within `radius` of a point (any part of them).
func ids_near(point: Vector3, radius: float) -> Array[int]:
	PhysicsServer3D.shape_set_data(_query_sphere, maxf(radius, TOUCH_M))
	return _query(_query_sphere, Transform3D(Basis(), point))


## IDs of objects a shape standing at `position` would overlap.
func ids_overlapping(shape: Dictionary, position: Vector3) -> Array[int]:
	var shape_rid := _make_shape(shape, TOUCH_M)
	var out := _query(shape_rid, _transform(shape, position))
	PhysicsServer3D.free_rid(shape_rid)
	return out



func _state() -> PhysicsDirectSpaceState3D:
	return PhysicsServer3D.space_get_direct_state(_space)


func _query(shape_rid: RID, xform: Transform3D) -> Array[int]:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape_rid = shape_rid
	q.transform = xform
	q.collision_mask = LAYER
	return _to_ids(_state().intersect_shape(q, MAX_RESULTS))


func _to_ids(hits: Array[Dictionary]) -> Array[int]:
	var out: Array[int] = []
	for hit in hits:
		var id: int = _ids.get(hit.rid, 0)
		if id != 0 and not out.has(id):
			out.append(id)
	out.sort()
	return out


## A physics shape, made smaller by `shrink` on every side.
func _make_shape(shape: Dictionary, shrink: float) -> RID:
	if shape.has("sphere"):
		var sphere := PhysicsServer3D.sphere_shape_create()
		PhysicsServer3D.shape_set_data(sphere, maxf(float(shape.sphere) - shrink, TOUCH_M))
		return sphere
	var box := PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(box, (_shape_size(shape) * 0.5 - Vector3.ONE * shrink).max(Vector3.ONE * TOUCH_M))
	return box


static func _shape_size(shape: Dictionary) -> Vector3:
	if shape.has("sphere"):
		return Vector3.ONE * float(shape.sphere) * 2.0
	var s: Array = shape.box
	return Vector3(s[0], s[1], s[2])


## Shapes stand on their position: the centre is half their height above it.
static func _transform(shape: Dictionary, position: Vector3) -> Transform3D:
	return Transform3D(Basis(), position + Vector3(0, _shape_size(shape).y * 0.5, 0))
