extends FieldLayer
## A field layer that stores its values on a grid over its bounds (x/z),
## one point every "spacing_m", interpolated in between.
##
## Requests go to the nearest point and are resolved after the tick:
##   adds are summed; takes share what's there fairly (everyone gets the same
##   fraction of what they asked if there isn't enough), never going below the
##   quantity's min; the max is applied last. granted() tells takers what they got.
## On attach it starts from the value of the layers below (handover), or from
## the definition's "initial" if nothing was there.

static func settings() -> Dictionary:
	return {
		"spacing_m": {"kind": "number", "min_exclusive": 0, "optional": true},
		## Starting value where no layer was below.
		"initial": {"kind": "number", "optional": true},
	}


var spacing_m := 1.0
var min_value := -INF
var max_value := INF

var _origin := Vector2.ZERO
var _size := Vector2i.ZERO
var _values: PackedFloat32Array = []
var _adds: Dictionary[int, float] = {}
var _take_totals: Dictionary[int, float] = {}
## [index, requester id, amount] for takers that want to know what they got.
var _takers: Array[Array] = []
var _grants: Dictionary[int, float] = {}


func on_created(ctx: SimContext) -> void:
	super(ctx)
	spacing_m = definition.get("spacing_m", 1.0)
	var quantity_def := ctx.content.get_def(quantity)
	min_value = quantity_def.get("min", -INF)
	max_value = quantity_def.get("max", INF)


func on_attach(ctx: SimContext) -> void:
	_origin = Vector2(bounds.position.x, bounds.position.z)
	_size = Vector2i(floori(bounds.size.x / spacing_m) + 1, floori(bounds.size.z / spacing_m) + 1)
	_values.resize(_size.x * _size.y)
	var initial: Variant = definition.get("initial")
	for i in _values.size():
		var pos := point_position(i)
		if initial != null and not ctx.fields.is_provided(quantity, pos):
			_values[i] = initial
		else:
			_values[i] = ctx.fields.sample(ctx, quantity, pos, -1, false)


func point_count() -> int:
	return _values.size()


## World position of grid point i (y = the middle of the bounds).
func point_position(i: int) -> Vector3:
	var x := _origin.x + (i % _size.x) * spacing_m
	var z := _origin.y + (i / _size.x) * spacing_m
	return Vector3(x, bounds.get_center().y, z)


func value_at_point(i: int) -> float:
	return _values[i]


func value_at(_ctx: SimContext, pos: Vector3, _tick: int) -> float:
	var g := ((Vector2(pos.x, pos.z) - _origin) / spacing_m).clamp(Vector2.ZERO, Vector2(_size - Vector2i.ONE))
	var p := Vector2i(floori(g.x), floori(g.y))
	var f := g - Vector2(p)
	var p1 := (p + Vector2i.ONE).min(_size - Vector2i.ONE)
	var top := lerpf(_values[_index(p.x, p.y)], _values[_index(p1.x, p.y)], f.x)
	var bottom := lerpf(_values[_index(p.x, p1.y)], _values[_index(p1.x, p1.y)], f.x)
	return lerpf(top, bottom, f.y)


func receive_add(ctx: SimContext, pos: Vector3, amount: float) -> void:
	add_at_point(ctx, _nearest(pos), amount)


func receive_take(ctx: SimContext, pos: Vector3, amount: float, requester: int) -> void:
	take_at_point(ctx, _nearest(pos), amount, requester)


func add_at_point(ctx: SimContext, i: int, amount: float) -> void:
	if amount <= 0.0:
		return
	_adds[i] = _adds.get(i, 0.0) + amount
	ctx.request_resolution(self)


func take_at_point(ctx: SimContext, i: int, amount: float, requester: int = 0) -> void:
	if amount <= 0.0:
		return
	_take_totals[i] = _take_totals.get(i, 0.0) + amount
	if requester != 0:
		_takers.append([i, requester, amount])
	ctx.request_resolution(self)


func granted(requester: int) -> float:
	return _grants.get(requester, 0.0)


func resolve_requests(_ctx: SimContext) -> void:
	var share: Dictionary[int, float] = {}
	var touched: Array = _adds.keys()
	for i: int in _take_totals:
		if not _adds.has(i):
			touched.append(i)
	for i: int in touched:
		var available: float = _values[i] + _adds.get(i, 0.0)
		var wanted: float = _take_totals.get(i, 0.0)
		var ratio := 1.0
		if wanted > 0.0 and wanted > available - min_value:
			ratio = maxf(available - min_value, 0.0) / wanted
		share[i] = ratio
		_values[i] = clampf(available - wanted * ratio, min_value, max_value)
	# Only the requesters in this batch get a new answer; others keep theirs.
	var fresh: Dictionary[int, float] = {}
	for taker in _takers:
		fresh[taker[1]] = fresh.get(taker[1], 0.0) + taker[2] * share[taker[0]]
	_grants.merge(fresh, true)
	_adds.clear()
	_take_totals.clear()
	_takers.clear()


func _index(x: int, z: int) -> int:
	return z * _size.x + x


func _nearest(pos: Vector3) -> int:
	var g := ((Vector2(pos.x, pos.z) - _origin) / spacing_m).round()
	var p := Vector2i(g).clamp(Vector2i.ZERO, _size - Vector2i.ONE)
	return _index(p.x, p.y)
