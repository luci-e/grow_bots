class_name SimContext
extends RefCounted
## What objects and actions work with: the world, the content, events, and
## creating objects.

var world: WorldState
var content: ContentRegistry
## Events emitted since the last flush. Only SimCore empties it.
var events: Array[Dictionary] = []
## Problems creating objects (bad scripts). Collected by SimCore.
var errors: PackedStringArray = []
## Every quantity's field layers: sample, add, take (see FieldIndex).
var fields := FieldIndex.new()
## Where things are: physics bodies of placed objects (see SimSpace).
var space: SimSpace

var _scripts: Dictionary[String, GDScript] = {}
var _traits: Dictionary[String, Array] = {}
var _to_resolve: Array[SimObject] = []
## [object id, new position], applied at resolution.
var _moves: Array[Array] = []


## `physics_space`: the physics space to use (the game world's); by default the
## simulation gets a private one.
func _init(p_world: WorldState, p_content: ContentRegistry, physics_space := RID()) -> void:
	world = p_world
	content = p_content
	space = SimSpace.new(physics_space)


## Records an event. Events are plain data, e.g.
## {"type": "crop_stage", "tick": 1830, "crop": 42, "stage": "mature"}.
## Listeners receive them when the current tick or action is finished.
func emit(type: String, fields: Dictionary = {}) -> void:
	var event := fields.duplicate()
	event["type"] = type
	event["tick"] = world.tick
	events.append(event)


## Creates an object of a declared object type and adds it to the world.
## `owner_id`: the object it belongs to; it's removed together with its owner.
## Returns null (and records an error) if the type or its script is broken.
func create(type_id: String, owner_id: int = 0) -> SimObject:
	var def := content.get_def(type_id)
	if def.get("type") != "object_type":
		_fail("%s is not an object type" % type_id)
		return null
	var script := _script_for(type_id, def)
	if script == null:
		return null
	var obj: Variant = script.new()
	if not obj is SimObject:
		_fail("%s (%s): script %s doesn't extend SimObject" % [type_id, content.source_of(type_id), script.resource_path])
		return null
	obj.type_id = type_id
	obj.definition = def
	obj.owner_id = owner_id
	world.add(obj)
	obj.on_created(self)
	return obj


## Removes an object, everything it owns, and their field layers.
func remove(id: int) -> void:
	for obj in world.remove(id):
		if obj is FieldLayer:
			fields.remove_layer(obj)
		space.remove_body(obj.id)
		fields.forget(obj.id)


## Gives an object a physics body standing at `position`. `shape` defaults to
## the object type's "shape". Doesn't check for overlaps: actions check
## overlapping() in validate() first. Returns "" or what's wrong.
func place(obj: SimObject, position: Vector3, shape: Dictionary = {}) -> String:
	if shape.is_empty():
		shape = obj.definition.get("shape", {})
	var problem := SimSpace.shape_problem(shape)
	if not problem.is_empty():
		return "%s: %s" % [obj.type_id, problem]
	space.set_body(obj.id, shape, position)
	obj.position = position
	obj.placed = true
	return ""


## Moves a placed object. Applied at the end of the tick (or action), so during
## a tick everyone sees where things were when it started.
func move(obj: SimObject, position: Vector3) -> void:
	_moves.append([obj.id, position])


## Placed objects whose shape contains the point. `filter`: a trait or an object
## type (subtypes included); "" for anything. Sorted by ID.
func objects_at(point: Vector3, filter := "") -> Array[SimObject]:
	return _objects(space.ids_at(point), filter)


## Placed objects overlapping a box (touching doesn't count).
func objects_in(box: AABB, filter := "") -> Array[SimObject]:
	return _objects(space.ids_in(box), filter)


## Placed objects with any part within `radius` of a point.
func objects_near(point: Vector3, radius: float, filter := "") -> Array[SimObject]:
	return _objects(space.ids_near(point, radius), filter)


## Placed objects a shape standing at `position` would overlap.
func overlapping(shape: Dictionary, position: Vector3, filter := "") -> Array[SimObject]:
	return _objects(space.ids_overlapping(shape, position), filter)


## Whether an object matches a filter: a trait it has, or a type it is (or extends).
func matches(obj: SimObject, filter: String) -> bool:
	if filter.is_empty():
		return true
	match content.get_def(filter).get("type"):
		"trait":
			return has_trait(obj, filter)
		"object_type":
			return is_a(obj, filter)
	return false


func _objects(ids: Array[int], filter: String) -> Array[SimObject]:
	var out: Array[SimObject] = []
	for id in ids:
		var obj := world.get_object(id)
		if obj != null and matches(obj, filter):
			out.append(obj)
	return out


## True if the object is of this type, or of a type whose script extends its script.
func is_a(obj: SimObject, type_id: String) -> bool:
	if obj.type_id == type_id:
		return true
	var wanted := script_of(type_id)
	return wanted != null and script_extends(obj.get_script(), wanted)


## Traits an object type has: its own, plus those of every object type whose
## script its script extends.
func traits_of(type_id: String) -> Array[String]:
	if _traits.has(type_id):
		return _traits[type_id]
	var out: Array[String] = []
	out.assign(content.get_def(type_id).get("traits", []))
	var script := script_of(type_id)
	if script != null:
		for other in content.ids_of_type("object_type"):
			if other == type_id:
				continue
			var other_script := script_of(other)
			if other_script != null and other_script != script and script_extends(script, other_script):
				for trait_id: String in content.get_def(other).get("traits", []):
					if not out.has(trait_id):
						out.append(trait_id)
	_traits[type_id] = out
	return out


func has_trait(obj: SimObject, trait_id: String) -> bool:
	return traits_of(obj.type_id).has(trait_id)


## The script of an object type, or null if it's broken (error recorded).
func script_of(type_id: String) -> GDScript:
	var def := content.get_def(type_id)
	if def.get("type") != "object_type":
		return null
	return _script_for(type_id, def)


static func script_extends(script: Script, ancestor: Script) -> bool:
	var current := script
	while current != null:
		if current == ancestor:
			return true
		current = current.get_base_script()
	return false


static func script_has_method(script: Script, method: String) -> bool:
	var current := script
	while current != null:
		for info in current.get_script_method_list():
			if info.name == method:
				return true
		current = current.get_base_script()
	return false


## Called by an owner of shared state when it receives a request,
## so its resolve_requests() runs at the end of the tick (or action).
func request_resolution(owner: SimObject) -> void:
	if not _to_resolve.has(owner):
		_to_resolve.append(owner)


## Lets every owner that received requests apply them. Called by SimCore.
func resolve_requests() -> void:
	var owners := _to_resolve
	_to_resolve = []
	owners.sort_custom(func(a: SimObject, b: SimObject) -> bool: return a.id < b.id)
	for owner in owners:
		owner.resolve_requests(self)
	fields.after_resolution()
	var moves := _moves
	_moves = []
	for move_request in moves:
		var obj := world.get_object(move_request[0])
		if obj != null and obj.placed:
			space.move_body(obj.id, move_request[1])
			obj.position = move_request[1]


func _script_for(type_id: String, def: Dictionary) -> GDScript:
	if _scripts.has(type_id):
		return _scripts[type_id]
	if not def.get("script") is String:
		return null
	var path := content.resolve_path(type_id, def.script)
	var script: Variant = load(path) if ResourceLoader.exists(path) else null
	if not script is GDScript or not script.can_instantiate():
		_fail("%s (%s): can't load script %s" % [type_id, content.source_of(type_id), path])
		_scripts[type_id] = null
		return null
	_scripts[type_id] = script
	return script


func _fail(message: String) -> void:
	errors.append(message)
	push_error("Simulation: " + message)
