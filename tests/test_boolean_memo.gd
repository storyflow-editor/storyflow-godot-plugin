extends SceneTree
## Boolean reads after a write in the same pass, held to the StoryFlow Editor's own runtime.
##
## The plugin memoizes each boolean it computes on the node that computed it, where the editor
## reads every boolean afresh. A write that leaves those memos standing hands its old answer to
## every later read in the pass.
##
##   M1  A Set Bool reading a boolean that a write in the same pass changed gets the new answer:
##       a Get Bool after a Set Bool (local and global), a Greater Than after a Set Int, an Array
##       Contains after a Remove From Array, a Not over Has Map Key after a Set Map Value, an And
##       after a Set Character Var and an Array Contains over a character's array after a Remove
##       From Array of it.
##   M2  A Branch on an And, an Or, an Equal or a Not Bool after such a write takes the branch the
##       new answer picks.
##   M3  The chain walk run before a Branch or an option condition refreshes an And, an Or and an
##       Equal Bool node itself, as it does a Not and every other boolean, not only their inputs.
##   M4  The same holds for writes and resets a game makes in the middle of a pass, here from a
##       background image change: through the component or the manager, to variables or characters.
##   M5  A For Each Bool element answers its own value on every iteration wherever a boolean is
##       read: a Branch on it or on a Not, an And or an Or over it, and an option condition on it
##       or on a Not over it, with or without a write earlier in the body.
##   M6  Each boolean output of a node answers its own value, however the reads interleave: a Run
##       Script's two outputs read in either order and through an And over both, and a Get Map
##       Value's value and isValid.
##
## Graphs are written in the exported JSON dialect and go through the importer.

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")
const Value = preload("res://addons/storyflow/core/storyflow_variant.gd")

const HERO := "cast\\hero.sfc"

var checks := 0
var failures := 0
var manager: Node
var errors: Array = []


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	_test_reads_after_writes()
	_test_branches_after_writes()
	_test_chain_walk_refreshes()
	_test_host_writes_in_a_pass()
	for rollback in [false, true]:
		_test_for_each_bool_element(rollback)
	_test_outputs_of_one_node()
	print("Boolean memo: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


# =============================================================================
# M1. A read after a write in the same pass
# =============================================================================

func _test_reads_after_writes() -> void:
	for case in [
			{"name": "a Get Bool after a Set Bool of its variable", "cond": "flag",
				"nodes": [_node("flag", "getBool", {"variable": "flag"}), _node("write", "setBool", {"variable": "flag", "value": false})],
				"chain": [["write", "1"]], "variables": [_variable("flag", "boolean", true)]},
			{"name": "a global Get Bool after a Set Bool of its variable", "cond": "flag",
				"nodes": [_node("flag", "getBool", {"variable": "flag", "isGlobal": true}),
					_node("write", "setBool", {"variable": "flag", "isGlobal": true, "value": false})],
				"chain": [["write", "1"]], "globals": [_variable("flag", "boolean", true)]},
			{"name": "a Greater Than over a Get Int after a Set Int", "cond": "more",
				"nodes": [_node("count", "getInt", {"variable": "count"}), _node("more", "greaterThan", {"value2": 0}),
					_node("write", "setInt", {"variable": "count", "value": 0})],
				"edges": [_data("count", "integer-", "more", "integer-1")],
				"chain": [["write", "1"]], "variables": [_variable("count", "integer", 1)]},
			{"name": "an Array Contains after a Remove From Array of its array", "cond": "has",
				"nodes": [_node("items", "getIntArray", {"variable": "items"}), _node("has", "arrayContainsInt", {"value": 5}),
					_node("write", "removeFromIntArray", {"value": 0})],
				"edges": [_data("items", "integer-array-", "has", "integer-array-1"), _data("items", "integer-array-", "write", "integer-array-2")],
				"chain": [["write", "1"]], "variables": [_variable("items", "integer", [5], {"isArray": true})]},
			{"name": "a Not over a Has Map Key after a Set Map Value", "cond": "missing",
				"nodes": [_node("bag", "getMap", {"variable": "bag", "keyType": "string", "valueType": "integer"}),
					_node("has", "hasMapKey", {"keyType": "string", "valueType": "integer", "key": "k"}), _node("missing", "notBool"),
					_node("write", "setMapValue", {"keyType": "string", "valueType": "integer", "key": "k", "value": 1})],
				"edges": [_data("bag", "map-string-integer", "has", "map-string-integer-1"), _data("has", "boolean-", "missing", "boolean-"),
					_data("bag", "map-string-integer", "write", "map-string-integer-2")],
				"chain": [["write", "1"]], "variables": [_variable("bag", "map", [], {"keyType": "string", "valueType": "integer"})]},
			{"name": "an And over a Get Character Var after a Set Character Var", "cond": "brave",
				"nodes": [_node("hero", "getCharacterVar", {"characterPath": HERO, "variable": "Brave", "variableType": "boolean"}),
					_node("brave", "andBool", {"value2": true}),
					_node("write", "setCharacterVar", {"characterPath": HERO, "variable": "Brave", "variableType": "boolean", "value": false})],
				"edges": [_data("hero", "boolean-", "brave", "boolean-1")], "chain": [["write", "1"]]},
			{"name": "an Array Contains over a character's array after a Remove From Array of it", "cond": "carrying",
				"nodes": [_node("bag", "getCharacterVar", {"characterPath": HERO, "variable": "Inventory", "variableType": "string", "isArray": true}),
					_node("carrying", "arrayContainsString", {"value": "sword"}), _node("write", "removeFromStringArray", {"value": 0})],
				"edges": [_data("bag", "string-array-", "carrying", "string-array-1"), _data("bag", "string-array-", "write", "string-array-2")],
				"chain": [["write", "1"]]}]:
		var component = _start(_copy_story(case), case)
		_expect("M1 %s gets the new answer" % case.name, [_line_id(component), _copy(component), errors], ["Done", false, []])
		_dispose(component)


# =============================================================================
# M2. A Branch after a write
# =============================================================================

func _test_branches_after_writes() -> void:
	# main: Start -> Branch(op) -true-> Set Bool(Flag = written) -> Branch(op): true -> line Stale,
	# false -> line Fresh. The write turns op from true to false.
	for case in [["an And", _node("op", "andBool", {"value2": true}), "boolean-1", true],
			["an Or", _node("op", "orBool", {"value2": false}), "boolean-1", true],
			["an Equal", _node("op", "equalBool", {"value2": true}), "boolean-1", true],
			["a Not", _node("op", "notBool"), "boolean-", false]]:
		var initial: bool = case[3]
		var main := _script(
			[_node("flag", "getBool", {"variable": "flag"}), case[1], _node("first", "branch"),
				_node("write", "setBool", {"variable": "flag", "value": not initial}), _node("again", "branch"), _line("Stale"), _line("Fresh")],
			[_flow("0", "", "first"), _data("flag", "boolean-", "op", case[2]),
				_data("op", "boolean-", "first", "boolean-condition"), _data("op", "boolean-", "again", "boolean-condition"),
				_flow("first", "true", "write"), _flow("write", "1", "again"), _flow("again", "true", "Stale"), _flow("again", "false", "Fresh")],
			[_variable("flag", "boolean", initial)])
		var component = _start(main)
		_expect("M2 a Branch on %s Bool after a write takes the new branch" % case[0], [_line_id(component), errors], ["Fresh", []])
		_dispose(component)


# =============================================================================
# M3. The chain walk refreshes the node itself
# =============================================================================

func _test_chain_walk_refreshes() -> void:
	# main: Start -> line Wait, beside it Get Bool(Flag = false) feeding an And(Flag, true), an
	# Or(Flag, false) and an Equal(Flag, true), all three false. Each memo is overwritten with a
	# stale true before the walk, which has to leave the node's own answer behind.
	var main := _script(
		[_line("Wait"), _node("flag", "getBool", {"variable": "flag"}), _node("and", "andBool", {"value2": true}),
			_node("or", "orBool", {"value2": false}), _node("equal", "equalBool", {"value2": true})],
		[_flow("0", "", "Wait"), _data("flag", "boolean-", "and", "boolean-1"), _data("flag", "boolean-", "or", "boolean-1"),
			_data("flag", "boolean-", "equal", "boolean-1")],
		[_variable("flag", "boolean", false)])
	var component = _start(main)
	for op in ["and", "or", "equal"]:
		component._context.get_node_state(op).cached_output = Value.from_bool(true)
		component._evaluator.process_boolean_chain(op)
		_expect("M3 the chain walk refreshes %s itself" % op, component._evaluator.evaluate_boolean_from_node(op), false)
	_dispose(component)


# =============================================================================
# M4. Writes and resets a game makes in the middle of a pass
# =============================================================================

func _test_host_writes_in_a_pass() -> void:
	# main: Start -> [setup] -> Branch(cond) -true-> Set Background Image, whose change the game
	# answers with the write below -> Set Bool(Copy = cond) -> line Done.
	var flag := [_node("flag", "getBool", {"variable": "flag"})]
	var global_flag := [_node("flag", "getBool", {"variable": "flag", "isGlobal": true})]
	var brave := [_node("hero", "getCharacterVar", {"characterPath": HERO, "variable": "Brave", "variableType": "boolean"}),
		_node("brave", "andBool", {"value2": true})]
	var brave_edges := [_data("hero", "boolean-", "brave", "boolean-1")]
	for case in [
			{"name": "set_bool_variable on the component", "cond": "flag", "nodes": flag,
				"variables": [_variable("flag", "boolean", true)], "write": func(c): c.set_bool_variable("flag", false)},
			{"name": "set_global_variable on the manager", "cond": "flag", "nodes": global_flag,
				"globals": [_variable("flag", "boolean", true)], "write": func(_c): manager.set_global_variable("flag", Value.from_bool(false))},
			{"name": "reset_global_variables on the manager", "cond": "flag",
				"nodes": global_flag + [_node("arm", "setBool", {"variable": "flag", "isGlobal": true, "value": true})],
				"before": [["arm", "1"]], "globals": [_variable("flag", "boolean", false)], "write": func(_c): manager.reset_global_variables()},
			{"name": "reset_variables on the component", "cond": "flag",
				"nodes": flag + [_node("arm", "setBool", {"variable": "flag", "value": true})],
				"before": [["arm", "1"]], "variables": [_variable("flag", "boolean", false)], "write": func(c): c.reset_variables()},
			{"name": "set_character_variable on the component", "cond": "brave", "nodes": brave, "edges": brave_edges,
				"write": func(c): c.set_character_variable(HERO, "Brave", Value.from_bool(false))},
			{"name": "reset_runtime_characters on the manager", "cond": "brave",
				"nodes": brave + [_node("arm", "setCharacterVar", {"characterPath": HERO, "variable": "Brave", "variableType": "boolean", "value": true})],
				"edges": brave_edges, "before": [["arm", "1"]], "brave": false, "write": func(_c): manager.reset_runtime_characters()}]:
		case.nodes = case.nodes + [_node("bg", "setBackgroundImage")]
		case.chain = [["bg", "output"]]
		var component = _start(_copy_story(case), case, case.write)
		_expect("M4 a read after %s in the same pass gets the new answer" % case.name, [_line_id(component), _copy(component), errors], ["Done", false, []])
		_dispose(component)


# =============================================================================
# M5. A For Each Bool element in a boolean read
# =============================================================================

func _test_for_each_bool_element(rollback: bool) -> void:
	var mode := "rollback on" if rollback else "rollback off"
	var globals := {"globals": [_variable("log", "integer", [], {"isArray": true})], "rollback": rollback}
	for write in [false, true]:
		var when := "after a write in the body" if write else "with no write in the body"
		# main: For Each Bool over (true, false, true) -> [Set Int(Scratch = 1)] -> Branch(cond):
		# true -> Add To Array(Log, 1), false -> Add To Array(Log, 0). Completed -> line Done.
		for case in [["the element", null, "", [1, 0, 1]], ["a Not over the element", _node("op", "notBool"), "boolean-", [0, 1, 0]],
				["an And over the element", _node("op", "andBool", {"value2": true}), "boolean-1", [1, 0, 1]],
				["an Or over the element", _node("op", "orBool", {"value2": false}), "boolean-1", [1, 0, 1]]]:
			var main := _script(
				_bool_loop(write, case[1]) + [_node("check", "branch"), _node("logArray", "getIntArray", {"variable": "log", "isGlobal": true}),
					_node("one", "addToIntArray", {"value": 1}), _node("zero", "addToIntArray", {"value": 0})],
				_bool_loop_edges(write, case[1], case[2], "check", "boolean-condition") + [_flow("check", "true", "one"), _flow("check", "false", "zero"),
					_data("logArray", "integer-array-", "one", "integer-array-2"), _data("logArray", "integer-array-", "zero", "integer-array-2")],
				_bool_loop_variables())
			var component = _start(main, globals)
			_expect("M5 %s: a Branch on %s %s reads it on every iteration" % [mode, case[0], when], [_line_id(component), _log(), errors], ["Done", case[3], []])
			_dispose(component)

		# main: For Each Bool over (true, false, true) -> [Set Int(Scratch = 1)] -> line Pick with
		# options Shown, on condition cond, and Next. Next -> Set Int(Step = 1), the end of the body.
		# Completed -> line Done.
		for case in [["the element", null, "", [["shown", "next"], ["next"], ["shown", "next"]]],
				["a Not over the element", _node("op", "notBool"), "boolean-", [["next"], ["shown", "next"], ["next"]]]]:
			var main := _script(
				_bool_loop(write, case[1]) + [_line("Pick", ["shown", "next"]), _node("step", "setInt", {"variable": "step", "value": 1})],
				_bool_loop_edges(write, case[1], case[2], "Pick", "boolean-shown") + [_flow("Pick", "next", "step")],
				_bool_loop_variables())
			var component = _start(main, globals)
			var offered := []
			for entry in 3:
				offered.append(_offered(component))
				component.select_option("next")
			_expect("M5 %s: an option on %s %s reads it on every iteration" % [mode, case[0], when], [offered, _line_id(component), errors], [case[3], "Done", []])
			_dispose(component)


# =============================================================================
# M6. The boolean outputs of one node
# =============================================================================

func _test_outputs_of_one_node() -> void:
	# main: Run Script(sub) -> Set Bool(First = one output) -> Set Bool(Second = the other) ->
	# Set Bool(Both = And(A, B)) -> line Done. sub: Start -> End, with outputs A = true and B = false.
	var sub := _script([_node("subEnd", "end")], [_flow("0", "", "subEnd")],
		[_variable("A", "boolean", true, {"isOutput": true}), _variable("B", "boolean", false, {"isOutput": true})])
	for order in [["a", "b"], ["b", "a"]]:
		var main := _script(
			[_node("call", "runScript", {"script": "sub.json", "scriptInterface": {"outputs": [
					{"id": "a", "name": "A", "type": "boolean"}, {"id": "b", "name": "B", "type": "boolean"}]}}),
				_node("first", "setBool", {"variable": "first"}), _node("second", "setBool", {"variable": "second"}),
				_node("both", "andBool"), _node("setBoth", "setBool", {"variable": "both"}), _line("Done")],
			[_flow("0", "", "call"), _flow("call", "output", "first"), _flow("first", "1", "second"), _flow("second", "1", "setBoth"),
				_flow("setBoth", "1", "Done"), _data("call", "boolean-out-" + order[0], "first", "boolean-2"),
				_data("call", "boolean-out-" + order[1], "second", "boolean-2"), _data("call", "boolean-out-a", "both", "boolean-1"),
				_data("call", "boolean-out-b", "both", "boolean-2"), _data("both", "boolean-", "setBoth", "boolean-2")],
			[_variable("first", "boolean", order[0] != "a"), _variable("second", "boolean", order[1] != "a"), _variable("both", "boolean", true)])
		var component = _start(main, {"scripts": {"sub.json": sub}})
		_expect("M6 a Run Script's outputs read %s then %s each answer their own value" % [order[0].to_upper(), order[1].to_upper()],
			[_line_id(component), _local(component, "first"), _local(component, "second"), _local(component, "both"), errors],
			["Done", order[0] == "a", order[1] == "a", false, []])
		_dispose(component)

	# main: Set Bool(Value = Get Map Value(Bag, k).value) -> Set Bool(Valid = its isValid) -> line
	# Done, with Bag holding k = false.
	var main := _script(
		[_node("bag", "getMap", {"variable": "bag", "keyType": "string", "valueType": "boolean"}),
			_node("read", "getMapValue", {"keyType": "string", "valueType": "boolean", "key": "k"}),
			_node("value", "setBool", {"variable": "value"}), _node("valid", "setBool", {"variable": "valid"}), _line("Done")],
		[_flow("0", "", "value"), _flow("value", "1", "valid"), _flow("valid", "1", "Done"),
			_data("bag", "map-string-boolean", "read", "map-string-boolean-1"),
			_data("read", "boolean-value", "value", "boolean-2"), _data("read", "boolean-isValid", "valid", "boolean-2")],
		[_variable("bag", "map", [{"key": "k", "value": false}], {"keyType": "string", "valueType": "boolean"}),
			_variable("value", "boolean", true), _variable("valid", "boolean", false)])
	var component = _start(main)
	_expect("M6 a Get Map Value's value and isValid each answer their own value",
		[_line_id(component), _local(component, "value"), _local(component, "valid"), errors], ["Done", false, true, []])
	_dispose(component)


# =============================================================================
# Stories
# =============================================================================

## main: Start -> `before` -> Branch(cond) -true-> `chain` -> Set Bool(Copy = cond) -> line Done,
## false -> line Skipped. The Branch reads cond first, so its answer is memoized when the chain
## changes what it should be. `before` and `chain` list [node id, exec output] in order; `cond` is
## the node whose boolean output both read. Copy starts true and every case ends with cond false.
func _copy_story(case: Dictionary) -> Dictionary:
	var nodes: Array = case.nodes + [_node("check", "branch"), _node("copy", "setBool", {"variable": "copy"}), _line("Done"), _line("Skipped")]
	var edges: Array = case.get("edges", []) + [_data(case.cond, "boolean-", "check", "boolean-condition"),
		_data(case.cond, "boolean-", "copy", "boolean-2"), _flow("check", "false", "Skipped")]
	var steps: Array = [["0", ""]] + case.get("before", []) + [["check", "true"]] + case.chain + [["copy", "1"]]
	for i in steps.size():
		edges.append(_flow(steps[i][0], steps[i][1], steps[i + 1][0] if i + 1 < steps.size() else "Done"))
	return _script(nodes, edges, case.get("variables", []) + [_variable("copy", "boolean", true)])


## The loop every M5 story walks: For Each Bool over the local Flags (true, false, true), with
## Set Int(Scratch = 1) first in its body when `write`, and `op`, when given, over its element.
## Completed -> line Done.
func _bool_loop(write: bool, op) -> Array:
	var nodes := [_node("flags", "getBoolArray", {"variable": "flags"}), _node("loop", "forEachBoolLoop"), _line("Done")]
	if write:
		nodes.append(_node("scratch", "setInt", {"variable": "scratch", "value": 1}))
	if op:
		nodes.append(op)
	return nodes


## The wires of [method _bool_loop]: the loop body runs into `target`, and the element, through
## `op` when given, feeds `target`'s input `target_input`.
func _bool_loop_edges(write: bool, op, op_input: String, target: String, target_input: String) -> Array:
	var edges := [_flow("0", "", "loop"), _data("flags", "boolean-array-", "loop", "boolean-array-array"), _flow("loop", "completed", "Done")]
	if write:
		edges += [_flow("loop", "loopBody", "scratch"), _flow("scratch", "1", target)]
	else:
		edges.append(_flow("loop", "loopBody", target))
	if op:
		edges += [_data("loop", "boolean-element", "op", op_input), _data("op", "boolean-", target, target_input)]
	else:
		edges.append(_data("loop", "boolean-element", target, target_input))
	return edges


func _bool_loop_variables() -> Array:
	return [_variable("flags", "boolean", [true, false, true], {"isArray": true}), _variable("scratch", "integer", 0), _variable("step", "integer", 0)]


## characters.json with the hero, whose Brave starts as `brave` and whose Inventory holds a sword.
func _characters(brave: bool) -> Dictionary:
	return {"characters": {HERO: {"name": "Hero", "image": "", "variables": {
		"var-brave": {"id": "var-brave", "name": "Brave", "type": "boolean", "value": brave},
		"var-inventory": {"id": "var-inventory", "name": "Inventory", "type": "string", "isArray": true, "value": ["sword"]}}}}}


# =============================================================================
# The exported JSON dialect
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


func _line(id: String, choices: Array = []) -> Dictionary:
	var listed := []
	for choice in choices:
		listed.append({"id": choice, "text": choice})
	return _node(id, "dialogue", {"text": id, "choices": listed})


func _variable(id: String, type: String, value, extra: Dictionary = {}) -> Dictionary:
	var variable := {"id": id, "name": id, "type": type, "value": value}
	variable.merge(extra)
	return variable


## A flow edge out of the output `output` ("" for Start).
func _flow(source: String, output: String, target: String) -> Dictionary:
	return _data(source, output, target, "0")


func _data(source: String, output: String, target: String, input: String) -> Dictionary:
	return {"id": "%s-%s-%s-%s" % [source, output, target, input], "source": source, "target": target,
		"sourceHandle": "source-%s-%s" % [source, output], "targetHandle": "target-%s-%s" % [target, input]}


# =============================================================================
# Harness
# =============================================================================

## Import the story as the editor sends it, with the globals, the hero, the rollback setting and
## any other scripts from `case`, and start it. `on_background` runs whenever the story changes
## the background image.
func _start(main: Dictionary, case: Dictionary = {}, on_background := Callable()):
	var globals := {}
	for variable in case.get("globals", []):
		globals[variable.id] = variable
	var scripts := {"main.json": main}
	scripts.merge(case.get("scripts", {}))
	var payload := {"version": "1.0", "startupScript": "main.json", "scripts": scripts,
		"metadata": {"dialogueRollback": {"version": 1, "enabled": case.get("rollback", false), "historyLimit": 100}},
		"globalVariables": globals, "characters": _characters(case.get("brave", true))}
	var project = Importer.new().import_project_from_json(JSON.parse_string(JSON.stringify(payload)))
	manager.set_project(project)
	var component = Component.new()
	component.trace_enabled = false
	root.add_child(component)
	errors = []
	component.error_occurred.connect(func(message): errors.append(message))
	if on_background.is_valid():
		component.background_image_changed.connect(func(_image): on_background.call(component))
	component.start_dialogue_with_script(project.startup_script)
	return component


func _dispose(component) -> void:
	component.stop_dialogue()
	root.remove_child(component)
	component.free()


## The line on screen, or "" when the walk stopped before reaching one.
func _line_id(component) -> String:
	var dialogue = component.get_current_dialogue()
	return dialogue.node_id if dialogue else ""


func _copy(component) -> bool:
	return _local(component, "copy")


func _local(component, id: String) -> bool:
	return component._context.local_variables[id].value.get_bool()


func _log() -> Array:
	var logged := []
	for element in manager.get_global_variables()["log"].value.get_array():
		logged.append(element.get_int())
	return logged


## The ids of the options on screen.
func _offered(component) -> Array:
	var ids := []
	var dialogue = component.get_current_dialogue()
	if dialogue:
		for option in dialogue.options:
			ids.append(option.id)
	return ids
