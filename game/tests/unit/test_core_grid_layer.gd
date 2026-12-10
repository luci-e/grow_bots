extends GutTest
## core's stored grid layer (used for soil moisture): requests are resolved
## after the tick; adds sum; takes share fairly; limits hold.

var ctx: SimContext
var layer: FieldLayer
const AT := Vector3(1, 0, 1)


func before_each() -> void:
	ctx = SimContext.new(WorldState.new(), Game.content)
	layer = ctx.create("core:soil_moisture_grid")
	layer.bounds = AABB(Vector3(0, -1, 0), Vector3(3, 2, 3))
	assert_eq(ctx.fields.add_layer(ctx, layer), "")


func _value() -> float:
	return ctx.fields.sample(ctx, "core:soil_moisture", AT)


func test_points_start_at_initial_when_nothing_was_below() -> void:
	assert_eq(layer.point_count(), 16)
	assert_eq(_value(), 30.0)


func test_requests_change_nothing_until_resolved() -> void:
	ctx.fields.add(ctx, "core:soil_moisture", AT, 10.0)
	ctx.fields.take(ctx, "core:soil_moisture", AT, 2.0)
	assert_eq(_value(), 30.0)
	ctx.resolve_requests()
	assert_eq(_value(), 38.0)


func test_takes_are_shared_fairly_and_never_go_below_zero() -> void:
	ctx.fields.take(ctx, "core:soil_moisture", AT, 40.0, 101)
	ctx.fields.take(ctx, "core:soil_moisture", AT, 20.0, 102)
	ctx.resolve_requests()
	assert_eq(_value(), 0.0)
	assert_almost_eq(ctx.fields.granted(101), 20.0, 0.0001, "two thirds of 30")
	assert_almost_eq(ctx.fields.granted(102), 10.0, 0.0001, "one third of 30")


func test_granted_is_kept_until_the_requester_takes_again() -> void:
	ctx.fields.take(ctx, "core:soil_moisture", AT, 5.0, 101)
	ctx.resolve_requests()
	ctx.fields.take(ctx, "core:soil_moisture", AT, 3.0, 102)
	ctx.resolve_requests()
	ctx.resolve_requests()
	assert_almost_eq(ctx.fields.granted(101), 5.0, 0.0001, "others' takes don't overwrite it")
	assert_almost_eq(ctx.fields.granted(102), 3.0, 0.0001)
	ctx.fields.take(ctx, "core:soil_moisture", AT, 1.0, 101)
	ctx.resolve_requests()
	assert_almost_eq(ctx.fields.granted(101), 1.0, 0.0001)


func test_additions_this_tick_are_available_to_takes() -> void:
	ctx.fields.add(ctx, "core:soil_moisture", AT, 10.0)
	ctx.fields.take(ctx, "core:soil_moisture", AT, 40.0, 101)
	ctx.resolve_requests()
	assert_eq(_value(), 0.0)
	assert_almost_eq(ctx.fields.granted(101), 40.0, 0.0001)


func test_max_is_applied_last() -> void:
	ctx.fields.add(ctx, "core:soil_moisture", AT, 500.0)
	ctx.resolve_requests()
	assert_eq(_value(), 100.0)


func test_values_are_interpolated_between_points() -> void:
	ctx.fields.add(ctx, "core:soil_moisture", Vector3(2, 0, 1), 10.0)
	ctx.resolve_requests()
	assert_almost_eq(ctx.fields.sample(ctx, "core:soil_moisture", Vector3(1.5, 0, 1)), 35.0, 0.0001)
