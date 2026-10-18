extends SceneTree
## A float comes back from a save as the very same double, and saves written before that held
## still load.
##
## Godot 4.3 lost floats at both ends of a save, so the checks come in two groups:
##  - its JSON.stringify keeps 15 significant digits, so 0.1 + 0.2 (0.30000000000000004) was
##    written as 0.3 and came back as a different number;
##  - its JSON parser reads numbers with Godot's own strtod, which does not round correctly: it
##    misreads about a third of the 17-digit texts of random doubles, most by one unit in the
##    last place, and reads the denormals as zero, so more digits alone could not fix it.
##
## The reader's oracle is tests/fixtures/float-texts.json: number texts as other writers spell
## them (JavaScript's shortest, 17 significant digits, long decimals and exact ties), each with
## the double a correctly rounding reader gives it, generated with Node.js.

const CharacterScript := preload("res://addons/storyflow/core/storyflow_character.gd")
const ImporterScript := preload("res://addons/storyflow/editor/storyflow_importer.gd")
const ManagerScript := preload("res://addons/storyflow/core/storyflow_manager.gd")
const ProjectScript := preload("res://addons/storyflow/core/storyflow_project.gd")
const StoreScript := preload("res://addons/storyflow/core/storyflow_data_asset_store.gd")
const Types := preload("res://addons/storyflow/core/storyflow_types.gd")
const VariantScript := preload("res://addons/storyflow/core/storyflow_variant.gd")

const SAVE_DIR := "user://storyflow_saves/"
const HERO_PATH := "characters\\hero.json"
const BASE := "da_0a1b2c3d4e5f60718293a4b5c6d7e8f9"
const CHILD := "da_1b2c3d4e5f60718293a4b5c6d7e8f90a"
const V_SPEED := "9c4f7e25a3b84a19bd60e2f7c81a5d03"
const V_ARMOR := "f21c05e9a4b7436d80fe5c91b3a7d268"

var checks := 0
var failures := 0
var manager: Node
var hard: Array = []


func _initialize() -> void:
	await process_frame
	hard = _hard_values()
	_setup_runtime()
	_test_round_trip()
	_test_reads_as_the_nearest_double()
	_test_old_saves_still_load()
	_test_layout_unchanged()
	_test_unpaired_numbers()
	print("Save float precision: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## Doubles a lossy save gets wrong. Bit patterns stand in where a GDScript literal would itself
## go through Godot's inexact reader on the way into this test.
func _hard_values() -> Array:
	return [
		["0.1 + 0.2", 0.1 + 0.2],
		["1 / 3", 1.0 / 3.0],
		["2 / 3", 2.0 / 3.0],
		["PI", PI],
		["-PI", -PI],
		["TAU / 7", TAU / 7.0],
		["123456.78901234567", 123456.78901234567],
		["-2.5", -2.5],
		["2^53 + 2", pow(2.0, 53) + 2.0],
		["0.49999999999999994", _from_bits("3fdfffffffffffff")],
		["212985.59536051773, which no text read by Godot's own reader gives back", _from_bits("4109ffccc34c6008")],
		["the double nearest 1e23", _from_bits("44b52d02c7e14af6")],
		["the smallest denormal", _from_bits("0000000000000001")],
		["a denormal in the middle of the range", _from_bits("0000000123456789")],
		["the largest denormal", _from_bits("000fffffffffffff")],
		["the smallest normal", _from_bits("0010000000000000")],
		["the largest double", _from_bits("7fefffffffffffff")],
		["the most negative double", _from_bits("ffefffffffffffff")],
		["negative zero", _from_bits("8000000000000000")],
	]


# =============================================================================
# Writer and reader together
# =============================================================================

func _test_round_trip() -> void:
	var samples := _samples()
	var seed: Dictionary = manager.get_data_asset_seed()
	var overlay: Dictionary = manager.get_data_asset_overlay()
	for i in hard.size():
		manager.set_global_variable("hard_%d" % i, VariantScript.from_float(hard[i][1]))
	manager.set_global_variable("samples", _float_array(samples))
	var weights := {}
	for i in hard.size():
		weights["w%d" % i] = VariantScript.from_float(hard[i][1])
	manager.set_global_variable("weights", VariantScript.from_map(weights))
	var hero: CharacterScript = manager.get_runtime_character(HERO_PATH)
	hero.variables["mood"]["value"] = VariantScript.from_float(0.1 + 0.2)
	hero.variables["history"]["value"] = _float_array(_hard_floats())
	StoreScript.try_set(seed, overlay, BASE, V_SPEED, VariantScript.from_float(0.1 + 0.2))
	StoreScript.try_set(seed, overlay, CHILD, V_ARMOR, VariantScript.from_float(1.0 / 3.0))
	_expect("the save writes", manager.save_to_slot("float_exact"), true)

	manager.reset_all_state()
	_expect_same("a reset puts the first Float back to its default", _global_float("hard_0"), 0.0)
	_expect("the save loads", manager.load_from_slot("float_exact"), true)

	for i in hard.size():
		_expect_same("%s in a Float variable" % hard[i][0], _global_float("hard_%d" % i), hard[i][1])
	_expect_all_same("%d random and story-like doubles in a Float array" % samples.size(), _floats(_global_value("samples").get_array()), samples)
	var loaded_weights: Dictionary = _global_value("weights").get_map()
	var weight_values := []
	for i in hard.size():
		var entry = loaded_weights.get("w%d" % i, null)
		weight_values.append(entry.get_float() if entry is VariantScript else NAN)
	_expect_all_same("every hard double as a Float map value", weight_values, _hard_floats())

	hero = manager.get_runtime_character(HERO_PATH)
	_expect_same("0.1 + 0.2 in a character's Float variable", hero.variables["mood"]["value"].get_float(), 0.1 + 0.2)
	_expect_all_same("every hard double in a character's Float array", _floats(hero.variables["history"]["value"].get_array()), _hard_floats())
	seed = manager.get_data_asset_seed()
	overlay = manager.get_data_asset_overlay()
	_expect_same("0.1 + 0.2 in a Data Asset Float", _resolved_float(seed, overlay, BASE, V_SPEED), 0.1 + 0.2)
	_expect_same("1 / 3 in an inherited Data Asset Float", _resolved_float(seed, overlay, CHILD, V_ARMOR), 1.0 / 3.0)

	_expect("0.1 + 0.2 is written as 0.30000000000000004",
		_read_slot_text("float_exact").contains("\"value\": 0.30000000000000004"), true)


# =============================================================================
# The reader against a correctly rounding one
# =============================================================================

func _test_reads_as_the_nearest_double() -> void:
	var file := FileAccess.open("res://tests/fixtures/float-texts.json", FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text()) if file else null
	var cases: Array = parsed.get("cases", []) if parsed is Dictionary else []
	_expect("the fixture carries all 271 texts", cases.size(), 271)
	var texts := PackedStringArray()
	for case in cases:
		texts.append(case[0])
	_write_slot_text("float_texts", '{"version": "1", "globalVariables": {"texts": {"id": "texts", "name": "texts", "type": "Float", "isArray": true, "value": [%s]}}, "characters": {}, "usedOnceOnlyOptions": [], "dataAssets": {}}' % ", ".join(texts))
	_expect("a save holding them as Float array values loads", manager.load_from_slot("float_texts"), true)

	var loaded := _floats(_global_value("texts").get_array())
	_expect("and holds every one of them", loaded.size(), cases.size())
	var misses := []
	for i in mini(cases.size(), loaded.size()):
		var expected := _from_bits(cases[i][1])
		if cases[i].size() > 2:
			_expect_same("%s (%s) reads as the nearest double" % [_shortened(cases[i][0]), cases[i][2]], loaded[i], expected)
		elif _bits(loaded[i]) != _bits(expected):
			misses.append("%s read as %s" % [cases[i][0], _bits(loaded[i])])
	_expect("every random and story-like text reads as the nearest double (%d misses%s)" % [misses.size(), ", first " + misses[0] if misses else ""], misses.size(), 0)


# =============================================================================
# Compatibility
# =============================================================================

## A save from before this fix: Godot's own JSON.stringify of the document. Its floats are the
## 15-digit texts that writer kept, and they load as they always did.
func _test_old_saves_still_load() -> void:
	var values := [1.0 / 3.0, 0.1 + 0.2, -0.001234567890123456, 123456.78901234567, 2.5, 0.00001, -273.15, 6.02214076]
	var doc := {"version": "1", "globalVariables": {"samples": {"id": "samples", "name": "samples", "type": "Float", "isArray": true, "value": values}},
		"characters": {}, "usedOnceOnlyOptions": [], "dataAssets": {}}
	var text := JSON.stringify(doc, "\t")
	_write_slot_text("float_old", text)
	_expect("a save written the old way loads", manager.load_from_slot("float_old"), true)
	var before: Array = JSON.parse_string(text)["globalVariables"]["samples"]["value"]
	_expect_all_same("and its floats read as they always did", _floats(_global_value("samples").get_array()), before)


## The writer keeps Godot's layout: a save whose floats are all short is byte for byte what
## JSON.stringify(document, "\t") wrote before.
func _test_layout_unchanged() -> void:
	manager.reset_all_state()
	manager.set_global_variable("hard_0", VariantScript.from_float(2.5))
	manager.set_global_variable("samples", _float_array([0.5, -3.0, 1e-5, 100.25]))
	_expect("a save of short floats writes", manager.save_to_slot("float_layout"), true)
	var text := _read_slot_text("float_layout")
	_expect("and is laid out exactly as JSON.stringify lays it out", text, JSON.stringify(JSON.parse_string(text), "\t"))


## A hand-edited save that repeats a key: the parser keeps the key in its FIRST place with its
## LAST value, so the numbers no longer line up with their texts. Godot's own reading stands.
func _test_unpaired_numbers() -> void:
	var record := '{"id": "%s", "name": "%s", "type": "Float", "isArray": false, "value": %s}'
	_write_slot_text("float_unpaired", '{"version": "1", "globalVariables": {"hard_0": "overwritten below", "hard_1": %s, "hard_0": %s}, "characters": {}, "usedOnceOnlyOptions": [], "dataAssets": {}}' % [
		record % ["hard_1", "hard_1", "0.5"], record % ["hard_0", "hard_0", "0.25"]])
	_expect("a save whose numbers cannot be paired with their texts loads", manager.load_from_slot("float_unpaired"), true)
	_expect_same("and the repeated key keeps its own value", _global_float("hard_0"), 0.25)
	_expect_same("and the key between them keeps its own", _global_float("hard_1"), 0.5)


# =============================================================================
# Setup and helpers
# =============================================================================

func _setup_runtime() -> void:
	var T := Types.VariableType
	var project = ProjectScript.new()
	var seed_file := FileAccess.open("res://tests/fixtures/engine-contract/data-assets-seed.json", FileAccess.READ)
	project.data_assets = ImporterScript.new()._parse_data_assets(JSON.parse_string(seed_file.get_as_text()).get("dataAssets", {}))
	var globals := {
		"samples": _var("samples", T.FLOAT, _float_array([]), true),
		"texts": _var("texts", T.FLOAT, _float_array([]), true),
		"weights": _var("weights", T.MAP, VariantScript.from_map({}), false),
	}
	globals["weights"]["key_type"] = T.STRING
	globals["weights"]["value_type"] = T.FLOAT
	for i in hard.size():
		globals["hard_%d" % i] = _var("hard_%d" % i, T.FLOAT, VariantScript.from_float(0.0), false)
	project.global_variables = globals

	var hero = CharacterScript.new()
	hero.character_name = "Hero"
	hero.character_path = HERO_PATH
	hero.variables = {
		"mood": {"name": "mood", "type": T.FLOAT, "value": VariantScript.from_float(0.0)},
		"history": {"name": "history", "type": T.FLOAT, "value": _float_array([1.0])},
	}
	project.characters = {HERO_PATH: hero}

	manager = ManagerScript.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	manager.set_project(project)


func _var(id: String, type: Types.VariableType, value, is_array: bool) -> Dictionary:
	return {"id": id, "name": id, "type": type, "is_array": is_array, "value": value}


func _float_array(values: Array) -> VariantScript:
	var elements: Array = []
	for value in values:
		elements.append(VariantScript.from_float(value))
	var variant := VariantScript.new()
	variant.set_array(elements)
	variant.type = Types.VariableType.FLOAT
	return variant


func _hard_floats() -> Array:
	var values := []
	for entry in hard:
		values.append(entry[1])
	return values


## The hard doubles, random bit patterns over the whole finite range, and the kind of numbers a
## story holds: cents, and what dividing and scaling them gives.
func _samples() -> Array:
	var values := _hard_floats()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261018
	var bytes := PackedByteArray()
	bytes.resize(8)
	while values.size() < 1500:
		bytes.encode_u32(0, rng.randi())
		bytes.encode_u32(4, rng.randi())
		var value := bytes.decode_double(0)
		if is_finite(value):
			values.append(value)
	for i in 500:
		var cents := rng.randi_range(-1000000, 1000000) / 100.0
		values.append([cents, cents / rng.randi_range(1, 97), cents * 1.1, sqrt(absf(cents))][i % 4])
	return values


func _global_value(var_id: String) -> VariantScript:
	var value = manager.get_global_variable(var_id).get("value", null)
	return value if value is VariantScript else VariantScript.new()


func _global_float(var_id: String) -> float:
	return _global_value(var_id).get_float()


func _resolved_float(seed: Dictionary, overlay: Dictionary, asset_id: String, variable_id: String) -> float:
	var value = StoreScript.try_resolve(seed, overlay, asset_id, variable_id)
	return value.get_float() if value is VariantScript else NAN


func _floats(elements: Array) -> Array:
	var values := []
	for element in elements:
		values.append(element.get_float() if element is VariantScript else NAN)
	return values


func _write_slot_text(slot_name: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var file := FileAccess.open(SAVE_DIR + slot_name + ".json", FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read_slot_text(slot_name: String) -> String:
	var file := FileAccess.open(SAVE_DIR + slot_name + ".json", FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


## A double's IEEE 754 bit pattern, big-endian hex: the only spelling of a double that no reader
## can round.
static func _bits(value: float) -> String:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_double(0, value)
	bytes.reverse()
	return bytes.hex_encode()


static func _from_bits(hex: String) -> float:
	var bytes := hex.hex_decode()
	bytes.reverse()
	return bytes.decode_double(0)


static func _shortened(text: String) -> String:
	return text if text.length() <= 40 else text.left(24) + "..." + text.right(12)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


## Equal as doubles, bit for bit: == would let -0.0 pass for 0.0.
func _expect_same(label: String, actual: float, expected: float) -> void:
	checks += 1
	if _bits(actual) != _bits(expected):
		failures += 1
		printerr("FAIL: %s\n  expected %s (%s)\n  got      %s (%s)" % [label, String.num_scientific(expected), _bits(expected), String.num_scientific(actual), _bits(actual)])


func _expect_all_same(label: String, actual: Array, expected: Array) -> void:
	checks += 1
	var misses := 0
	var first := ""
	for i in expected.size():
		if i >= actual.size() or _bits(actual[i]) != _bits(expected[i]):
			misses += 1
			if first.is_empty():
				first = "#%d expected %s got %s" % [i, _bits(expected[i]), _bits(actual[i]) if i < actual.size() else "nothing"]
	if misses > 0 or actual.size() != expected.size():
		failures += 1
		printerr("FAIL: %s\n  %d of %d differ (%d loaded), first %s" % [label, misses, expected.size(), actual.size(), first])
