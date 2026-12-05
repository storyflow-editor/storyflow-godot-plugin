extends SceneTree
## The Subtitles dialogue template (addons/storyflow/ui/templates/subtitles/storyflow_subtitles.tscn) against
## StoryFlow Editor's build sheet for it (docs/ui-parity/build-sheet-subtitles-side-log.md in the editor's
## repository). The scene's Stage is the 1920x1080 frame before the base sizes it, so the Godot editor shows the
## template as it plays at 1080p. A real component plays the parity story (tests/fixtures/dialogue-log-v1/parity)
## inside a 1920x1080 SubViewport, walked as the parity contract walks it with the template's own input:
## ShowReplies twice, a click on the first option, the pointer's first motion over the next line's first option and
## Enter, then Back. At each state every part shown sits where the sheet's section 5 measured it, with the engine
## footer of ruling E7, and every other part is absent. Then, with
## tests/template_test_stub.gd: ShowReplies on lines that can't go on (R37, E11), story text that looks like
## markup, white space and a long word (Review Focus 2), the Line's shadow and the text colours, an empty line, a
## wrapped row, the rows' looks, a keyboard highlight ending with its line, a Line a restyle lifts and a portrait
## stage, where the Line keeps the sheet's side margins.
##
## Run from the repository root:
##   godot --headless --audio-driver Dummy --script res://tests/test_template_subtitles.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")
const Stub = preload("res://tests/template_test_stub.gd")
const SCENE := "res://addons/storyflow/ui/templates/subtitles/storyflow_subtitles.tscn"
const PARITY := "res://tests/fixtures/dialogue-log-v1/parity"

## The parity story's lines, in the walk's order: narration, a speaker, three options, six options, the last line.
const NARRATION := "b9568c11723c4fe883682894e51e5c40"
const SPEAKER := "0dc413f68bdc4bc29f42dbce73719fdd"
const OPTIONS_3 := "3b13255852244761b557e85c684c5198"
const OPTIONS_6 := "82444aa3015e4e529f6e88441314c307"
const LAST := "a39ca5eb08c94383b689b035e2a3eb7e"
## A point of the 1920x1080 stage that holds nothing but the Stage itself.
const EMPTY := Vector2(1500, 300)

## The parts the parity contract measures for Subtitles (tests/ui-parity/parity-contract.json in the editor's
## repository).
const PARTS := ["Line", "Options", "Option1", "Option2", "Option3", "Option4", "Option5", "Option6", "Back", "ShowReplies", "Leave"]
## Boxes sized by their text, held to 4 px. Every other part is held to 2.
const TEXT_SIZED := ["Line", "ShowReplies", "Leave"]
## The sheet's section 5 at 1920x1080, with the engine footer: ShowReplies, then Leave 24 to its right, then Back
## 8 to the right of Leave (E7).
const LINE := Rect2(510, 971, 900, 47)
const SHOW_REPLIES := Rect2(1630, 1037, 110, 22)
const LEAVE := Rect2(1764, 1037, 92, 22)
const BACK := Rect2(1864, 1032, 32, 32)
const THREE := {"Options": Rect2(680, 775, 560, 130), "Option1": Rect2(680, 775, 560, 40), "Option2": Rect2(680, 820, 560, 40),
	"Option3": Rect2(680, 865, 560, 40)}
const SIX := {"Options": Rect2(680, 640, 560, 265), "Option1": Rect2(680, 640, 560, 40), "Option2": Rect2(680, 685, 560, 40),
	"Option3": Rect2(680, 730, 560, 40), "Option4": Rect2(680, 775, 560, 40), "Option5": Rect2(680, 820, 560, 40),
	"Option6": Rect2(680, 865, 560, 40)}
## The option rows' fills (section 3): normal, then hover, which pressed (E10) and the highlight (section 7 item 4) share.
const ROW_FILL := Color("#8291a266")
const ROW_LIT := Color("#8291a2a6")

var checks := 0
var failures := 0
var manager: Node
var project
var viewport: SubViewport
var scene: PackedScene


func _initialize() -> void:
	await process_frame
	scene = load(SCENE) as PackedScene
	_check("the Subtitles scene loads", scene != null)
	if scene:
		_test_stage_design_rect()
		manager = Manager.new()
		manager.name = "StoryFlowRuntime"
		root.add_child(manager)
		project = Importer.new().import_project(PARITY, "user://template_subtitles/parity")
		manager.set_project(project)
		viewport = SubViewport.new()
		viewport.size = Vector2i(1920, 1080)
		root.add_child(viewport)
		# A game's window hears from the system that the pointer is over it. A SubViewport outside a container never
		# does, and until it does Godot hands a Control under the pointer none of its motions.
		viewport.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
		await _test_parity_walk()
		await _test_show_replies()
		await _test_line_text()
		await _test_line_shadow_and_text_colours()
		await _test_empty_line_and_wrapped_row()
		await _test_row_looks()
		await _test_highlight_ends_with_its_line()
		await _test_lifted_line()
		await _test_narrow_stage()
		root.remove_child(viewport)
		viewport.free()
		await process_frame
	print("Subtitles template: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: %s" % label)


## Plays the parity story from its start in a new component inside the viewport, Subtitles its UI.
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


## A Subtitles the stub drives, in the viewport, with a dialogue started. [param restyle], when given, is called
## with the scene's root before it enters the tree, as a restyled .tscn would be.
func _stubbed(restyle := Callable()) -> Array:
	var stub: Node = Stub.new()
	viewport.add_child(stub)
	var ui := scene.instantiate()
	if restyle.is_valid():
		restyle.call(ui)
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


## The part named [param part_name] under the template's Stage, or null.
func _part(ui: Node, part_name: String) -> Control:
	return ui.get_node("Stage").find_child(part_name, true, false) as Control


## The first node of [param type] under [param control], or null.
func _inner(control: Control, type: String) -> Control:
	if control == null:
		return null
	var found := control.find_children("*", type, true, false)
	return found[0] as Control if not found.is_empty() else null


## The text each option row shows, Option1 first.
func _row_texts(ui: Node) -> Array:
	var texts := []
	var index := 1
	while _part(ui, "Option%d" % index):
		texts.append((_inner(_part(ui, "Option%d" % index), "Label") as Label).text)
		index += 1
	return texts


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


func _near(rect: Rect2, want: Rect2, tolerance: float) -> bool:
	return absf(rect.position.x - want.position.x) <= tolerance and absf(rect.position.y - want.position.y) <= tolerance \
		and absf(rect.size.x - want.size.x) <= tolerance and absf(rect.size.y - want.size.y) <= tolerance


func _format(rect: Rect2) -> String:
	return "[%s, %s, %s, %s]" % [snappedf(rect.position.x, 0.01), snappedf(rect.position.y, 0.01), snappedf(rect.size.x, 0.01), snappedf(rect.size.y, 0.01)]


## Every part [param want] names is shown where it says, within 2 px or 4 px for a text-sized box. Every other part
## the contract measures is absent.
func _check_parts(ui: Node, state: String, want: Dictionary) -> void:
	for part_name in PARTS:
		var control := _part(ui, part_name)
		if want.has(part_name):
			var tolerance := 4.0 if part_name in TEXT_SIZED else 2.0
			var rect := control.get_global_rect() if control else Rect2()
			_check("%s: %s at %s within %d px (got %s)" % [state, part_name, _format(want[part_name]), tolerance, _format(rect)],
				_shown(control) and _near(rect, want[part_name], tolerance))
		else:
			_check("%s: %s is absent" % [state, part_name], not _shown(control))


func _with(parts: Dictionary, more: Dictionary) -> Dictionary:
	var all := parts.duplicate()
	all.merge(more)
	return all


## Waits for the template's fades and deferred redraws to finish.
func _settle(ui: Node) -> void:
	for i in 600:
		await process_frame
		if not is_instance_valid(ui) or ui.is_settled():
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
	_button(at, true, true)


## Pushes a press of the left button at [param at], then its release, as [param pressed] and [param released] ask.
func _button(at: Vector2, pressed: bool, released: bool) -> void:
	for down in [true, false]:
		if (down and not pressed) or (not down and not released):
			continue
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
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


## The parity contract's walk with the parts at each state, each step taken through the template's own input. The row
## the click chose is kept for the next line: it draws the normal fill until the pointer moves, and Enter chooses it
## once the pointer's first motion over it has highlighted it.
func _test_parity_walk() -> void:
	var component := _start()
	var ui := _ui(component)
	var show_replies := _part(ui, "ShowReplies") as Button
	_check("ShowReplies is a button (E11)", show_replies != null)
	if show_replies == null:
		await _dispose(component)
		return
	var line := _inner(_part(ui, "Line"), "Label") as Label
	var plain := {"Line": LINE, "ShowReplies": SHOW_REPLIES, "Leave": LEAVE}
	var chosen := {"Line": LINE, "Leave": LEAVE, "Back": BACK}
	await _settle(ui)
	_check("the walk starts on the narration", _node(component) == NARRATION)
	_check_parts(ui, "narration", plain)
	_check("narration: the Line reads the line alone", line.text == "The rain had not stopped since morning.")
	_check("narration: ShowReplies reads Skip line (R37)", show_replies.text == "Skip line")

	_click(_center(show_replies))
	_check("a click on ShowReplies goes on once (E11)", _node(component) == SPEAKER)
	await _settle(ui)
	_check_parts(ui, "speaker", _with(plain, {"Back": BACK}))
	_check("speaker: the Line reads Speaker: line", line.text == "Mara: You came back. I was starting to think you wouldn't.")
	_check("speaker: ShowReplies reads Skip line (R37)", show_replies.text == "Skip line")

	_click(_center(show_replies))
	_check("ShowReplies goes on to the three options", _node(component) == OPTIONS_3)
	_check("ShowReplies hides as the options show, at once (R37)", not _shown(show_replies))
	await _settle(ui)
	_check_parts(ui, "options-3", _with(THREE, chosen))
	_check("options-3: the Line reads Mara's question", line.text == "Mara: So, what now?")
	_check("options-3: the rows read the options in order",
		_row_texts(ui) == ["Tell me what happened.", "I brought what you asked for.", "We should leave before dark."])

	_click(_center(_part(ui, "Option1")))
	_check("a click on Option1 chooses it", _node(component) == OPTIONS_6)
	await _settle(ui)
	_check_parts(ui, "options-6", _with(SIX, chosen))
	_check("options-6: the Line reads Mara's warning", line.text == "Mara: Then choose carefully.")
	_check("options-6: the rows read the options in order",
		_row_texts(ui) == ["Stay here.", "Head for the river.", "Ask about the letter.", "Check the door.", "Wait for Ren.", "Say nothing."])
	# The click left the pointer where Option1 was. The next line keeps that row, which Godot still counts as hovered
	# though the six rows hang it higher, and puts its new Option4 under the pointer.
	_check("options-6: with the pointer where the click left it, every row draws the normal fill and none is highlighted (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		_fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)) and ui._highlight == -1)
	var first := _part(ui, "Option1")
	_move(_center(first))
	_check("the pointer's first motion inside Option1 highlights it and it alone draws the hover fill (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		ui._highlight == 0 and first.has_focus() and _fill(first).is_equal_approx(ROW_LIT)
		and _fills(ui).slice(1).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)))
	_key(KEY_ENTER)
	_check("Enter then chooses it", _node(component) == LAST and _last_reply(component) == "Stay here.")
	await _settle(ui)
	_check_parts(ui, "log", _with(plain, {"Back": BACK}))
	_check("log: the Line reads Ren's line", line.text == "Ren: Whatever you decide, decide it now.")
	_check("log: ShowReplies reads Skip line (R37)", show_replies.text == "Skip line")

	_click(_center(_part(ui, "Back")))
	_check("a click on Back goes back to the six options", _node(component) == OPTIONS_6)
	await _settle(ui)
	_check_parts(ui, "back", _with(SIX, chosen))
	_check("back: the Line reads Mara's warning again", line.text == "Mara: Then choose carefully.")

	_click(_center(_part(ui, "Leave")))
	_check("a click on Leave ends the dialogue", not component.is_dialogue_active())
	await _dispose(component)


## R37 and E11 on lines the story can't show: ShowReplies shows only on a line a click goes on from.
func _test_show_replies() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var show_replies := _part(ui, "ShowReplies")
	_move(EMPTY)
	var stuck: Object = Stub.line("Nothing leads on.")
	stuck.can_advance = false
	stub.show_line(stuck)
	await _settle(ui)
	_check("a line without options that can't go on shows no ShowReplies (R37)", not _shown(show_replies))
	var voiced: Object = Stub.line("Listen.")
	voiced.audio_advance_on_end = true
	stub.show_line(voiced)
	await _settle(ui)
	_check("a line waiting for its voice without skip shows no ShowReplies", not _shown(show_replies))
	_click(EMPTY)
	_click(SHOW_REPLIES.get_center())
	_key(KEY_SPACE)
	_check("and neither a click nor Space goes on", stub.calls.is_empty())
	voiced.audio_allow_skip = true
	stub.refresh()
	await process_frame
	_check("once its voice may be skipped ShowReplies shows and reads Skip line",
		_shown(show_replies) and _near(show_replies.get_global_rect(), SHOW_REPLIES, 4.0) and (show_replies as Button).text == "Skip line")
	_click(_center(show_replies))
	_check("and a click on it goes on", stub.calls == [["advance"]])
	await _free_stubbed(pair)


## Review Focus 2: story text shows as written, with the Line collapsing white space and wrapping inside its box.
func _test_line_text() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var line_box := _part(ui, "Line")
	var line := _inner(line_box, "Label") as Label
	var markup := "[b]x[/b] {y} [url=a]b[/url]"
	var reply := "[i]Yes.[/i] {0}"
	# A game's own translation catalog holding the same keys must not change what the story says.
	var catalog := Translation.new()
	catalog.locale = TranslationServer.get_locale()
	catalog.add_message(markup, "Translated.")
	catalog.add_message(reply, "Translated.")
	TranslationServer.add_translation(catalog)
	stub.show_line(Stub.line(markup, [reply]))
	await _settle(ui)
	_check("a line that looks like markup shows exactly its characters", line.text == markup and line.get_total_character_count() == markup.length())
	var row := _inner(_part(ui, "Option1"), "Label") as Label
	_check("so does an option that looks like markup", row != null and row.text == reply and row.get_total_character_count() == reply.length())
	TranslationServer.remove_translation(catalog)

	stub.show_line(Stub.line("  One\n\ntwo   three\t\tfour \r\n", ["Go\n  on. "], "Mara"))
	await _settle(ui)
	_check("line breaks and runs of white space collapse to single spaces", line.text == "Mara: One two three four" and line.get_line_count() == 1)
	row = _inner(_part(ui, "Option1"), "Label") as Label
	_check("in an option too", row != null and row.text == "Go on." and row.get_line_count() == 1)

	var word := "W".repeat(300)
	stub.show_line(Stub.line(word))
	await _settle(ui)
	var box := line_box.get_global_rect()
	_check("a 300-character word shows whole", line.text == word)
	_check("and wraps onto several lines, every one of them shown", line.get_line_count() > 1 and line.get_visible_line_count() == line.get_line_count())
	_check("inside the Line's box, which keeps its width and its bottom (got %s)" % _format(box),
		absf(box.position.x - 510.0) <= 2.0 and absf(box.size.x - 900.0) <= 2.0 and absf(box.end.y - 1018.0) <= 2.0
		and box.encloses(line.get_global_rect()))
	_check("and grows to hold every line", line.size.y >= line.get_line_count() * line.get_line_height() - 0.01
		and absf(box.size.y - line.size.y - 20.0) <= 0.01)
	await _free_stubbed(pair)


## The sheet's section 3 and item 7.7: the Line's text is #fcfeff with a shadow 2 down, blurred 6, in black at 0.8, and
## the rows' text is #fcfdfe with none. The captures run over black, where the shadow can't be seen, so it is held here.
func _test_line_shadow_and_text_colours() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.show_line(Stub.line("Pick one.", ["A."]))
	await _settle(ui)
	var line := _inner(_part(ui, "Line"), "Label") as Label
	var look := line.label_settings if line else null
	_check("the Line's text is #fcfeff (got %s)" % [look.font_color if look else null],
		look != null and look.font_color.is_equal_approx(Color("#fcfeff")))
	_check("with a shadow 2 down, 6 wide, in #000000cc (got %s, %s, %s)"
		% [look.shadow_offset if look else null, look.shadow_size if look else null, look.shadow_color if look else null],
		look != null and look.shadow_offset == Vector2(0, 2) and look.shadow_size == 6 and look.shadow_color.is_equal_approx(Color("#000000cc")))
	var row := _inner(_part(ui, "Option1"), "Label") as Label
	var row_look := row.label_settings if row else null
	_check("the rows' text is #fcfdfe with no shadow (got %s)" % [row_look.font_color if row_look else null],
		row_look != null and row_look.font_color.is_equal_approx(Color("#fcfdfe")) and row_look.shadow_color.a == 0.0)
	await _free_stubbed(pair)


## The sheet's section 3: an empty line shrinks the Line to its padding, and a long option wraps and grows its row,
## its icon 20x20 at x 12, centred and never stretched (E9).
func _test_empty_line_and_wrapped_row() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.show_line(Stub.line("", ["Yes.", "No."]))
	await _settle(ui)
	_check("an empty line shrinks the Line to its padding (got %s)" % _format(_part(ui, "Line").get_global_rect()),
		_near(_part(ui, "Line").get_global_rect(), Rect2(510, 998, 900, 20), 2.0))
	_check("and the replies move down with it (got %s)" % _format(_part(ui, "Options").get_global_rect()),
		_near(_part(ui, "Options").get_global_rect(), Rect2(680, 847, 560, 85), 2.0))

	var long := "I brought what you asked for, though it cost me far more than I want to say out loud."
	stub.show_line(Stub.line("Well?", [long, "Nothing."]))
	await _settle(ui)
	var first := _part(ui, "Option1")
	var text := _inner(first, "Label") as Label
	var lines := text.get_line_count() if text else 0
	_check("a long option wraps", lines >= 2 and text.text == long)
	_check("its row grows to hold its lines, 24 each (got %s)" % _format(first.get_global_rect()),
		absf(first.size.y - lines * 24.0) <= 0.5 and absf(first.size.x - 560.0) <= 0.01)
	_check("the next row sits 5 below it", absf(_part(ui, "Option2").get_global_rect().position.y - first.get_global_rect().end.y - 5.0) <= 0.5)
	for row_name in ["Option1", "Option2"]:
		var row := _part(ui, row_name)
		var icon := _inner(row, "TextureRect") as TextureRect
		var rect := icon.get_global_rect() if icon else Rect2()
		_check("%s's icon is option-icon.png, 20x20 at x 12, centred and never stretched (got %s)" % [row_name, _format(rect)],
			icon != null and icon.texture != null and icon.texture.resource_path.ends_with("/option-icon.png")
			and rect.size == Vector2(20, 20) and icon.texture.get_size() == Vector2(20, 20)
			and absf(rect.position.x - row.get_global_rect().position.x - 12.0) <= 0.01
			and absf(rect.get_center().y - row.get_global_rect().get_center().y) <= 0.5)
	_check("the label starts at x 40 of its row and ends 12 from its right", text != null
		and absf(text.get_global_rect().position.x - first.get_global_rect().position.x - 40.0) <= 0.01
		and absf(first.get_global_rect().end.x - text.get_global_rect().end.x - 12.0) <= 0.01)
	await _free_stubbed(pair)


## The rows' looks: the normal fill, the hover fill under the pointer, on the highlighted row (section 7 item 4)
## and while pressed (E10), with nothing drawn over the highlighted row. A press dragged off its row leaves every
## row in the normal fill with nothing highlighted, as Play does.
func _test_row_looks() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Pick one.", ["A.", "B.", "C."]))
	await _settle(ui)
	var rows := [_part(ui, "Option1"), _part(ui, "Option2"), _part(ui, "Option3")]
	_check("the rows draw the normal fill", rows.all(func(row): return _fill(row).is_equal_approx(ROW_FILL)))
	_key(KEY_DOWN)
	_check("the highlighted row draws the hover fill", _fill(rows[0]).is_equal_approx(ROW_LIT) and _fill(rows[1]).is_equal_approx(ROW_FILL))
	_check("and nothing over it", rows[0].has_focus() and rows[0].get_theme_stylebox("focus") is StyleBoxEmpty)
	_key(KEY_DOWN)
	_check("the look follows the highlight", _fill(rows[0]).is_equal_approx(ROW_FILL) and _fill(rows[1]).is_equal_approx(ROW_LIT))
	_move(_center(rows[2]))
	_check("the row under the pointer draws the hover fill", _fill(rows[2]).is_equal_approx(ROW_LIT) and _fill(rows[1]).is_equal_approx(ROW_FILL))
	_button(_center(rows[2]), true, false)
	_check("a pressed row draws the hover fill (E10)", (rows[2] as Button).get_draw_mode() == BaseButton.DRAW_PRESSED and _fill(rows[2]).is_equal_approx(ROW_LIT))
	# Godot sends the held motions to the pressed row even once the pointer has left it.
	_drag(EMPTY)
	_check("dragged off its row with the button held, the press leaves nothing highlighted and every row draws the normal fill (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		ui._highlight == -1 and _fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)))
	_button(EMPTY, false, true)
	_check("released away from its row the press chooses nothing", stub.calls.is_empty())
	_check("and every row still draws the normal fill with nothing highlighted (got %s, highlight %d)" % [_fills(ui), ui._highlight],
		ui._highlight == -1 and _fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)))
	_key(KEY_ENTER)
	_check("so Enter chooses nothing", stub.calls.is_empty())
	stub.show_line(Stub.line("Pick again.", ["D.", "E.", "F."]))
	await process_frame
	rows = [_part(ui, "Option1"), _part(ui, "Option2"), _part(ui, "Option3")]
	_check("a new line's rows draw the normal fill", rows.all(func(row): return _fill(row).is_equal_approx(ROW_FILL)))
	await _free_stubbed(pair)


## A keyboard highlight ends with its line. With the pointer away from the rows, Down lights Option1; the next
## line, which keeps that row, shows it with the normal fill again (the base's reset on a fresh line, then the
## template's _on_highlight_changed).
func _test_highlight_ends_with_its_line() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Pick one.", ["A.", "B."]))
	await _settle(ui)
	_key(KEY_DOWN)
	_check("Down lights Option1", _fill(_part(ui, "Option1")).is_equal_approx(ROW_LIT))
	stub.show_line(Stub.line("Pick again.", ["C.", "D."]))
	await _settle(ui)
	_check("the next line's Option1 draws the normal fill", _fill(_part(ui, "Option1")).is_equal_approx(ROW_FILL))
	await _free_stubbed(pair)


## A restyle that lifts the Line by its offset_bottom in the .tscn needs no code: the replies still hang directly
## above it, the Options ending 66 above its top.
func _test_lifted_line() -> void:
	var pair := _stubbed(func(root_node: Node): _part(root_node, "Line").offset_bottom = -100.0)
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.show_line(Stub.line("Well?", ["Yes.", "No."]))
	await _settle(ui)
	var line := _part(ui, "Line").get_global_rect()
	var options := _part(ui, "Options").get_global_rect()
	_check("the lifted Line ends 100 higher, at 918 (got %s)" % _format(line), absf(line.end.y - 918.0) <= 0.01)
	_check("and the replies hang directly above it, the Options ending 66 above its top (got %s)" % _format(options),
		absf(line.position.y - options.end.y - 66.0) <= 0.01)
	await _free_stubbed(pair)


## A stage narrower than 948, the Line's 900 and 24 on each side (section 3): in a 1080x1920 viewport the stage is
## 607.5 wide, the Line narrows to keep 24 on each side and the replies keep their 560, centred. Rects in design
## units, the Stage's own.
func _test_narrow_stage() -> void:
	viewport.size = Vector2i(1080, 1920)
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.show_line(Stub.line("You came back. I was starting to think you wouldn't.", ["Tell me what happened.", "Nothing."], "Mara"))
	await _settle(ui)
	var stage := ui.get_node(^"Stage") as Control
	var to_stage := stage.get_global_transform().affine_inverse()
	var line := to_stage * _part(ui, "Line").get_global_rect()
	var text := _inner(_part(ui, "Line"), "Label") as Label
	var options := to_stage * _part(ui, "Options").get_global_rect()
	_check("a 1080x1920 viewport makes the stage 607.5 wide (got %s)" % snappedf(stage.size.x, 0.01), absf(stage.size.x - 607.5) <= 0.01)
	_check("the Line keeps 24 on each side of the narrow stage (got %s)" % _format(line),
		absf(line.position.x - 24.0) <= 0.01 and absf(stage.size.x - line.end.x - 24.0) <= 0.01)
	_check("its text wraps to the narrower width, every line shown (got %d lines)" % text.get_line_count(),
		text.get_line_count() > 1 and text.get_visible_line_count() == text.get_line_count())
	_check("the replies keep their 560, centred on the stage (got %s)" % _format(options),
		absf(options.size.x - 560.0) <= 0.01 and absf(options.get_center().x - stage.size.x / 2.0) <= 0.01)
	await _free_stubbed(pair)
	viewport.size = Vector2i(1920, 1080)
