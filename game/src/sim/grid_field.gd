class_name GridField
extends SimObject
## A value spread over space on a grid: soil moisture, soil temperature, ...
## Base class for field object types declared by mods.
##
## Reading: value_at() / sample() return the value from the start of the tick.
## Changing: through requests, resolved after every object has ticked:
##   add(amount)   summed; never conflicts.
##   take(amount)  from a limited supply. If takes exceed what's there, everyone
##                 gets the same share of what they asked. Never goes below zero
##                 (or the field's min). granted() tells a taker what it got.
## Additions made in a tick are available to takes in the same tick.
## Values are clamped to [min, max] last.
##
## Definition settings: "spacing_m" (default 1), "default", "min", "max".
## Only points inside allocated areas exist; requests elsewhere are ignored.

var spacing_m := 1.0
var default_value := 0.0
var min_value := -INF
var max_value := INF

var _values: Dictionary[Vector2i, float] = {}
var _adds: Dictionary[Vector2i, float] = {}
var _take_totals: Dictionary[Vector2i, float] = {}
## [point, requester id, amount] for takers that want to know what they got.
var _takers: Array[Array] = []
var _grants: Dictionary[int, float] = {}


func on_created(_ctx: SimContext) -> void:
	spacing_m = definition.get("spacing_m", 1.0)
	default_value = definition.get("default", 0.0)
	min_value = definition.get("min", -INF)
	max_value = definition.get("max", INF)


## Creates the points in a rectangle (in grid points), at the default value.
func allocate(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var p := Vector2i(x, y)
			if not _values.has(p):
				_values[p] = default_value


func has_point(p: Vector2i) -> bool:
	return _values.has(p)


func points() -> Array[Vector2i]:
	return _values.keys()


## The grid point nearest to a world position (x, z; y is height and ignored).
func point_of(pos: Vector3) -> Vector2i:
	return Vector2i(roundi(pos.x / spacing_m), roundi(pos.z / spacing_m))


## Value at a grid point; the default outside allocated areas.
func value_at(p: Vector2i) -> float:
	return _values.get(p, default_value)


## Value at any world position, interpolated between the 4 nearest points.
func sample(pos: Vector3) -> float:
	var g := Vector2(pos.x, pos.z) / spacing_m
	var p := Vector2i(floori(g.x), floori(g.y))
	var f := g - Vector2(p)
	var top := lerpf(value_at(p), value_at(p + Vector2i(1, 0)), f.x)
	var bottom := lerpf(value_at(p + Vector2i(0, 1)), value_at(p + Vector2i(1, 1)), f.x)
	return lerpf(top, bottom, f.y)


## Request: add to a point. A negative amount is treated as a take.
func add(ctx: SimContext, p: Vector2i, amount: float) -> void:
	if amount < 0.0:
		take(ctx, p, -amount)
		return
	if not _values.has(p) or amount == 0.0:
		return
	_adds[p] = _adds.get(p, 0.0) + amount
	ctx.request_resolution(self)


## Request: take from a point. Pass your id as `requester` to read granted() later.
func take(ctx: SimContext, p: Vector2i, amount: float, requester: int = 0) -> void:
	if not _values.has(p) or amount <= 0.0:
		return
	_take_totals[p] = _take_totals.get(p, 0.0) + amount
	if requester != 0:
		_takers.append([p, requester, amount])
	ctx.request_resolution(self)


## What a requester actually received at the last resolution.
func granted(requester: int) -> float:
	return _grants.get(requester, 0.0)


func resolve_requests(_ctx: SimContext) -> void:
	var share: Dictionary[Vector2i, float] = {}
	var touched := _adds.keys()
	for p: Vector2i in _take_totals:
		if not _adds.has(p):
			touched.append(p)
	for p: Vector2i in touched:
		var available: float = _values[p] + _adds.get(p, 0.0)
		var wanted: float = _take_totals.get(p, 0.0)
		var ratio := 1.0
		if wanted > 0.0 and wanted > available - min_value:
			ratio = maxf(available - min_value, 0.0) / wanted
		share[p] = ratio
		_values[p] = clampf(available - wanted * ratio, min_value, max_value)
	_grants.clear()
	for taker in _takers:
		_grants[taker[1]] = _grants.get(taker[1], 0.0) + taker[2] * share[taker[0]]
	_adds.clear()
	_take_totals.clear()
	_takers.clear()
