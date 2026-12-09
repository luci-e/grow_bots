class_name WorldState
extends RefCounted
## Everything that changes during a run. This is what gets saved and synced.

## Simulation ticks since the run started.
var tick: int = 0
## The planet definition this run takes place on.
var planet_id: String = ""
## The only source of randomness for game rules, so runs are repeatable.
var rng := RandomNumberGenerator.new()

var _next_id: int = 1
var _objects: Dictionary[int, SimObject] = {}
var _by_type: Dictionary[String, Array] = {}
var _singletons: Dictionary[String, SimObject] = {}
var _tickers: Array[SimObject] = []
var _children: Dictionary[int, Array] = {}


func _init(random_seed: int = 0) -> void:
	rng.seed = random_seed


## Adds an object, gives it a fresh ID and returns that ID.
## Usually called through SimContext.create().
func add(obj: SimObject) -> int:
	assert(obj.id == 0, "WorldState.add(): object already belongs to a world")
	obj.id = _next_id
	_next_id += 1
	_objects[obj.id] = obj
	if not _by_type.has(obj.type_id):
		_by_type[obj.type_id] = []
	_by_type[obj.type_id].append(obj)
	if obj.definition.get("singleton", false):
		_singletons[obj.type_id] = obj
	if obj.has_method("on_sim_tick"):
		_tickers.append(obj)
	if obj.owner_id != 0:
		if not _children.has(obj.owner_id):
			_children[obj.owner_id] = []
		_children[obj.owner_id].append(obj.id)
	return obj.id


## Removes an object and everything it owns. Returns all removed objects.
## Usually called through SimContext.remove(), which also detaches field layers.
func remove(id: int) -> Array[SimObject]:
	var removed: Array[SimObject] = []
	var obj: SimObject = _objects.get(id)
	if obj == null:
		return removed
	for child_id: int in _children.get(id, []):
		removed.append_array(remove(child_id))
	_children.erase(id)
	if obj.owner_id != 0 and _children.has(obj.owner_id):
		_children[obj.owner_id].erase(id)
	removed.append(obj)
	_objects.erase(id)
	_by_type[obj.type_id].erase(obj)
	_tickers.erase(obj)
	if _singletons.get(obj.type_id) == obj:
		_singletons.erase(obj.type_id)
	return removed


func has(id: int) -> bool:
	return _objects.has(id)


## The object with this ID, or null.
func get_object(id: int) -> SimObject:
	return _objects.get(id)


## All objects of a type, oldest first.
func objects_of_type(type_id: String) -> Array:
	return _by_type.get(type_id, []).duplicate()


## The single object of a singleton type (e.g. "core:clock"), or null.
func singleton(type_id: String) -> SimObject:
	return _singletons.get(type_id)


## Objects that have on_sim_tick(), oldest first.
func tickers() -> Array[SimObject]:
	return _tickers.duplicate()


func object_count() -> int:
	return _objects.size()
