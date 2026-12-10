extends SceneTree
## The dialogue log class against the scenarios StoryFlow Editor's runtime recorded
## (tests/fixtures/dialogue-log-v1/scenarios.json): each scenario's ops replayed on a
## StoryFlowDialogueLog, with its entries, its mark and its change count checked at every expect.
##
## Run from the repository root:
##   godot --headless --script res://tests/test_dialogue_log_model.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const DialogueLog = preload("res://addons/storyflow/core/storyflow_dialogue_log.gd")
const FIXTURES := "res://tests/fixtures/dialogue-log-v1/"
var checks := 0
var failures := 0

func _initialize() -> void:
	var scenarios = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES + "scenarios.json"))
	_check("scenarios.json holds the scenarios", scenarios is Array and not scenarios.is_empty())
	if scenarios is Array:
		for scenario in scenarios:
			_replay(scenario)
	print("Dialogue log model: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: %s" % label)

func _replay(scenario: Dictionary) -> void:
	var dialogue_log = DialogueLog.new(int(scenario.limit))
	var changes := [0]
	dialogue_log.changed.connect(func(): changes[0] += 1)
	var marks := {}
	var expects := 0
	for op in scenario.ops:
		match op.op:
			"enter": dialogue_log.enter()
			"present": dialogue_log.present(op.line.nodeId, op.line.speaker, op.line.text, PackedStringArray(op.line.blocks))
			"leave": dialogue_log.leave()
			"reply": dialogue_log.reply(op.text)
			"clear": dialogue_log.clear()
			"mark": marks[op["as"]] = dialogue_log.mark()
			"restore": dialogue_log.restore(marks[op.mark])
			"expect":
				expects += 1
				var label := "%s, expect %d" % [scenario.name, expects]
				_check_same(label + ": entries", dialogue_log.entries(), op.entries.map(_entry))
				_check_same(label + ": mark", dialogue_log.mark(), {"seq": int(op.mark.seq), "live": null if op.mark.live == null else int(op.mark.live)})
				_check_same(label + ": changes", changes[0], int(op.changes))
				changes[0] = 0
			_:
				_check("%s: knows the op %s" % [scenario.name, op.op], false)

## An expected entry in the shape entries() gives: an int seq, nodeId read as node_id and the blocks as a PackedStringArray.
func _entry(expected: Dictionary) -> Dictionary:
	if expected.kind == "line":
		return {"seq": int(expected.seq), "kind": "line", "node_id": expected.nodeId, "speaker": expected.speaker, "text": expected.text, "blocks": PackedStringArray(expected.blocks)}
	return {"seq": int(expected.seq), "kind": "reply", "text": expected.text}

## Equal by type as well as by value, so an int seq or live and PackedStringArray blocks are part of the check.
func _check_same(label: String, actual, expected) -> void:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	_check(label, same)
	if not same:
		printerr("  got:      %s\n  expected: %s" % [actual, expected])
