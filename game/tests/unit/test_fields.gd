extends GutTest
## The engine's field plumbing: stacking, blend modes, exclusivity, request routing.

var ctx: SimContext


func before_each() -> void:
	var content := ContentRegistry.new()
	content.load_mod("base", "res://tests/fixtures/mods/base")
	content.finish()
	ctx = SimContext.new(WorldState.new(), content)


func _layer(value: float, area: AABB, mode := FieldLayer.Mode.REPLACE, blend_m := 0.0, exclusive := false, owner := 0) -> FieldLayer:
	var layer: FieldLayer = ctx.create("base:layer", owner)
	layer.value = value
	layer.bounds = area
	layer.mode = mode
	layer.blend_m = blend_m
	layer.exclusive = exclusive
	assert_eq(ctx.fields.add_layer(ctx, layer), "")
	return layer


func _box(x: float, z: float, size: float) -> AABB:
	return AABB(Vector3(x, -1, z), Vector3(size, 2, size))


func _at(x: float, z: float) -> float:
	return ctx.fields.sample(ctx, "base:heat", Vector3(x, 0, z))


func test_no_layer_gives_the_quantity_default() -> void:
	assert_eq(_at(0, 0), 7.0)
	assert_false(ctx.fields.is_provided("base:heat", Vector3.ZERO))


func test_smaller_replace_layer_is_on_top_even_across_a_border() -> void:
	_layer(10, _box(0, 0, 100))       # site ground
	_layer(20, _box(0, 0, 10))        # farm zone
	_layer(30, _box(8, 4, 4))         # planter straddling the farm zone's edge
	assert_eq(_at(50, 50), 10.0)
	assert_eq(_at(2, 2), 20.0)
	assert_eq(_at(9, 5), 30.0, "inside the planter, within the farm zone")
	assert_eq(_at(11, 5), 30.0, "inside the planter, outside the farm zone")


func test_order_of_creation_does_not_matter() -> void:
	_layer(30, _box(8, 4, 4))
	_layer(20, _box(0, 0, 10))
	_layer(10, _box(0, 0, 100))
	assert_eq(_at(9, 5), 30.0)
	assert_eq(_at(2, 2), 20.0)


func test_blend_fades_into_what_is_below_at_its_edges() -> void:
	_layer(0, _box(0, 0, 100))
	_layer(10, _box(10, 10, 10), FieldLayer.Mode.BLEND, 2.0)
	assert_almost_eq(_at(15, 15), 10.0, 0.0001, "well inside")
	assert_almost_eq(_at(11, 15), 5.0, 0.0001, "1 m from the edge, half way")
	assert_almost_eq(_at(30, 30), 0.0, 0.0001, "outside")


func test_blend_with_nothing_below_fades_into_the_default() -> void:
	_layer(10, _box(10, 10, 10), FieldLayer.Mode.BLEND, 2.0)
	assert_almost_eq(_at(15, 15), 10.0, 0.0001)
	assert_almost_eq(_at(11, 15), 8.5, 0.0001, "half way to the default 7")
	assert_almost_eq(_at(30, 30), 7.0, 0.0001)


func test_add_layers_apply_on_top_and_ignore_order() -> void:
	_layer(20, _box(0, 0, 10))
	_layer(5, _box(0, 0, 4), FieldLayer.Mode.ADD)
	_layer(-2, _box(2, 2, 4), FieldLayer.Mode.ADD)
	assert_eq(_at(1, 1), 25.0)
	assert_eq(_at(3, 3), 23.0)
	assert_eq(ctx.fields.sample(ctx, "base:heat", Vector3(3, 0, 3), -1, false), 20.0, "without modifiers")


func test_requests_go_to_layers_by_their_share() -> void:
	var ground := _layer(0, _box(0, 0, 100))
	var zone := _layer(10, _box(10, 10, 10), FieldLayer.Mode.BLEND, 2.0)
	var heater := _layer(5, _box(0, 0, 100), FieldLayer.Mode.ADD)
	ctx.fields.take(ctx, "base:heat", Vector3(11, 0, 15), 4.0)
	ctx.fields.add(ctx, "base:heat", Vector3(50, 0, 50), 3.0)
	assert_eq(zone.received, [["take", 2.0]])
	assert_eq(ground.received, [["take", 2.0], ["add", 3.0]])
	assert_eq(heater.received, [], "modifiers don't receive requests")


func test_exclusive_layers_refuse_overlaps_but_touching_is_fine() -> void:
	_layer(22, _box(0, 0, 10), FieldLayer.Mode.REPLACE, 0.0, true)
	assert_eq(ctx.fields.conflicts("base:heat", _box(5, 5, 10), false).size(), 1)
	assert_eq(ctx.fields.conflicts("base:heat", _box(10, 0, 10), false).size(), 0, "touching edge")
	var intruder: FieldLayer = ctx.create("base:layer")
	intruder.bounds = _box(5, 5, 10)
	assert_string_contains(ctx.fields.add_layer(ctx, intruder), "can't share its base:heat")


func test_exclusive_layer_can_sit_on_a_larger_one_and_be_surrounded() -> void:
	_layer(10, _box(0, 0, 100))
	assert_eq(ctx.fields.conflicts("base:heat", _box(10, 10, 10), true).size(), 0, "sits on the ground")
	_layer(22, _box(10, 10, 10), FieldLayer.Mode.REPLACE, 0.0, true)
	assert_eq(ctx.fields.conflicts("base:heat", _box(0, 0, 50), false).size(), 0, "a zone around it is fine")
	assert_eq(ctx.fields.conflicts("base:heat", _box(12, 12, 2), false).size(), 1, "nothing inside it")


func test_non_exclusive_overlap_is_allowed() -> void:
	_layer(1, _box(0, 0, 10))
	_layer(2, _box(5, 5, 4))
	assert_eq(_at(6, 6), 2.0)


func test_same_size_overlap_warns_and_newer_wins() -> void:
	_layer(1, _box(0, 0, 10))
	_layer(2, _box(5, 0, 10))
	assert_eq(_at(7, 5), 2.0)
	assert_eq(ctx.fields.warnings.size(), 1)


func test_unknown_quantity_is_refused() -> void:
	var layer: FieldLayer = ctx.create("base:layer")
	layer.quantity = "base:nope"
	assert_string_contains(ctx.fields.add_layer(ctx, layer), "unknown quantity 'base:nope'")


func test_removing_an_owner_removes_its_layers() -> void:
	_layer(10, _box(0, 0, 100))
	var planter := ctx.create("base:counter")
	_layer(30, _box(0, 0, 4), FieldLayer.Mode.REPLACE, 0.0, false, planter.id)
	assert_eq(_at(1, 1), 30.0)
	ctx.remove(planter.id)
	assert_eq(_at(1, 1), 10.0)
	assert_eq(ctx.world.object_count(), 1, "only the ground layer is left")
