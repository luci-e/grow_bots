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
## - Things that take up space get a physics body with ctx.place(); after that,
##   move them only with ctx.move() (applied at the end of the tick).
##
## Settings: an object type's JSON may only contain the fields declared by its
## script's `static func settings()` (each script declares only its own; base
## scripts' are added automatically) and its traits' "settings". Typos are
## reported at startup. Same field kinds as content schemas (§4.3).

## Unique within the world. 0 means "not added to a world yet".
var id: int = 0
## The object type's ID, e.g. "core:crop_plant".
var type_id: String = ""
## The object type's definition, for settings stored in JSON.
var definition: Dictionary = {}
## The object this one belongs to (0 = none). Removing the owner removes it too:
## a planter's soil layer goes away with the planter.
var owner_id: int = 0
## Where it stands, if placed (see SimContext.place()). Only ctx.place() and
## ctx.move() change it, together with the physics body.
var position := Vector3.ZERO
var placed := false


## The JSON settings this script adds. Override in a script to declare its own.
static func settings() -> Dictionary:
	return {
		"name": {"kind": "string", "optional": true},
		## Default physics shape when placed: {"box": [x, y, z]} or {"sphere": r}.
		"shape": {"kind": "dict", "optional": true},
	}


## Called once, right after the object is added to the world.
func on_created(_ctx: SimContext) -> void:
	pass


## Owners of shared state override this to apply the requests they received
## this tick. Called after every object has ticked (and after each action).
func resolve_requests(_ctx: SimContext) -> void:
	pass
