extends GutTest
## The simulation framework: objects, actions, ticks and events, using the test mod.

var events: Array[Dictionary] = []
var _cores: Array[SimCore] = []


func after_each() -> void:
	# Listener lambdas that capture `core` form a reference cycle: break it.
	for core in _cores:
		for connection in core.events_flushed.get_connections():
			core.events_flushed.disconnect(connection.callable)
	_cores.clear()


func _core(extra: Array[Dictionary] = []) -> SimCore:
	var content := ContentRegistry.new()
	content.load_mod("base", "res://tests/fixtures/mods/base")
	for def in extra:
		content.add_definition(def, "base", "res://tests/fixtures/mods/base", "test")
	content.finish()
	assert_eq(content.errors, PackedStringArray())
	var core := SimCore.new(WorldState.new(42), content)
	core.ctx.create("base:counter")
	events.clear()
	_cores.append(core)
	core.events_flushed.connect(func(batch: Array[Dictionary]) -> void: events.append_array(batch))
	return core


func _counter(core: SimCore) -> SimObject:
	return core.ctx.world.objects_of_type("base:counter")[0]


func test_world_gives_unique_ids_that_are_never_reused() -> void:
	var core := _core()
	var world := core.ctx.world
	var a := core.ctx.create("base:counter").id
	var b := core.ctx.create("base:counter").id
	assert_ne(a, b)
	world.remove(a)
	assert_false(world.has(a))
	assert_eq(core.ctx.create("base:counter").id, b + 1)


func test_worlds_start_with_nothing_but_what_was_created() -> void:
	var core := _core([{"id": "base:extra", "type": "object_type", "script": "scripts/counter.gd"}])
	assert_eq(core.ctx.world.object_count(), 1)
	assert_eq(core.ctx.world.objects_of_type("base:extra"), [])


func test_objects_with_on_sim_tick_tick_every_step() -> void:
	var core := _core()
	core.run_ticks(3)
	assert_eq(_counter(core).ticks, 3)
	assert_eq(events.map(func(e: Dictionary) -> int: return e.tick), [1, 2, 3])


func test_action_applies_immediately_and_flushes() -> void:
	var core := _core()
	core.submit(Command.make("base:bump", null, {"amount": 3}))
	assert_eq(_counter(core).value, 3)
	assert_eq(events.size(), 1)
	assert_eq(events[0].type, "bumped")


func test_rejections_explain_why() -> void:
	var core := _core()
	core.submit(Command.make("base:nope"))
	core.submit(Command.make("base:bump", null, {}))
	core.submit(Command.make("base:bump", null, {"amount": "three"}))
	core.submit(Command.make("base:bump", null, {"amount": 500}, 7))
	core.submit(Command.make("base:poke", 9999))
	var reasons := events.map(func(e: Dictionary) -> String: return e.reason)
	assert_eq(reasons, ["unknown action base:nope", "missing 'amount'", "'amount' must be a number",
		"too much", "needs an existing base:counter"])
	assert_eq(events[3].player, 7)
	assert_eq(_counter(core).value, 0)


func test_actions_for_lists_what_can_target_something() -> void:
	var core := _core()
	assert_eq(core.actions_for(_counter(core).id), ["base:bump", "base:poke"] as Array[String])
	assert_eq(core.actions_for(Vector3.ZERO), ["base:bump"] as Array[String])


func test_listener_commands_run_after_the_flush_not_inside_it() -> void:
	var core := _core()
	var counter := _counter(core)
	var seen_totals: Array[int] = []
	core.events_flushed.connect(func(batch: Array[Dictionary]) -> void:
		for e in batch:
			if e.type == "bumped":
				seen_totals.append(counter.value)
				if e.amount == 1:
					core.submit(Command.make("base:bump", null, {"amount": 10}))
					assert_eq(counter.value, 1, "not applied while still inside the flush"))
	core.submit(Command.make("base:bump", null, {"amount": 1}))
	assert_eq(counter.value, 11)
	assert_eq(seen_totals, [1, 11] as Array[int])


func test_runaway_listener_is_stopped() -> void:
	var core := _core()
	core.events_flushed.connect(func(_batch: Array[Dictionary]) -> void:
		core.submit(Command.make("base:bump", null, {"amount": 1})))
	core.submit(Command.make("base:bump", null, {"amount": 1}))
	assert_eq(_counter(core).value, SimCore.MAX_COMMANDS_PER_DRAIN)
	assert_push_error("listener is probably looping")


func test_broken_scripts_are_reported() -> void:
	var core := _core([
		{"id": "base:ghost", "type": "object_type", "script": "res://nope.gd"},
		{"id": "base:wrong", "type": "action", "script": "res://src/sim/command.gd", "target": "none"},
	])
	var all := "\n".join(core.errors)
	assert_string_contains(all, "can't load script res://nope.gd")
	assert_string_contains(all, "doesn't extend Action")
	assert_push_error("can't load script")


func test_object_type_settings_are_checked() -> void:
	var core := _core([
		{"id": "base:typo", "type": "object_type", "script": "scripts/test_layer.gd", "quantity": "base:heat", "blnd_m": 1},
		{"id": "base:bad_mode", "type": "object_type", "script": "scripts/test_layer.gd", "quantity": "base:heat", "mode": "blnd"},
		{"id": "base:no_quantity", "type": "object_type", "script": "scripts/test_layer.gd"},
		{"id": "base:bad_shape", "type": "object_type", "script": "scripts/block.gd", "shape": {"box": [1, 1]}},
	])
	var all := "\n".join(core.errors)
	assert_string_contains(all, "base:typo (test): unknown setting 'blnd_m'")
	assert_string_contains(all, "base:bad_mode (test): 'mode' must be one of replace, blend, add")
	assert_string_contains(all, "base:no_quantity (test): missing 'quantity'")
	assert_string_contains(all, "base:bad_shape (test): a box needs three sizes above 0")
	assert_eq(core.errors.size(), 4, all)
