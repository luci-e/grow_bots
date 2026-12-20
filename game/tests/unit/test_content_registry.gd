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


# --- Gameplay and presentation (ARCHITECTURE.md §4.6) ---

func test_presentation_types_and_their_entries_are_presentation() -> void:
	var content := _load(["base", "looks"])
	assert_eq(content.errors, PackedStringArray())
	assert_true(content.is_presentation("looks:visual"), "a presentation type")
	assert_true(content.is_presentation("looks:bean_visual"), "an entry of one")
	assert_false(content.is_presentation("base:bean"))
	assert_false(content.is_presentation("base:crop"), "an ordinary content type")
	assert_true(Game.content.is_presentation("core:visual"))


func test_the_last_loaded_provider_wins() -> void:
	var content := _load(["base", "looks", "looks_hd"])
	assert_eq(content.errors, PackedStringArray())
	assert_eq(content.providers_of("base:bean", "looks:visual"), ["looks:bean_visual", "looks_hd:bean_visual"] as Array[String])
	assert_eq(content.provider_of("base:bean", "looks:visual"), "looks_hd:bean_visual")
	assert_eq(content.provider_of("base:dirt", "looks:visual"), "", "nothing provides a visual for dirt")


func test_providing_for_something_that_doesnt_exist_is_reported() -> void:
	var content := _load(["base", "looks", "looks_broken"])
	assert_eq(content.errors.size(), 1)
	assert_string_contains(content.errors[0], "base:ghost")


func test_presentation_only_mods_dont_change_the_game() -> void:
	var plain := _load(["base"]).gameplay_fingerprint()
	assert_eq(_load(["base"]).gameplay_fingerprint(), plain, "same mods, same fingerprint")
	assert_eq(_load(["base", "looks"]).gameplay_fingerprint(), plain, "a visuals mod")
	assert_eq(_load(["base", "looks", "looks_hd"]).gameplay_fingerprint(), plain, "two visuals mods")


func test_gameplay_mods_and_code_change_the_game() -> void:
	var plain := _load(["base"]).gameplay_fingerprint()
	assert_ne(_load(["base", "addon"]).gameplay_fingerprint(), plain, "a mod that changes a crop")
	assert_ne(_load(["base", "looks", "looks_scripted"]).gameplay_fingerprint(), plain, "a visuals mod with scripts")
