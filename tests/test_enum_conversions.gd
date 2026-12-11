extends SceneTree
## Headless tests for the intToEnum / stringToEnum conversion nodes.
##
## Covers three bugs:
##   1. The importer's _parse_node_data() whitelist dropped "enumValues",
##      so node-level enum value lists never survived import.
##   2. Enum inputs are pulled through evaluate_string_from_node(), which had
##      no INT_TO_ENUM / STRING_TO_ENUM arms, so the conversions always
##      produced "" (the dedicated evaluate_enum_from_node() had no callers).
##      Editor exports also carry no data on conversion nodes at all - the
##      enum values must be resolved from the downstream node, matching the
##      HTML runtime.
##   3. An unwired input gave the first value, or mapped a value carried on
##      the node. The HTML runtime reads only the wire: unwired is "".
##
## Run from the repository root (import first to build the class cache):
##   godot --headless --import
##   godot --headless --script res://tests/test_enum_conversions.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const ImporterScript := preload("res://addons/storyflow/editor/storyflow_importer.gd")
const ManagerScript := preload("res://addons/storyflow/core/storyflow_manager.gd")

const ENUM_VALUES := ["apple", "banana", "cherry"]

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	await process_frame

	_run_import_tests()
	_run_runtime_tests()

	if _failures == 0:
		print("ALL %d CHECKS PASSED" % _checks)
	else:
		print("%d OF %d CHECKS FAILED" % [_failures, _checks])
	quit(1 if _failures > 0 else 0)


# =============================================================================
# Import Tests (whitelist)
# =============================================================================

func _run_import_tests() -> void:
	var json := _build_script_json(
		{"type": "intToEnum", "data": {"value": 2, "enumValues": ENUM_VALUES}},
		{"id": "var1", "name": "result", "type": "enum", "value": ""}
	)
	# Variable-backed enum nodes carry a denormalized copy of the variable's
	# values in their data in the editor's .sfe format - cover that shape too.
	json["nodes"]["1"]["data"]["enumValues"] = ENUM_VALUES

	var importer := ImporterScript.new()
	var sf_script: StoryFlowScript = importer.import_script(_json_round_trip(json))
	_check("import: script parsed", sf_script != null)
	if sf_script == null:
		return

	var conv_data: Dictionary = sf_script.get_node("2").get("data", {})
	_check("import: intToEnum node keeps enumValues",
		conv_data.get("enumValues", []) == ENUM_VALUES)

	var set_data: Dictionary = sf_script.get_node("1").get("data", {})
	_check("import: setEnum node keeps enumValues",
		set_data.get("enumValues", []) == ENUM_VALUES)


# =============================================================================
# Runtime Tests (end-to-end: import -> run graph -> setEnum result)
# =============================================================================

func _run_runtime_tests() -> void:
	var bare_var := {"id": "var1", "name": "result", "type": "enum", "value": ""}
	var var_with_values := {
		"id": "var1", "name": "result", "type": "enum",
		"value": "apple", "enumValues": ENUM_VALUES,
	}

	# enumValues stored on the conversion node itself (hand-authored JSON).
	_run_case("intToEnum, own enumValues, index 2",
		_build_script_json({"type": "intToEnum", "data": {"enumValues": ENUM_VALUES}}, bare_var, {"type": "integer", "value": 2}),
		"cherry")

	# Editor exports write conversion nodes with no data - the values come
	# from the variable of the downstream setEnum node (HTML runtime parity).
	_run_case("intToEnum, downstream variable enumValues, index 1",
		_build_script_json({"type": "intToEnum"}, var_with_values, {"type": "integer", "value": 1}),
		"banana")

	# Out-of-range indexes clamp into the list.
	_run_case("intToEnum, index clamped",
		_build_script_json({"type": "intToEnum", "data": {"enumValues": ENUM_VALUES}}, bare_var, {"type": "integer", "value": 99}),
		"cherry")
	_run_case("intToEnum, negative index clamped",
		_build_script_json({"type": "intToEnum", "data": {"enumValues": ENUM_VALUES}}, bare_var, {"type": "integer", "value": -5}),
		"apple")

	# stringToEnum passes a matching value through.
	_run_case("stringToEnum, matching value",
		_build_script_json({"type": "stringToEnum", "data": {"enumValues": ENUM_VALUES}}, bare_var, {"type": "string", "value": "banana"}),
		"banana")

	# stringToEnum falls back to the first value when nothing matches.
	_run_case("stringToEnum, no match falls back to first",
		_build_script_json({"type": "stringToEnum", "data": {"enumValues": ENUM_VALUES}}, bare_var, {"type": "string", "value": "durian"}),
		"apple")

	# Unwired, both give "" - as exported with no data, and with a value carried
	# on the node that the HTML runtime never reads.
	_run_case("intToEnum, unwired",
		_build_script_json({"type": "intToEnum"}, var_with_values), "")
	_run_case("intToEnum, unwired with a value on the node",
		_build_script_json({"type": "intToEnum", "data": {"value": 2, "enumValues": ENUM_VALUES}}, var_with_values), "")
	_run_case("stringToEnum, unwired",
		_build_script_json({"type": "stringToEnum"}, var_with_values), "")
	_run_case("stringToEnum, unwired with a value on the node",
		_build_script_json({"type": "stringToEnum", "data": {"value": "banana", "enumValues": ENUM_VALUES}}, var_with_values), "")

	# Wired, with no list to map into, both give "".
	_run_case("intToEnum, wired with no list",
		_build_script_json({"type": "intToEnum"}, bare_var, {"type": "integer", "value": 1}), "")
	_run_case("stringToEnum, wired with no list",
		_build_script_json({"type": "stringToEnum"}, bare_var, {"type": "string", "value": "banana"}), "")


## Import the script JSON, run the graph start -> setEnum -> end, and assert
## the value the setEnum node stored into the "result" variable.
func _run_case(case_name: String, script_json: Dictionary, expected: String) -> void:
	var importer := ImporterScript.new()
	var sf_script: StoryFlowScript = importer.import_script(_json_round_trip(script_json))
	_check("%s: script imported" % case_name, sf_script != null)
	if sf_script == null:
		return
	sf_script.script_path = "test"

	var project := StoryFlowProject.new()
	project.scripts["test"] = sf_script

	var mgr: Node = root.get_node_or_null("StoryFlowRuntime")
	if mgr == null:
		mgr = ManagerScript.new()
		mgr.name = "StoryFlowRuntime"
		root.add_child(mgr)
	mgr.set_project(project)

	var component := StoryFlowComponent.new()
	component.trace_enabled = false
	root.add_child(component)

	var captured: Array = []
	component.variable_changed.connect(func(info: StoryFlowVariableChangeInfo) -> void:
		if info.name == "result":
			captured.append(info.value.get_string() if info.value else "")
	)

	component.start_dialogue_with_script("test")

	var got: String = captured.back() if captured.size() > 0 else "<no variable_changed>"
	_check("%s: expected \"%s\", got \"%s\"" % [case_name, expected, got], got == expected)

	root.remove_child(component)
	component.free()


# =============================================================================
# Helpers
# =============================================================================

## Minimal script graph: start(0) -> setEnum(1) -> end(3), with the conversion
## node (2) wired into the setEnum's enum input. With an [param input]
## ({ "type": "integer" | "string", "value" }), a Get of variable var2 holding
## that value (4) is wired into the conversion node's input; without one the
## input stays unwired.
func _build_script_json(conversion_node: Dictionary, variable: Dictionary, input: Dictionary = {}) -> Dictionary:
	var script_json := {
		"nodes": {
			"0": {"type": "start"},
			"1": {"type": "setEnum", "data": {"variable": "var1", "isGlobal": false}},
			"2": conversion_node,
			"3": {"type": "end"},
		},
		"connections": [
			{"id": "c1", "source": "0", "target": "1", "sourceHandle": "source-0-", "targetHandle": "target-1-"},
			{"id": "c2", "source": "2", "target": "1", "sourceHandle": "source-2-enum-2", "targetHandle": "target-1-enum-1"},
			{"id": "c3", "source": "1", "target": "3", "sourceHandle": "source-1-1", "targetHandle": "target-3-"},
		],
		"variables": {"var1": variable},
	}
	if not input.is_empty():
		var type: String = input["type"]
		script_json["nodes"]["4"] = {"type": "getInt" if type == "integer" else "getString", "data": {"variable": "var2", "isGlobal": false}}
		script_json["connections"].append({"id": "c4", "source": "4", "target": "2",
			"sourceHandle": "source-4-%s-" % type, "targetHandle": "target-2-%s-" % type})
		script_json["variables"]["var2"] = {"id": "var2", "name": "input", "type": type, "value": input["value"]}
	return script_json


## Serialize and reparse so fixtures arrive exactly as real JSON files do
## (string keys, numbers as floats, no GDScript-only types).
func _json_round_trip(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


func _check(label: String, ok: bool) -> void:
	_checks += 1
	if ok:
		print("  PASS: %s" % label)
	else:
		_failures += 1
		printerr("  FAIL: %s" % label)
