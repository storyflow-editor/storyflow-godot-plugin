extends Node
## A stand-in for StoryFlowComponent that the dialogue template tests drive by hand. It has the
## component's template-facing signals and methods. A test sets the line on screen (its text, speaker,
## options, can_advance and audio flags), whether Back is available and the log. It reads back what the
## template asked for.
##
## [method show_line] shows a line as a new entry, [method refresh] shows the same line again as an
## update, [method restore] brings a line back as Back does and [method start] starts a dialogue.
## [member calls] records each choose, advance, stop and Back in order.

const StoryFlowCharacterData = preload("res://addons/storyflow/core/storyflow_character_data.gd")
const StoryFlowDialogueOption = preload("res://addons/storyflow/core/storyflow_dialogue_option.gd")
const StoryFlowDialogueState = preload("res://addons/storyflow/core/storyflow_dialogue_state.gd")

signal dialogue_started()
signal dialogue_updated(state: StoryFlowDialogueState)
signal dialogue_ended()
signal dialogue_restored(state: StoryFlowDialogueState)
signal rollback_availability_changed(availability: Dictionary)
signal dialogue_log_changed()

## The line on screen, or null.
var state: StoryFlowDialogueState = null
## Whether a dialogue runs. [method stop_dialogue] ends it and [method start] starts one.
var active := true
## What [method can_go_back] answers.
var back_available := false
## What [method get_dialogue_log] gives, in the component's entry shape.
var log_entries: Array = []
## Each call the template made, in order: [code]["choose", option_id][/code], [code]["advance"][/code],
## [code]["stop"][/code] or [code]["back"][/code].
var calls: Array = []
var _serial := 0


## A line's state as the component builds it: [param options] are the shown options' texts, with the ids
## [code]option-1[/code], [code]option-2[/code] and so on. It can advance when it has no options; a test
## sets [code]can_advance[/code] and the audio flags on the result as it needs.
static func line(text: String, options: Array = [], speaker := "") -> StoryFlowDialogueState:
	var made := StoryFlowDialogueState.new()
	made.is_valid = true
	made.node_id = text
	made.text = text
	made.can_advance = options.is_empty()
	if speaker != "":
		made.character = StoryFlowCharacterData.new()
		made.character.name = speaker
	for i in options.size():
		var option := StoryFlowDialogueOption.new()
		option.id = "option-%d" % (i + 1)
		option.text = options[i]
		made.options.append(option)
	return made


## Starts a dialogue, as the component does before its first line.
func start() -> void:
	active = true
	dialogue_started.emit()


## Shows [param shown] as a new line: a new entry serial, then [signal dialogue_updated].
func show_line(shown: StoryFlowDialogueState) -> void:
	state = shown
	_serial += 1
	dialogue_updated.emit(state)


## Shows the line on screen again with the same entry serial, as a redraw after a variable changed.
func refresh() -> void:
	dialogue_updated.emit(state)


## Brings [param shown] back as Back does: a restored state with a new entry serial, then
## [signal dialogue_restored]. Back's availability is left as [member back_available] says, unannounced.
func restore(shown: StoryFlowDialogueState) -> void:
	shown.is_restored = true
	state = shown
	_serial += 1
	dialogue_restored.emit(state)


## Sets whether Back is available and announces it with [signal rollback_availability_changed].
func set_back(available: bool) -> void:
	back_available = available
	rollback_availability_changed.emit(get_rollback_availability())


## Replaces the log and announces it with [signal dialogue_log_changed].
func set_log(entries: Array) -> void:
	log_entries = entries
	dialogue_log_changed.emit()


func select_option(option_id: String) -> void:
	calls.append(["choose", option_id])


func advance_dialogue() -> void:
	calls.append(["advance"])


## Ends the dialogue: [signal dialogue_ended], as the component's stop does after freeing its UI. The test
## owns the template here, so nothing is freed.
func stop_dialogue() -> void:
	calls.append(["stop"])
	active = false
	dialogue_ended.emit()


## Records the request and answers as the component would, without restoring a line: a test that wants
## one calls [method restore].
func go_back() -> Dictionary:
	calls.append(["back"])
	return {"ok": back_available} if back_available else {"ok": false, "reason": "empty"}


func can_go_back() -> bool:
	return back_available


func get_rollback_availability() -> Dictionary:
	return {"canGoBack": back_available, "steps": 1 if back_available else 0, "reason": null if back_available else "empty"}


func get_current_dialogue() -> StoryFlowDialogueState:
	return state


func get_dialogue_entry_serial() -> int:
	return _serial


func get_dialogue_log() -> Array:
	return log_entries


func is_dialogue_active() -> bool:
	return active
