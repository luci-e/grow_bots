class_name ModContent
extends RefCounted
## Bridge between Godot Mod Loader and our content registry.
## Mod Loader decides which mods are active and their load order;
## we read each one's content/ folder.

const DEFAULT_MANIFEST_KEY := "grow_bots"


static func build_from_mod_loader() -> ContentRegistry:
	var content := ContentRegistry.new()
	for mod: ModData in ModLoaderStore.mod_load_order:
		if not mod.is_active or not mod.is_loadable:
			continue
		content.load_mod(content_namespace_of(mod.dir_path, mod.manifest.name), mod.dir_path)
	content.finish()
	return content


## The namespace a mod uses for its content IDs: manifest.json
## extra.grow_bots.content_namespace, or the mod's name in lowercase.
static func content_namespace_of(mod_dir: String, fallback_name: String) -> String:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(mod_dir.path_join("manifest.json")))
	if manifest is Dictionary:
		var ns: Variant = manifest.get("extra", {}).get(DEFAULT_MANIFEST_KEY, {}).get("content_namespace")
		if ns is String and not ns.is_empty():
			return ns
	return fallback_name.to_snake_case()
