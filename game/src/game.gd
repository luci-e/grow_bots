extends Node
## Autoload "Game": loads all content once at startup.
## Godot Mod Loader has already found and ordered the mods by the time this runs.

var content: ContentRegistry


func _ready() -> void:
	content = ModContent.build_from_mod_loader()
	for message in content.errors:
		push_error("Content: " + message)
