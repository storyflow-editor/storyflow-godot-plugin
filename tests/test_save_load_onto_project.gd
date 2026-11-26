extends SceneTree
## Headless tests for what a save load lands on: the project's values first, in place, then each
## saved value its declaration still takes. The same rule the HTML runtime, the Unreal plugin and
## the Unity plugin load by, so a save made before the project changed still loads into it.
##
## Every project value here differs from the saved one and from the session write before the load,
## so a load that kept the session's state, or skipped a value, cannot pass.
##
## Run from the repository root (import first to build the class cache):
##   godot --headless --import
##   godot --headless --script res://tests/test_save_load_onto_project.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const CharacterScript := preload("res://addons/storyflow/core/storyflow_character.gd")
const ManagerScript := preload("res://addons/storyflow/core/storyflow_manager.gd")
const ProjectScript := preload("res://addons/storyflow/core/storyflow_project.gd")
const Types := preload("res://addons/storyflow/core/storyflow_types.gd")
const VariantScript := preload("res://addons/storyflow/core/storyflow_variant.gd")

const SAVE_DIR := "user://storyflow_saves/"
const HERO := "chars\\hero.sfc"
const VILLAIN := "chars\\villain.sfc"
const NEWCOMER := "chars\\newcomer.sfc"

var _checks: int = 0
var _failures: int = 0
var _manager: Node = null


func _initialize() -> void:
	await process_frame
	_setup_runtime()

	_test_globals()
	_test_characters_added_since_the_save()
	_test_character_values_that_no_longer_fit()
	_test_character_names()

	if _failures == 0:
		print("ALL %d CHECKS PASSED" % _checks)
	else:
		print("%d OF %d CHECKS FAILED" % [_failures, _checks])
	quit(1 if _failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	_checks += 1
	if ok:
		print("  PASS: %s" % label)
	else:
		_failures += 1
		print("  FAIL: %s" % label)


# =============================================================================
# 1. Global variables
# =============================================================================

## A save from before the project changed: Mood was text then, Rank had a "captain" option, Trust
## did not exist yet and Gone has been deleted since.
func _test_globals() -> void:
	print("-- global variables load onto the project --")
	_manager.reset_all_state()
	var globals: Dictionary = _manager.get_global_variables()
	globals["var_trust"]["value"] = VariantScript.from_bool(false)

	_write_slot("onto_globals", {"version": "1", "globalVariables": {
		"var_gold": {"id": "var_gold", "name": "Gold", "type": "Integer", "isArray": false, "value": 40},
		"var_mood": {"id": "var_mood", "name": "Mood", "type": "String", "isArray": false, "value": "happy"},
		"var_rank": {"id": "var_rank", "name": "Rank", "type": "Enum", "isArray": false, "value": "captain"},
		"var_items": {"id": "var_items", "name": "Items", "type": "String", "isArray": true, "value": ["map", "rope"]},
		"var_gone": {"id": "var_gone", "name": "Gone", "type": "Integer", "isArray": false, "value": 5},
	}, "characters": {}, "usedOnceOnlyOptions": [], "dataAssets": {}})
	_check("the older save loads", _manager.load_from_slot("onto_globals"))

	_check("the loaded game has the project's five variables", globals.size() == 5)
	_check("a saved variable the project deleted is dropped", not globals.has("var_gone"))
	_check("a saved value that still fits comes back", globals["var_gold"]["value"].get_int() == 40)
	_check("a value saved as another type leaves the project's value", globals["var_mood"]["value"].get_string() == "calm")
	_check("an enum option the project no longer has leaves the project's value", globals["var_rank"]["value"].get_string() == "private")
	_check("and the options stay the project's", globals["var_rank"]["enum_values"].has("sergeant"))
	var items: Array = globals["var_items"]["value"].get_array()
	_check("a saved list comes back whole, in order", items.size() == 2 and items[1].get_string() == "rope")
	_check("a variable added since the save has the project's value, not the session's",
		globals["var_trust"]["value"].get_bool())


# =============================================================================
# 2. Characters added since the save
# =============================================================================

## THE reported bug in the Unreal plugin, pinned here for parity: a character made after the save
## must still be there after loading it, with the project's values rather than the session's.
func _test_characters_added_since_the_save() -> void:
	print("-- a character added since the save keeps its project values --")
	_manager.reset_all_state()
	var characters: Dictionary = _manager.get_runtime_characters()
	var hero_before: CharacterScript = characters[HERO]
	characters[NEWCOMER].variables["Title"]["value"] = VariantScript.from_string("session title")
	characters[VILLAIN].variables["Coins"]["value"] = VariantScript.from_int(42)

	_write_slot("onto_newcomer", {"version": "1", "globalVariables": {}, "characters": {
		HERO: {"name": "Hero", "nameIsLiteral": false, "image": "portraits/hero.png", "variables": {
			"Coins": {"id": "var_coins", "name": "Coins", "type": "Integer", "isArray": false, "value": 55}}},
	}, "usedOnceOnlyOptions": [], "dataAssets": {}})
	_check("the save loads", _manager.load_from_slot("onto_newcomer"))

	_check("all three of the project's characters are loaded", characters.size() == 3)
	_check("the newcomer is among them", characters.has(NEWCOMER))
	_check("with its name", characters[NEWCOMER].character_name == "Newcomer")
	_check("and the project's value, not the session's",
		characters[NEWCOMER].variables["Title"]["value"].get_string() == "the new")
	_check("a character the save left out has the project's values",
		characters[VILLAIN].variables["Coins"]["value"].get_int() == 1)
	_check("the saved value reached the hero", characters[HERO].variables["Coins"]["value"].get_int() == 55)
	_check("and it is the same hero object a host held before the load", is_same(characters[HERO], hero_before))


# =============================================================================
# 3. Saved character values whose fields changed since
# =============================================================================

func _test_character_values_that_no_longer_fit() -> void:
	print("-- saved character values must fit their fields --")
	_manager.reset_all_state()
	var characters: Dictionary = _manager.get_runtime_characters()

	_write_slot("onto_fit", {"version": "1", "globalVariables": {}, "characters": {
		HERO: {"name": "Hero", "nameIsLiteral": false, "image": "portraits/hero.png", "variables": {
			"Title": {"id": "var_title", "name": "Title", "type": "String", "isArray": false, "value": "saved title"},
			"Coins": {"id": "var_coins", "name": "Coins", "type": "String", "isArray": false, "value": "lots"},
			"Inventory": {"id": "var_inventory", "name": "Inventory", "type": "String", "isArray": false, "value": "sword"},
			"Reputation": {"id": "var_reputation", "name": "Reputation", "type": "Map", "isArray": false,
				"keyType": "String", "valueType": "String", "value": [{"key": "guards", "value": "friendly"}]},
			"Nickname": {"id": "var_nickname", "name": "Nickname", "type": "String", "isArray": false, "value": "sneaky"}}},
		"chars\\ghost.sfc": {"name": "Ghost", "nameIsLiteral": true, "image": "", "variables": {}},
	}, "usedOnceOnlyOptions": [], "dataAssets": {}})
	_check("the save loads", _manager.load_from_slot("onto_fit"))

	var hero: CharacterScript = characters[HERO]
	_check("a saved character the project no longer has is not loaded", not characters.has("chars\\ghost.sfc"))
	_check("a value that still fits comes back", hero.variables["Title"]["value"].get_string() == "saved title")
	_check("a value saved as another type leaves the project's value", hero.variables["Coins"]["value"].get_int() == 7)
	_check("a single value saved for a list leaves the project's list", hero.variables["Inventory"]["value"].get_array().size() == 2)
	_check("a map saved with another value type leaves the project's map", hero.variables["Reputation"]["value"].get_map().size() == 2)
	_check("a saved variable the hero no longer declares is not added", not hero.variables.has("Nickname"))


# =============================================================================
# 4. Character names
# =============================================================================

func _test_character_names() -> void:
	print("-- character names --")
	_manager.reset_all_state()
	var characters: Dictionary = _manager.get_runtime_characters()

	_write_slot("onto_names", {"version": "1", "globalVariables": {}, "characters": {
		HERO: {"name": "Sir Hero", "nameIsLiteral": true, "image": "portraits/hero.png", "variables": {}},
		VILLAIN: {"name": "chars/villain.sfc.old_name", "nameIsLiteral": false, "image": "", "variables": {}},
	}, "usedOnceOnlyOptions": [], "dataAssets": {}})
	_check("the save loads", _manager.load_from_slot("onto_names"))

	_check("a name the story wrote comes back", characters[HERO].character_name == "Sir Hero")
	_check("still as written text", characters[HERO].name_is_literal)
	_check("an authored name keeps the project's name", characters[VILLAIN].character_name == "Villain")
	_check("and stays authored", not characters[VILLAIN].name_is_literal)


# =============================================================================
# Runtime setup
# =============================================================================

func _setup_runtime() -> void:
	var T := Types.VariableType
	var project = ProjectScript.new()
	project.global_variables = {
		"var_gold": _var("var_gold", "Gold", T.INTEGER, VariantScript.from_int(10)),
		"var_mood": _enum_var("var_mood", "Mood", "calm", ["calm", "angry"]),
		"var_rank": _enum_var("var_rank", "Rank", "private", ["private", "sergeant"]),
		"var_items": _array_var("var_items", "Items", ["map"]),
		"var_trust": _var("var_trust", "Trust", T.BOOLEAN, VariantScript.from_bool(true)),
	}

	var hero := _character(HERO, "Hero", "portraits/hero.png")
	hero.variables = {
		"Title": _var("var_title", "Title", T.STRING, VariantScript.from_string("the bold")),
		"Coins": _var("var_coins", "Coins", T.INTEGER, VariantScript.from_int(7)),
		"Inventory": _array_var("var_inventory", "Inventory", ["sword", "shield"]),
		"Reputation": _map_var("var_reputation", "Reputation", {
			"guards": VariantScript.from_int(3), "thieves": VariantScript.from_int(5)}),
	}
	var villain := _character(VILLAIN, "Villain", "")
	villain.variables = {"Coins": _var("var_coins", "Coins", T.INTEGER, VariantScript.from_int(1))}
	var newcomer := _character(NEWCOMER, "Newcomer", "")
	newcomer.variables = {"Title": _var("var_title", "Title", T.STRING, VariantScript.from_string("the new"))}
	project.characters = {HERO: hero, VILLAIN: villain, NEWCOMER: newcomer}

	_manager = ManagerScript.new()
	_manager.name = "StoryFlowRuntime"
	root.add_child(_manager)
	_manager.set_project(project)


func _character(path: String, name: String, image: String) -> CharacterScript:
	var c = CharacterScript.new()
	c.character_name = name
	c.image_key = image
	c.character_path = path
	return c


func _var(id: String, name: String, type: Types.VariableType, value) -> Dictionary:
	return {"id": id, "name": name, "type": type, "is_array": false, "value": value}


func _enum_var(id: String, name: String, value: String, options: Array) -> Dictionary:
	var v := _var(id, name, Types.VariableType.ENUM, VariantScript.from_enum(value))
	v["enum_values"] = options
	return v


func _array_var(id: String, name: String, values: Array) -> Dictionary:
	var elements: Array = []
	for value in values:
		elements.append(VariantScript.from_string(str(value)))
	var variant := VariantScript.new()
	variant.set_array(elements)
	variant.type = Types.VariableType.STRING
	var v := _var(id, name, Types.VariableType.STRING, variant)
	v["is_array"] = true
	return v


func _map_var(id: String, name: String, entries: Dictionary) -> Dictionary:
	var v := _var(id, name, Types.VariableType.MAP, VariantScript.from_map(entries))
	v["key_type"] = Types.VariableType.STRING
	v["value_type"] = Types.VariableType.INTEGER
	return v


func _write_slot(slot_name: String, doc: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var file := FileAccess.open(SAVE_DIR + slot_name + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify(doc, "\t"))
	file.close()
