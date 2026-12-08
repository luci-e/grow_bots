extends GutTest
## The core mod's farming rules: plant, water, grow, wither, harvest.

const CropPlant := preload("res://mods-unpacked/GrowBots-Core/scripts/objects/crop_plant.gd")

var events: Array[Dictionary] = []
var _cores: Array[SimCore] = []


func after_each() -> void:
	for core in _cores:
		for connection in core.events_flushed.get_connections():
			core.events_flushed.disconnect(connection.callable)
	_cores.clear()


func _core(content: ContentRegistry = Game.content) -> SimCore:
	var world := WorldState.new(1)
	world.planet_id = "core:test_planet"
	var core := SimCore.new(world, content)
	assert_eq(core.errors, PackedStringArray())
	core.ctx.singleton("core:moisture").allocate(Rect2i(0, 0, 8, 8))
	events.clear()
	_cores.append(core)
	core.events_flushed.connect(func(batch: Array[Dictionary]) -> void: events.append_array(batch))
	return core


func _day(core: SimCore) -> int:
	return core.ctx.singleton("core:clock").ticks_per_day


func _plant(core: SimCore, pos: Vector3, species := "core:crop_a") -> CropPlant:
	core.submit(Command.make("core:plant", pos, {"species": species}))
	return core.ctx.world.objects_of_type("core:crop_plant").back()


func _of_type(type_name: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.type == type_name)


func test_clock_announces_each_day() -> void:
	var core := _core()
	core.run_ticks(_day(core) * 2)
	assert_eq(_of_type("day_started").map(func(e: Dictionary) -> int: return e.day), [1, 2])


func test_condition_fitness() -> void:
	assert_eq(CropPlant.condition_fitness(30, [20, 40]), 1.0)
	assert_almost_eq(CropPlant.condition_fitness(15, [20, 40]), 0.5, 0.0001)
	assert_eq(CropPlant.condition_fitness(5, [20, 40]), 0.0)


func test_watered_crop_grows_to_maturity_and_is_harvested_into_a_crate() -> void:
	var core := _core()
	var crop := _plant(core, Vector3(2, 0, 2))
	for day in 3:
		core.submit(Command.make("core:water", Vector3(2, 0, 2), {"amount": 10.0}))
		core.run_ticks(_day(core))
	assert_eq(crop.stage, "mature")
	assert_gt(crop.quality, 0.8)
	assert_eq(_of_type("crop_stage").map(func(e: Dictionary) -> String: return e.stage), ["sprout", "growing", "mature"])
	core.submit(Command.make("core:harvest", crop.id))
	assert_false(core.ctx.world.has(crop.id))
	var crate: SimObject = core.ctx.world.objects_of_type("core:crate")[0]
	assert_eq(crate.contents[0].species, "core:crop_a")
	assert_eq(crate.contents[0].count, 1)


func test_dry_crop_withers_and_says_why() -> void:
	var core := _core()
	var crop := _plant(core, Vector3(2, 0, 2))
	core.run_ticks(_day(core) * 6)
	assert_true(crop.withered)
	var withered := _of_type("crop_withered")
	assert_eq(withered.size(), 1)
	assert_eq(withered[0].limiting, "moisture_pct")


func test_moisture_never_goes_negative() -> void:
	var core := _core()
	core.run_ticks(_day(core) * 10)
	var moisture: GridField = core.ctx.singleton("core:moisture")
	assert_eq(moisture.value_at(Vector2i(2, 2)), 0.0)


func test_rules_for_planting_and_harvesting() -> void:
	var core := _core()
	var crop := _plant(core, Vector3(2, 0, 2))
	_plant(core, Vector3(2.2, 0, 1.9))
	core.submit(Command.make("core:plant", Vector3(50, 0, 50), {"species": "core:crop_a"}))
	core.submit(Command.make("core:plant", Vector3(3, 0, 3), {"species": "core:loam"}))
	core.submit(Command.make("core:harvest", crop.id))
	var reasons := _of_type("command_rejected").map(func(e: Dictionary) -> String: return e.reason)
	assert_eq(reasons, ["something is already growing there", "not farmable soil",
		"'species' refers to core:loam, which is a 'core:soil_material', not a 'core:crop'",
		"the crop isn't ready yet"])


func test_tick_order_does_not_change_results() -> void:
	var results: Array = []
	for shuffled in [false, true]:
		var core := _core()
		core.shuffle_tick_order = shuffled
		for x in 4:
			_plant(core, Vector3(x, 0, 1), "core:crop_a" if x % 2 == 0 else "core:crop_b")
		core.submit(Command.make("core:water", Vector3(1, 0, 1), {"amount": 25.0}))
		core.run_ticks(_day(core) * 2)
		var moisture: GridField = core.ctx.singleton("core:moisture")
		var snapshot: Array = []
		for crop: CropPlant in core.ctx.world.objects_of_type("core:crop_plant"):
			snapshot.append([crop.progress, crop.health, crop.quality, moisture.value_at(crop.point)])
		results.append(snapshot)
	assert_eq(results[0], results[1])


func _with_hooks_mod(extra: Array[Dictionary] = []) -> ContentRegistry:
	var content := ContentRegistry.new()
	content.load_mod("core", "res://mods-unpacked/GrowBots-Core")
	content.load_mod("hooks", "res://tests/fixtures/mods/hooks")
	for def in extra:
		content.add_definition(def, "hooks", "res://tests/fixtures/mods/hooks", "test")
	assert_true(content.finish(), str(content.errors))
	return content


func test_harvest_is_offered_for_crops_only() -> void:
	var core := _core()
	var crop := _plant(core, Vector3(2, 0, 2))
	assert_eq(core.actions_for(crop.id), ["core:harvest"] as Array[String])
	assert_eq(core.actions_for(Vector3(2, 0, 2)), ["core:plant", "core:water"] as Array[String])


func test_anything_harvestable_can_be_harvested_with_default_steps() -> void:
	var core := _core(_with_hooks_mod())
	var log: SimObject = core.ctx.create("hooks:mushroom_log")
	core.submit(Command.make("core:harvest", log.id))
	core.submit(Command.make("core:harvest", log.id))
	assert_true(core.ctx.world.has(log.id), "after_harvest kept it in the world")
	assert_eq(_of_type("harvested")[0].item, {"from": "hooks:mushroom_log", "count": 3, "quality": 1.0})
	assert_eq(_of_type("command_rejected")[0].reason, "no mushrooms yet")


func test_non_harvestable_things_are_refused() -> void:
	var core := _core()
	var crate: SimObject = core.ctx.create("core:crate")
	core.submit(Command.make("core:harvest", crate.id))
	assert_eq(_of_type("command_rejected")[0].reason, "only works on things that are core:harvestable")


func test_subtypes_inherit_traits_through_their_script() -> void:
	var core := _core(_with_hooks_mod())
	var vine: SimObject = core.ctx.create("hooks:vine")
	assert_true(core.ctx.is_a(vine, "core:crop_plant"))
	assert_true(core.ctx.has_trait(vine, "core:harvestable"))
	assert_eq(core.actions_for(vine.id), ["core:harvest"] as Array[String])


func test_missing_required_hook_is_reported() -> void:
	var content := _with_hooks_mod([{"id": "hooks:fake", "type": "object_type",
		"script": "res://tests/fixtures/mods/base/scripts/counter.gd", "traits": ["core:harvestable"]}])
	var core := SimCore.new(WorldState.new(), content)
	assert_string_contains("\n".join(core.errors), "hooks:fake (test): is core:harvestable but its script has no harvest_problem()")


func test_species_hook_can_change_the_harvest() -> void:
	var core := _core(_with_hooks_mod())
	var crop := _plant(core, Vector3(2, 0, 2), "hooks:golden")
	for day in 2:
		core.submit(Command.make("core:water", Vector3(2, 0, 2), {"amount": 10.0}))
		core.run_ticks(_day(core))
	core.submit(Command.make("core:harvest", crop.id))
	assert_eq(_of_type("command_rejected"), [] as Array[Dictionary])
	assert_eq(_of_type("harvested").map(func(e: Dictionary) -> int: return e.item.count), [2])
