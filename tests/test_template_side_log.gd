extends SceneTree
## The Side Log dialogue template (addons/storyflow/ui/templates/side_log/storyflow_side_log.tscn) against StoryFlow
## Editor's build sheet for it (docs/ui-parity/build-sheet-subtitles-side-log.md in the editor's repository). The
## scene's Stage is the 1920x1080 frame before the base sizes it, so the Godot editor shows the template as it plays at
## 1080p. A real component plays the parity story (tests/fixtures/dialogue-log-v1/parity) inside a 1920x1080
## SubViewport, walked as the parity contract walks it with the template's own input: a click on the Continue twice, a
## click on the first option, the pointer's first motion over the next line's first option and Enter, then Back. At
## each state every part shown sits where the sheet's section 5 measured it, with Leave where ruling E7 puts it, every
## other part is absent and the log's entries read what the component's log holds. Then, with
## tests/template_test_stub.gd: the entries as section 3 draws them, kept from change to change; a line's text right
## after its speaker's name with a speaker_gap of 0; story text that looks like markup, line breaks and a long word
## (Review Focus 2, E13); the Continue and the Options by the line (section 0.6); the rows' looks; a log too long for
## the panel, kept at its end with its bar taking its width (E15); a row the keys highlight out of view, scrolled into
## it whole and no further on a 1080p and a 720p stage; the wheel, which only scrolls a log that can scroll, rows
## included, and moves the highlight over a log that can't and outside the panel, while a turn with Ctrl held at
## either end of the log is left to the game. Last, the panel on a 4:3 stage.
##
## Run from the repository root:
##   godot --headless --audio-driver Dummy --script res://tests/test_template_side_log.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")
const Stub = preload("res://tests/template_test_stub.gd")
const SCENE := "res://addons/storyflow/ui/templates/side_log/storyflow_side_log.tscn"
const PARITY := "res://tests/fixtures/dialogue-log-v1/parity"

## The parity story's lines, in the walk's order: narration, a speaker, three options, six options, the last line.
const NARRATION := "b9568c11723c4fe883682894e51e5c40"
const SPEAKER := "0dc413f68bdc4bc29f42dbce73719fdd"
const OPTIONS_3 := "3b13255852244761b557e85c684c5198"
const OPTIONS_6 := "82444aa3015e4e529f6e88441314c307"
const LAST := "a39ca5eb08c94383b689b035e2a3eb7e"
## A point of the 1920x1080 stage left of the panel, which holds nothing but the Stage itself.
const EMPTY := Vector2(640, 540)
## A point of the panel below everything the parity walk shows.
const PANEL_EMPTY := Vector2(1600, 900)

## The parts the parity contract measures for the Side Log (tests/ui-parity/parity-contract.json in the editor's
## repository).
const PARTS := ["Panel", "Log", "Options", "Option1", "Option2", "Option3", "Option4", "Option5", "Option6", "Continue", "Back", "Leave"]
## Boxes sized by their text, held to 4 du. Every other part is held to 2.
const TEXT_SIZED := ["Log"]
## The sheet's section 5 at 1920x1080, with Leave at the header's [W - 56, 24] (E7).
const PANEL := Rect2(1280, 0, 640, 1080)
const BACK := Rect2(1304, 24, 32, 32)
const LEAVE := Rect2(1864, 24, 32, 32)
## A line of log text, and the gap between the log's entries and under the Log.
const LINE_HEIGHT := 27.0
const GAP := 14.0
## The option rows' fills (section 3): none, then hover's, which pressed (E10) and the highlight (section 7 item 6) share.
const ROW_FILL := Color(0, 0, 0, 0)
const ROW_LIT := Color("#ffffff0f")
## The parity walk's log, entry by entry: a line's speaker in upper case before its text, a reply's text alone.
const NARRATION_TEXT := "The rain had not stopped since morning."
const SPEAKER_TEXT := "MARA You came back. I was starting to think you wouldn't."
const OPTIONS_3_TEXT := "MARA So, what now?"
const OPTIONS_6_TEXT := "MARA Then choose carefully."
const LAST_TEXT := "REN Whatever you decide, decide it now."

var checks := 0
var failures := 0
var manager: Node
var project
var viewport: SubViewport
var scene: PackedScene


func _initialize() -> void:
	await process_frame
	scene = load(SCENE) as PackedScene
	_check("the Side Log scene loads", scene != null)
	if scene:
		_test_stage_design_rect()
		manager = Manager.new()
		manager.name = "StoryFlowRuntime"
		root.add_child(manager)
		project = Importer.new().import_project(PARITY, "user://template_side_log/parity")
		manager.set_project(project)
		viewport = SubViewport.new()
		viewport.size = Vector2i(1920, 1080)
		root.add_child(viewport)
		# A game's window hears from the system that the pointer is over it. A SubViewport outside a container never
		# does, and until it does Godot hands a Control under the pointer none of its motions.
		viewport.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
		await _test_parity_walk()
		await _test_entries()
		await _test_no_speaker_gap()
		await _test_story_text()
		await _test_continue_and_options()
		await _test_row_looks()
		await _test_scrolling()
		await _test_highlight_in_view(Vector2i(1920, 1080))
		await _test_highlight_in_view(Vector2i(1280, 720))
		await _test_wheel()
		await _test_four_by_three()
		root.remove_child(viewport)
		viewport.free()
		await process_frame
	print("Side Log template: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: %s" % label)


## Plays the parity story from its start in a new component inside the viewport, the Side Log its UI.
func _start() -> Node:
	var component := Component.new()
	component.trace_enabled = false
	component.dialogue_ui_scene = scene
	viewport.add_child(component)
	component.start_dialogue_with_script(project.startup_script)
	return component


func _dispose(component: Node) -> void:
	component.stop_dialogue()
	viewport.remove_child(component)
	component.free()
	await process_frame


## A Side Log the stub drives, in the viewport, with a dialogue started.
func _stubbed() -> Array:
	var stub: Node = Stub.new()
	viewport.add_child(stub)
	var ui := scene.instantiate()
	ui.initialize_with_component(stub)
	viewport.add_child(ui)
	stub.start()
	return [stub, ui]


func _free_stubbed(pair: Array) -> void:
	for node in [pair[1], pair[0]]:
		viewport.remove_child(node)
		node.free()
	await process_frame


func _ui(component: Node) -> Node:
	return component._dialogue_ui_instance


func _node(component: Node) -> String:
	var state = component.get_current_dialogue()
	return state.node_id if state else ""


## A line's entry in the component's log shape.
static func _line(seq: int, text: String, speaker := "", blocks: Array = []) -> Dictionary:
	return {"seq": seq, "kind": "line", "node_id": "node-%d" % seq, "speaker": speaker, "text": text, "blocks": PackedStringArray(blocks)}


## A reply's entry in the component's log shape.
static func _reply(seq: int, text: String) -> Dictionary:
	return {"seq": seq, "kind": "reply", "text": text}


## The part named [param part_name] under the template's Stage, or null.
func _part(ui: Node, part_name: String) -> Control:
	return ui.get_node("Stage").find_child(part_name, true, false) as Control


## The first node of [param type] under [param control], or null.
func _inner(control: Control, type: String) -> Control:
	if control == null:
		return null
	var found := control.find_children("*", type, true, false)
	return found[0] as Control if not found.is_empty() else null


## The log's entries on screen, oldest first: the Log's shown RichTextLabels.
func _entries(ui: Node) -> Array:
	var log_part := _part(ui, "Log")
	if log_part == null:
		return []
	return log_part.get_children().filter(func(child: Node) -> bool: return child is RichTextLabel and (child as Control).visible)


## The log's one entry on screen, or null when it shows another count.
func _only_entry(ui: Node) -> RichTextLabel:
	var entries := _entries(ui)
	return entries[0] as RichTextLabel if entries.size() == 1 else null


## What each of [param entries] reads. An inline image, the gap after a speaker's name, reads as one space.
func _texts(entries: Array) -> Array:
	return entries.map(func(entry: RichTextLabel) -> String: return entry.get_parsed_text())


## What the entries for [param component]'s log read: a line's speaker in upper case and its text, then its text
## blocks each on a line of its own, a reply's text alone (section 3).
func _logged_texts(component: Node) -> Array:
	var texts := []
	for entry in component.get_dialogue_log():
		if entry.kind == "reply":
			texts.append(entry.text)
			continue
		var parts := PackedStringArray()
		for part in PackedStringArray([entry.text]) + entry.blocks:
			if not part.is_empty():
				parts.append(part)
		var body := "\n".join(parts)
		texts.append(body if entry.speaker.is_empty() else "%s %s" % [entry.speaker.to_upper(), body])
	return texts


## The log's entries read [param want] at [param state], and so does the component's log.
func _check_log(ui: Node, component: Node, state: String, want: Array) -> void:
	var shown := _texts(_entries(ui))
	_check("%s: the log's entries read %s (got %s)" % [state, want, shown], shown == want)
	_check("%s: each entry reads its entry of the component's log (got %s)" % [state, _logged_texts(component)], _logged_texts(component) == want)


## The text each option row shows, Option1 first.
func _row_texts(ui: Node) -> Array:
	var texts := []
	var index := 1
	while _part(ui, "Option%d" % index):
		texts.append((_inner(_part(ui, "Option%d" % index), "Label") as Label).text)
		index += 1
	return texts


## The file of [param font]'s face: its own, or its base font's for a variation.
func _face(font: Font) -> String:
	var variation := font as FontVariation
	if variation:
		return _face(variation.base_font)
	return font.resource_path if font else ""


## Whether [param font] slants its glyphs by a 0.25 skew, as Chromium synthesizes italic (section 7 item 1).
func _slanted(font: Font) -> bool:
	var variation := font as FontVariation
	return variation != null and variation.variation_transform.is_equal_approx(Transform2D(Vector2(1, 0.25), Vector2(0, 1), Vector2.ZERO))


## Whether [param entry] is drawn as a reply: Rubik-Regular 23 slanted by the 0.25 skew, in #9aa4b1.
func _is_reply(entry: Control) -> bool:
	var font := entry.get_theme_font("normal_font") if entry else null
	return font != null and _slanted(font) and _face(font).ends_with("/Rubik-Regular.ttf") \
		and entry.get_theme_font_size("normal_font_size") == 23 and entry.get_theme_color("default_color").is_equal_approx(Color("#9aa4b1"))


## Whether [param control] is drawn: visible in the tree and with an area, faded out neither by itself nor by
## anything above it.
func _shown(control: Control) -> bool:
	if control == null or not control.is_visible_in_tree() or control.size.x <= 0.0 or control.size.y <= 0.0:
		return false
	if control.self_modulate.a <= 0.0:
		return false
	var item: CanvasItem = control
	while item:
		if item.modulate.a <= 0.0:
			return false
		item = item.get_parent() as CanvasItem
	return true


## Whether [param values] are [param want], each to a hundredth.
func _all_near(values: Array, want: Array) -> bool:
	if values.size() != want.size():
		return false
	for i in values.size():
		if absf(values[i] - want[i]) > 0.01:
			return false
	return true


func _near(rect: Rect2, want: Rect2, tolerance: float) -> bool:
	return absf(rect.position.x - want.position.x) <= tolerance and absf(rect.position.y - want.position.y) <= tolerance \
		and absf(rect.size.x - want.size.x) <= tolerance and absf(rect.size.y - want.size.y) <= tolerance


## Whether [param control] shows whole inside [param view], a rect on screen.
func _whole(control: Control, view: Rect2) -> bool:
	return control != null and view.grow(0.01).encloses(control.get_global_rect())


func _format(rect: Rect2) -> String:
	return "[%s, %s, %s, %s]" % [snappedf(rect.position.x, 0.01), snappedf(rect.position.y, 0.01), snappedf(rect.size.x, 0.01), snappedf(rect.size.y, 0.01)]


## Every part [param want] names is shown where it says, within 2 du or 4 du for a text-sized box. Every other part
## the contract measures is absent.
func _check_parts(ui: Node, state: String, want: Dictionary) -> void:
	for part_name in PARTS:
		var control := _part(ui, part_name)
		if want.has(part_name):
			var tolerance := 4.0 if part_name in TEXT_SIZED else 2.0
			var rect := control.get_global_rect() if control else Rect2()
			_check("%s: %s at %s within %d du (got %s)" % [state, part_name, _format(want[part_name]), tolerance, _format(rect)],
				_shown(control) and _near(rect, want[part_name], tolerance))
		else:
			_check("%s: %s is absent" % [state, part_name], not _shown(control))


## The parts of a parity state on the 1920 stage: the Panel and Leave; Back when [param back]; the Log
## [param log_height] tall at the column's top; under it, 14 below, [param rows] option rows 40 tall with no gap or,
## with none, the Continue (section 5's rule for any state).
func _state(log_height: float, rows: int, back: bool) -> Dictionary:
	var under := 88.0 + log_height + GAP
	var parts := {"Panel": PANEL, "Log": Rect2(1312, 88, 576, log_height), "Leave": LEAVE}
	if back:
		parts["Back"] = BACK
	if rows == 0:
		parts["Continue"] = Rect2(1312, under, 32, 32)
	else:
		parts["Options"] = Rect2(1312, under, 576, rows * 40.0)
		for i in rows:
			parts["Option%d" % (i + 1)] = Rect2(1312, under + i * 40.0, 576, 40)
	return parts


## Waits for the template's fades and deferred redraws to finish, then a frame for the layout they started.
func _settle(ui: Node) -> void:
	for i in 600:
		await process_frame
		if not is_instance_valid(ui) or ui.is_settled():
			await process_frame
			return
	_check("the template settles", false)


func _key(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		viewport.push_input(event)


func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	viewport.push_input(event)


## Pushes a motion to [param at] with the left button held.
func _drag(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	viewport.push_input(event)


func _click(at: Vector2) -> void:
	_move(at)
	_button(at, MOUSE_BUTTON_LEFT)


## Pushes a press of [param button] at [param at], then its release, as [param pressed] and [param released] ask,
## with [param modifier] ("ctrl", "alt", "meta" or "shift") held.
func _button(at: Vector2, button: MouseButton, pressed := true, released := true, modifier := "") -> void:
	for down in [true, false]:
		if (down and not pressed) or (not down and not released):
			continue
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.global_position = at
		event.pressed = down
		if modifier != "":
			event.set(modifier + "_pressed", true)
		viewport.push_input(event)


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


## The fill [param row] draws now: the box of its draw mode, as a Button picks it.
func _fill(row: Control) -> Color:
	var button := row as Button
	if button == null:
		return Color.TRANSPARENT
	var box := button.get_theme_stylebox(["normal", "pressed", "hover", "disabled", "hover_pressed"][button.get_draw_mode()]) as StyleBoxFlat
	return box.bg_color if box else Color.TRANSPARENT


## The fill each option row draws now, Option1 first.
func _fills(ui: Node) -> Array:
	var fills := []
	var index := 1
	while _part(ui, "Option%d" % index):
		fills.append(_fill(_part(ui, "Option%d" % index)))
		index += 1
	return fills


## The text of the newest reply in [param component]'s log, the option the last choice took.
func _last_reply(component: Node) -> String:
	var replies: Array = component.get_dialogue_log().filter(func(entry): return entry.kind == "reply")
	return replies.back().text if not replies.is_empty() else ""


## The Stage as the scene holds it, instantiated and in no tree, so before the base sizes it: the 1080p frame at
## the origin, which is what the Godot editor shows.
func _test_stage_design_rect() -> void:
	var ui := scene.instantiate()
	var stage := ui.get_node_or_null(^"Stage") as Control
	var rect := Rect2(stage.position, stage.size) if stage else Rect2()
	_check("the scene's Stage is 1920x1080 at (0, 0) before the base sizes it (got %s)" % _format(rect),
		stage != null and rect == Rect2(0, 0, 1920, 1080))
	ui.free()


## The parity contract's walk with the parts and the log at each state, each step taken through the template's own
## input. The Continue is an image, so a click on it reaches the Stage and goes on (E11). The click on Option1 leaves
## the pointer over the reply it logs, where no row is; Enter chooses the next line's Option1 once the pointer's first
## motion over it has highlighted it.
func _test_parity_walk() -> void:
	var component := _start()
	var ui := _ui(component)
	var go_on := _part(ui, "Continue")
	_check("the Side Log has a Continue", go_on != null)
	if go_on == null:
		await _dispose(component)
		return
	await _settle(ui)
	_check("the walk starts on the narration", _node(component) == NARRATION)
	_check_parts(ui, "narration", _state(27, 0, false))
	_check_log(ui, component, "narration", [NARRATION_TEXT])

	_click(_center(go_on))
	_check("a click on the Continue goes on (E11)", _node(component) == SPEAKER)
	await _settle(ui)
	_check_parts(ui, "speaker", _state(95, 0, true))
	_check_log(ui, component, "speaker", [NARRATION_TEXT, SPEAKER_TEXT])
	var entries := _entries(ui)
	_check("speaker: Mara's entry wraps onto two lines, its second starting back at the column's left edge",
		entries.size() == 2 and (entries[1] as RichTextLabel).get_line_count() == 2)

	_click(_center(go_on))
	_check("a click on the Continue goes on to the three options", _node(component) == OPTIONS_3)
	await _settle(ui)
	_check_parts(ui, "options-3", _state(136, 3, true))
	_check_log(ui, component, "options-3", [NARRATION_TEXT, SPEAKER_TEXT, OPTIONS_3_TEXT])
	_check("options-3: the rows read the options in order, numbered",
		_row_texts(ui) == ["1. Tell me what happened.", "2. I brought what you asked for.", "3. We should leave before dark."])
	_click(PANEL_EMPTY)
	_check("a click on the panel does not go on from a line with options", _node(component) == OPTIONS_3)

	_click(_center(_part(ui, "Option1")))
	_check("a click on Option1 chooses it", _node(component) == OPTIONS_6)
	await _settle(ui)
	_check_parts(ui, "options-6", _state(218, 6, true))
	_check_log(ui, component, "options-6", [NARRATION_TEXT, SPEAKER_TEXT, OPTIONS_3_TEXT, "Tell me what happened.", OPTIONS_6_TEXT])
	entries = _entries(ui)
	_check("options-6: the reply is drawn as a reply and the line after it is not",
		entries.size() == 5 and _is_reply(entries[3]) and not _is_reply(entries[4]))
	_check("options-6: the rows read the options in order, numbered", _row_texts(ui) == ["1. Stay here.", "2. Head for the river.",
		"3. Ask about the letter.", "4. Check the door.", "5. Wait for Ren.", "6. Say nothing."])
	_check("options-6: with the pointer where the click left it, every row draws no fill and none is highlighted (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		_fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)) and ui._highlight == -1)
	var first := _part(ui, "Option1")
	_move(_center(first))
	_check("the pointer's first motion over Option1 highlights it and it alone draws the hover fill (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		ui._highlight == 0 and first.has_focus() and _fill(first).is_equal_approx(ROW_LIT)
		and _fills(ui).slice(1).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)))
	_key(KEY_ENTER)
	_check("Enter then chooses it", _node(component) == LAST and _last_reply(component) == "Stay here.")
	await _settle(ui)
	_check_parts(ui, "log", _state(300, 0, true))
	_check_log(ui, component, "log", [NARRATION_TEXT, SPEAKER_TEXT, OPTIONS_3_TEXT, "Tell me what happened.", OPTIONS_6_TEXT,
		"Stay here.", LAST_TEXT])

	_click(_center(_part(ui, "Back")))
	_check("a click on Back goes back to the six options", _node(component) == OPTIONS_6)
	await _settle(ui)
	_check_parts(ui, "back", _state(218, 6, true))
	_check_log(ui, component, "back", [NARRATION_TEXT, SPEAKER_TEXT, OPTIONS_3_TEXT, "Tell me what happened.", OPTIONS_6_TEXT])

	_click(_center(_part(ui, "Leave")))
	_check("a click on Leave ends the dialogue", not component.is_dialogue_active())
	await _dispose(component)


## Section 3's entries, drawn from the log on every change: a line's name in upper case in the bold font, then its
## text and its text blocks each on a line of its own (an empty one takes none), 27 a line and 14 apart; narration
## with no name; a reply in the ReplyTemplate's slanted font and colour. A change keeps the entries it leaves alone,
## rewrites the one it changes in place, drops the ones the log dropped and draws a kind the log changed anew.
func _test_entries() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var logged := [_line(1, "The rain fell."), _line(2, "You came back.", "Mara"), _reply(3, "Tell me what happened."),
		_line(4, "It began at the mill.", "Ren", ["The mill burned down.", "", "Nobody saw who did it."])]
	stub.show_line(Stub.line("It began at the mill.", [], "Ren"))
	stub.set_log(logged)
	await _settle(ui)
	var shown := _entries(ui)
	_check("one entry per logged entry, oldest first, a name in upper case and each text block on a line of its own (got %s)"
		% [_texts(shown)],
		_texts(shown) == ["The rain fell.", "MARA You came back.", "Tell me what happened.",
			"REN It began at the mill.\nThe mill burned down.\nNobody saw who did it."])
	if shown.size() != 4:
		await _free_stubbed(pair)
		return
	var heights := shown.map(func(entry: Control) -> float: return entry.size.y)
	_check("entries are 27 a line (got %s)" % [heights], _all_near(heights, [27.0, 27.0, 27.0, 81.0]))
	var gaps := []
	for i in range(1, shown.size()):
		gaps.append(shown[i].position.y - shown[i - 1].get_rect().end.y)
	_check("and 14 apart (got %s)" % [gaps], _all_near(gaps, [GAP, GAP, GAP]))
	_check("they fill the column, x 1312 and 576 wide (got %s)" % _format(shown[0].get_global_rect()),
		shown.all(func(entry: Control) -> bool: return absf(entry.get_global_rect().position.x - 1312.0) <= 0.01 and absf(entry.size.x - 576.0) <= 0.01))
	var line_entry := shown[1] as RichTextLabel
	_check("a line's text is Rubik-Regular 23 in #e6e9ee, never slanted",
		_face(line_entry.get_theme_font("normal_font")).ends_with("/Rubik-Regular.ttf") and line_entry.get_theme_font_size("normal_font_size") == 23
		and line_entry.get_theme_color("default_color").is_equal_approx(Color("#e6e9ee")) and not _slanted(line_entry.get_theme_font("normal_font")))
	_check("its name is Rubik-Bold 23 in #e2b04a, 11 before the text",
		_face(line_entry.get_theme_font("bold_font")).ends_with("/Rubik-Bold.ttf") and line_entry.get_theme_font_size("bold_font_size") == 23
		and ui.speaker_color.is_equal_approx(Color("#e2b04a")) and ui.speaker_gap == 11)
	_check("a reply is Rubik-Regular 23 slanted by a 0.25 skew, in #9aa4b1", _is_reply(shown[2]) and not _is_reply(shown[0]))

	logged = [logged[0], logged[1], logged[2], _line(4, "It began at the old mill.", "Ren")]
	stub.set_log(logged)
	await _settle(ui)
	var after := _entries(ui)
	_check("a change to the line on screen rewrites its entry in place and leaves the others (got %s)" % [_texts(after)],
		after == shown and _texts(after)[3] == "REN It began at the old mill." and absf(after[3].size.y - LINE_HEIGHT) <= 0.01)

	stub.set_log([logged[1], logged[2], logged[3], _line(5, "Then what?", "Mara")])
	await _settle(ui)
	after = _entries(ui)
	_check("an entry the log drops goes and a new one comes last, the rest kept (got %s)" % [_texts(after)],
		after.size() == 4 and after.slice(0, 3) == shown.slice(1) and not is_instance_valid(shown[0])
		and _texts(after) == ["MARA You came back.", "Tell me what happened.", "REN It began at the old mill.", "MARA Then what?"])

	stub.set_log([logged[1], logged[2]])
	await _settle(ui)
	_check("Back's trim drops the entries after its mark", _entries(ui) == shown.slice(1, 3))

	stub.set_log([_line(1, "A new talk."), _reply(2, "A reply where a line was.")])
	await _settle(ui)
	after = _entries(ui)
	_check("a log started again draws its entries, a reply where a line was drawn anew as a reply (got %s)" % [_texts(after)],
		_texts(after) == ["A new talk.", "A reply where a line was."] and after.size() == 2 and _is_reply(after[1]) and not _is_reply(after[0]))

	stub.set_log([])
	await _settle(ui)
	_check("an empty log shows no entry and the Log is absent", _entries(ui).is_empty() and not _shown(_part(ui, "Log")))
	await _free_stubbed(pair)


## A speaker_gap of 0 puts a line's text right after its speaker's name, with no gap image between them.
func _test_no_speaker_gap() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	ui.speaker_gap = 0
	stub.show_line(Stub.line("You came back.", [], "Mara"))
	stub.set_log([_line(1, "You came back.", "Mara")])
	await _settle(ui)
	var entry := _only_entry(ui)
	_check("with a speaker_gap of 0 the text follows the name with nothing between (got %s)" % JSON.stringify(entry.get_parsed_text() if entry else null),
		entry != null and entry.get_parsed_text() == "MARAYou came back.")
	await _free_stubbed(pair)


## Review Focus 2 with E13: story text shows exactly as written in the entries and the rows, even where a game's own
## translation catalog holds the same keys. An entry keeps its line breaks and runs of spaces and wraps inside the
## column, a 300-character word too. A row collapses white space after its number, as Subtitles' rows do.
func _test_story_text() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var markup := "[b]x[/b] {y} [url=a]b[/url]"
	var reply := "[i]Yes.[/i] {0}"
	var catalog := Translation.new()
	catalog.locale = TranslationServer.get_locale()
	catalog.add_message(markup, "Translated.")
	catalog.add_message(reply, "Translated.")
	# The row reads its number before the option's text, so the catalog holds that whole text too.
	catalog.add_message("1. " + reply, "Translated.")
	TranslationServer.add_translation(catalog)
	stub.show_line(Stub.line(markup, [reply], "Mara"))
	stub.set_log([_line(1, markup, "Mara"), _reply(2, reply), _line(3, markup)])
	await _settle(ui)
	var shown := _entries(ui)
	_check("a line that looks like markup shows exactly its characters after its speaker's name (got %s)" % [_texts(shown)],
		shown.size() == 3 and shown[0].get_parsed_text() == "MARA " + markup)
	_check("so does narration", shown.size() == 3 and shown[2].get_parsed_text() == markup
		and shown[2].get_total_character_count() == markup.length())
	_check("and a reply", shown.size() == 3 and shown[1].get_parsed_text() == reply and shown[1].get_total_character_count() == reply.length())
	var row := _inner(_part(ui, "Option1"), "Label") as Label
	_check("and a row, after its number", row != null and row.text == "1. " + reply and row.get_total_character_count() == ("1. " + reply).length())
	TranslationServer.remove_translation(catalog)

	# A CRLF shows as one break. Godot 4.6 drops its CR from a RichTextLabel's parsed text, where 4.3 keeps it.
	var breaks := "One\nTwo\n\nThree  four\t five\r\nsix"
	stub.set_log([_line(1, breaks, "Mara")])
	await _settle(ui)
	var entry := _only_entry(ui)
	_check("an entry keeps its line breaks and runs of spaces, a CRLF as one break (E13) (got %s)" % JSON.stringify(entry.get_parsed_text() if entry else null),
		entry != null and entry.get_parsed_text().replace("\r\n", "\n") == "MARA " + breaks.replace("\r\n", "\n") and entry.get_line_count() == 5)
	_check("a line apiece, 27 each (got %s)" % _format(entry.get_global_rect() if entry else Rect2()),
		entry != null and absf(entry.size.y - 5 * LINE_HEIGHT) <= 0.01)

	var word := "W".repeat(300)
	stub.set_log([_line(1, word, "Mara")])
	await _settle(ui)
	entry = _only_entry(ui)
	var log_box := _part(ui, "Log").get_global_rect()
	_check("a 300-character word shows whole", entry != null and entry.get_parsed_text() == "MARA " + word)
	_check("and wraps onto several lines of the column, 27 each, all inside the Log (got %d lines, %s)"
		% [entry.get_line_count() if entry else 0, _format(entry.get_global_rect() if entry else Rect2())],
		entry != null and entry.get_line_count() > 1 and entry.get_content_width() <= 576.01 and absf(entry.size.x - 576.0) <= 0.01
		and absf(entry.size.y - entry.get_line_count() * LINE_HEIGHT) <= 0.01 and log_box.encloses(entry.get_global_rect()))

	stub.show_line(Stub.line("Pick.", ["  Go\n  on. ", "Two\tspaces  here."]))
	await _settle(ui)
	_check("a row collapses runs of white space to single spaces after its number (got %s)" % [_row_texts(ui)],
		_row_texts(ui) == ["1. Go on.", "2. Two spaces here."])
	await _free_stubbed(pair)


## Section 0.6 and the graph: the Continue shows, 14 under the Log at the column's left edge, only on a line with no
## options that a click goes on from; the Options show only while the line has options. A click on the Continue, a
## click on the panel where nothing is and Space go on from such a line (E11).
func _test_continue_and_options() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var go_on := _part(ui, "Continue")
	if go_on == null:
		_check("the Side Log has a Continue", false)
		await _free_stubbed(pair)
		return
	_move(EMPTY)
	stub.set_log([_line(1, "Nothing leads on.")])
	var stuck: Object = Stub.line("Nothing leads on.")
	stuck.can_advance = false
	stub.show_line(stuck)
	await _settle(ui)
	_check("a line that can't go on shows no Continue", not _shown(go_on))
	_check("and a line without options no Options", not _shown(_part(ui, "Options")))
	var voiced: Object = Stub.line("Listen.")
	voiced.audio_advance_on_end = true
	stub.show_line(voiced)
	await _settle(ui)
	_check("a line waiting for its voice without skip shows no Continue", not _shown(go_on))
	_click(EMPTY)
	_click(PANEL_EMPTY)
	_key(KEY_SPACE)
	_check("and neither a click nor Space goes on", stub.calls.is_empty())
	voiced.audio_allow_skip = true
	stub.refresh()
	await process_frame
	_check("once its voice may be skipped the Continue shows, 14 under the Log at the column's left edge (got %s)" % _format(go_on.get_global_rect()),
		_shown(go_on) and _near(go_on.get_global_rect(), Rect2(1312, 88 + LINE_HEIGHT + GAP, 32, 32), 0.01))
	var image := go_on as TextureRect
	_check("it is continue.png drawn 32x32, whole", image != null and image.texture != null and image.texture.resource_path.ends_with("/continue.png")
		and image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	_click(_center(go_on))
	_check("a click on it goes on", stub.calls == [["advance"]])
	_click(PANEL_EMPTY)
	_check("so does a click on the panel where nothing is", stub.calls == [["advance"], ["advance"]])
	_key(KEY_SPACE)
	_check("and Space", stub.calls == [["advance"], ["advance"], ["advance"]])
	stub.show_line(Stub.line("Which?", ["Left.", "Right."]))
	await _settle(ui)
	_check("a line with options shows the Options 14 under the Log and no Continue (got %s)" % _format(_part(ui, "Options").get_global_rect()),
		_shown(_part(ui, "Options")) and _near(_part(ui, "Options").get_global_rect(), Rect2(1312, 88 + LINE_HEIGHT + GAP, 576, 80), 0.01)
		and not _shown(go_on))
	await _free_stubbed(pair)


## Section 3's rows: 576 wide and 40 tall with no gap, the label "N. text" in Rubik-Regular 23 #e2b04a from x 1324 to
## 12 short of the row's right edge, centred. No fill until hover, the highlight (section 7 item 6) or a press (E10)
## light a row with #ffffff0f, with nothing drawn over the highlighted row. A long option wraps and grows its row, 27
## a line, and a press dragged off its row leaves every row unlit.
func _test_row_looks() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	var long := "I brought what you asked for, though it cost me far more than I want to say out loud to anyone here."
	stub.set_log([_line(1, "Pick one.", "Mara")])
	stub.show_line(Stub.line("Pick one.", ["A.", long, "C."], "Mara"))
	await _settle(ui)
	var rows := [_part(ui, "Option1"), _part(ui, "Option2"), _part(ui, "Option3")]
	if rows.has(null):
		_check("three options make three rows", false)
		await _free_stubbed(pair)
		return
	_check("the rows draw no fill", _fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)))
	var label := _inner(rows[0], "Label") as Label
	var settings := label.label_settings if label else null
	_check("a row's label is Rubik-Regular 23 in #e2b04a", settings != null and settings.font_size == 23
		and _face(settings.font).ends_with("/Rubik-Regular.ttf") and settings.font_color.is_equal_approx(Color("#e2b04a")))
	var first: Rect2 = rows[0].get_global_rect()
	_check("from x 1324 to 12 short of its row's right edge, centred in the row (got %s)" % _format(label.get_global_rect()),
		_near(label.get_global_rect(), Rect2(1324, first.position.y, 552, 40), 0.01) and label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER)
	var wrapped := _inner(rows[1], "Label") as Label
	_check("a long option wraps and grows its row, 27 a line (got %d lines, %s)" % [wrapped.get_line_count(), _format(rows[1].get_global_rect())],
		wrapped.get_line_count() >= 2 and absf(rows[1].size.y - wrapped.get_line_count() * LINE_HEIGHT) <= 0.01)
	_check("the rows are 576 wide and touch", rows.all(func(each: Control) -> bool: return absf(each.size.x - 576.0) <= 0.01)
		and absf(rows[1].position.y - rows[0].get_rect().end.y) <= 0.01 and absf(rows[2].position.y - rows[1].get_rect().end.y) <= 0.01)
	_key(KEY_DOWN)
	_check("the highlighted row draws the hover fill", _fill(rows[0]).is_equal_approx(ROW_LIT) and _fill(rows[1]).is_equal_approx(ROW_FILL))
	_check("and nothing over it", rows[0].has_focus() and rows[0].get_theme_stylebox("focus") is StyleBoxEmpty)
	_move(_center(rows[2]))
	_check("the row under the pointer draws the hover fill", _fill(rows[2]).is_equal_approx(ROW_LIT) and _fill(rows[0]).is_equal_approx(ROW_FILL))
	_button(_center(rows[2]), MOUSE_BUTTON_LEFT, true, false)
	_check("a pressed row draws the hover fill (E10)", (rows[2] as Button).get_draw_mode() == BaseButton.DRAW_PRESSED and _fill(rows[2]).is_equal_approx(ROW_LIT))
	# Godot sends the held motions to the pressed row even once the pointer has left it.
	_drag(EMPTY)
	_check("dragged off its row with the button held, the press leaves nothing highlighted and no row lit (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		ui._highlight == -1 and _fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)))
	_button(EMPTY, MOUSE_BUTTON_LEFT, false, true)
	_check("released away from its row the press chooses nothing", stub.calls.is_empty())
	_key(KEY_2)
	_check("2 chooses the second option", stub.calls == [["choose", "option-2"]])
	_click(_center(rows[0]))
	_check("a click on a row chooses its option", stub.calls.back() == ["choose", "option-1"])
	await _free_stubbed(pair)


## E15 with section 1's scrolling: a log too long for the panel shows the Scroll's bar, 6 wide along the panel's right
## edge, which takes its width from the log while shown. After each change the Scroll jumps to its end, so the newest
## entry and the Continue or the options after it show inside the panel. Over the log the wheel scrolls it and leaves
## the highlight alone; the scroll it gave stays until the next change, and at the log's end the wheel does nothing.
## A log that fits again hides the bar.
func _test_scrolling() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	var logged := []
	for i in 30:
		var text := "Line %d of the talk." % (i + 1)
		if i % 4 == 0:
			text = "Line %d of the talk, which runs on long enough to wrap onto a second line of the log." % (i + 1)
		logged.append(_line(i + 1, text, "Mara" if i % 2 == 0 else ""))
	stub.show_line(Stub.line("Line 30 of the talk."))
	stub.set_log(logged)
	await _settle(ui)
	var scroll := _part(ui, "Scroll") as ScrollContainer
	var shown := _entries(ui)
	_check("30 lines: thirty entries in a Scroll", scroll != null and shown.size() == 30)
	if scroll == null or shown.size() != 30:
		await _free_stubbed(pair)
		return
	var bar := scroll.get_v_scroll_bar()
	var panel := _part(ui, "Panel").get_global_rect()
	var view := scroll.get_global_rect()
	var go_on := _part(ui, "Continue")
	_check("the log overflows and shows the bar, 6 wide along the panel's right edge for the Scroll's full height (got %s)" % _format(bar.get_global_rect()),
		bar.visible and _near(bar.get_global_rect(), Rect2(1914, 56, 6, 1024), 0.01))
	_check("while shown the bar takes its width from the log, 570 of 576 (E15) (got %s)" % _format(_part(ui, "Log").get_global_rect()),
		absf(_part(ui, "Log").size.x - 570.0) <= 0.01)
	_check("the Scroll is at its end (got %s of %s)" % [bar.value, bar.max_value - bar.page],
		bar.value > 0.0 and absf(bar.value - (bar.max_value - bar.page)) <= 0.01)
	_check("the last line is inside the Panel's rect and the Scroll's (got %s)" % _format(shown.back().get_global_rect()),
		panel.encloses(shown.back().get_global_rect()) and view.encloses(shown.back().get_global_rect()))
	_check("and so is the Continue under it, the column's padding of 32 under that (got %s)" % _format(go_on.get_global_rect()),
		_shown(go_on) and view.encloses(go_on.get_global_rect()) and absf(go_on.get_global_rect().end.y - 1048.0) <= 0.01)

	logged.append(_line(31, "Which way now?", "Mara"))
	stub.show_line(Stub.line("Which way now?", ["North.", "South.", "East."], "Mara"))
	stub.set_log(logged)
	await _settle(ui)
	var third := _part(ui, "Option3")
	_check("a new line with options jumps to the end again, its entry and its last row inside the Scroll (got %s)" % _format(third.get_global_rect()),
		view.encloses(_entries(ui).back().get_global_rect()) and view.encloses(third.get_global_rect())
		and absf(bar.value - (bar.max_value - bar.page)) <= 0.01)

	var over_log := _center(_entries(ui)[27])
	_key(KEY_DOWN)
	var end := bar.value
	_button(over_log, MOUSE_BUTTON_WHEEL_UP)
	var up := bar.value
	_check("over the log the wheel scrolls it up and leaves the highlight alone (got %s from %s, highlight %d)" % [up, end, ui._highlight],
		up < end and ui._highlight == 0)
	await process_frame
	scroll.queue_sort()
	await process_frame
	await process_frame
	_check("the scroll the wheel gave stays while nothing changes (got %s)" % bar.value, is_equal_approx(bar.value, up))
	_button(over_log, MOUSE_BUTTON_WHEEL_DOWN)
	_check("the wheel scrolls it back down to its end, the highlight still alone (got %s, highlight %d)" % [bar.value, ui._highlight],
		is_equal_approx(bar.value, end) and ui._highlight == 0)
	_button(over_log, MOUSE_BUTTON_WHEEL_DOWN)
	_check("at its end the wheel over the log does nothing, the highlight still alone (got %s, highlight %d)" % [bar.value, ui._highlight],
		is_equal_approx(bar.value, end) and ui._highlight == 0)

	bar.value = 0.0
	await process_frame
	logged.append(_reply(32, "North."))
	stub.set_log(logged)
	await _settle(ui)
	_check("the next change jumps back to the end (got %s of %s)" % [bar.value, bar.max_value - bar.page],
		absf(bar.value - (bar.max_value - bar.page)) <= 0.01)

	stub.set_log([_line(1, "Short again.")])
	await _settle(ui)
	_check("a log that fits again hides the bar and gives the log back its 576 (got %s)" % _format(_part(ui, "Log").get_global_rect()),
		not bar.visible and absf(_part(ui, "Log").size.x - 576.0) <= 0.01 and bar.value == 0.0)
	await _free_stubbed(pair)


## A row the highlight moves to scrolls into view whole and no further, on a [param size] stage. Godot 4.3's own
## follow_focus misses by the Stage's scale, so at 720p it would leave the row cut. Under a log scrolled up, Down and
## then Up highlight a row below the view; a row already whole in view leaves the scroll where it is. Then three rows
## taller together than the Scroll, any two of them shorter: at the log's end the first one starts above the view,
## and Up to it scrolls back.
func _test_highlight_in_view(size: Vector2i) -> void:
	viewport.size = size
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var at := "%dx%d" % [size.x, size.y]
	# One du on screen: the Stage is 1080 du tall.
	var unit := size.y / 1080.0
	_move(EMPTY)
	var logged := []
	for i in 30:
		logged.append(_line(i + 1, "Line %d of the talk." % (i + 1), "Mara"))
	stub.set_log(logged)
	stub.show_line(Stub.line("Line 30 of the talk.", ["North.", "South.", "East."], "Mara"))
	await _settle(ui)
	var scroll := _part(ui, "Scroll") as ScrollContainer
	var rows := [_part(ui, "Option1"), _part(ui, "Option2"), _part(ui, "Option3")]
	if scroll == null or rows.has(null):
		_check("%s: a long log and three options in a Scroll" % at, false)
		await _free_stubbed(pair)
		viewport.size = Vector2i(1920, 1080)
		return
	var bar := scroll.get_v_scroll_bar()
	var view := scroll.get_global_rect()

	bar.value = 0.0
	await process_frame
	_check("%s: scrolled up, the rows are below the view" % at, not rows.any(func(row: Control) -> bool: return _whole(row, view)))
	_key(KEY_DOWN)
	await process_frame
	var box: Rect2 = rows[0].get_global_rect()
	_check("%s: Down highlights Option1 and scrolls it up whole, its bottom on the Scroll's (got %s in %s)" % [at, _format(box), _format(view)],
		ui._highlight == 0 and _whole(rows[0], view) and view.end.y - box.end.y < unit)
	_key(KEY_DOWN)
	await process_frame
	box = rows[1].get_global_rect()
	_check("%s: Down then brings Option2 up whole and no further (got %s in %s)" % [at, _format(box), _format(view)],
		ui._highlight == 1 and _whole(rows[1], view) and view.end.y - box.end.y < unit)
	var kept := bar.value
	_key(KEY_UP)
	await process_frame
	_check("%s: Up to Option1, whole in view already, leaves the scroll where it is (got %s, was %s)" % [at, bar.value, kept],
		ui._highlight == 0 and bar.value == kept and _whole(rows[0], view))
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	await process_frame
	bar.value = 0.0
	await process_frame
	_key(KEY_UP)
	await process_frame
	box = rows[1].get_global_rect()
	_check("%s: scrolled up again, Up from Option3 highlights Option2 and scrolls it up whole (got %s in %s)" % [at, _format(box), _format(view)],
		ui._highlight == 1 and _whole(rows[1], view) and view.end.y - box.end.y < unit)

	# About 15 lines a row: three outgrow the Scroll's 1024 du, two fit in it at 27 or 29 du a line.
	var tall := "The ferry waits below the mill while the river climbs the old stone steps. ".repeat(10)
	stub.set_log([_line(1, "Choose.", "Mara")])
	stub.show_line(Stub.line("Choose.", [tall, tall, tall], "Mara"))
	await _settle(ui)
	rows = [_part(ui, "Option1"), _part(ui, "Option2"), _part(ui, "Option3")]
	var end := bar.value
	_check("%s: three tall rows outgrow the Scroll, which shows its end, Option1 starting above the view (got %s)" % [at, _format(rows[0].get_global_rect())],
		absf(end - (bar.max_value - bar.page)) <= 0.01 and rows[0].get_global_rect().position.y < view.position.y
		and _whole(rows[1], view) and _whole(rows[2], view))
	_key(KEY_UP)
	_key(KEY_UP)
	await process_frame
	_check("%s: Up highlights Option3, then Option2, both whole in view, and the scroll stays at its end (got %s of %s)" % [at, bar.value, end],
		ui._highlight == 1 and bar.value == end)
	_key(KEY_UP)
	await process_frame
	box = rows[0].get_global_rect()
	_check("%s: Up to Option1 scrolls it down whole, its top on the Scroll's (got %s in %s)" % [at, _format(box), _format(view)],
		ui._highlight == 0 and _whole(rows[0], view) and box.position.y - view.position.y < unit)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	await process_frame
	box = rows[2].get_global_rect()
	_check("%s: Down to Option3, below the view now, scrolls it up whole and no further (got %s in %s)" % [at, _format(box), _format(view)],
		ui._highlight == 2 and _whole(rows[2], view) and view.end.y - box.end.y < unit)
	await _free_stubbed(pair)
	viewport.size = Vector2i(1920, 1080)


## The wheel as ruled for the Side Log: while the log can scroll, its bar shown, the wheel over it, rows included,
## only scrolls it. At either end it does nothing and it never moves the highlight. With no bar, and anywhere outside
## the panel, it moves the highlight (E8). Each turn over the log starts from Option2 highlighted, so a turn that
## reached the highlight would move it either way.
func _test_wheel() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	# 21 one-line entries and three rows outgrow the Scroll by little, so the rows show whole at the log's top and end.
	var logged := []
	for i in 21:
		logged.append(_line(i + 1, "Line %d of the talk." % (i + 1)))
	var options := ["North.", "South.", "East."]
	stub.set_log(logged)
	stub.show_line(Stub.line("Line 21 of the talk.", options))
	await _settle(ui)
	var scroll := _part(ui, "Scroll") as ScrollContainer
	var rows := [_part(ui, "Option1"), _part(ui, "Option2"), _part(ui, "Option3")]
	var shown := _entries(ui)
	if scroll == null or rows.has(null) or shown.size() != 21:
		_check("21 entries and three options in a Scroll", false)
		await _free_stubbed(pair)
		return
	var bar := scroll.get_v_scroll_bar()
	var view := scroll.get_global_rect()
	var end := bar.value
	_check("the log outgrows the Scroll by little: the bar shows, the Scroll at its end, every row whole (got %s of %s)" % [end, bar.max_value - bar.page],
		bar.visible and end > 0.0 and absf(end - (bar.max_value - bar.page)) <= 0.01 and rows.all(func(row: Control) -> bool: return _whole(row, view)))
	var entry: Control = shown[10]

	ui.highlight(1, "keys")
	_move(_center(entry))
	_button(_center(entry), MOUSE_BUTTON_WHEEL_DOWN)
	_check("at the log's end the wheel down over an entry does nothing (got %s of %s, highlight %d)" % [bar.value, end, ui._highlight],
		bar.value == end and ui._highlight == 1)
	ui.highlight(1, "keys")
	_button(_center(entry), MOUSE_BUTTON_WHEEL_UP)
	_check("the wheel up from the end scrolls the log and leaves the highlight (got %s from %s, highlight %d)" % [bar.value, end, ui._highlight],
		bar.value < end and ui._highlight == 1)
	bar.value = 0.0
	await process_frame
	_check("at the log's top every row shows whole too", rows.all(func(row: Control) -> bool: return _whole(row, view)))
	ui.highlight(1, "keys")
	_move(_center(entry))
	_button(_center(entry), MOUSE_BUTTON_WHEEL_UP)
	_check("at the log's top the wheel up over an entry does nothing (got %s, highlight %d)" % [bar.value, ui._highlight],
		bar.value == 0.0 and ui._highlight == 1)
	_button(_center(entry), MOUSE_BUTTON_WHEEL_UP, true, false, "ctrl")
	_check("at the log's top Ctrl+wheel up over an entry is left to the game: unhandled, the log and the highlight stay (got %s, highlight %d)"
		% [bar.value, ui._highlight], not viewport.is_input_handled() and bar.value == 0.0 and ui._highlight == 1)
	_button(_center(entry), MOUSE_BUTTON_WHEEL_UP, false, true, "ctrl")
	_move(_center(rows[1]))
	ui.highlight(1, "keys")
	_button(_center(rows[1]), MOUSE_BUTTON_WHEEL_UP)
	_check("nor does the wheel up over the option row the pointer lights there (got %s, highlight %d)" % [bar.value, ui._highlight],
		bar.value == 0.0 and ui._highlight == 1)
	bar.value = end
	await process_frame
	_move(_center(rows[1]))
	ui.highlight(1, "keys")
	_button(_center(rows[1]), MOUSE_BUTTON_WHEEL_DOWN)
	_check("nor the wheel down over that row at the log's end (got %s of %s, highlight %d)" % [bar.value, end, ui._highlight],
		bar.value == end and ui._highlight == 1)
	_move(_center(entry))
	ui.highlight(1, "keys")
	_button(_center(entry), MOUSE_BUTTON_WHEEL_DOWN, true, false, "ctrl")
	_check("at the log's end Ctrl+wheel down over an entry is left to the game: unhandled, the log and the highlight stay (got %s of %s, highlight %d)"
		% [bar.value, end, ui._highlight], not viewport.is_input_handled() and bar.value == end and ui._highlight == 1)
	_button(_center(entry), MOUSE_BUTTON_WHEEL_DOWN, false, true, "ctrl")

	stub.set_log([_line(1, "Short.")])
	stub.show_line(Stub.line("Short.", options))
	await _settle(ui)
	entry = _only_entry(ui)
	if entry == null:
		_check("a short log shows its one entry", false)
		await _free_stubbed(pair)
		return
	_move(_center(entry))
	var seen := []
	for turn in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_button(_center(entry), turn)
		seen.append(ui._highlight)
	_check("with no bar the wheel over the log moves the highlight, down twice then up (got %s)" % [seen], not bar.visible and seen == [0, 1, 0])
	_move(_center(rows[2]))
	_button(_center(rows[2]), MOUSE_BUTTON_WHEEL_UP)
	_check("and so does the wheel over the option row the pointer lights (got highlight %d)" % ui._highlight, ui._highlight == 1)

	stub.set_log(logged)
	stub.show_line(Stub.line("Line 21 of the talk.", options))
	await _settle(ui)
	_move(EMPTY)
	end = bar.value
	seen = []
	for turn in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_button(EMPTY, turn)
		seen.append(ui._highlight)
	_check("with the bar shown the wheel outside the panel moves the highlight and leaves the log (got %s, %s of %s)" % [seen, bar.value, end],
		bar.visible and seen == [0, 1, 0] and bar.value == end)
	await _free_stubbed(pair)


## Section 7 item 11: the panel is 640 at any aspect ratio, at the stage's right edge, with Back and Leave in its
## header and the log in its column. Here a 1440x1080 viewport: a 4:3 stage 1440 wide.
func _test_four_by_three() -> void:
	viewport.size = Vector2i(1440, 1080)
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.set_back(true)
	stub.set_log([_line(1, NARRATION_TEXT)])
	stub.show_line(Stub.line(NARRATION_TEXT))
	await _settle(ui)
	_check_parts(ui, "4:3", {"Panel": Rect2(800, 0, 640, 1080), "Log": Rect2(832, 88, 576, 27), "Continue": Rect2(832, 129, 32, 32),
		"Back": Rect2(824, 24, 32, 32), "Leave": Rect2(1384, 24, 32, 32)})
	await _free_stubbed(pair)
	viewport.size = Vector2i(1920, 1080)
