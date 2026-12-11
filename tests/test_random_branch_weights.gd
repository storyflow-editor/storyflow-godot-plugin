extends SceneTree
## Random Branch weights held to the StoryFlow Editor's own runtime.
##
##   W1  When every option weighs 0 the first option is taken, and one random draw is still spent,
##       so the draws after it come out as they do in the editor.
##   W2  A weight below 0 counts as 0.
##   W3  An option the author weighed 0 is never taken while another option weighs more.
##   W4  In a For Each body, all options weighing 0 and the first unconnected is a finished
##       iteration: the loop runs every entry and takes Completed.
##
## Weights are written inline, as the editor exports them, and go through the importer.

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")

## What the rollback stream holds after one draw from 1 (test_dialogue_rollback_safety's golden sequence).
const ONE_DRAW_FROM_ONE := 270369

var checks := 0
var failures := 0
var manager: Node


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)

	for rollback in [false, true]:
		var mode := "rollback on" if rollback else "rollback off"
		var picked := _pick([0, 0], rollback, 1)
		_expect("W1 %s: every option weighing 0 takes the first" % mode, picked.line, "left")
		if rollback:
			_expect("W1 rollback on: one random draw is spent", picked.rng, ONE_DRAW_FROM_ONE)
		picked = _pick([-3, -1], rollback, 1)
		_expect("W2 %s: weights below 0 count as 0 and the first is taken" % mode, picked.line, "left")
		if rollback:
			_expect("W2 rollback on: one random draw is spent", picked.rng, ONE_DRAW_FROM_ONE)
		var taken := []
		for rng_seed in range(1, 21):
			taken.append(_pick([0, 1], rollback, rng_seed).line)
		_expect("W3 %s: an option weighing 0 is never taken" % mode, taken.has("left"), false)
		_expect("W4 %s: all options weighing 0 in a For Each body, the first unconnected, finish the loop" % mode,
			_loop(rollback), {"line": "Done", "log": [1, 2]})

	print("Random Branch weights: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


## Start -> line A -> Random Branch(left, right weighing `weights`), left -> line left,
## right -> line right. Answer the line it lands on and the rollback stream after the draw.
func _pick(weights: Array, rollback: bool, rng_seed: int) -> Dictionary:
	var main := _script(
		[_line("A"), _branch(weights), _line("left"), _line("right")],
		[_flow("0", "", "A"), _flow("A", "", "branch"), _flow("branch", "left", "left"), _flow("branch", "right", "right")])
	var component = _start(main, rollback)
	if rollback:
		component._rollback.rng_state = rng_seed
	component.advance_dialogue()
	var dialogue = component.get_current_dialogue()
	var picked := {"line": dialogue.node_id if dialogue else "", "rng": component._rollback.rng_state if rollback else 0}
	_dispose(component)
	return picked


## Start -> For Each over (1, 2) -> Add To Array(Log, entry) -> Random Branch(left, right both
## weighing 0), left unconnected, right -> line Wrong; Completed -> line Done.
func _loop(rollback: bool) -> Dictionary:
	var main := _script(
		[_node("entries", "getIntArray", {"variable": "entries"}), _node("loop", "forEachIntLoop"),
			_node("logArray", "getIntArray", {"variable": "log", "isGlobal": true}), _node("log", "addToIntArray"),
			_branch([0, 0]), _line("Wrong"), _line("Done")],
		[_flow("0", "", "loop"), _data("entries", "integer-array-", "loop", "integer-array-array"),
			_flow("loop", "loopBody", "log"), _data("logArray", "integer-array-", "log", "integer-array-2"),
			_data("loop", "integer-element", "log", "integer-3"), _flow("log", "1", "branch"),
			_flow("branch", "right", "Wrong"), _flow("loop", "completed", "Done")])
	var component = _start(main, rollback)
	var dialogue = component.get_current_dialogue()
	var logged := []
	for element in manager.get_global_variables()["log"].value.get_array():
		logged.append(element.get_int())
	var ended := {"line": dialogue.node_id if dialogue else "", "log": logged}
	_dispose(component)
	return ended


func _start(main: Dictionary, rollback: bool):
	var project = Importer.new().import_project_from_json(JSON.parse_string(JSON.stringify({
		"version": "1.0", "startupScript": "main.json", "scripts": {"main.json": main},
		"metadata": {"dialogueRollback": {"version": 1, "enabled": rollback, "historyLimit": 100}},
		"globalVariables": {"log": {"id": "log", "name": "log", "type": "integer", "value": [], "isArray": true}}})))
	manager.set_project(project)
	var component = Component.new()
	component.trace_enabled = false
	root.add_child(component)
	component.start_dialogue_with_script(project.startup_script)
	return component


func _dispose(component) -> void:
	component.stop_dialogue()
	root.remove_child(component)
	component.free()


# =============================================================================
# The exported JSON dialect
# =============================================================================

func _script(nodes: Array, connections: Array) -> Dictionary:
	var by_id := {"0": {"type": "start", "id": "0"}}
	for node in nodes:
		by_id[node.id] = node
	return {"startNode": "0", "nodes": by_id, "connections": connections, "variables": {
		"entries": {"id": "entries", "name": "entries", "type": "integer", "value": [1, 2], "isArray": true}}}


## A Random Branch with the options left and right weighing `weights`.
func _branch(weights: Array) -> Dictionary:
	return _node("branch", "randomBranch", {"options": [{"id": "left", "weight": weights[0]}, {"id": "right", "weight": weights[1]}]})


func _node(id: String, type: String, fields: Dictionary = {}) -> Dictionary:
	var node := {"type": type, "id": id}
	node.merge(fields)
	return node


func _line(id: String) -> Dictionary:
	return _node(id, "dialogue", {"text": id, "choices": []})


## A flow edge out of the output `output` ("" for Start and a line's own output).
func _flow(source: String, output: String, target: String) -> Dictionary:
	return _data(source, output, target, "0")


func _data(source: String, output: String, target: String, input: String) -> Dictionary:
	return {"id": "%s-%s-%s-%s" % [source, output, target, input], "source": source, "target": target,
		"sourceHandle": "source-%s-%s" % [source, output], "targetHandle": "target-%s-%s" % [target, input]}
