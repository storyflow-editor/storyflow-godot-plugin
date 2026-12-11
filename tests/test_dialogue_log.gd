extends SceneTree
## The dialogue log on the native component, against the cases StoryFlow Editor's runtime recorded
## (tests/fixtures/dialogue-log-v1/): each case's export is imported and its ops replayed with
## select_option, advance_dialogue and go_back; get_dialogue_log() must equal the recorded log
## after the start and after every op, seq included. Then what the traces leave out: the log a
## dialogue_updated listener reads, an advance that comes back to its line, choices into nodes at
## which StoryFlow Editor's runtime ends its walk, a refused Back, the log after the end and at the
## next start, a line that follows its variable, a text block with no authored text and the
## 200-entry cap.
##
## Run from the repository root:
##   godot --headless --script res://tests/test_dialogue_log.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")
const Graph = preload("res://tests/data_asset_test_graph.gd")
const Types = preload("res://addons/storyflow/core/storyflow_types.gd")
const Value = preload("res://addons/storyflow/core/storyflow_variant.gd")
const FIXTURES := "res://tests/fixtures/dialogue-log-v1/"
const SCRATCH := "user://dialogue_log/"
var checks := 0
var failures := 0
var manager: Node

class RefusingComponent extends Component:
	var refuse_prepare := false
	var refuse_commit := false
	var refuse_recovery := false
	func _rollback_prepare_state(data: Dictionary, recovery: bool) -> Dictionary:
		return {} if refuse_prepare else super._rollback_prepare_state(data, recovery)
	func _rollback_commit_state(prepared: Dictionary, recovery: bool) -> bool:
		var committed := super._rollback_commit_state(prepared, recovery)
		if refuse_commit and not recovery:
			return false
		return committed and not (recovery and refuse_recovery)

## A dialogue UI that keeps the log it reads when the component hands itself over.
class LogReadingUI extends Control:
	var seen = null
	func initialize_with_component(component) -> void:
		seen = component.get_dialogue_log()

func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	var cases: Array = _json(FIXTURES + "manifest.json").cases
	var traces: Dictionary = _json(FIXTURES + "expected-traces.json")
	_check("every case has a trace", not cases.is_empty() and cases.size() == traces.size() and cases.all(func(name): return traces.has(name)))
	for case_name in cases:
		_replay(case_name, traces.get(case_name, []))
	_test_updated_listener_reads_the_new_line()
	_test_advance_comes_back_to_its_line()
	_test_walk_back_without_entering()
	_test_refused_back()
	_test_end_and_next_start()
	_test_live_entry_follows_its_variable()
	_test_block_without_authored_text()
	_test_cap()
	print("Dialogue log: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: %s" % label)

## Equal by type as well as by value, so an int seq and PackedStringArray blocks are part of the check.
func _check_same(label: String, actual, expected) -> void:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	_check(label, same)
	if not same:
		printerr("  got:      %s\n  expected: %s" % [actual, expected])

func _json(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _project(case_name: String):
	return Importer.new().import_project(FIXTURES + case_name, SCRATCH + case_name)

func _start(project, component = null, before_start := Callable()):
	manager.set_project(project)
	if component == null:
		component = Component.new()
	component.trace_enabled = false
	root.add_child(component)
	if before_start.is_valid():
		before_start.call(component)
	component.start_dialogue_with_script(project.startup_script)
	return component

func _dispose(component) -> void:
	component.stop_dialogue()
	root.remove_child(component)
	component.free()

## A trace's entry in the shape get_dialogue_log() gives: an int seq, nodeId read as node_id and the blocks as a PackedStringArray.
func _entry(expected: Dictionary) -> Dictionary:
	if expected.kind == "line":
		return _line(int(expected.seq), expected.nodeId, expected.text, expected.speaker, PackedStringArray(expected.blocks))
	return {"seq": int(expected.seq), "kind": "reply", "text": expected.text}

func _line(seq: int, node_id: String, text: String, speaker := "", blocks := PackedStringArray()) -> Dictionary:
	return {"seq": seq, "kind": "line", "node_id": node_id, "speaker": speaker, "text": text, "blocks": blocks}

func _replay(case_name: String, trace: Array) -> void:
	var component = _start(_project(case_name))
	var asserts := 0
	for op in trace:
		match op.op:
			"choose": component.select_option(op.option)
			"advance": component.advance_dialogue()
			"back": _check(case_name + ": Back succeeds", component.go_back().ok)
			"assert":
				asserts += 1
				var label := "%s, assert %d" % [case_name, asserts]
				var state = component.get_current_dialogue()
				_check(label + ": the line on screen is " + op.node, state != null and state.node_id == op.node)
				_check_same(label + ": the log", component.get_dialogue_log(), op.log.map(_entry))
			_:
				_check("%s: knows the op %s" % [case_name, op.op], false)
	_check(case_name + ": the trace asserts", asserts > 0)
	_dispose(component)

## A dialogue_updated listener reads the log with the line it is told about already in it.
func _test_updated_listener_reads_the_new_line() -> void:
	var seen := []
	var component = _start(_project("back-trim"), null, func(owner):
		owner.dialogue_updated.connect(func(state): seen.append([state.node_id, owner.get_dialogue_log()])))
	component.advance_dialogue()
	_check_same("a dialogue_updated listener reads the log with its line in it", seen, [["A", [_line(1, "A", "A")]], ["B", [_line(1, "A", "A"), _line(2, "B", "B")]]])
	_dispose(component)

## An advance takes the header's wire off the line. When it leads to a Set node with no output, the story comes
## back to the line, and the log enters it again, as a choice's does in the set-return case. The wire goes into the
## Set node's exec input, target-setX-0, as StoryFlow Editor exports it.
func _test_advance_comes_back_to_its_line() -> void:
	var project = _project("back-trim")
	var set_x := Graph.node("setX", Types.NodeType.SET_BOOL, "setBool", {"variable": "x", "value": Value.from_bool(true)})
	project.scripts = {"advance": Graph.build("advance", {"0": Graph.start(), "A": Graph.dialogue("A"), "setX": set_x},
		[Graph.exec("0", "A"), Graph.edge("A", "source-A-", "setX", "target-setX-0")],
		{"x": Graph.scalar_var("x", "X", Types.VariableType.BOOLEAN, Value.from_bool(false))})}
	project.startup_script = "advance"
	var component = _start(project)
	component.advance_dialogue()
	_check_same("an advance that comes back to its line adds the line again", component.get_dialogue_log(), [_line(1, "A", "A"), _line(2, "A", "A")])
	_dispose(component)

## A choice into Play Audio, Set Background Image, an array or a map entry node with nothing after it comes back to
## the line here, as one into a Set node does, while StoryFlow Editor's runtime ends the walk there. Either way the
## log keeps the line and the reply alone and changes once, for the reply (E21). So it does after a choice into a Set
## node whose exec input comes from another node than the line, where StoryFlow Editor ends the walk too.
func _test_walk_back_without_entering() -> void:
	var set_x := Graph.node("end", Types.NodeType.SET_BOOL, "setBool", {"variable": "x", "value": Value.from_bool(true)})
	var ends := {
		"Play Audio": Graph.node("end", Types.NodeType.PLAY_AUDIO, "playAudio", {}),
		"Set Background Image": Graph.node("end", Types.NodeType.SET_BACKGROUND_IMAGE, "setBackgroundImage", {}),
		"Clear Bool Array": Graph.node("end", Types.NodeType.CLEAR_BOOL_ARRAY, "clearBoolArray", {}),
		"Clear Map": Graph.node("end", Types.NodeType.CLEAR_MAP, "clearMap", {}),
		"a Set Bool whose exec input comes from a Branch first": set_x,
	}
	for what in ends:
		var nodes := {"0": Graph.start(), "A": Graph.dialogue("A", [{"id": "go", "text": "Go"}]), "end": ends[what]}
		var edges := [Graph.exec("0", "A"), Graph.edge("A", "source-A-go", "end", "target-end-0")]
		if ends[what] == set_x:
			nodes["B"] = Graph.node("B", Types.NodeType.BRANCH, "branch", {})
			edges.push_front(Graph.edge("B", "source-B-true", "end", "target-end-0"))
		var project = _project("back-trim")
		project.scripts = {"ends": Graph.build("ends", nodes, edges, {"x": Graph.scalar_var("x", "X", Types.VariableType.BOOLEAN, Value.from_bool(false))})}
		project.startup_script = "ends"
		var component = _start(project)
		var changes := [0]
		component.dialogue_log_changed.connect(func(): changes[0] += 1)
		component.select_option("go")
		var state = component.get_current_dialogue()
		_check("a choice into %s with nothing after it shows the line again" % what, state != null and state.node_id == "A")
		_check_same("a choice into %s with nothing after it logs the line and the reply alone" % what, component.get_dialogue_log(),
			[_line(1, "A", "A"), {"seq": 2, "kind": "reply", "text": "Go"}])
		_check("a choice into %s with nothing after it changes the log once, for the reply" % what, changes[0] == 1)
		_dispose(component)

## A Back that fails, before its commit or at it, leaves the log as it was and emits no change. So does one with no history.
func _test_refused_back() -> void:
	var component = _start(_project("back-trim"))
	var changes := [0]
	component.dialogue_log_changed.connect(func(): changes[0] += 1)
	_check("a Back with no history is refused", not component.go_back().ok)
	_check("a Back with no history emits no dialogue_log_changed", changes[0] == 0)
	_check_same("a Back with no history leaves the log as it was", component.get_dialogue_log(), [_line(1, "A", "A")])
	_dispose(component)
	for mode in ["prepare", "commit", "recovery"]:
		component = _start(_project("back-trim"), RefusingComponent.new())
		component.advance_dialogue()
		changes[0] = 0
		component.dialogue_log_changed.connect(func(): changes[0] += 1)
		component.refuse_prepare = mode == "prepare"
		component.refuse_commit = mode != "prepare"
		component.refuse_recovery = mode == "recovery"
		_check(mode + ": the Back is refused", component.go_back() == {"ok": false, "reason": "restoreFailed"})
		_check(mode + ": a refused Back emits no dialogue_log_changed", changes[0] == 0)
		_check_same(mode + ": a refused Back leaves the log as it was", component.get_dialogue_log(), [_line(1, "A", "A"), _line(2, "B", "B")])
		if mode != "recovery":
			component.advance_dialogue()
			_check_same(mode + ": the log goes on after a refused Back", component.get_dialogue_log(), [_line(1, "A", "A"), _line(2, "B", "B"), _line(3, "C", "C")])
		_dispose(component)

## The log outlives its dialogue: dialogue_ended's listeners and the host read it after the end. The next start clears
## it before its UI is made, with one change, and then its first line enters.
func _test_end_and_next_start() -> void:
	var component = _start(_project("back-trim"))
	component.advance_dialogue()
	var ended := []
	var changes := []
	component.dialogue_ended.connect(func(): ended.append(component.get_dialogue_log()))
	component.dialogue_log_changed.connect(func(): changes.append(component.get_dialogue_log()))
	component.stop_dialogue()
	var last_log := [_line(1, "A", "A"), _line(2, "B", "B")]
	_check_same("dialogue_ended's listeners read the log", ended, [last_log])
	_check_same("the log is readable after the end", component.get_dialogue_log(), last_log)
	_check("the end changes nothing in the log", changes.is_empty())
	var ui := LogReadingUI.new()
	var scene := PackedScene.new()
	scene.pack(ui)
	ui.free()
	component.dialogue_ui_scene = scene
	component.start_dialogue_with_script(manager.get_project().startup_script)
	_check_same("the next start clears the log with one change, then its first line enters", changes, [[], [_line(1, "A", "A")]])
	_check_same("the next start clears the log before its UI is made", component._dialogue_ui_instance.seen, [])
	_dispose(component)

## The live entry follows its line: a host write to gold rebuilds the line, and the entry changes with it, once.
func _test_live_entry_follows_its_variable() -> void:
	var component = _start(_project("follows"))
	var changes := [0]
	var seen := []
	component.dialogue_log_changed.connect(func(): changes[0] += 1)
	component.dialogue_updated.connect(func(_state): seen.append(component.get_dialogue_log()))
	component.set_int_variable("gold", 7)
	_check_same("a host write updates the live entry", component.get_dialogue_log(), [_line(1, "A", "Gold: 7")])
	_check("a host write changes the log once", changes[0] == 1)
	_check_same("the rebuilt line's dialogue_updated listener reads the entry as it is now", seen, [[_line(1, "A", "Gold: 7")]])
	_dispose(component)

## A text block with no authored text stays on the line's state but out of the log, as StoryFlow Editor's runtime
## leaves it out. A block with authored text is logged as shown, even when it shows nothing. Back to the line keeps
## its entry as it was logged.
func _test_block_without_authored_text() -> void:
	var project = _project("back-trim")
	var line := Graph.dialogue("A")
	line["data"]["textBlocks"] = [{"id": "unwritten", "text": ""}, {"id": "blank", "text": "{Note}"}, {"id": "written", "text": "Written"}]
	project.scripts = {"blocks": Graph.build("blocks", {"0": Graph.start(), "A": line, "B": Graph.dialogue("B")},
		[Graph.exec("0", "A"), Graph.exec("A", "B")], {"note": Graph.scalar_var("note", "Note", Types.VariableType.STRING, Value.from_string(""))})}
	project.startup_script = "blocks"
	var component = _start(project)
	var shown_blocks := func(): return component.get_current_dialogue().text_blocks.map(func(block): return block.text)
	var logged := [_line(1, "A", "A", "", PackedStringArray(["", "Written"]))]
	_check_same("the line's state keeps a block with no authored text", shown_blocks.call(), ["", "", "Written"])
	_check_same("the log leaves out a block with no authored text and keeps one that shows nothing", component.get_dialogue_log(), logged)
	component.advance_dialogue()
	var changes := [0]
	component.dialogue_log_changed.connect(func(): changes[0] += 1)
	_check("Back to a line with a block with no authored text succeeds", component.go_back().ok)
	_check_same("the restored line's state keeps the block with no authored text", shown_blocks.call(), ["", "", "Written"])
	_check_same("Back leaves the restored line's entry as it was logged", component.get_dialogue_log(), logged)
	_check("Back changes the log once, for the entry it drops", changes[0] == 1)
	_dispose(component)

## The log keeps its newest 200 entries. Back never rewinds seq, and a line whose entry the cap dropped enters anew.
func _test_cap() -> void:
	var component = _start(_project("revisit"))
	# Each Again adds its reply and A again: 1 + 101 x 2 = 203 entries.
	for i in 101:
		component.select_option("again")
	var entries: Array = component.get_dialogue_log()
	_check("a log of 203 entries keeps the newest 200", entries.size() == 200 and entries[0].seq == 4 and entries[0].kind == "reply" and entries[199].seq == 203 and entries[199].node_id == "A")
	# History keeps the last 101 lines, back to A at seq 3, whose entry the cap dropped.
	var backs := 0
	while component.can_go_back():
		if not component.go_back().ok:
			break
		backs += 1
	_check("Back reaches the oldest line history keeps", backs == 100 and component.get_current_dialogue().node_id == "A")
	_check_same("a restored line whose entry the cap dropped enters anew, with the next seq", component.get_dialogue_log(), [_line(204, "A", "A")])
	_dispose(component)
