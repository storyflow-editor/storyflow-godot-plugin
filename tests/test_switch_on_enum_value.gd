extends SceneTree
## Switch on Enum with a value pin (switchOnEnumValue) held to the StoryFlow Editor's own runtime.
##
##   S1  The value arrives on the enum pin: an enum variable, a character's enum variable bound by
##       the character's id and a Data Asset enum field each leave through the output named after
##       their value.
##   S2  Int to Enum and String to Enum wired into the pin map into the Switch's own value list.
##   S3  An output is taken for exactly its value: Act1 never leaves through the Act10 wire, even
##       with that wire listed first.
##   S4  With nothing on Default, an unwired pin takes no output, and neither does a value whose
##       output has nothing connected: the walk stops on the Switch.
##   S5  In a For Each body a value with nothing connected to its output or to Default finishes the
##       iteration, and the loop goes on to Completed.
##   S6  The importer keeps the type and the value list, and a node exported before it had a list.
##   S7  A value with no wire of its own leaves through Default, "source-<id>-", and so does an
##       unwired pin, whose empty value builds that handle. A value with a wire of its own takes it,
##       even with the Default wire listed first.
##
## A loop body or a walk ending on the node also runs with the other tails in test_loop_parity.gd
## and test_array_node_parity.gd. Graphs are written in the exported JSON dialect and go through
## the importer.

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const FX = preload("res://tests/character_test_fixtures.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")
const Types = preload("res://addons/storyflow/core/storyflow_types.gd")

const MOODS := ["Happy", "Sad"]
const RELATIONSHIPS := ["Friend", "Rival", "Lover"]

var checks := 0
var failures := 0
var manager: Node
var errors: Array = []


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	_test_value_sources()
	_test_conversions()
	_test_exact_match()
	_test_no_output()
	for rollback in [false, true]:
		_test_loop_body(rollback)
	_test_import()
	_test_default()
	print("Switch On Enum Value: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


# =============================================================================
# S1. The value comes from whatever is wired into the pin
# =============================================================================

func _test_value_sources() -> void:
	# main: Start -> Switch(Mood = Sad), outputs Happy and Sad.
	var component = _start(_switch_story(_enum_feed("mood", "Sad", MOODS), MOODS, MOODS))
	_expect("S1 an enum variable on the pin picks its output", [_line_id(component), errors], ["Sad", []])
	_dispose(component)

	# main: Start -> Switch(Relationship of the character with Alice's id). The path field names
	# Bob, who holds Friend, so a read that ignored the id would take another output.
	var relationship := _node("relationship", "getCharacterVar", {"characterPath": FX.BOB_KEY,
		"variable": "Relationship", "variableType": "enum", "characterId": FX.ALICE_ID})
	component = _start(_switch_story({"nodes": [relationship], "edges": [_into_pin("relationship")]}, RELATIONSHIPS, RELATIONSHIPS), {
		"characters": {"characters": {FX.ALICE_KEY: _character("Alice", "Rival"), FX.BOB_KEY: _character("Bob", "Friend")}},
		"characterIndex": FX.index_payload()})
	_expect("S1 a character's enum variable on the pin picks its output", [_line_id(component), errors], ["Rival", []])
	_dispose(component)

	# main: Start -> Switch(Kind of the Data Asset Bond).
	var feed := {
		"nodes": [_node("pill", "getDataAsset", {"assetId": "bond"}),
			_node("kind", "getDataAssetVariable", {"variableId": "kind", "variable": "Kind", "variableType": "enum"})],
		"edges": [_data("pill", "dataAsset-", "kind", "dataAsset-asset"), _into_pin("kind")]}
	component = _start(_switch_story(feed, RELATIONSHIPS, RELATIONSHIPS), {"dataAssets": {"bond": {"id": "bond", "name": "Bond",
		"variables": [{"id": "kind", "name": "Kind", "type": "enum", "enumValues": RELATIONSHIPS, "value": "Lover"}]}}})
	_expect("S1 a Data Asset enum field on the pin picks its output", [_line_id(component), errors], ["Lover", []])
	_dispose(component)


# =============================================================================
# S2. Int to Enum and String to Enum take the Switch's list
# =============================================================================

## The converters are exported with no list of their own: they use the one of the node their
## output feeds, here the Switch's Happy and Sad.
func _test_conversions() -> void:
	# main: Start -> Switch(Int To Enum(Choice = 1)).
	var feed := {
		"nodes": [_node("choice", "getInt", {"variable": "choice"}), _node("convert", "intToEnum")],
		"edges": [_data("choice", "integer-", "convert", "integer-"), _into_pin("convert")],
		"variables": [_variable("choice", "integer", 1)]}
	var component = _start(_switch_story(feed, MOODS, MOODS))
	_expect("S2 Int to Enum of 1 is the Switch's second value", [_line_id(component), errors], ["Sad", []])
	_dispose(component)

	# main: Start -> Switch(String To Enum(Pick)). A string matching no value is the first value.
	for case in [["Sad", "Sad"], ["Grumpy", "Happy"]]:
		feed = {
			"nodes": [_node("pick", "getString", {"variable": "pick"}), _node("convert", "stringToEnum")],
			"edges": [_data("pick", "string-", "convert", "string-"), _into_pin("convert")],
			"variables": [_variable("pick", "string", case[0])]}
		component = _start(_switch_story(feed, MOODS, MOODS))
		_expect("S2 String to Enum of %s maps into the Switch's list" % case[0], [_line_id(component), errors], [case[1], []])
		_dispose(component)


# =============================================================================
# S3. Exact match
# =============================================================================

func _test_exact_match() -> void:
	# main: Start -> Switch(Act), outputs Act10 and Act1 with the Act10 wire listed first, so a
	# lookup matching the start of a handle would send Act1 down the Act10 wire.
	for value in ["Act1", "Act10"]:
		var component = _start(_switch_story(_enum_feed("act", value, ["Act1", "Act10"]), ["Act10", "Act1"], ["Act1", "Act10"]))
		_expect("S3 %s takes exactly its own output" % value, [_line_id(component), errors], [value, []])
		_dispose(component)


# =============================================================================
# S4. No output for the value
# =============================================================================

func _test_no_output() -> void:
	# main: Start -> Switch with nothing on its pin, outputs Happy and Sad both connected.
	var component = _start(_switch_story({}, MOODS, MOODS))
	_expect("S4 an unwired pin takes no output, not the first one",
		[_line_id(component), component._context.current_node_id, errors], ["", "sw", []])
	_dispose(component)

	# main: Start -> Switch(Mood = Sad) listing Happy and Sad, only Happy connected.
	component = _start(_switch_story(_enum_feed("mood", "Sad", MOODS), ["Happy"], MOODS))
	_expect("S4 a value whose output has nothing connected stops the walk on the Switch",
		[_line_id(component), component._context.current_node_id, errors], ["", "sw", []])
	_dispose(component)


# =============================================================================
# S5. In a For Each body
# =============================================================================

func _test_loop_body(rollback: bool) -> void:
	# main: For Each over (Happy, Sad, Happy) -> Switch(String To Enum(entry)): Happy -> Add To
	# Array(Log, 1), Sad with nothing connected. Completed -> line Done.
	var main := _script(
		[_node("moods", "getStringArray", {"variable": "moods"}), _node("loop", "forEachStringLoop"),
			_node("convert", "stringToEnum"), _node("sw", "switchOnEnumValue", {"enumValues": MOODS}),
			_node("logArray", "getIntArray", {"variable": "log", "isGlobal": true}), _node("happy", "addToIntArray", {"value": 1}),
			_line("Done")],
		[_flow("0", "", "loop"), _data("moods", "string-array-", "loop", "string-array-array"),
			_flow("loop", "loopBody", "sw"), _data("loop", "string-element", "convert", "string-"), _into_pin("convert"),
			_flow("sw", "Happy", "happy"), _data("logArray", "integer-array-", "happy", "integer-array-2"),
			_flow("loop", "completed", "Done")],
		[_variable("moods", "string", ["Happy", "Sad", "Happy"], {"isArray": true})])
	var component = _start(main, {"globalVariables": {"log": _variable("log", "integer", [], {"isArray": true})}}, rollback)
	_expect("S5 rollback %s: Sad with nothing connected finishes its iteration and the loop reaches Completed" % ("on" if rollback else "off"),
		[_line_id(component), _global("log"), component._context.loop_stack.size(), errors], ["Done", [1, 1], 0, []])
	_dispose(component)


# =============================================================================
# S6. Import
# =============================================================================

func _test_import() -> void:
	# main: one Switch exported with its list, one exported before it had one.
	var imported = Importer.new().import_script(JSON.parse_string(JSON.stringify(_script(
		[_node("listed", "switchOnEnumValue", {"enumValues": RELATIONSHIPS}), _node("unlisted", "switchOnEnumValue")], []))))
	var listed: Dictionary = imported.get_node("listed")
	var unlisted: Dictionary = imported.get_node("unlisted")
	_expect("S6 the importer keeps the type and the value list",
		[listed.type, listed.type_string, listed.data.get("enumValues")],
		[Types.NodeType.SWITCH_ON_ENUM_VALUE, "switchOnEnumValue", RELATIONSHIPS])
	_expect("S6 a node exported without a list keeps the type and has no list",
		[unlisted.type, unlisted.data.has("enumValues")], [Types.NodeType.SWITCH_ON_ENUM_VALUE, false])


# =============================================================================
# S7. Default
# =============================================================================

func _test_default() -> void:
	# main: Start -> Switch(Mood = Sad) listing Happy and Sad, Happy and Default connected.
	var component = _start(_with_default(_switch_story(_enum_feed("mood", "Sad", MOODS), ["Happy"], MOODS)))
	_expect("S7 a value with no wire of its own takes Default", [_line_id(component), errors], ["Default", []])
	_dispose(component)

	# main: Start -> Switch(Mood = Sad) with Happy, Sad and Default connected, the Default wire first.
	component = _start(_with_default(_switch_story(_enum_feed("mood", "Sad", MOODS), MOODS, MOODS)))
	_expect("S7 a value with a wire of its own takes it and not Default", [_line_id(component), errors], ["Sad", []])
	_dispose(component)

	# main: Start -> Switch with nothing on its pin, Happy, Sad and Default connected.
	component = _start(_with_default(_switch_story({}, MOODS, MOODS)))
	_expect("S7 an unwired pin takes Default", [_line_id(component), errors], ["Default", []])
	_dispose(component)


# =============================================================================
# Stories
# =============================================================================

## main: Start -> Switch listing `values`, then a line for each of `outputs`, named after its value
## and wired in that order. `feed` holds what puts a value on the Switch's pin, the wire into the
## pin included, and the local variables it reads. An empty feed leaves the pin unwired.
func _switch_story(feed: Dictionary, outputs: Array, values: Array) -> Dictionary:
	var nodes: Array = feed.get("nodes", []) + [_node("sw", "switchOnEnumValue", {"enumValues": values})]
	var edges: Array = feed.get("edges", []) + [_flow("0", "", "sw")]
	for value in outputs:
		nodes.append(_line(value))
		edges.append(_flow("sw", value, value))
	return _script(nodes, edges, feed.get("variables", []))


## `story` with a line Default on the Switch's Default output, its wire listed before every other.
func _with_default(story: Dictionary) -> Dictionary:
	story.nodes["Default"] = _line("Default")
	story.connections.push_front(_flow("sw", "", "Default"))
	return story


## A Get Enum of the local variable `id` on the Switch's pin.
func _enum_feed(id: String, value: String, values: Array) -> Dictionary:
	return {"nodes": [_node(id, "getEnum", {"variable": id})], "edges": [_into_pin(id)],
		"variables": [_variable(id, "enum", value, {"enumValues": values})]}


## The wire from a node's enum output into the Switch's value pin.
func _into_pin(source: String) -> Dictionary:
	return _data(source, "enum-", "sw", "enum-1")


## A characters.json record whose enum variable Relationship holds `relationship`.
func _character(name: String, relationship: String) -> Dictionary:
	return {"name": name, "image": "", "variables": {"var-relationship": {"id": "var-relationship",
		"name": "Relationship", "type": "enum", "value": relationship, "enumValues": RELATIONSHIPS}}}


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


func _line(id: String) -> Dictionary:
	return _node(id, "dialogue", {"text": id, "choices": []})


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

## Import the story as the editor sends it, with the characters, Data Assets or globals in `extra`,
## and start it.
func _start(main: Dictionary, extra: Dictionary = {}, rollback: bool = false):
	var payload := {"version": "1.0", "startupScript": "main.json",
		"metadata": {"dialogueRollback": {"version": 1, "enabled": rollback, "historyLimit": 100}},
		"scripts": {"main.json": main}}
	payload.merge(extra)
	var project = Importer.new().import_project_from_json(JSON.parse_string(JSON.stringify(payload)))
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


## The line on screen, or "" when the walk stopped before reaching one.
func _line_id(component) -> String:
	var dialogue = component.get_current_dialogue()
	return dialogue.node_id if dialogue else ""


func _global(id: String) -> Array:
	var values := []
	for element in manager.get_global_variables()[id].value.get_array():
		values.append(element.get_int())
	return values
