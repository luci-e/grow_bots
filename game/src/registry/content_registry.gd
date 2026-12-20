class_name ContentRegistry
extends RefCounted
## All content definitions, loaded from mods' JSON files.
##
## Usage: load_mod() for each mod in load order, then finish().
## After that the registry is read-only for the rest of the session.
## A later mod can override an earlier definition by reusing its ID: the whole
## definition is replaced.
##
## The engine only knows three built-in types (below). Every other type is a
## "content_type" definition declared by a mod, with its own schema.
##
## Schema field kinds:
##   string, number, bool, dict, array, color ("#rrggbb"),
##   range      [min, max] with min <= max
##   range_set  a dict whose listed "keys" are all ranges
##   ref        the ID of another definition whose type is "ref"
##   ref_list   an array of such IDs
##   map        a dict whose keys are IDs of type "ref" and whose values match "values"
##              (another field spec), e.g. crop ranges keyed by quantity
##   vector3    [x, y, z], three numbers
##   ref_any    the ID of any existing definition (a presentation entry's "for")
## Options: "optional": true, "min": n (inclusive), "min_exclusive": n,
##   "one_of": [allowed values].
## Fields not in the schema are allowed and kept, for mods' own scripts.
##
## Gameplay and presentation (ARCHITECTURE.md §4.6): a content_type with
## "presentation": true makes all its entries presentation: optional, never read
## by the simulation, not part of the gameplay fingerprint. A presentation entry
## points at what it's for with "for"; providers_of() / provider_of() find them.

const ID_PATTERN := "^[a-z0-9_]+:[a-z0-9_]+$"

const BUILTIN_SCHEMAS: Dictionary = {
	## Declares a kind of definition and its schema, e.g. "core:crop".
	"content_type": {
		"schema": {"kind": "dict"},
		"presentation": {"kind": "bool", "optional": true},
	},
	## A kind of simulation object. Worlds start empty: whoever sets one up creates them.
	## "traits": what it affords (inherited by object types whose script extends its script).
	"object_type": {
		"script": {"kind": "string"},
		"traits": {"kind": "ref_list", "ref": "trait", "optional": true},
	},
	## A contract an object type can declare, e.g. "core:harvestable".
	## "required": hook methods its script must have; "optional": hooks it may define.
	"trait": {
		"required": {"kind": "array", "optional": true},
		"optional": {"kind": "array", "optional": true},
		## Extra JSON fields object types with this trait may set, e.g. "harvest_count".
		"settings": {"kind": "dict", "optional": true},
	},
	## Something that can be measured somewhere: soil moisture, air temperature, ...
	## Its value at a place comes from field layers (see FieldIndex).
	## "default": the value where no layer provides it. "min"/"max": limits for stored values.
	"quantity": {
		"name": {"kind": "string"},
		"unit": {"kind": "string"},
		"default": {"kind": "number", "optional": true},
		"min": {"kind": "number", "optional": true},
		"max": {"kind": "number", "optional": true},
	},
	## Something a client can do (a verb). "target": "point", "none",
	## "object:<object type>" (that type or its subtypes) or "object[<trait>]".
	"action": {
		"script": {"kind": "string"},
		"target": {"kind": "string"},
		"params": {"kind": "dict", "optional": true},
	},
}

## Human-readable problems found while loading. Empty means all good.
var errors: PackedStringArray = []

var _defs: Dictionary[String, Dictionary] = {}
## Where each definition came from, for error messages.
var _sources: Dictionary[String, String] = {}
## Folder of the mod that defined each ID, to resolve relative script paths.
var _mod_dirs: Dictionary[String, String] = {}
## IDs in the order they were first defined.
var _order: Array[String] = []
## [content namespace, folder] of each loaded mod, in load order.
var _mods: Array[Array] = []
var _id_regex := RegEx.create_from_string(ID_PATTERN)
var _finished := false


## Loads every *.json file under `<mod_dir>/content/`.
## `content_namespace` is the prefix this mod uses for its own IDs, e.g. "core".
func load_mod(content_namespace: String, mod_dir: String) -> void:
	assert(not _finished, "ContentRegistry: load_mod() after finish()")
	_mods.append([content_namespace, mod_dir])
	var content_dir := mod_dir.path_join("content")
	for file_path in _json_files(content_dir):
		var source := "mod '%s', %s" % [content_namespace, file_path.trim_prefix(mod_dir + "/")]
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(file_path)) != OK:
			errors.append("%s: invalid JSON at line %d: %s" % [source, json.get_error_line(), json.get_error_message()])
			continue
		if not json.data is Dictionary:
			errors.append("%s: expected one JSON object per file" % source)
			continue
		add_definition(json.data, content_namespace, mod_dir, source)


## Adds one definition. Used by load_mod(), and directly by tests.
func add_definition(def: Dictionary, content_namespace: String, mod_dir: String, source: String) -> void:
	var id: Variant = def.get("id")
	if not id is String or _id_regex.search(id) == null:
		errors.append("%s: 'id' must look like \"namespace:name\" (lowercase, digits, _), got %s" % [source, str(id)])
		return
	if not def.get("type") is String:
		errors.append("%s: %s has no 'type'" % [source, id])
		return
	var id_namespace: String = id.get_slice(":", 0)
	if id_namespace != content_namespace and not _defs.has(id):
		errors.append("%s: %s uses another mod's namespace but doesn't override anything. Use \"%s:...\"" % [source, id, content_namespace])
		return
	if _defs.has(id) and _defs[id].type != def.type:
		errors.append("%s: %s overrides a '%s' with a '%s'" % [source, id, _defs[id].type, def.type])
		return
	if not _defs.has(id):
		_order.append(id)
	_defs[id] = def
	_sources[id] = source
	_mod_dirs[id] = mod_dir


## Validates every definition against its schema. Call once, after all mods are loaded
## (definitions can refer to things declared by later mods). Returns true when all is good.
func finish() -> bool:
	for id in _order:
		var def := _defs[id]
		var schema := schema_of(def.type)
		if schema.is_empty() and not BUILTIN_SCHEMAS.has(def.type):
			errors.append("%s (%s): unknown type %s" % [id, _sources[id], def.type])
			continue
		for field: String in schema:
			for message in check_value(field, def.get(field), schema[field]):
				_error(id, message)
		def.make_read_only()
	_finished = true
	return errors.is_empty()


func has(id: String) -> bool:
	return _defs.has(id)


## The definition with this ID, or an empty dictionary.
func get_def(id: String) -> Dictionary:
	return _defs.get(id, {})


## IDs of all definitions of a type, in load order.
func ids_of_type(type_name: String) -> Array[String]:
	var out: Array[String] = []
	for id in _order:
		if _defs[id].type == type_name:
			out.append(id)
	return out


## Whether a definition is presentation: an entry of a presentation type, or a
## presentation type itself.
func is_presentation(id: String) -> bool:
	var def: Dictionary = _defs.get(id, {})
	if def.is_empty():
		return false
	if def.type == "content_type":
		return def.get("presentation", false) == true
	return _defs.get(def.type, {}).get("presentation", false) == true


## Entries of `type_name` whose "for" is `target_id`, in load order.
func providers_of(target_id: String, type_name: String) -> Array[String]:
	var out: Array[String] = []
	for id in ids_of_type(type_name):
		if _defs[id].get("for") == target_id:
			out.append(id)
	return out


## The entry of `type_name` that provides for `target_id`: the last loaded, or "".
func provider_of(target_id: String, type_name: String) -> String:
	var all := providers_of(target_id, type_name)
	return all.back() if not all.is_empty() else ""


## A hash of everything that decides the game: every gameplay definition, every
## mod's data/ files, and all scripts of every mod that has code. Two players
## with the same fingerprint play the same game; presentation-only mods (no code,
## only presentation entries) don't change it. See ARCHITECTURE.md §4.6.
func gameplay_fingerprint() -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	var ids := _defs.keys()
	ids.sort()
	for id: String in ids:
		if not is_presentation(id):
			hashing.update(("def %s %s\n" % [id, JSON.stringify(_defs[id], "", true, true)]).to_utf8_buffer())
	for mod: Array in _mods:
		var files := _files(mod[1].path_join("data"), "")
		if _has_code(mod[1]):
			files.append_array(_files(mod[1], ".gd"))
		files.sort()
		for file_path in files:
			hashing.update(("file %s %s\n" % [mod[0], file_path.trim_prefix(mod[1])]).to_utf8_buffer())
			hashing.update(FileAccess.get_file_as_bytes(file_path))
	return hashing.finish().hex_encode()


## Whether a mod folder has code: any .gd file other than an empty mod_main.gd
## (which Godot Mod Loader requires even for data-only mods).
static func _has_code(mod_dir: String) -> bool:
	for file_path in _files(mod_dir, ".gd"):
		if file_path.get_file() != "mod_main.gd" or file_path.get_base_dir() != mod_dir:
			return true
		for line in FileAccess.get_file_as_string(file_path).split("\n"):
			var text := line.strip_edges()
			if not text.is_empty() and not text.begins_with("#") and not text.begins_with("extends "):
				return true
	return false


## The schema for a type: built-in, or from its content_type definition.
func schema_of(type_name: String) -> Dictionary:
	if BUILTIN_SCHEMAS.has(type_name):
		return BUILTIN_SCHEMAS[type_name]
	var type_def: Dictionary = _defs.get(type_name, {})
	if type_def.get("type") == "content_type" and type_def.get("schema") is Dictionary:
		return type_def.schema
	return {}


## Turns a path inside a definition into a full path:
## "res://..." stays as is, anything else is relative to the defining mod's folder.
func resolve_path(id: String, path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return path
	return _mod_dirs.get(id, "").path_join(path)


func source_of(id: String) -> String:
	return _sources.get(id, "?")


## Checks one value against a schema entry. Returns the problems (empty if fine).
## Also used for action parameters.
func check_value(field: String, value: Variant, spec: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	if value == null:
		if not spec.get("optional", false):
			out.append("missing '%s'" % field)
		return out
	match spec.get("kind"):
		"string":
			if not value is String:
				out.append("'%s' must be a string" % field)
		"number":
			if not _is_number(value):
				out.append("'%s' must be a number" % field)
			elif spec.has("min") and value < spec.min:
				out.append("'%s' must be at least %s" % [field, spec.min])
			elif spec.has("min_exclusive") and value <= spec.min_exclusive:
				out.append("'%s' must be greater than %s" % [field, spec.min_exclusive])
		"bool":
			if not value is bool:
				out.append("'%s' must be true or false" % field)
		"dict":
			if not value is Dictionary:
				out.append("'%s' must be an object" % field)
		"array":
			if not value is Array:
				out.append("'%s' must be a list" % field)
		"color":
			if not value is String or not Color.html_is_valid(value):
				out.append("'%s' must be a color like \"#6b4a2b\"" % field)
		"range":
			if not _is_range(value):
				out.append("'%s' must be [min, max] with min <= max" % field)
		"range_set":
			if not value is Dictionary:
				out.append("'%s' must be an object" % field)
			else:
				for key: String in spec.get("keys", []):
					if not value.has(key):
						out.append("missing '%s.%s'" % [field, key])
					elif not _is_range(value[key]):
						out.append("'%s.%s' must be [min, max] with min <= max" % [field, key])
		"ref":
			out.append_array(_check_ref(field, value, spec.get("ref", "")))
		"ref_list":
			if not value is Array:
				out.append("'%s' must be a list of IDs" % field)
			else:
				for item: Variant in value:
					out.append_array(_check_ref(field, item, spec.get("ref", "")))
		"map":
			if not value is Dictionary:
				out.append("'%s' must be an object" % field)
			else:
				for key: Variant in value:
					out.append_array(_check_ref(field, key, spec.get("ref", "")))
					out.append_array(check_value("%s.%s" % [field, key], value[key], spec.get("values", {})))
		"vector3":
			if not value is Array or value.size() != 3 or not value.all(_is_number):
				out.append("'%s' must be [x, y, z]" % field)
		"ref_any":
			if not value is String or not _defs.has(value):
				out.append("'%s' refers to %s, which doesn't exist" % [field, str(value)])
		var unknown:
			out.append("'%s' has unknown kind %s in its schema" % [field, str(unknown)])
	if out.is_empty() and spec.has("one_of") and not spec.one_of.has(value):
		out.append("'%s' must be one of %s" % [field, ", ".join(spec.one_of.map(func(v: Variant) -> String: return str(v)))])
	return out


func _check_ref(field: String, value: Variant, ref_type: String) -> PackedStringArray:
	if not value is String or not _defs.has(value):
		return PackedStringArray(["'%s' refers to %s, which doesn't exist" % [field, str(value)]])
	if _defs[value].type != ref_type:
		return PackedStringArray(["'%s' refers to %s, which is a '%s', not a '%s'" % [field, value, _defs[value].type, ref_type]])
	return PackedStringArray()


func _error(id: String, message: String) -> void:
	errors.append("%s (%s): %s" % [id, _sources[id], message])


static func _is_number(value: Variant) -> bool:
	return value is float or value is int


static func _is_range(value: Variant) -> bool:
	return value is Array and value.size() == 2 \
		and _is_number(value[0]) and _is_number(value[1]) and value[0] <= value[1]


static func _json_files(dir_path: String) -> PackedStringArray:
	return _files(dir_path, ".json")


## Files under a folder (recursively) ending with `extension` ("" for all), sorted.
static func _files(dir_path: String, extension: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	var files := dir.get_files()
	files.sort()
	for file_name in files:
		if file_name.ends_with(extension) and not file_name.ends_with(".uid") and not file_name.ends_with(".import"):
			out.append(dir_path.path_join(file_name))
	var subdirs := dir.get_directories()
	subdirs.sort()
	for sub in subdirs:
		out.append_array(_files(dir_path.path_join(sub), extension))
	return out
