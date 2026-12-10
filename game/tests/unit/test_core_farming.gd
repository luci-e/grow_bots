extends GutTest
## The core mod's farming rules: plant, water, grow, wither, harvest.

const CropPlant := preload("res://mods-unpacked/GrowBots-Core/scripts/objects/crop_plant.gd")
const PlanetSurface := preload("res://mods-unpacked/GrowBots-Core/scripts/objects/planet_surface.gd")
## The farm zone every test starts with: 8 x 8 m of soil at the origin.
const FARM := AABB(Vector3(0, -1, 0), Vector3(7, 2, 7))

var events: Array[Dictionary] = []
var _cores: Array[SimCore] = []


func after_each() -> void:
	for core in _cores:
		for connection in core.events_flushed.get_connections():
			core.events_flushed.disconnect(connection.callable)
	_cores.clear()


func _core(content: ContentRegistry = Game.content) -> SimCore:
	var world := WorldState.new(1)
	var core := SimCore.new(world, content)
	assert_eq(core.errors, PackedStringArray())
	var planet: PlanetSurface = core.ctx.create("core:planet_surface")
	assert_eq(planet.land(core.ctx, "core:test_planet"), "")
	var zone: SimObject = core.ctx.create("core:farm_zone")
	assert_eq(zone.place(core.ctx, FARM), "")
	events.clear()
	_cores.append(core)
	core.events_flushed.connect(func(batch: Array[Dictionary]) -> void: events.append_array(batch))
	return core


func _day(core: SimCore) -> int:
	return _planet(core).ticks_per_day()


func _planet(core: SimCore) -> PlanetSurface:
	return core.ctx.world.objects_of_type("core:planet_surface")[0]


func _plant(core: SimCore, pos: Vector3, species := "core:crop_a") -> CropPlant:
	core.submit(Command.make("core:plant", pos, {"species": species}))
	return core.ctx.world.objects_of_type("core:crop_plant").back()


func _moisture(core: SimCore, pos: Vector3) -> float:
	return core.ctx.fields.sample(core.ctx, "core:soil_moisture", pos)


func _of_type(type_name: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.type == type_name)


func test_planet_sets_the_time_of_day() -> void:
	var core := _core()
	var planet := _planet(core)
	assert_eq(_day(core), 20 * 60 * SimCore.TICKS_PER_SECOND)
	assert_eq(planet.hour(_day(core) / 2), 12.0)
	assert_eq(planet.day(_day(core) * 2 + 1), 2)
	assert_eq(core.ctx.fields.sample(core.ctx, "core:day_length", Vector3(1e5, 0, -3)), 20.0)
	var not_a_planet: PlanetSurface = core.ctx.create("core:planet_surface")
	assert_eq(not_a_planet.land(core.ctx, "core:loam"), "core:loam is not a planet")


func test_crops_grow_slower_in_a_gravity_well_but_see_the_same_sun() -> void:
	var core := _core()
	var well: SimObject = core.ctx.create("core:gravity_well")
	assert_eq(well.place(core.ctx, Vector3(5, 0, 5)), "")
	var normal := _plant(core, Vector3(1, 0, 1))
	var slow := _plant(core, Vector3(5, 0, 5))
	var sample := func(q: String, pos: Vector3) -> float: return core.ctx.fields.sample(core.ctx, q, pos)
	assert_eq(sample.call("core:time_rate", Vector3(5, 0, 5)), 0.5)
	assert_eq(sample.call("core:time_rate", Vector3(1, 0, 1)), 1.0)
	assert_almost_eq(sample.call("core:time_rate", Vector3(2.5, 0, 5)), 0.75, 0.0001, "the edge fades into normal time")
	core.run_ticks(_day(core) / 2)
	assert_eq(sample.call("core:light", Vector3(5, 0, 5)), sample.call("core:light", Vector3(1, 0, 1)))
	assert_gt(normal.progress, 0.0)
	assert_almost_eq(slow.progress, normal.progress * 0.5, normal.progress * 0.05)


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
	assert_eq(withered[0].limiting, "core:soil_moisture")


func test_moisture_never_goes_negative() -> void:
	var core := _core()
	core.run_ticks(_day(core) * 10)
	assert_eq(_moisture(core, Vector3(2, 0, 2)), 0.0)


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
		var snapshot: Array = []
		for crop: CropPlant in core.ctx.world.objects_of_type("core:crop_plant"):
			snapshot.append([crop.progress, crop.health, crop.quality, _moisture(core, crop.position)])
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


func test_planter_straddling_the_farm_edge_keeps_its_own_soil() -> void:
	var core := _core()
	core.submit(Command.make("core:water", Vector3(6, 0, 3), {"amount": 20.0}))
	var planter: SimObject = core.ctx.create("core:planter")
	assert_eq(planter.place(core.ctx, AABB(Vector3(6, -1, 2), Vector3(4, 2, 2))), "", "half in, half out of the farm")
	assert_almost_eq(_moisture(core, Vector3(6, 0, 3)), 50.0, 0.001, "started from the ground it covered")
	assert_almost_eq(_moisture(core, Vector3(9, 0, 3)), 30.0, 0.001, "outside the farm: nothing below, so 'initial'")
	core.submit(Command.make("core:water", Vector3(8, 0, 3), {"amount": 10.0}))
	assert_almost_eq(_moisture(core, Vector3(8, 0, 3)), 40.0, 0.001, "watering reaches the planter")
	assert_almost_eq(_moisture(core, Vector3(7, 0, 3)), 45.0, 0.001, "the splash lands in the planter too")
	core.submit(Command.make("core:plant", Vector3(9, 0, 3), {"species": "core:crop_a"}))
	assert_eq(_of_type("command_rejected"), [] as Array[Dictionary], "a planter outside the farm is farmable")
	core.ctx.remove(planter.id)
	assert_almost_eq(_moisture(core, Vector3(6, 0, 3)), 50.0, 0.001, "the ground below is untouched")
	assert_almost_eq(_moisture(core, Vector3(7, 0, 3)), 40.0, 0.001)
	assert_false(core.ctx.fields.is_provided("core:soil_moisture", Vector3(9, 0, 3)))


func test_greenhouse_climate_heater_and_blended_walls() -> void:
	var core := _core()
	var noon := _day(core) / 2
	core.run_ticks(noon)
	var outside := core.ctx.fields.sample(core.ctx, "core:air_temperature", Vector3(50, 0, 50))
	var greenhouse: SimObject = core.ctx.create("core:greenhouse")
	assert_eq(greenhouse.place(core.ctx, AABB(Vector3(20, -1, 20), Vector3(10, 4, 10))), "")
	var heater: SimObject = core.ctx.create("core:heater")
	assert_eq(heater.place(core.ctx, Vector3(25, 0, 25)), "")
	var temp := func(x: float, z: float) -> float:
		return core.ctx.fields.sample(core.ctx, "core:air_temperature", Vector3(x, 0, z))
	assert_almost_eq(temp.call(23, 23), 27.0, 0.001, "22 °C inside + 5 from the heater")
	assert_almost_eq(temp.call(28.5, 20.5), lerpf(outside, 22.0, 0.5), 0.001, "half way at 0.5 m from the wall")
	assert_almost_eq(temp.call(50, 50), outside, 0.001)
	var second: SimObject = core.ctx.create("core:greenhouse")
	assert_eq(second.place(core.ctx, AABB(Vector3(25, -1, 25), Vector3(10, 4, 10))), "overlaps another climate-controlled space")
	assert_eq(second.place(core.ctx, AABB(Vector3(30, -1, 20), Vector3(10, 4, 10))), "", "next to it is fine")


func test_a_mod_quantity_works_with_crops_that_mention_it() -> void:
	var core := _core(_with_hooks_mod())
	var salt: FieldLayer = core.ctx.create("hooks:salt_flat")
	salt.bounds = AABB(Vector3(4, -1, 0), Vector3(3, 2, 7))
	assert_eq(core.ctx.fields.add_layer(core.ctx, salt), "")
	var fine := _plant(core, Vector3(1, 0, 1), "hooks:salt_fearing")
	var salty := _plant(core, Vector3(5, 0, 1), "hooks:salt_fearing")
	core.run_ticks(_day(core) * 2)
	assert_false(fine.withered)
	assert_true(salty.withered)
	assert_eq(_of_type("crop_withered")[0].limiting, "hooks:salinity")


func test_species_hook_can_change_the_harvest() -> void:
	var core := _core(_with_hooks_mod())
	var crop := _plant(core, Vector3(2, 0, 2), "hooks:golden")
	for day in 2:
		core.submit(Command.make("core:water", Vector3(2, 0, 2), {"amount": 10.0}))
		core.run_ticks(_day(core))
	core.submit(Command.make("core:harvest", crop.id))
	assert_eq(_of_type("command_rejected"), [] as Array[Dictionary])
	assert_eq(_of_type("harvested").map(func(e: Dictionary) -> int: return e.item.count), [2])


func test_crops_take_up_space() -> void:
	var core := _core(_with_hooks_mod())
	_plant(core, Vector3(2, 0, 2))
	var vine: SimObject = core.ctx.create("hooks:vine")
	assert_eq(core.ctx.place(vine, Vector3(5, 0, 5), {"box": [1, 2, 1]}), "")
	var heater: SimObject = core.ctx.create("core:heater")
	assert_eq(heater.place(core.ctx, Vector3(2, 0, 5)), "")
	for pos in [Vector3(2.5, 0, 2), Vector3(5.2, 0, 5.2), Vector3(2.3, 0, 5)]:
		core.submit(Command.make("core:plant", pos, {"species": "core:crop_a"}))
	var touching := _plant(core, Vector3(2.75, 0, 2))
	var reasons := _of_type("command_rejected").map(func(e: Dictionary) -> String: return e.reason)
	assert_eq(reasons, ["something is already growing there", "something is already growing there",
		"blocked by core:heater"], "a crop, a crop subtype, a heater")
	assert_eq(touching.position, Vector3(2.75, 0, 2), "touching boxes are fine")
	assert_eq(core.ctx.objects_near(Vector3(2, 0, 2), 1.0, "core:harvestable").size(), 2)
