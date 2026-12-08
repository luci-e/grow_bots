class_name Action
extends RefCounted
## Base for action scripts declared by mods ("action" definitions).
## One instance per action type; the Command carries the specifics.
##
## The engine already checked the target kind and the parameters against the
## definition before validate() is called.

## The action's ID, e.g. "core:water".
var id: String = ""
var definition: Dictionary = {}


## Returns "" if the command can be applied now, otherwise the reason it can't.
## Must not change the world.
func validate(_ctx: SimContext, _command: Command) -> String:
	return ""


## Changes the world and emits events describing what happened.
## Shared state (fields) is changed through requests, resolved right after.
func apply(_ctx: SimContext, _command: Command) -> void:
	pass
