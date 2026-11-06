extends SceneTree
## A walk that never reaches a line stops at the processing guard, 1,000 nodes as in Unity and Unreal.
##
## The walk used to recurse: every node it moved on to was another few GDScript calls deep. Godot
## stops a script at about 2,000 nested calls, about 500 Set nodes in a row, and heavier nodes ran
## the native stack out at about the same depth, which ended the game process. So the guard could
## not reach 1,000. The walk is now a loop that takes each next node in turn, so its length costs
## no stack.
##
##   P0 The guard stops at 1,000 nodes, as in Unity and Unreal.
##   P1 A cycle of Set nodes with no line stops at the guard with the error and ends the dialogue.
##   P2 A cycle of heavier nodes, array and map writes, stops at the guard the same way.
##   P3 A cycle through a Run Script that returns stops at the guard the same way.
##   P4 A chain of Set nodes just under the guard still reaches its line.
##   P5 A chain of 600 array and map writes, past where the recursive walk crashed, reaches its line.
##
## Graphs are written in the exported JSON dialect and go through the importer. Run under
## tests/run_tests.ps1, which also fails on any SCRIPT ERROR, such as Godot's stack overflow.

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")

const TOO_DEEP := "Max processing depth exceeded (%d) - possible cyclic graph" % StoryFlowExecutionContext.MAX_PROCESSING_DEPTH

var checks := 0
var failures := 0
var manager: Node
var errors: Array = []


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	_expect("P0 the guard stops at 1,000 nodes, as in Unity and Unreal", StoryFlowExecutionContext.MAX_PROCESSING_DEPTH, 1000)
	for rollback in [false, true]:
		_test_cycle("P1", "of Set nodes", [_node("one", "setInt", {"variable": "count", "value": 1}),
			_node("two", "setBool", {"variable": "flag", "value": true})], rollback)
		_test_cycle("P2", "of array and map writes", [_node("one", "addToIntArray", {"variable": "numbers", "value": 1}),
			_node("two", "setMapValue", {"variable": "pairs", "keyType": "string", "valueType": "integer", "value1": "k", "value2": 1})], rollback)
		_test_run_script_cycle(rollback)
	_test_chain_under_the_guard()
	_test_long_chain_of_heavy_nodes()
	print("Processing depth: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


func _mode(rollback: bool) -> String:
	return "rollback on" if rollback else "rollback off"


# =============================================================================
# P1, P2. Cycles of nodes with no line
# =============================================================================

## main: line A, Go -> one -> two -> back to one.
func _test_cycle(id: String, kind: String, cycle: Array, rollback: bool) -> void:
	var main := _script([_line("A", ["go"])] + cycle,
		[_flow("0", "", "A"), _flow("A", "go", "one"), _flow("one", "1", "two"), _flow("two", "1", "one")])
	var component = _start({"main.json": main}, rollback)
	component.select_option("go")
	_expect("%s %s: a cycle %s with no line stops at the guard with the error and ends the dialogue" % [id, _mode(rollback), kind],
		[errors, component.is_dialogue_active(), manager.is_dialogue_active()], [[TOO_DEEP], false, false])
	_dispose(component)


# =============================================================================
# P3. A cycle through Run Script
# =============================================================================

## main: line A, Go -> Run Script(sub), its output back into the same Run Script. sub: Start -> End.
func _test_run_script_cycle(rollback: bool) -> void:
	var main := _script([_line("A", ["go"]), _node("call", "runScript", {"script": "sub.json"})],
		[_flow("0", "", "A"), _flow("A", "go", "call"), _flow("call", "output", "call")])
	var sub := _script([_node("done", "end")], [_flow("0", "", "done")])
	var component = _start({"main.json": main, "sub.json": sub}, rollback)
	component.select_option("go")
	_expect("P3 %s: a cycle through a Run Script that returns stops at the guard with the error and ends the dialogue" % _mode(rollback),
		[errors, component.is_dialogue_active(), manager.is_dialogue_active()], [[TOO_DEEP], false, false])
	_dispose(component)


# =============================================================================
# P4. A long chain under the guard
# =============================================================================

## main: line A, Go -> Set Int x (guard - 10) -> line Done.
func _test_chain_under_the_guard() -> void:
	var length: int = StoryFlowExecutionContext.MAX_PROCESSING_DEPTH - 10
	var nodes := [_line("A", ["go"]), _line("Done", [])]
	var connections := [_flow("0", "", "A"), _flow("A", "go", "n0")]
	for i in length:
		nodes.append(_node("n%d" % i, "setInt", {"variable": "count", "value": i}))
		connections.append(_flow("n%d" % i, "1", "n%d" % (i + 1) if i + 1 < length else "Done"))
	var component = _start({"main.json": _script(nodes, connections)})
	component.select_option("go")
	_expect("P4 a chain of %d Set nodes reaches its line" % length, [_line_id(component), errors], ["Done", []])
	_dispose(component)


# =============================================================================
# P5. A long chain of heavy nodes
# =============================================================================

## main: line A, Go -> 600 nodes alternating Add To Int Array(Numbers, 1) and Set Map Value(Pairs) -> line Done.
func _test_long_chain_of_heavy_nodes() -> void:
	var length := 600
	var nodes := [_line("A", ["go"]), _line("Done", [])]
	var connections := [_flow("0", "", "A"), _flow("A", "go", "n0")]
	for i in length:
		if i % 2 == 0:
			nodes.append(_node("n%d" % i, "addToIntArray", {"variable": "numbers", "value": 1}))
		else:
			nodes.append(_node("n%d" % i, "setMapValue", {"variable": "pairs", "keyType": "string", "valueType": "integer", "value1": "k", "value2": i}))
		connections.append(_flow("n%d" % i, "1", "n%d" % (i + 1) if i + 1 < length else "Done"))
	var component = _start({"main.json": _script(nodes, connections)})
	component.select_option("go")
	_expect("P5 a chain of %d array and map writes reaches its line" % length, [_line_id(component), errors], ["Done", []])
	_dispose(component)


# =============================================================================
# Helpers
# =============================================================================

func _script(nodes: Array, connections: Array) -> Dictionary:
	var by_id := {"0": {"type": "start", "id": "0"}}
	for node in nodes:
		by_id[node.id] = node
	var declared := {}
	for variable in [_variable("count", "integer", 0), _variable("flag", "boolean", false),
			_variable("numbers", "integer", [], {"isArray": true}), _variable("pairs", "map", [], {"keyType": "string", "valueType": "integer"})]:
		declared[variable.id] = variable
	return {"startNode": "0", "nodes": by_id, "connections": connections, "variables": declared}


func _node(id: String, type: String, fields: Dictionary = {}) -> Dictionary:
	var node := {"type": type, "id": id}
	node.merge(fields)
	return node


func _line(id: String, choices: Array) -> Dictionary:
	var options := []
	for choice in choices:
		options.append({"id": choice, "text": choice})
	return _node(id, "dialogue", {"text": id, "choices": options})


func _variable(id: String, type: String, value, extra: Dictionary = {}) -> Dictionary:
	var variable := {"id": id, "name": id, "type": type, "value": value}
	variable.merge(extra)
	return variable


func _flow(source: String, output: String, target: String) -> Dictionary:
	return {"id": "%s-%s-%s-0" % [source, output, target], "source": source, "target": target,
		"sourceHandle": "source-%s-%s" % [source, output], "targetHandle": "target-%s-0" % target}


func _start(scripts: Dictionary, rollback: bool = false):
	var project = Importer.new().import_project_from_json({
		"version": "1.0", "startupScript": "main.json",
		"metadata": {"dialogueRollback": {"version": 1, "enabled": rollback, "historyLimit": 100}},
		"scripts": scripts})
	manager.set_project(project)
	var component = Component.new()
	component.trace_enabled = false
	root.add_child(component)
	errors = []
	component.error_occurred.connect(func(message): errors.append(message))
	component.start_dialogue_with_script(project.startup_script)
	return component


func _dispose(component) -> void:
	component.stop_dialogue()
	root.remove_child(component)
	component.free()


func _line_id(component) -> String:
	var dialogue = component.get_current_dialogue()
	return dialogue.node_id if dialogue else ""
