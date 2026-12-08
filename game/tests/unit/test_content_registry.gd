extends GutTest

const FIXTURES := "res://tests/fixtures/mods"


func _load(mods: Array[String]) -> ContentRegistry:
	var content := ContentRegistry.new()
	for mod in mods:
		content.load_mod(mod, FIXTURES.path_join(mod))
	content.finish()
	return content


func test_core_mod_loads_without_errors() -> void:
	# Game.content was built through Godot Mod Loader at startup, from the real core mod.
	assert_eq(Game.content.errors, PackedStringArray(), "core content errors")
	assert_true(Game.content.has("core:crop_a"))
	assert_eq(Game.content.get_def("core:test_planet").default_soil, "core:loam")


func test_mods_declare_their_own_types() -> void:
	var content := _load(["base"])
	assert_eq(content.errors, PackedStringArray())
	assert_eq(content.ids_of_type("content_type"), ["base:soil", "base:crop"] as Array[String], "files load in name order")
	assert_eq(content.ids_of_type("base:crop"), ["base:bean"] as Array[String])
	assert_eq(content.schema_of("base:crop").growth_days.kind, "number")


func test_later_mod_overrides_and_adds() -> void:
	var content := _load(["base", "addon"])
	assert_eq(content.errors, PackedStringArray())
	assert_eq(content.get_def("base:bean").name, "Better Bean")
	assert_eq(content.ids_of_type("base:crop"), ["base:bean", "addon:pea"] as Array[String])
	assert_true(content.get_def("addon:pea").my_mod_data.anything, "unknown fields are kept for mod scripts")


func test_definitions_are_read_only_after_finish() -> void:
	assert_true(_load(["base"]).get_def("base:bean").is_read_only())


func test_relative_script_paths_resolve_to_the_mod_folder() -> void:
	var content := _load(["base"])
	assert_eq(content.resolve_path("base:counter", "scripts/counter.gd"), FIXTURES.path_join("base/scripts/counter.gd"))
	assert_eq(content.resolve_path("base:counter", "res://x.gd"), "res://x.gd")


func test_broken_mod_reports_every_problem_without_crashing() -> void:
	var content := _load(["base", "broken"])
	assert_false(content.errors.is_empty())
	var all := "\n".join(content.errors)
	gut.p(all)
	assert_string_contains(all, "invalid JSON")
	assert_string_contains(all, "'id' must look like")
	assert_string_contains(all, "unknown type broken:spaceship")
	assert_string_contains(all, "uses another mod's namespace")
	assert_string_contains(all, "missing 'ranges.moisture_pct'")
	assert_string_contains(all, "'ranges.moisture_pct' must be [min, max]")
	assert_string_contains(all, "'growth_days' must be greater than 0")
	assert_string_contains(all, "base:bean, which is a 'base:crop', not a 'base:soil'")
	assert_string_contains(all, "content/bad_range.json", "errors name the file")


func test_references_must_exist() -> void:
	var content := ContentRegistry.new()
	content.load_mod("base", FIXTURES.path_join("base"))
	content.add_definition({"id": "base:x", "type": "base:crop", "name": "X",
		"ranges": {"moisture_pct": [1, 2]}, "growth_days": 1, "soil": "base:missing"}, "base", "", "test")
	assert_false(content.finish())
	assert_string_contains("\n".join(content.errors), "base:missing, which doesn't exist")
