class_name SimObject
extends RefCounted
## Base for every object in the world: crops, crates, field layers, a planet, ...
## Object types are declared by mods ("object_type" definitions) with a script
## that extends this class.
##
## Rules (ARCHITECTURE.md §5):
## - To act every tick, define `func on_sim_tick(ctx: SimContext) -> void`.
##   During a tick, read the world as it was at the start of the tick, change only
##   your own state, and change shared state through requests (see FieldLayer and FieldIndex).
## - Refer to other objects by `id`, never by holding them.

## Unique within the world. 0 means "not added to a world yet".
var id: int = 0
## The object type's ID, e.g. "core:crop_plant".
var type_id: String = ""
## The object type's definition, for settings stored in JSON.
var definition: Dictionary = {}
## The object this one belongs to (0 = none). Removing the owner removes it too:
## a planter's soil layer goes away with the planter.
var owner_id: int = 0


## Called once, right after the object is added to the world.
func on_created(_ctx: SimContext) -> void:
	pass


## Owners of shared state override this to apply the requests they received
## this tick. Called after every object has ticked (and after each action).
func resolve_requests(_ctx: SimContext) -> void:
	pass
