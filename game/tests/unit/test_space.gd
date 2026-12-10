extends GutTest
## Where things are: bodies in the physics engine, queried through SimContext.

var ctx: SimContext


func before_each() -> void:
	var content := ContentRegistry.new()
	content.load_mod("base", "res://tests/fixtures/mods/base")
	assert_true(content.finish(), str(content.errors))
	ctx = SimContext.new(WorldState.new(), content)


func _block(pos: Vector3, type_id := "base:block") -> SimObject:
	var obj := ctx.create(type_id)
	assert_eq(ctx.place(obj, pos), "")
	return obj


func _ids(objects: Array[SimObject]) -> Array:
	return objects.map(func(o: SimObject) -> int: return o.id)


func test_placed_objects_can_be_found_where_they_stand() -> void:
	var a := _block(Vector3(0, 0, 0))
	var b := _block(Vector3(5, 0, 0))
	ctx.create("base:block")  # never placed: not in space
	assert_true(a.placed)
	assert_eq(a.position, Vector3.ZERO)
	assert_eq(_ids(ctx.objects_at(Vector3(0, 0.5, 0))), [a.id], "shapes stand on their position")
	assert_eq(_ids(ctx.objects_at(Vector3(0, -0.5, 0))), [], "nothing below the position")
	assert_eq(_ids(ctx.objects_in(AABB(Vector3(-1, 0, -1), Vector3(10, 1, 2)))), [a.id, b.id])
	assert_eq(_ids(ctx.objects_near(Vector3(3, 0.5, 0), 1.6)), [b.id], "any part within the radius")
	assert_eq(_ids(ctx.objects_near(Vector3(3, 0.5, 0), 2.6)), [a.id, b.id])


func test_touching_is_not_overlapping() -> void:
	var a := _block(Vector3.ZERO)
	assert_eq(_ids(ctx.overlapping({"box": [1, 1, 1]}, Vector3(1, 0, 0))), [], "faces touch")
	assert_eq(_ids(ctx.overlapping({"box": [1, 1, 1]}, Vector3(0.9, 0, 0))), [a.id])
	assert_eq(_ids(ctx.overlapping({"sphere": 0.5}, Vector3(0, 1, 0))), [], "sitting on top")


func test_filters_match_types_and_their_subtypes() -> void:
	var small := _block(Vector3.ZERO)
	var big := _block(Vector3(3, 0, 0), "base:big_block")
	var everything := AABB(Vector3(-10, -10, -10), Vector3(20, 20, 20))
	assert_eq(_ids(ctx.objects_in(everything, "base:block")), [small.id, big.id], "big_block extends block")
	assert_eq(_ids(ctx.objects_in(everything, "base:big_block")), [big.id])
	assert_eq(_ids(ctx.objects_in(everything, "base:counter")), [])


func test_moves_apply_at_resolution() -> void:
	var a := _block(Vector3.ZERO)
	ctx.move(a, Vector3(10, 0, 0))
	assert_eq(_ids(ctx.objects_at(Vector3(0, 0.5, 0))), [a.id], "still where it was during the tick")
	assert_eq(a.position, Vector3.ZERO)
	ctx.resolve_requests()
	assert_eq(_ids(ctx.objects_at(Vector3(0, 0.5, 0))), [])
	assert_eq(_ids(ctx.objects_at(Vector3(10, 0.5, 0))), [a.id])
	assert_eq(a.position, Vector3(10, 0, 0))


func test_removing_an_object_removes_its_body_and_its_owned_ones() -> void:
	var a := _block(Vector3.ZERO)
	var child := ctx.create("base:block", a.id)
	ctx.place(child, Vector3(4, 0, 0))
	assert_eq(ctx.space.body_count(), 2)
	ctx.remove(a.id)
	assert_eq(ctx.space.body_count(), 0)
	assert_eq(_ids(ctx.objects_near(Vector3.ZERO, 10)), [])


func test_bad_shapes_are_refused() -> void:
	var obj := ctx.create("base:block")
	assert_eq(ctx.place(obj, Vector3.ZERO, {"box": [1, 0, 1]}), "base:block: a box needs three sizes above 0")
	assert_eq(ctx.place(obj, Vector3.ZERO, {"cone": 1}), "base:block: a shape must be {\"box\": [x, y, z]} or {\"sphere\": r}")
	assert_false(obj.placed)


func test_every_simulation_has_its_own_space() -> void:
	_block(Vector3.ZERO)
	var other := SimContext.new(WorldState.new(), ctx.content)
	assert_eq(other.objects_at(Vector3(0, 0.5, 0)), [] as Array[SimObject])
