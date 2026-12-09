extends Node
## Placeholder main scene: lists what was loaded, then plants, waters and
## harvests one crop headless, printing every event.


func _ready() -> void:
	var content: ContentRegistry = Game.content
	print("Grow Bots: %d mods active" % ModLoaderStore.mod_load_order.size())
	var types: Array[String] = ["content_type", "quantity", "trait", "object_type", "action"]
	types.append_array(content.ids_of_type("content_type"))
	for type_name in types:
		print("  %-18s %s" % [type_name, ", ".join(content.ids_of_type(type_name))])

	var world := WorldState.new(1)
	var core := SimCore.new(world, content)
	if not core.errors.is_empty():
		_quit(1)
		return
	var planet: Variant = core.ctx.create("core:planet_surface")
	planet.land(core.ctx, "core:test_planet")
	core.ctx.create("core:farm_zone").place(core.ctx, AABB(Vector3(0, -1, 0), Vector3(7, 2, 7)))
	core.events_flushed.connect(func(events: Array[Dictionary]) -> void:
		for event in events:
			print("  ", event))
	core.submit(Command.make("core:plant", Vector3(2, 0, 2), {"species": "core:crop_a"}))
	var crop_id: int = world.objects_of_type("core:crop_plant")[0].id
	for day in 3:
		core.submit(Command.make("core:water", Vector3(2, 0, 2), {"amount": 10.0}))
		core.run_ticks(planet.ticks_per_day())
	core.submit(Command.make("core:harvest", crop_id))

	var error_count := content.errors.size() + core.errors.size()
	print("Ran %d ticks. Errors: %d" % [world.tick, error_count])
	_quit(0 if error_count == 0 else 1)


func _quit(code: int) -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(code)
