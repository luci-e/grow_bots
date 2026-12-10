class_name SimCore
extends RefCounted
## The simulation itself, without real-time timing: tests call step() directly,
## the Simulation node calls it 4 times a second.
##
## Tick (ARCHITECTURE.md §5):
##   1. every object with on_sim_tick() ticks, reading the start-of-tick state
##   2. owners of shared state resolve the requests they received
##   3. events are flushed to listeners
## Actions (submit()) apply one at a time between ticks, each followed by
## resolution and a flush. Listeners may submit commands; they are queued and
## applied after the current flush, never in the middle of a tick.

## Emitted after each tick and each command with the events they produced.
signal events_flushed(events: Array[Dictionary])

const TICKS_PER_SECOND := 4
const SECONDS_PER_TICK := 1.0 / TICKS_PER_SECOND
## Commands applied in one go before we assume listeners are looping forever.
const MAX_COMMANDS_PER_DRAIN := 10000

var ctx: SimContext
## Problems creating objects or actions. Empty means all good.
var errors: PackedStringArray = []
## Test aid: tick objects in a random order. Results must not change;
## if they do, some object breaks the "change only your own state" rule.
var shuffle_tick_order := false

var _actions: Dictionary[String, Action] = {}
var _pending: Array[Command] = []
var _busy := false


## `physics_space`: the game world's physics space; tests leave it out and get a private one.
func _init(world: WorldState, content: ContentRegistry, physics_space := RID()) -> void:
	ctx = SimContext.new(world, content, physics_space)
	for action_id in content.ids_of_type("action"):
		_load_action(action_id)
	_check_traits()
	_check_settings()
	errors.append_array(ctx.errors)


## Applies a command now, or right after the current tick/flush if one is in progress.
func submit(command: Command) -> void:
	_pending.append(command)
	if not _busy:
		_drain()


## Advances the simulation by one tick.
func step() -> void:
	if _busy:
		push_error("SimCore.step() called during a tick or flush; ignored")
		return
	_busy = true
	ctx.world.tick += 1
	var tickers := ctx.world.tickers()
	if shuffle_tick_order:
		var order_rng := RandomNumberGenerator.new()
		order_rng.seed = ctx.world.tick
		for i in range(tickers.size() - 1, 0, -1):
			var j := order_rng.randi_range(0, i)
			var tmp := tickers[i]
			tickers[i] = tickers[j]
			tickers[j] = tmp
	for obj in tickers:
		if ctx.world.has(obj.id):
			obj.call("on_sim_tick", ctx)
	ctx.resolve_requests()
	_flush()
	_busy = false
	_drain()


## Runs many ticks as fast as possible (tests, skipping time).
func run_ticks(count: int) -> void:
	for i in count:
		step()


## IDs of the actions that can target this (a Vector3 point or an object ID),
## e.g. to build a menu. Doesn't check parameters or validate().
func actions_for(target: Variant) -> Array[String]:
	var out: Array[String] = []
	for action_id: String in _actions:
		if _target_problem(_actions[action_id].definition, target).is_empty():
			out.append(action_id)
	return out


func _drain() -> void:
	_busy = true
	var applied := 0
	while not _pending.is_empty():
		if applied >= MAX_COMMANDS_PER_DRAIN:
			push_error("SimCore: more than %d commands in a row, dropping %d (a listener is probably looping)" % [MAX_COMMANDS_PER_DRAIN, _pending.size()])
			_pending.clear()
			break
		_apply(_pending.pop_front())
		_flush()
		applied += 1
	_busy = false


func _apply(command: Command) -> void:
	var action: Action = _actions.get(command.action_id)
	var reason := ""
	if action == null:
		reason = "unknown action %s" % command.action_id
	else:
		reason = _target_problem(action.definition, command.target)
		if reason.is_empty():
			reason = _params_problem(action.definition, command.params)
		if reason.is_empty():
			reason = action.validate(ctx, command)
	if not reason.is_empty():
		ctx.emit("command_rejected", {
			"action": command.action_id,
			"player": command.player_id,
			"reason": reason,
		})
		return
	action.apply(ctx, command)
	ctx.resolve_requests()


func _target_problem(def: Dictionary, target: Variant) -> String:
	var kind: String = def.target
	if kind == "none":
		return ""
	if kind == "point":
		return "" if target is Vector3 else "needs a position"
	if kind.begins_with("object[") and kind.ends_with("]"):
		var trait_id := kind.trim_prefix("object[").trim_suffix("]")
		if not target is int or not ctx.world.has(target):
			return "needs something that is %s" % trait_id
		if not ctx.has_trait(ctx.world.get_object(target), trait_id):
			return "only works on things that are %s" % trait_id
		return ""
	if kind.begins_with("object:"):
		var wanted := kind.trim_prefix("object:")
		if not target is int or not ctx.world.has(target):
			return "needs an existing %s" % wanted
		if not ctx.is_a(ctx.world.get_object(target), wanted):
			return "only works on %s" % wanted
		return ""
	return "has an unknown target kind %s" % kind


func _params_problem(def: Dictionary, params: Dictionary) -> String:
	var specs: Dictionary = def.get("params", {})
	for param: String in specs:
		var problems := ctx.content.check_value(param, params.get(param), specs[param])
		if not problems.is_empty():
			return problems[0]
	return ""


func _load_action(action_id: String) -> void:
	var content := ctx.content
	var def := content.get_def(action_id)
	var path := content.resolve_path(action_id, def.script)
	var script: Variant = load(path) if ResourceLoader.exists(path) else null
	var instance: Variant = script.new() if script is GDScript and script.can_instantiate() else null
	if not instance is Action:
		errors.append("%s (%s): script %s is missing or doesn't extend Action" % [action_id, content.source_of(action_id), path])
		return
	instance.id = action_id
	instance.definition = def
	_actions[action_id] = instance


## Every object type must have the hooks its traits require.
func _check_traits() -> void:
	var content := ctx.content
	for type_id in content.ids_of_type("object_type"):
		var script := ctx.script_of(type_id)
		if script == null:
			continue
		for trait_id in ctx.traits_of(type_id):
			for method: String in content.get_def(trait_id).get("required", []):
				if not SimContext.script_has_method(script, method):
					errors.append("%s (%s): is %s but its script has no %s()" % [type_id, content.source_of(type_id), trait_id, method])


## Every object type's JSON fields must be declared settings (see SimObject.settings()).
func _check_settings() -> void:
	var content := ctx.content
	for type_id in content.ids_of_type("object_type"):
		var script := ctx.script_of(type_id)
		if script == null:
			continue
		var schema := settings_of(type_id)
		var def := content.get_def(type_id)
		for field: String in def:
			if not schema.has(field) and not field in ["id", "type", "script", "traits"]:
				errors.append("%s (%s): unknown setting '%s' (not declared by its script or traits)" % [type_id, content.source_of(type_id), field])
		for field: String in schema:
			for problem in content.check_value(field, def.get(field), schema[field]):
				errors.append("%s (%s): %s" % [type_id, content.source_of(type_id), problem])
		if def.has("shape"):
			var problem := SimSpace.shape_problem(def.shape)
			if not problem.is_empty():
				errors.append("%s (%s): %s" % [type_id, content.source_of(type_id), problem])


## The settings an object type may have in its JSON: declared by its script,
## its base scripts and its traits.
func settings_of(type_id: String) -> Dictionary:
	var out := {}
	var script: Script = ctx.script_of(type_id)
	while script != null:
		if SimContext.script_has_method(script, "settings"):
			out.merge(script.call("settings"))
		script = script.get_base_script()
	for trait_id in ctx.traits_of(type_id):
		out.merge(ctx.content.get_def(trait_id).get("settings", {}))
	return out


func _flush() -> void:
	if ctx.events.is_empty():
		return
	var out := ctx.events
	ctx.events = []
	events_flushed.emit(out)
