extends SceneTree
## Run Flow depth held to the StoryFlow Editor's own runtime: a line restarts the count.
##
## Every Run Flow pushes a flow frame and only an End pops one. Run Flow is a jump, so a story that
## loops back through it (a menu's Back to Start, a shop that reopens) never reaches an End, and the
## frames piled up until the 50-frame limit, which is meant for loops with no pause, stopped the
## game with "Too many nested flows". A line is a pause, so showing one empties the flow stack.
##
##   F1 A Run Flow loop back to Start through a line runs 60 laps with no error.
##   F2 A loop back into a flow of the script, a shop that reopens, runs 60 rounds with no error.
##   F3 A Run Flow loop with no line in it still stops at the limit with the error. Before the story's
##      first line nothing can be shown after it, so the dialogue ends.
##   F4 An exit flow reached after a line in a called script still leaves through the caller's exit.
##   F5 A walk that runs out of connections inside a flow shows its line again, and that showing
##      restarts the count too. The editor's runtime shows nothing at such a dead end, so there the
##      walk's frames stay.
##
## Graphs are written in the exported JSON dialect and go through the importer.

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")

const TOO_DEEP := "Too many nested flows - possible infinite loop"

var checks := 0
var failures := 0
var manager: Node
var errors: Array = []


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	for rollback in [false, true]:
		_test_loop_back_to_start(rollback)
		_test_shop_that_reopens(rollback)
		_test_dead_end_inside_a_flow(rollback)
	_test_loop_with_no_line()
	_test_exit_flow_after_a_line()
	print("Run Flow depth: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


func _mode(rollback: bool) -> String:
	return "rollback on" if rollback else "rollback off"


# =============================================================================
# F1, F2. Loops through a line
# =============================================================================

## main: Menu (Again) -> Run Flow(Start).
func _test_loop_back_to_start(rollback: bool) -> void:
	var main := _script(
		[_line("Menu", ["again"]), _node("back", "runFlow", {"flowId": "start"})],
		[_flow("0", "", "Menu"), _flow("Menu", "again", "back")])
	var component = _start({"main.json": main}, rollback)
	for lap in 60:
		component.select_option("again")
	_expect("F1 %s: 60 laps back to Start through a line raise no error and end on the line" % _mode(rollback),
		[errors, _line_id(component), component.is_waiting_for_input(), _depth(component)], [[], "Menu", true, 0])
	if rollback:
		# Back restores the line before the last lap, whose depth started over at that line too.
		var result: Dictionary = component.go_back()
		_expect("F1 rollback on: Back from the line returns to the line, with the depth started over",
			[result.get("ok", false), _line_id(component), _depth(component)], [true, "Menu", 0])
		component.select_option("again")
		_expect("F1 rollback on: and the lap after Back starts over at the line as well",
			[errors, _line_id(component), _depth(component)], [[], "Menu", 0])
	_dispose(component)


## main: Run Flow(Shop) -> Shop entry -> Shop (Buy) -> Set Int(Bought = Bought + 1) -> Run Flow(Shop).
func _test_shop_that_reopens(rollback: bool) -> void:
	var main := _script(
		[_node("open", "runFlow", {"flowId": "shop"}), _node("entry", "entryFlow", {"flowId": "shop"}), _line("Shop", ["buy"]),
			_node("bought", "getInt", {"variable": "bought"}), _node("plus", "plus", {"value2": 1}),
			_node("count", "setInt", {"variable": "bought"}), _node("reopen", "runFlow", {"flowId": "shop"})],
		[_flow("0", "", "open"), _flow("entry", "", "Shop"), _flow("Shop", "buy", "count"), _flow("count", "1", "reopen"),
			_data("bought", "integer-", "plus", "integer-1"), _data("plus", "integer-", "count", "integer-2")],
		[_variable("bought", "integer", 0)])
	main["flows"] = [{"id": "shop", "name": "Shop"}]
	var component = _start({"main.json": main}, rollback)
	for sale in 60:
		component.select_option("buy")
	_expect("F2 %s: a shop that reopens through its own flow sells 60 times with no error" % _mode(rollback),
		[errors, _line_id(component), _local(component, "bought"), _depth(component)], [[], "Shop", 60, 0])
	_dispose(component)


# =============================================================================
# F3. A loop with no line in it
# =============================================================================

## main: Run Flow(Spin) -> Spin entry -> Run Flow(Spin), entered at Start and from a line.
func _test_loop_with_no_line() -> void:
	var spin_nodes := [_node("entry", "entryFlow", {"flowId": "spin"}), _node("again", "runFlow", {"flowId": "spin"})]
	var spin_edges := [_flow("entry", "", "again")]
	var main := _script(spin_nodes + [_node("go", "runFlow", {"flowId": "spin"})], spin_edges + [_flow("0", "", "go")])
	main["flows"] = [{"id": "spin", "name": "Spin"}]
	var component = _start({"main.json": main})
	_expect("F3 a Run Flow loop with no line, entered at Start, stops at the limit with the error, which ends the dialogue",
		[errors, component.is_dialogue_active()], [[TOO_DEEP], false])
	_dispose(component)

	# main: A (Go) -> Run Flow(Spin). Each choice runs the loop to the limit again, and the line,
	# shown again at the dead end, starts the count over.
	main = _script(spin_nodes + [_line("A", ["go"]), _node("go", "runFlow", {"flowId": "spin"})],
		spin_edges + [_flow("0", "", "A"), _flow("A", "go", "go")])
	main["flows"] = [{"id": "spin", "name": "Spin"}]
	component = _start({"main.json": main})
	var steps := []
	for choice in 2:
		component.select_option("go")
		steps.append([errors.size(), _line_id(component), component.is_waiting_for_input(), _depth(component)])
	_expect("F3 the same loop entered from a line stops at the limit on every choice and keeps the line",
		[steps, errors], [[[1, "A", true, 0], [2, "A", true, 0]], [TOO_DEEP, TOO_DEEP]])
	_dispose(component)


# =============================================================================
# F4. Exit flows
# =============================================================================

## main: Run Script(sub), its exit Quit -> line Quit, its output -> line Normal.
## sub: Inside (Leave) -> Run Flow(Quit), an exit flow.
func _test_exit_flow_after_a_line() -> void:
	var sub := _script(
		[_line("Inside", ["leave"]), _node("quit", "runFlow", {"flowId": "quit"})],
		[_flow("0", "", "Inside"), _flow("Inside", "leave", "quit")])
	sub["flows"] = [{"id": "quit", "name": "Quit", "isExit": true}]
	var main := _script(
		[_node("call", "runScript", {"script": "sub.json"}), _line("Quit"), _line("Normal")],
		[_flow("0", "", "call"), _flow("call", "exit-quit", "Quit"), _flow("call", "output", "Normal")])
	var component = _start({"main.json": main, "sub.json": sub})
	var inside := [_line_id(component), component._context.call_stack.size()]
	component.select_option("leave")
	_expect("F4 an exit flow reached after a line in a called script leaves through the caller's exit",
		[inside, _line_id(component), component._context.call_stack.size(), _depth(component), errors], [["Inside", 1], "Quit", 0, 0, []])
	_dispose(component)


# =============================================================================
# F5. A dead end inside a flow
# =============================================================================

## main: A (Go) -> Run Flow(Side) -> Side entry -> Set Int(Count = Count + 1), with nothing after it.
func _test_dead_end_inside_a_flow(rollback: bool) -> void:
	var main := _script(
		[_line("A", ["go"]), _node("side", "runFlow", {"flowId": "side"}), _node("entry", "entryFlow", {"flowId": "side"}),
			_node("count", "getInt", {"variable": "count"}), _node("plus", "plus", {"value2": 1}), _node("bump", "setInt", {"variable": "count"})],
		[_flow("0", "", "A"), _flow("A", "go", "side"), _flow("entry", "", "bump"),
			_data("count", "integer-", "plus", "integer-1"), _data("plus", "integer-", "bump", "integer-2")],
		[_variable("count", "integer", 0)])
	main["flows"] = [{"id": "side", "name": "Side"}]
	var component = _start({"main.json": main}, rollback)
	for choice in 60:
		component.select_option("go")
	_expect("F5 %s: 60 walks that run out of connections inside a flow keep the line with no error" % _mode(rollback),
		[errors, _line_id(component), component.is_waiting_for_input(), _local(component, "count"), _depth(component)], [[], "A", true, 60, 0])
	_dispose(component)


# =============================================================================
# The exported JSON dialect and the harness
# =============================================================================

func _script(nodes: Array, connections: Array, variables: Array = []) -> Dictionary:
	var by_id := {"0": {"type": "start", "id": "0"}}
	for node in nodes:
		by_id[node.id] = node
	var declared := {}
	for variable in variables:
		declared[variable.id] = variable
	return {"startNode": "0", "nodes": by_id, "connections": connections, "variables": declared}


func _node(id: String, type: String, fields: Dictionary = {}) -> Dictionary:
	var node := {"type": type, "id": id}
	node.merge(fields)
	return node


func _line(id: String, options: Array = []) -> Dictionary:
	var choices := []
	for option in options:
		choices.append({"id": option, "text": option})
	return _node(id, "dialogue", {"text": id, "choices": choices})


func _variable(id: String, type: String, value) -> Dictionary:
	return {"id": id, "name": id, "type": type, "value": value}


func _flow(source: String, output: String, target: String) -> Dictionary:
	return _data(source, output, target, "0")


func _data(source: String, output: String, target: String, input: String) -> Dictionary:
	return {"id": "%s-%s-%s-%s" % [source, output, target, input], "source": source, "target": target,
		"sourceHandle": "source-%s-%s" % [source, output], "targetHandle": "target-%s-%s" % [target, input]}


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
	return dialogue.node_id if dialogue and dialogue.is_valid else ""


func _depth(component) -> int:
	return component._context.flow_call_stack.size()


func _local(component, id: String) -> int:
	return component._context.local_variables[id].value.get_int()
