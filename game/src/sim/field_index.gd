class_name FieldIndex
extends RefCounted
## The plumbing behind fields: finds the layers covering a position and combines
## them; routes add/take requests to the layers in proportion to their share.
##
## Stacking at a position (ARCHITECTURE.md §5.4):
## 1. The quantity's "default" is the bottom of every stack.
## 2. REPLACE and BLEND layers covering it go on top, largest region lowest
##    (same size: the newer one on top, with a warning when they're attached).
##    Each mixes in with its weight (REPLACE: 1, so it hides everything below;
##    BLEND: fades at its edges into what's below, the default included).
## 3. ADD layers covering it are added on top, scaled by their weight.

## Problems that don't stop the game but should be fixed (e.g. same-size overlaps).
var warnings: PackedStringArray = []

var _layers: Dictionary[String, Array] = {}
var _taken_from: Dictionary[int, Array] = {}
## Per requester: the layers it took from at its most recent resolution.
var _last_taken_from: Dictionary[int, Array] = {}


## Attaches a layer. Returns "" or the reason it can't be (unknown quantity,
## overlaps an exclusive layer). Check conflicts() first to refuse a placement cleanly.
func add_layer(ctx: SimContext, layer: FieldLayer) -> String:
	if ctx.content.get_def(layer.quantity).get("type") != "quantity":
		return "%s provides unknown quantity '%s'" % [layer.type_id, layer.quantity]
	if layer.mode != FieldLayer.Mode.ADD:
		var blocking := conflicts(layer.quantity, layer.bounds, layer.exclusive, layer.id)
		if not blocking.is_empty():
			return "overlaps %s, which can't share its %s" % [_describe(blocking[0]), layer.quantity]
		for other: FieldLayer in _layers.get(layer.quantity, []):
			if other.mode != FieldLayer.Mode.ADD and other.bounds.intersects(layer.bounds) \
					and is_equal_approx(other.bounds.get_volume(), layer.bounds.get_volume()):
				warnings.append("%s and %s overlap with the same size for %s; the newer one wins" % [_describe(layer), _describe(other), layer.quantity])
				push_warning("Fields: " + warnings[-1])
	layer.on_attach(ctx)
	if not _layers.has(layer.quantity):
		_layers[layer.quantity] = []
	_layers[layer.quantity].append(layer)
	return ""


func remove_layer(layer: FieldLayer) -> void:
	if _layers.has(layer.quantity):
		_layers[layer.quantity].erase(layer)


## REPLACE/BLEND layers of a quantity that would block a region from being placed.
## An exclusive layer shares its space with nothing except the layers it sits on
## (those that fully enclose it): so a new region conflicts with an overlapping
## layer if the new one is exclusive and that layer doesn't enclose it, or if that
## layer is exclusive and the new region doesn't enclose it. Touching isn't overlapping.
func conflicts(quantity: String, region: AABB, exclusive: bool, ignore_id: int = 0) -> Array[FieldLayer]:
	var out: Array[FieldLayer] = []
	for layer: FieldLayer in _layers.get(quantity, []):
		if layer.id == ignore_id or layer.mode == FieldLayer.Mode.ADD or not layer.bounds.intersects(region):
			continue
		if (exclusive and not layer.bounds.encloses(region)) or (layer.exclusive and not region.encloses(layer.bounds)):
			out.append(layer)
	return out


## Whether any REPLACE/BLEND layer provides this quantity here.
func is_provided(quantity: String, pos: Vector3) -> bool:
	return not contributions(quantity, pos).is_empty()


## The REPLACE/BLEND layers that make up the value here, with their share:
## [[layer, share], ...], bottom first. The quantity's default gets the rest
## (1 - the sum of the shares).
func contributions(quantity: String, pos: Vector3) -> Array[Array]:
	var stack: Array[FieldLayer] = []
	for layer: FieldLayer in _layers.get(quantity, []):
		if layer.mode != FieldLayer.Mode.ADD and layer.covers(pos):
			stack.append(layer)
	stack.sort_custom(_is_below)
	var out: Array[Array] = []
	for layer in stack:
		var w := layer.weight(pos)
		for entry in out:
			entry[1] *= 1.0 - w
		out.append([layer, w])
	return out.filter(func(entry: Array) -> bool: return entry[1] > 0.0)


## The value of a quantity at a position. `tick` < 0 means now. Layers that
## store values only know the present; formula layers can answer for any tick.
func sample(ctx: SimContext, quantity: String, pos: Vector3, tick: int = -1, include_add: bool = true) -> float:
	if tick < 0:
		tick = ctx.world.tick
	var value := 0.0
	var rest := 1.0
	for entry in contributions(quantity, pos):
		value += entry[1] * entry[0].value_at(ctx, pos, tick)
		rest -= entry[1]
	if rest > 0.000001:
		value += rest * float(ctx.content.get_def(quantity).get("default", 0.0))
	if include_add:
		for layer: FieldLayer in _layers.get(quantity, []):
			if layer.mode == FieldLayer.Mode.ADD and layer.covers(pos):
				value += layer.weight(pos) * layer.value_at(ctx, pos, tick)
	return value


## Request: add to a quantity here, split between the layers by their share.
## A negative amount is a take. The default's share goes nowhere.
func add(ctx: SimContext, quantity: String, pos: Vector3, amount: float) -> void:
	if amount < 0.0:
		take(ctx, quantity, pos, -amount)
		return
	for entry in contributions(quantity, pos):
		entry[0].receive_add(ctx, pos, amount * entry[1])


## Request: take from a quantity here, split between the layers by their share.
## Pass your id as `requester` to read granted() after the next resolution.
func take(ctx: SimContext, quantity: String, pos: Vector3, amount: float, requester: int = 0) -> void:
	for entry in contributions(quantity, pos):
		var layer: FieldLayer = entry[0]
		layer.receive_take(ctx, pos, amount * entry[1], requester)
		if requester != 0:
			if not _taken_from.has(requester):
				_taken_from[requester] = []
			if not _taken_from[requester].has(layer):
				_taken_from[requester].append(layer)


## What a requester received from its takes, at the most recent resolution
## that included one of its takes.
func granted(requester: int) -> float:
	var total := 0.0
	for layer: FieldLayer in _last_taken_from.get(requester, []):
		total += layer.granted(requester)
	return total


## Called by SimContext after owners resolved their requests.
func after_resolution() -> void:
	for requester: int in _taken_from:
		_last_taken_from[requester] = _taken_from[requester]
	_taken_from = {}


## Drops what's remembered about a requester (it was removed).
func forget(requester: int) -> void:
	_last_taken_from.erase(requester)
	_taken_from.erase(requester)


static func _is_below(a: FieldLayer, b: FieldLayer) -> bool:
	var va := a.bounds.get_volume()
	var vb := b.bounds.get_volume()
	if not is_equal_approx(va, vb):
		return va > vb
	return a.id < b.id


static func _describe(layer: FieldLayer) -> String:
	return "%s#%d" % [layer.type_id, layer.id]
