extends GutTest
## Fields: reads see the start-of-tick state; adds sum; takes share fairly.

var ctx: SimContext
var field: GridField
const P := Vector2i(0, 0)


func before_each() -> void:
	var content := ContentRegistry.new()
	content.add_definition({"id": "t:field", "type": "object_type", "script": "res://src/sim/grid_field.gd",
		"default": 5, "min": 0, "max": 100}, "t", "", "test")
	content.finish()
	ctx = SimContext.new(WorldState.new(), content)
	field = ctx.create("t:field")
	field.allocate(Rect2i(0, 0, 2, 2))


func test_allocated_points_start_at_default() -> void:
	assert_eq(field.points().size(), 4)
	assert_eq(field.value_at(P), 5.0)
	assert_false(field.has_point(Vector2i(5, 5)))


func test_requests_change_nothing_until_resolved() -> void:
	field.add(ctx, P, 10.0)
	field.take(ctx, P, 2.0)
	assert_eq(field.value_at(P), 5.0)
	ctx.resolve_requests()
	assert_eq(field.value_at(P), 13.0)


func test_takes_are_shared_fairly_and_never_go_below_min() -> void:
	field.take(ctx, P, 4.0, 101)
	field.take(ctx, P, 4.0, 102)
	ctx.resolve_requests()
	assert_eq(field.value_at(P), 0.0)
	assert_almost_eq(field.granted(101), 2.5, 0.0001)
	assert_almost_eq(field.granted(102), 2.5, 0.0001)


func test_additions_this_tick_are_available_to_takes() -> void:
	field.add(ctx, P, 3.0)
	field.take(ctx, P, 8.0, 101)
	ctx.resolve_requests()
	assert_eq(field.value_at(P), 0.0)
	assert_almost_eq(field.granted(101), 8.0, 0.0001)


func test_negative_add_is_a_take() -> void:
	field.add(ctx, P, -50.0)
	ctx.resolve_requests()
	assert_eq(field.value_at(P), 0.0)


func test_max_is_applied_last() -> void:
	field.add(ctx, P, 500.0)
	ctx.resolve_requests()
	assert_eq(field.value_at(P), 100.0)


func test_requests_outside_allocated_area_are_ignored() -> void:
	field.add(ctx, Vector2i(9, 9), 10.0)
	ctx.resolve_requests()
	assert_false(field.has_point(Vector2i(9, 9)))


func test_sample_interpolates_between_points() -> void:
	field.add(ctx, Vector2i(1, 0), 10.0)
	ctx.resolve_requests()
	assert_almost_eq(field.sample(Vector3(0.5, 0, 0)), 10.0, 0.0001)
	assert_eq(field.point_of(Vector3(0.6, 3, 1.4)), Vector2i(1, 1))
