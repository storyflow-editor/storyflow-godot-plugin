extends SceneTree
## Float to Int held to the StoryFlow Editor's own runtime, which rounds with Math.round: to the
## nearest integer, with an exact half toward positive infinity (2.5 is 3, -2.5 is -2). Godot's
## roundi takes a half away from zero instead, and floori drops the fraction. An unwired input
## gives 0, whatever value the node carries.
##
## Graphs are written in the exported JSON dialect and go through the importer as parsed values,
## never re-serialized here: Godot 4.3's JSON.stringify writes 0.49999999999999994 as 0.5 even at
## full precision, while its parser reads the editor's text for that value exactly.

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")

var checks := 0
var failures := 0
var manager: Node


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	for case in [["2.5", 2.5, 3], ["-2.5", -2.5, -2], ["-2.6", -2.6, -3], ["2.4999", 2.4999, 2], ["2.6", 2.6, 3],
			["0.5", 0.5, 1], ["-0.5", -0.5, 0], ["-0.4", -0.4, 0], ["1.5", 1.5, 2], ["-1.5", -1.5, -1], ["3", 3.0, 3],
			["-3", -3.0, -3], ["0.49999999999999994", 0.49999999999999994, 0]]:
		_expect("%s converts to %d" % [case[0], case[2]], _converted(case[1], true), case[2])
	_expect("an unwired input converts to 0, not the value the node carries", _converted(2.7, false), 0)
	print("Float to Int: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


## main: Start -> Set Int(Result = Float To Int(Get Float(Input = value))) -> line Done. Unwired,
## the Float To Int carries `value` itself and nothing feeds it.
func _converted(value: float, wired: bool) -> int:
	var nodes := [_node("convert", "floatToInt", {} if wired else {"value": value}),
		_node("set", "setInt", {"variable": "result"}), _node("Done", "dialogue", {"text": "Done", "choices": []})]
	var edges := [_flow("0", "", "set"), _data("convert", "integer-", "set", "integer-2"), _flow("set", "1", "Done")]
	if wired:
		nodes.append(_node("input", "getFloat", {"variable": "input"}))
		edges.append(_data("input", "float-", "convert", "float-"))
	var by_id := {"0": {"type": "start", "id": "0"}}
	for node in nodes:
		by_id[node.id] = node
	var main := {"startNode": "0", "nodes": by_id, "connections": edges, "variables": {
		"input": {"id": "input", "name": "input", "type": "float", "value": value},
		"result": {"id": "result", "name": "result", "type": "integer", "value": -99}}}
	var payload := {"version": "1.0", "startupScript": "main.json", "scripts": {"main.json": main}}
	var project = Importer.new().import_project_from_json(payload)
	manager.set_project(project)
	var component = Component.new()
	component.trace_enabled = false
	root.add_child(component)
	component.start_dialogue_with_script(project.startup_script)
	var dialogue = component.get_current_dialogue()
	var result: int = component._context.local_variables["result"].value.get_int() if dialogue and dialogue.node_id == "Done" else -999
	component.stop_dialogue()
	root.remove_child(component)
	component.free()
	return result


func _node(id: String, type: String, fields: Dictionary = {}) -> Dictionary:
	var node := {"type": type, "id": id}
	node.merge(fields)
	return node


func _flow(source: String, output: String, target: String) -> Dictionary:
	return _data(source, output, target, "0")


func _data(source: String, output: String, target: String, input: String) -> Dictionary:
	return {"id": "%s-%s-%s-%s" % [source, output, target, input], "source": source, "target": target,
		"sourceHandle": "source-%s-%s" % [source, output], "targetHandle": "target-%s-%s" % [target, input]}
