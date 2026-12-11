extends SceneTree
## The Dialogue node's Image, Audio and Character pins, held to the StoryFlow Editor's own runtime
## (its dialogue handler and the dialogue arms of its image, character and audio evaluators).
##
##   P1  A wired Character wins over the picked one: a global character variable holding a path
##       or a character id, read for the speaker, its name, {Character.Name} and the speaker path.
##   P2  A wired Image and a wired Audio win over the picked ones, for the line's state and the
##       background image signal.
##   P3  With nothing wired the picked values are shown, the character by its characterRefId.
##   P4  The pins are evaluated when the line is entered and kept when it is shown again: after an
##       option whose Set node changed the variable, at a dead end and through a variable re-render.
##   P5  The Image, Character and Audio outputs give what the line showed, not a new evaluation.
##   P6  Play Audio's audio output gives the audio it plays.
##   P7  Going back to a line keeps what it showed.
##   P8  Get and Set Character Var wired from a Dialogue's Character output take that output, not
##       another of the node's outputs.
##
## Graphs are written in the exported JSON dialect and go through the importer.

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const FX = preload("res://tests/character_test_fixtures.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")

var checks := 0
var failures := 0
var manager: Node
var errors: Array = []
var backgrounds: Array = []


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	_test_wired_character()
	_test_wired_media()
	_test_picked()
	_test_kept_on_render()
	_test_outputs()
	_test_play_audio_output()
	_test_go_back()
	_test_character_var_from_dialogue()
	print("Dialogue input pins: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


# =============================================================================
# P1. A wired Character
# =============================================================================

func _test_wired_character() -> void:
	# main: Start -> line(picked Bob, Character pin <- global `who`).
	for case in [["path", FX.ALICE_KEY], ["id", FX.ALICE_ID]]:
		var component = _start(_script([_speaker_line("line"), _node("who", "getCharacter", {"variable": "who", "isGlobal": true})],
			[_flow("0", "", "line"), _data("who", "character-", "line", "character-character-ref")]), {"who": _variable("who", "character", case[1])})
		var dialogue = component.get_current_dialogue()
		_expect("P1 a global character variable holding a %s speaks the line" % case[0],
			[dialogue.character.name if dialogue.character else null, component.get_current_speaker_path(), errors], ["Alice", FX.ALICE_KEY, []])
		_expect("P1 {Character.Name} names the wired speaker (%s)" % case[0], dialogue.text, "Hi Alice")
		_dispose(component)


# =============================================================================
# P2. A wired Image and Audio
# =============================================================================

func _test_wired_media() -> void:
	# main: Start -> line(picked img_picked / aud_picked, pins <- local `pic` and `snd`).
	var component = _start(_script([_speaker_line("line"),
			_node("pic", "getImage", {"variable": "pic"}), _node("snd", "getAudio", {"variable": "snd"})],
		[_flow("0", "", "line"), _data("pic", "image-", "line", "image-image-ref"), _data("snd", "audio-", "line", "audio-audio-ref")],
		[_variable("pic", "image", "img_wired"), _variable("snd", "audio", "aud_wired")]))
	var dialogue = component.get_current_dialogue()
	_expect("P2 the wired image and audio are the line's", [dialogue.image_key, dialogue.audio_key, errors], ["img_wired", "aud_wired", []])
	_expect("P2 the background shows the wired image", backgrounds, ["img_wired"])
	_dispose(component)


# =============================================================================
# P3. Nothing wired
# =============================================================================

func _test_picked() -> void:
	var component = _start(_script([_speaker_line("line")], [_flow("0", "", "line")]))
	var dialogue = component.get_current_dialogue()
	_expect("P3 with nothing wired the picked values are the line's",
		[dialogue.character.name if dialogue.character else null, component.get_current_speaker_path(), dialogue.image_key, dialogue.audio_key, dialogue.text, errors],
		["Bob", FX.BOB_KEY, "img_picked", "aud_picked", "Hi Bob", []])
	_expect("P3 the background shows the picked image", backgrounds, ["img_picked"])
	_dispose(component)


# =============================================================================
# P4. Evaluated on entry, kept when shown again
# =============================================================================

func _test_kept_on_render() -> void:
	# main: Start -> line(pins <- `who`, `pic`, `snd`). Option "change" sets all three to other
	# values and returns to the line; option "dead" leads nowhere.
	var change := _story_nodes()
	var component = _start(_script(change.nodes, change.edges, change.variables), {"who": _variable("who", "character", FX.ALICE_ID)})
	component.select_option("change")
	var dialogue = component.get_current_dialogue()
	_expect("P4 the line shown again after its option's Set nodes keeps what it showed",
		[dialogue.node_id, dialogue.character.name if dialogue.character else null, dialogue.text, dialogue.image_key, dialogue.audio_key, component.get_current_speaker_path()],
		["line", "Alice", "Hi Alice", "img_wired", "aud_wired", FX.ALICE_KEY])
	component.select_option("dead")
	dialogue = component.get_current_dialogue()
	_expect("P4 the line shown again at a dead end keeps what it showed",
		[dialogue.node_id, dialogue.character.name if dialogue.character else null, dialogue.image_key, dialogue.audio_key],
		["line", "Alice", "img_wired", "aud_wired"])
	component.set_string_variable("note", "x")
	dialogue = component.get_current_dialogue()
	_expect("P4 a variable re-render keeps what it showed",
		[dialogue.character.name if dialogue.character else null, dialogue.image_key, dialogue.audio_key, errors], ["Alice", "img_wired", "aud_wired", []])
	_dispose(component)


## The P4 and P5 story: `line` with its three pins wired, an option "change" whose Set nodes write
## Bob, img_other and aud_other and come back to the line, an option "dead" leading nowhere and an
## option "next" going to `echo`, whose pins are wired from the line's outputs.
func _story_nodes() -> Dictionary:
	var line := _speaker_line("line")
	line.choices = [{"id": "change", "text": "Change"}, {"id": "dead", "text": "Dead"}, {"id": "next", "text": "Next"}]
	var echo := _node("echo", "dialogue", {"text": "Echo {Character.Name}", "choices": []})
	return {
		"nodes": [line, echo,
			_node("who", "getCharacter", {"variable": "who", "isGlobal": true}),
			_node("pic", "getImage", {"variable": "pic"}), _node("snd", "getAudio", {"variable": "snd"}),
			_node("setWho", "setCharacter", {"variable": "who", "isGlobal": true, "value": FX.BOB_KEY}),
			_node("setPic", "setImage", {"variable": "pic", "value": "img_other"}),
			_node("setSnd", "setAudio", {"variable": "snd", "value": "aud_other"}),
			_node("note", "getString", {"variable": "note"})],
		"edges": [_flow("0", "", "line"),
			_data("who", "character-", "line", "character-character-ref"),
			_data("pic", "image-", "line", "image-image-ref"),
			_data("snd", "audio-", "line", "audio-audio-ref"),
			_flow("line", "change", "setWho"), _flow("setWho", "1", "setPic"), _flow("setPic", "1", "setSnd"),
			_flow("line", "next", "echo"),
			_data("line", "character-character-out", "echo", "character-character-ref"),
			_data("line", "image-image-out", "echo", "image-image-ref"),
			_data("line", "audio-audio-out", "echo", "audio-audio-ref")],
		"variables": [_variable("pic", "image", "img_wired"), _variable("snd", "audio", "aud_wired"), _variable("note", "string", "")],
	}


# =============================================================================
# P5. The outputs give what the line showed
# =============================================================================

func _test_outputs() -> void:
	var story := _story_nodes()
	var component = _start(_script(story.nodes, story.edges, story.variables), {"who": _variable("who", "character", FX.ALICE_KEY)})
	component.select_option("change")
	component.select_option("next")
	var dialogue = component.get_current_dialogue()
	_expect("P5 the outputs give what the line showed, after its variables changed",
		[dialogue.node_id, dialogue.character.name if dialogue.character else null, dialogue.text, dialogue.image_key, dialogue.audio_key, errors],
		["echo", "Alice", "Echo Alice", "img_wired", "aud_wired", []])
	_dispose(component)

	# main: Start -> echo, whose pins are wired from a line never shown: its picked values.
	var line := _speaker_line("line")
	var echo := _node("echo", "dialogue", {"text": "Echo {Character.Name}", "choices": []})
	component = _start(_script([line, echo], [_flow("0", "", "echo"),
		_data("line", "character-character-out", "echo", "character-character-ref"),
		_data("line", "image-image-out", "echo", "image-image-ref"),
		_data("line", "audio-audio-out", "echo", "audio-audio-ref")]))
	dialogue = component.get_current_dialogue()
	_expect("P5 the outputs of a line never shown give what it would show",
		[dialogue.character.name if dialogue.character else null, dialogue.image_key, dialogue.audio_key, errors], ["Bob", "img_picked", "aud_picked", []])
	_dispose(component)


# =============================================================================
# P6. Play Audio's output
# =============================================================================

func _test_play_audio_output() -> void:
	# main: Start -> Play Audio(aud_play) -> line, whose Audio pin is wired from Play Audio's output.
	var component = _start(_script([_speaker_line("line"), _node("play", "playAudio", {"value": "aud_play"})],
		[_flow("0", "", "play"), _flow("play", "output", "line"), _data("play", "audio-audio-output", "line", "audio-audio-ref")]))
	_expect("P6 Play Audio's output gives the audio it plays", [component.get_current_dialogue().audio_key, errors], ["aud_play", []])
	_dispose(component)


# =============================================================================
# P7. Going back
# =============================================================================

func _test_go_back() -> void:
	# The P5 story, with echo given an option "stay" leading nowhere and an option "on" going to
	# `last`. Echo is entered after the variables changed, so what it and the line showed is all
	# the snapshot taken there has of Alice.
	var story := _story_nodes()
	for node in story.nodes:
		if node.id == "echo":
			node.choices = [{"id": "stay", "text": "Stay"}, {"id": "on", "text": "On"}]
	story.nodes.append(_node("last", "dialogue", {"text": "Last", "choices": []}))
	story.edges.append(_flow("echo", "on", "last"))
	var component = _start(_script(story.nodes, story.edges, story.variables), {"who": _variable("who", "character", FX.ALICE_KEY)}, true)
	component.select_option("change")
	component.select_option("next")
	component.select_option("on")
	var back: Dictionary = component.go_back()
	var dialogue = component.get_current_dialogue()
	_expect("P7 going back shows the line as it was shown",
		[back.get("ok"), dialogue.node_id, dialogue.character.name if dialogue.character else null, component.get_current_speaker_path(), dialogue.image_key],
		[true, "echo", "Alice", FX.ALICE_KEY, "img_wired"])
	component.select_option("stay")
	dialogue = component.get_current_dialogue()
	_expect("P7 the line shown again after going back still keeps what it showed",
		[dialogue.node_id, dialogue.character.name if dialogue.character else null, dialogue.image_key, dialogue.audio_key, errors],
		["echo", "Alice", "img_wired", "aud_wired", []])
	_dispose(component)


# =============================================================================
# P8. Character Var nodes wired from a Dialogue's Character output
# =============================================================================

func _test_character_var_from_dialogue() -> void:
	# main: Start -> line(Character pin <- global `who` = Alice). Option "next" -> Set Character Var
	# (character <- line's Character output, Title = Queen) -> Set String(note = Get Character Var
	# (character <- line's Character output, Title)) -> echo. The node picks Bob and img_picked, so
	# reading the wrong output names someone else or nobody.
	var line := _speaker_line("line")
	line.choices = [{"id": "next", "text": "Next"}]
	var component = _start(_script([line, _node("echo", "dialogue", {"text": "Echo", "choices": []}),
			_node("who", "getCharacter", {"variable": "who", "isGlobal": true}),
			_node("write", "setCharacterVar", {"characterPath": FX.BOB_KEY, "variable": "Title", "variableType": "string", "value": "Queen"}),
			_node("read", "getCharacterVar", {"characterPath": FX.BOB_KEY, "variable": "Title", "variableType": "string"}),
			_node("keep", "setString", {"variable": "note"})],
		[_flow("0", "", "line"), _data("who", "character-", "line", "character-character-ref"),
			_flow("line", "next", "write"), _flow("write", "1", "keep"), _flow("keep", "1", "echo"),
			_data("line", "image-image-out", "echo", "image-image-ref"),
			_data("line", "character-character-out", "write", "character-character-input"),
			_data("line", "character-character-out", "read", "character-character-input"),
			_data("read", "string-", "keep", "string-2")],
		[_variable("note", "string", "")]), {"who": _variable("who", "character", FX.ALICE_KEY)}, false,
		{FX.ALICE_KEY: _titled("Alice", "Knight"), FX.BOB_KEY: _titled("Bob", "Doctor")})
	component.select_option("next")
	_expect("P8 Set and Get Character Var take the Dialogue's Character output",
		[component.get_current_dialogue().node_id, component.get_character_variable(FX.ALICE_KEY, "Title").get_string(),
			component.get_character_variable(FX.BOB_KEY, "Title").get_string(), component.get_string_variable("note"), errors],
		["echo", "Queen", "Doctor", "Queen", []])
	_dispose(component)


func _titled(name: String, title: String) -> Dictionary:
	return {"name": name, "image": "", "variables": {"Title": {"name": "Title", "type": "string", "value": title}}}


# =============================================================================
# The exported JSON dialect
# =============================================================================

## A line that picks Bob (by his id, with the path field naming him too), img_picked and aud_picked.
func _speaker_line(id: String) -> Dictionary:
	return _node(id, "dialogue", {"text": "Hi {Character.Name}", "choices": [], "character": FX.BOB_KEY,
		"characterRefId": FX.BOB_ID, "image": "img_picked", "audio": "aud_picked",
		"imageUseVarInput": true, "audioUseVarInput": true, "characterUseVarInput": true})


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


func _variable(id: String, type: String, value, extra: Dictionary = {}) -> Dictionary:
	var variable := {"id": id, "name": id, "type": type, "value": value}
	variable.merge(extra)
	return variable


func _flow(source: String, output: String, target: String) -> Dictionary:
	return _data(source, output, target, "0")


func _data(source: String, output: String, target: String, input: String) -> Dictionary:
	return {"id": "%s-%s-%s-%s" % [source, output, target, input], "source": source, "target": target,
		"sourceHandle": "source-%s-%s" % [source, output], "targetHandle": "target-%s-%s" % [target, input]}


# =============================================================================
# Harness
# =============================================================================

func _start(main: Dictionary, globals: Dictionary = {}, rollback: bool = false, characters: Dictionary = {}):
	if characters.is_empty():
		characters = {FX.ALICE_KEY: {"name": "Alice", "image": "", "variables": {}}, FX.BOB_KEY: {"name": "Bob", "image": "", "variables": {}}}
	var payload := {"version": "1.0", "startupScript": "main.json",
		"metadata": {"dialogueRollback": {"version": 1, "enabled": rollback, "historyLimit": 100}},
		"scripts": {"main.json": main}, "globalVariables": globals,
		"characters": {"characters": characters},
		"characterIndex": FX.index_payload()}
	var project = Importer.new().import_project_from_json(JSON.parse_string(JSON.stringify(payload)))
	manager.set_project(project)
	var component = Component.new()
	component.trace_enabled = false
	root.add_child(component)
	errors = []
	backgrounds = []
	component.error_occurred.connect(func(message): errors.append(message))
	component.background_image_changed.connect(func(key): backgrounds.append(key))
	component.start_dialogue_with_script(project.startup_script)
	return component


func _dispose(component) -> void:
	component.stop_dialogue()
	root.remove_child(component)
	component.free()
