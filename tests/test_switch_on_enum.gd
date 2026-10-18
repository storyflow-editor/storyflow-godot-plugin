extends SceneTree
## Switch on Enum (switchOnEnum) held to the StoryFlow Editor's own runtime.
##
##   E1  With no output connected for its variable's value the walk stops on the node, and the
##       editor warns that it found no output for the value. So does this plugin.
##   E2  At the end of a For Each body the same unconnected output is a finished iteration: the
##       loop goes on to Completed and nothing is warned.
##   E3  A value whose output is connected leaves through it without a warning.
##
## A SceneTree script cannot read its own warnings, so after checking where each walk ends here,
## the same stories run again in a child Godot started from this file and the checks read what
## it printed.
##
## Graphs are written in the exported JSON dialect and go through the importer.

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")

## The argument that makes this file the child run, and what that run prints when it is done.
const CHILD_RUN := "--switch-on-enum-stories"
const CHILD_DONE := "Switch On Enum stories ran"

var checks := 0
var failures := 0
var manager: Node


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	if CHILD_RUN in OS.get_cmdline_user_args():
		_run_stories()
		print(CHILD_DONE)
		quit(0)
		return

	var ended := _run_stories()
	_expect("E1 a value with nothing connected stops the walk on the Switch", ended.outside, {"line": "", "node": "outside", "log": []})
	_expect("E2 in a For Each body the loop finishes every entry and takes Completed", ended.inside, {"line": "Done", "node": "Done", "log": [1, 2]})
	_expect("E3 a value with its output connected leaves through it", ended.routed, {"line": "Happy", "node": "Happy", "log": []})

	var output := []
	var code := OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--quit-after", "600",
		"--path", ProjectSettings.globalize_path("res://"), "--script", get_script().resource_path, "--", CHILD_RUN]), output, true)
	var printed := "\n".join(output)
	_expect("the child run finished", [code, printed.contains(CHILD_DONE)], [0, true])
	_expect("E1 the stop warns that no output is connected for the value",
		printed.contains("StoryFlow: switchOnEnum node outside has no output connected for enum value 'Sad'"), true)
	_expect("E2 the finished iteration warns nothing", printed.contains("switchOnEnum node inside"), false)
	_expect("E3 the connected output warns nothing", printed.contains("switchOnEnum node routed"), false)
	if failures:
		print("Child run output:\n" + printed)
	print("Switch On Enum: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


# =============================================================================
# Stories
# =============================================================================

## Run the three stories and answer where each walk ended.
func _run_stories() -> Dictionary:
	# outside: Start -> Switch On Enum(Mood = Sad), only Happy connected.
	var outside := _script([_switch("outside"), _line("Happy")], [_flow("0", "", "outside"), _flow("outside", "Happy", "Happy")])
	# inside: For Each over (1, 2) -> Add To Array(Log, entry) -> Switch On Enum(Mood = Sad) with
	# only Happy connected, Completed -> line Done.
	var inside := _script(
		[_node("entries", "getIntArray", {"variable": "entries"}), _node("loop", "forEachIntLoop"),
			_node("logArray", "getIntArray", {"variable": "log", "isGlobal": true}), _node("log", "addToIntArray"),
			_switch("inside"), _line("Happy"), _line("Done")],
		[_flow("0", "", "loop"), _data("entries", "integer-array-", "loop", "integer-array-array"),
			_flow("loop", "loopBody", "log"), _data("logArray", "integer-array-", "log", "integer-array-2"),
			_data("loop", "integer-element", "log", "integer-3"), _flow("log", "1", "inside"),
			_flow("inside", "Happy", "Happy"), _flow("loop", "completed", "Done")])
	# routed: Start -> Switch On Enum(Mood = Happy) -> line Happy.
	var routed := _script([_switch("routed"), _line("Happy")], [_flow("0", "", "routed"), _flow("routed", "Happy", "Happy")], "Happy")
	return {"outside": _walk(outside), "inside": _walk(inside), "routed": _walk(routed)}


## A Switch On Enum over the local enum variable Mood (Happy, Sad).
func _switch(id: String) -> Dictionary:
	return _node(id, "switchOnEnum", {"variable": "mood", "enumValues": ["Happy", "Sad"]})


## Import and start `main`, then answer the line on screen, the node the walk stands on and the
## global Log.
func _walk(main: Dictionary) -> Dictionary:
	var project = Importer.new().import_project_from_json(JSON.parse_string(JSON.stringify({
		"version": "1.0", "startupScript": "main.json", "scripts": {"main.json": main},
		"globalVariables": {"log": {"id": "log", "name": "log", "type": "integer", "value": [], "isArray": true}}})))
	manager.set_project(project)
	var component = Component.new()
	component.trace_enabled = false
	root.add_child(component)
	component.start_dialogue_with_script(project.startup_script)
	var dialogue = component.get_current_dialogue()
	var logged := []
	for element in manager.get_global_variables()["log"].value.get_array():
		logged.append(element.get_int())
	var ended := {"line": dialogue.node_id if dialogue else "", "node": component._context.current_node_id, "log": logged}
	component.stop_dialogue()
	root.remove_child(component)
	component.free()
	return ended


# =============================================================================
# The exported JSON dialect
# =============================================================================

## A script with the local enum Mood holding `mood` and the local integer array Entries (1, 2).
func _script(nodes: Array, connections: Array, mood: String = "Sad") -> Dictionary:
	var by_id := {"0": {"type": "start", "id": "0"}}
	for node in nodes:
		by_id[node.id] = node
	return {"startNode": "0", "nodes": by_id, "connections": connections, "variables": {
		"mood": {"id": "mood", "name": "mood", "type": "enum", "value": mood, "enumValues": ["Happy", "Sad"]},
		"entries": {"id": "entries", "name": "entries", "type": "integer", "value": [1, 2], "isArray": true}}}


func _node(id: String, type: String, fields: Dictionary = {}) -> Dictionary:
	var node := {"type": type, "id": id}
	node.merge(fields)
	return node


func _line(id: String) -> Dictionary:
	return _node(id, "dialogue", {"text": id, "choices": []})


## A flow edge out of the output `output` ("" for Start).
func _flow(source: String, output: String, target: String) -> Dictionary:
	return _data(source, output, target, "0")


func _data(source: String, output: String, target: String, input: String) -> Dictionary:
	return {"id": "%s-%s-%s-%s" % [source, output, target, input], "source": source, "target": target,
		"sourceHandle": "source-%s-%s" % [source, output], "targetHandle": "target-%s-%s" % [target, input]}
