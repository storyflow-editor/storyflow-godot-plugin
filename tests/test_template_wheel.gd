extends SceneTree
## The Dialogue Wheel dialogue template (addons/storyflow/ui/templates/dialogue_wheel/storyflow_dialogue_wheel.tscn)
## against StoryFlow Editor's build sheet for it (docs/ui-parity/build-sheet-wheel-visual-novel.md in the editor's
## repository). The scene's Stage is the 1920x1080 frame before the base sizes it, so the Godot editor shows the
## template as it plays at 1080p. A real component plays the parity story (tests/fixtures/dialogue-log-v1/parity)
## inside a 1920x1080 SubViewport, walked as the parity contract walks it with the template's own input: a click on
## the stage twice, a click on the first option's segment, the mouse's first motion inside the next line's first
## segment and Enter, then Back. At each state every part shown sits where the sheet's section 6 measured it, with the
## engine's Leave of ruling E7, moved 32 lower as the sheet's changes since 2026-12-07 have it, every other part is
## absent and the labels sit beside their segments (section 4.4). The Line, the labels and the rows' text wear the
## black outline of those changes. Then, with tests/template_test_stub.gd: the options' hit areas, their shares of the
## hub and the bands along their leaders, the wheel held between lines with no fade, one option, seven and ten options in a list, keys
## past the count, the pointer following the highlight (section 4.6), the pointer where the highlight has it at once
## on a second initialize, a label_gap changed at run time, a press dragged off its segment and the colours the list
## shares with the ring (section 7, item 2), the wheel's dark back and its leaders' edges in Play's paint order. Then
## three restyles the template still takes (a row box that takes no
## fill; a LabelSettings on the labels and on the rows' text; no OptionTemplate at all), story text shown as
## written and collapsed (E13) and a gamepad's D-pad going through the ring's options by index.
## Last, the Wheel as the Godot editor runs it, out of the template: the ring it draws there with its back and edges,
## an Inspector change redrawing it and nothing else touched.
##
## Run from the repository root:
##   godot --headless --audio-driver Dummy --script res://tests/test_template_wheel.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")
const Stub = preload("res://tests/template_test_stub.gd")
const WheelLayout = preload("res://addons/storyflow/ui/templates/shared/storyflow_wheel_layout.gd")
const SCENE := "res://addons/storyflow/ui/templates/dialogue_wheel/storyflow_dialogue_wheel.tscn"
const PARITY := "res://tests/fixtures/dialogue-log-v1/parity"
const GOLDEN := "res://tests/fixtures/wheel-golden.json"

## The parity story's lines, in the walk's order: narration, a speaker, three options, six options, the last line.
const NARRATION := "b9568c11723c4fe883682894e51e5c40"
const SPEAKER := "0dc413f68bdc4bc29f42dbce73719fdd"
const OPTIONS_3 := "3b13255852244761b557e85c684c5198"
const OPTIONS_6 := "82444aa3015e4e529f6e88441314c307"
const LAST := "a39ca5eb08c94383b689b035e2a3eb7e"
## A point of the 1920x1080 stage that holds nothing but the Stage itself.
const EMPTY := Vector2(1500, 300)

## The parts the parity contract measures for the Dialogue Wheel (tests/ui-parity/parity-contract.json in the editor's
## repository).
const PARTS := ["Line", "Wheel", "Option1", "Option2", "Option3", "Option4", "Option5", "Option6", "Back", "Leave"]
## Boxes sized by their text, held to 4 px. Every other part is held to 2.
const TEXT_SIZED := ["Line"]
## The sheet's section 6 at 1920x1080, with Leave at [W - 56, 1024] (E7), the Line, the Wheel and its options 32
## lower. An option's rect is its segment's box.
const LINE := Rect2(520, 699, 880, 27)
const WHEEL := Rect2(410, 752, 1100, 320)
const BACK := Rect2(24, 1024, 32, 32)
const LEAVE := Rect2(1864, 1024, 32, 32)
const RIGHT_TOP := Rect2(994.188, 838.083, 104.159, 40.552)
const RIGHT_MIDDLE := Rect2(1074.838, 879.991, 38.481, 63.552)
const RIGHT_BOTTOM := Rect2(994.188, 933.216, 104.159, 52.701)
const THREE := {"Wheel": WHEEL, "Option1": RIGHT_TOP, "Option2": RIGHT_MIDDLE, "Option3": RIGHT_BOTTOM}
const SIX := {"Wheel": WHEEL, "Option1": RIGHT_TOP, "Option2": RIGHT_MIDDLE, "Option3": RIGHT_BOTTOM,
	"Option4": Rect2(821.653, 838.083, 104.159, 40.552), "Option5": Rect2(806.681, 879.991, 38.481, 63.552),
	"Option6": Rect2(821.653, 933.216, 104.159, 52.701)}
## The space between a leader's end and its label (the Wheel's gap prop).
const GAP := 16.0
## The labels on the 1920 stage (section 4.4): a right label starts at x 1209.472 and a left one at the Wheel's left
## edge, both 300.528 wide, centred on y 804.925, 912 or 1019.075 by their slot's row.
const RIGHT_LABEL_X := 1209.472
const LABEL_WIDTH := 300.528
const LABEL_Y := {"top": 804.925, "middle": 912.0, "bottom": 1019.075}
## The list of seven or more options (section 4.8): rows 40 tall and 16 apart, the column's bottom at y 1072, the
## Line's bottom 26 above the list's top (the Column's gap of 16 and the Line's margin of 10).
const ROW_HEIGHT := 40.0
const ROW_GAP := 16.0
const LIST_BOTTOM := 1072.0
const LINE_ABOVE := 26.0
## The text outline the Line, the labels and the rows' text wear: the Godot outline size that shows 2 px of black
## outside each glyph at 1080, as Play's 4 px stroke centred on the glyph's edge does. Measured on a capture: Godot
## shows a quarter of the size outside the glyph, so 4 would show 1 px.
const OUTLINE := 8

var checks := 0
var failures := 0
var manager: Node
var project
var viewport: SubViewport
var scene: PackedScene


## The Wheel as the Godot editor runs it, for [method _test_editor_preview]: [method _in_editor] says so, and it notes
## the fill of each section and the pointer's state each time it draws them.
class EditorWheel extends "res://addons/storyflow/ui/templates/dialogue_wheel/storyflow_wheel_view.gd":
	var fills := []
	var pointers := []
	var backs := []
	var edges := []

	func _in_editor() -> bool:
		return true

	func _draw_back(fill: Color, line: Color) -> void:
		backs.append([fill, line])
		super(fill, line)

	func _draw_edge(part: Dictionary, ink: Color) -> void:
		edges.append(ink)
		super(part, ink)

	func _draw_section(part: Dictionary, fill: Color) -> void:
		fills.append(fill)
		super(part, fill)

	func _draw_pointer(ink: Color) -> void:
		pointers.append([_angle, _arrow, _circle])
		super(ink)


## The Wheel at run time, noting the colour it draws each rim and the pointer in, for [method _test_shared_colours].
class InkedWheel extends "res://addons/storyflow/ui/templates/dialogue_wheel/storyflow_wheel_view.gd":
	var rim_inks := []
	var pointer_inks := []

	func _draw_rim(edge: String, ink: Color) -> void:
		rim_inks.append(ink)
		super(edge, ink)

	func _draw_pointer(ink: Color) -> void:
		pointer_inks.append(ink)
		super(ink)


## The Wheel at run time, noting what it paints in order, for [method _test_back_and_edges]: the back with its two
## colours, each section with its box and fill, each leader's edge with its box and colour, and the hub.
class PaintedWheel extends "res://addons/storyflow/ui/templates/dialogue_wheel/storyflow_wheel_view.gd":
	var painted := []

	func _draw_back(fill: Color, line: Color) -> void:
		painted.append(["back", fill, line])
		super(fill, line)

	func _draw_section(part: Dictionary, fill: Color) -> void:
		painted.append(["section", part.box, fill])
		super(part, fill)

	func _draw_edge(part: Dictionary, ink: Color) -> void:
		painted.append(["edge", part.edge.box, ink])
		super(part, ink)

	func _draw_hub() -> void:
		painted.append(["hub"])
		super()


## The Dialogue Wheel noting what the base reports instead of printing it, which fails the run.
class ReportingWheel extends "res://addons/storyflow/ui/templates/dialogue_wheel/storyflow_dialogue_wheel.gd":
	var reports := []

	func _report(message: String) -> void:
		reports.append(message)


func _initialize() -> void:
	await process_frame
	scene = load(SCENE) as PackedScene
	_check("the Dialogue Wheel scene loads", scene != null)
	if scene:
		_test_stage_design_rect()
		manager = Manager.new()
		manager.name = "StoryFlowRuntime"
		root.add_child(manager)
		project = Importer.new().import_project(PARITY, "user://template_wheel/parity")
		manager.set_project(project)
		viewport = SubViewport.new()
		viewport.size = Vector2i(1920, 1080)
		root.add_child(viewport)
		# A game's window hears from the system that the pointer is over it. A SubViewport outside a container never
		# does, and until it does Godot hands a Control under the pointer none of its motions.
		viewport.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
		await _test_parity_walk()
		await _test_hit_areas()
		await _test_hub_and_leader_hits()
		await _test_held_between_lines()
		await _test_one_option()
		await _test_listed_options()
		await _test_pointer()
		await _test_pointer_turns_and_rests()
		await _test_pointer_on_a_second_initialize()
		await _test_label_gap_at_run_time()
		await _test_press_dragged_off()
		await _test_shared_colours()
		await _test_back_and_edges()
		await _test_textured_rows()
		await _test_label_settings_colours()
		await _test_missing_option_template()
		await _test_story_text()
		await _test_pad()
		await _test_editor_preview()
		root.remove_child(viewport)
		viewport.free()
		await process_frame
	print("Dialogue Wheel template: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: %s" % label)


## Plays the parity story from its start in a new component inside the viewport, the Dialogue Wheel its UI.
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


## A Dialogue Wheel the stub drives, in the viewport, with a dialogue started. [param restyle], when given, is called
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


## The part named [param part_name] under the template's Stage, or null: the first in tree order, so an OptionN is the
## Wheel's segment.
func _part(ui: Node, part_name: String) -> Control:
	return ui.get_node("Stage").find_child(part_name, true, false) as Control


## The row named [param row_name] of the list the template shows for seven options or more, or null.
func _row(ui: Node, row_name: String) -> Control:
	var list := _part(ui, "List")
	return list.find_child(row_name, false, false) as Control if list else null


## The text [param row] shows.
func _row_text(row: Control) -> Label:
	return row.find_child("*", true, false) as Label if row else null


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


## The labels read [param texts], each beside its option's slot as section 4.4 places it: a right label left aligned
## from x 1209.472, a left one right aligned up to x 710.528, centred on its row's y. Labels past the options are absent.
func _check_labels(ui: Node, state: String, texts: Array) -> void:
	var slots: Array = WheelLayout.slots(texts.size())
	for i in 6:
		var label := _part(ui, "OptionLabel%d" % (i + 1)) as Label
		if i >= texts.size():
			_check("%s: OptionLabel%d is absent" % [state, i + 1], not _shown(label))
			continue
		var slot: String = slots[i]
		var right := slot.begins_with("right-")
		var x := RIGHT_LABEL_X if right else WHEEL.position.x
		var y: float = LABEL_Y[slot.get_slice("-", 1)]
		var rect := label.get_global_rect() if label else Rect2()
		_check("%s: OptionLabel%d reads \"%s\", %s aligned from x %s, %s wide and centred on y %s (got \"%s\" at %s)" % [state,
			i + 1, texts[i], "left" if right else "right", x, LABEL_WIDTH, y, label.text if label else "", _format(rect)],
			_shown(label) and label.text == texts[i]
			and label.horizontal_alignment == (HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT)
			and absf(rect.position.x - x) <= 2.0 and absf(rect.size.x - LABEL_WIDTH) <= 2.0 and absf(rect.get_center().y - y) <= 2.0)


func _with(parts: Dictionary, more: Dictionary) -> Dictionary:
	var all := parts.duplicate()
	all.merge(more)
	return all


## Waits for the template's fades, its pointer and its deferred redraws to finish, then one frame more for the
## containers to sort.
func _settle(ui: Node) -> void:
	for i in 600:
		await process_frame
		if not is_instance_valid(ui) or ui.is_settled():
			await process_frame
			return
	_check("the template settles", false)


## A point on the 1920 stage inside [param slot]'s segment: halfway along the spoke through its middle, from the
## inner arc to the outer one.
func _inside(slot: String) -> Vector2:
	var part: Dictionary = WheelLayout.geometry(WHEEL.size.x, WHEEL.size.y, GAP).slots[slot]
	var points: PackedVector2Array = part.points
	var spoke := points.size() >> 2
	return WHEEL.position + part.box.position + (points[spoke] + points[points.size() - 1 - spoke]) / 2.0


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


## Pushes a press of the left button at [param at] while [param down], else its release.
func _button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = down
	viewport.push_input(event)


func _click(at: Vector2) -> void:
	_move(at)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		viewport.push_input(event)


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


## The box [param row] draws now: the one of its draw mode, as a Button picks it.
func _box(row: Control) -> StyleBox:
	var button := row as Button
	if button == null:
		return null
	return button.get_theme_stylebox(["normal", "pressed", "hover", "disabled", "hover_pressed"][button.get_draw_mode()])


## The fill [param row] draws now: its box's, as a Button picks it.
func _fill(row: Control) -> Color:
	var box := _box(row) as StyleBoxFlat
	return box.bg_color if box else Color.TRANSPARENT


## The colour [param label] draws its text in: its LabelSettings' font colour when it has one, else its theme's.
func _ink(label: Label) -> Color:
	if label == null:
		return Color.TRANSPARENT
	return label.label_settings.font_color if label.label_settings else label.get_theme_color("font_color")


## Whether [param label] wears the template's text outline: [constant OUTLINE] in opaque black, from its LabelSettings
## when it has one, else from its theme.
func _outlined(label: Label) -> bool:
	if label == null:
		return false
	if label.label_settings:
		return label.label_settings.outline_size == OUTLINE and label.label_settings.outline_color == Color.BLACK
	return label.get_theme_constant("outline_size") == OUTLINE and label.get_theme_color("font_outline_color") == Color.BLACK


## The options [param wheel] lights, by index.
func _lit_options(wheel: Node) -> Array:
	return range(6).filter(func(i: int) -> bool: return wheel._is_lit(i))


## Every label of [param ui]'s ring wears [param wheel]'s normal text colour.
func _unlit_labels(ui: Node, wheel: Node) -> bool:
	return range(6).all(func(i: int) -> bool: return _ink(_part(ui, "OptionLabel%d" % (i + 1)) as Label) == wheel.normal_text)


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


## The parity contract's walk with the parts at each state, each step taken through the template's own input: a click
## on the stage goes on (E11), a click inside a segment chooses its option and a click on Back goes back. The segment
## the click chose stays under the still mouse on the next line: it is not lit until the mouse moves, and Enter
## chooses it once the mouse's first motion has highlighted it.
func _test_parity_walk() -> void:
	var component := _start()
	var ui := _ui(component)
	var line := _part(ui, "Line") as Label
	_check("the Line is a Label", line != null)
	if line == null:
		await _dispose(component)
		return
	var wheel = _part(ui, "Wheel")
	var plain := {"Line": LINE, "Leave": LEAVE}
	var chosen := {"Line": LINE, "Back": BACK, "Leave": LEAVE}
	await _settle(ui)
	_check("the walk starts on the narration", _node(component) == NARRATION)
	_check_parts(ui, "narration", plain)
	_check("narration: the Line reads the line alone", line.text == "The rain had not stopped since morning.")

	_click(EMPTY)
	_check("a click on the stage goes on (E11)", _node(component) == SPEAKER)
	await _settle(ui)
	_check_parts(ui, "speaker", _with(plain, {"Back": BACK}))
	_check("speaker: the Line reads Speaker: line", line.text == "Mara: You came back. I was starting to think you wouldn't.")

	_click(EMPTY)
	_check("a click on the stage goes on to the three options", _node(component) == OPTIONS_3)
	await _settle(ui)
	_check_parts(ui, "options-3", _with(THREE, chosen))
	_check("options-3: the Line reads Mara's question", line.text == "Mara: So, what now?")
	var look := line.label_settings
	_check("the Line wears the black outline and keeps its shadow", _outlined(line)
		and look.shadow_size == 6 and look.shadow_color == Color(0, 0, 0, 0.8) and look.shadow_offset == Vector2(0, 2))
	_check_labels(ui, "options-3", ["Tell me what happened.", "I brought what you asked for.", "We should leave before dark."])
	_check("options-3: nothing is lit and the pointer rests in the hub (section 7, item 3)",
		not (wheel._is_lit(0) or wheel._is_lit(1) or wheel._is_lit(2)) and wheel._arrow == 0.0 and wheel._circle == 0.0)
	_click(EMPTY)
	_check("a click on the stage does not go on from a line with options", _node(component) == OPTIONS_3)

	_click(_inside("right-top"))
	_check("a click inside Option1's segment chooses it", _node(component) == OPTIONS_6)
	await _settle(ui)
	_check_parts(ui, "options-6", _with(SIX, chosen))
	_check("options-6: the Line reads Mara's warning", line.text == "Mara: Then choose carefully.")
	_check_labels(ui, "options-6", ["Stay here.", "Head for the river.", "Ask about the letter.", "Check the door.", "Wait for Ren.", "Say nothing."])
	# The click left the mouse on Option1's segment, which the next line keeps in the same slot.
	_check("options-6: with the mouse where the click left it, no option is lit, none is highlighted and the pointer rests (got lit %s, highlight %d, arrow %s)"
		% [_lit_options(wheel), ui._highlight, wheel._arrow],
		_lit_options(wheel).is_empty() and _unlit_labels(ui, wheel) and ui._highlight == -1 and wheel._arrow == 0.0 and wheel._circle == 0.0)
	_move(_inside("right-top") + Vector2(2, 1))
	await _settle(ui)
	_check("the mouse's first motion inside Option1's segment lights it, highlights it and sends the pointer out to it (got lit %s, highlight %d, arrow %s at %s)"
		% [_lit_options(wheel), ui._highlight, wheel._arrow, wheel._angle],
		_lit_options(wheel) == [0] and ui._highlight == 0 and wheel._arrow == 1.0 and wheel._circle == 1.0
		and is_equal_approx(wheel._angle, WheelLayout.slot_angle("right-top")))
	_check("options-6: every label wears the black outline, the lit one as the others",
		range(6).all(func(i: int) -> bool: return _outlined(_part(ui, "OptionLabel%d" % (i + 1)) as Label)))
	_key(KEY_ENTER)
	_check("Enter then chooses it", _node(component) == LAST and _last_reply(component) == "Stay here.")
	await _settle(ui)
	_check_parts(ui, "log", _with(plain, {"Back": BACK}))
	_check("log: the Line reads Ren's line", line.text == "Ren: Whatever you decide, decide it now.")

	_click(_center(_part(ui, "Back")))
	_check("a click on Back goes back to the six options", _node(component) == OPTIONS_6)
	await _settle(ui)
	_check_parts(ui, "back", _with(SIX, chosen))
	_check("back: the Line reads Mara's warning again", line.text == "Mara: Then choose carefully.")

	_click(_center(_part(ui, "Leave")))
	_check("a click on Leave ends the dialogue", not component.is_dialogue_active())
	await _dispose(component)


## Section 4.4's input: an option takes the mouse on its segment's polygon and on its label's box, while the rest of
## its segment's box, like the rest of the Wheel, lets the mouse through to the stage.
func _test_hit_areas() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Well?", ["Yes.", "Maybe.", "No."]))
	await _settle(ui)
	var second := _part(ui, "Option2")
	_move(_inside("right-middle"))
	_check("a point inside segment 2's polygon picks Option2", second != null and viewport.gui_get_hovered_control() == second)
	var part: Dictionary = WheelLayout.geometry(WHEEL.size.x, WHEEL.size.y, GAP).slots["right-middle"]
	var corner: Vector2 = Vector2(part.box.end.x, part.box.position.y) + Vector2(-2, 2)
	_check("(the point near the top right corner of segment 2's box lies outside its polygon)",
		not Geometry2D.is_point_in_polygon(corner - part.box.position, part.points))
	_move(WHEEL.position + corner)
	_check("a point in segment 2's box outside its polygon picks no option", viewport.gui_get_hovered_control() == ui.get_node("Stage"))
	_click(WHEEL.position + corner)
	_check("and a click there chooses nothing", stub.calls.is_empty())
	var label := _part(ui, "OptionLabel2")
	_move(_center(label))
	_check("a point on Option2's label picks Option2", viewport.gui_get_hovered_control() == second)
	var right_end := label.get_global_rect().end - Vector2(2, 2)
	_move(right_end)
	_check("so does a point at the far end of the label's box, past its text", viewport.gui_get_hovered_control() == second)
	_click(_center(label))
	_check("and a click on the label chooses its option", stub.calls == [["choose", "option-2"]])
	await _free_stubbed(pair)


## The changes since 2026-12-07, Input: an option takes the mouse on its share of the hub too, a slice from the hub's
## centre out to the inner arc its segment ends on, and on a band LEADER.HIT wide along its leader line and on across
## the gap to its label. Hovering either lights the option as hovering its segment does, its segment, leader and label
## in the hover colours and the pointer out to it, and a click chooses it. A gap between two slices, a slot no option
## takes, a stretch and the hub under it take nothing, and a click there chooses nothing.
func _test_hub_and_leader_hits() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Choose.", ["A.", "B.", "C.", "D.", "E.", "F."]))
	await _settle(ui)
	var wheel = _part(ui, "Wheel")
	var slots: Array = WheelLayout.slots(6)
	for i in 6:
		var slot: String = slots[i]
		var option := _part(ui, "Option%d" % (i + 1))
		var label := _part(ui, "OptionLabel%d" % (i + 1)) as Label
		for spot in [["its share of the hub", _in_hub(WheelLayout.slot_angle(slot))], ["the band along its slanted leader", _beside_leader(slot)],
				["the band across the gap to its label", _before_label(slot)]]:
			_move(EMPTY)
			await _settle(ui)
			_move(spot[1])
			await _settle(ui)
			_check("a point on %s at %s picks Option%d, lights it alone with its label in the hover text and turns the pointer out to it (got %s, lit %s, highlight %d, arrow %s at %s)"
				% [spot[0], spot[1], i + 1, viewport.gui_get_hovered_control(), _lit_options(wheel), ui._highlight, wheel._arrow, wheel._angle],
				option != null and viewport.gui_get_hovered_control() == option and _lit_options(wheel) == [i] and ui._highlight == i
				and _ink(label) == wheel.hover_text and wheel._arrow == 1.0
				and is_equal_approx(fposmod(wheel._angle, 360.0), fposmod(WheelLayout.slot_angle(slot), 360.0)))
	_click(_in_hub(WheelLayout.slot_angle("right-middle")))
	_check("a click on Option2's share of the hub chooses it (got %s)" % [stub.calls], stub.calls == [["choose", "option-2"]])
	_click(_beside_leader("left-middle"))
	_check("a click on the band along Option5's leader chooses it (got %s)" % [stub.calls], stub.calls.back() == ["choose", "option-5"])
	_click(_before_label("left-bottom"))
	_check("a click on the band across the gap to Option6's label chooses it (got %s)" % [stub.calls], stub.calls.back() == ["choose", "option-6"])

	stub.show_line(Stub.line("Fewer.", ["A.", "B.", "C."]))
	await _settle(ui)
	stub.calls.clear()
	var stage := ui.get_node("Stage")
	var g: Dictionary = WheelLayout.geometry(WHEEL.size.x, WHEEL.size.y, GAP)
	var ring_top := WHEEL.position + Vector2(g.cx, (g.cy - WheelLayout.WHEEL.TILT * g.outer + g.hy - WheelLayout.WHEEL.TILT * g.inner) / 2.0)
	for spot in [["the gap between Option1's and Option2's slices of the hub", _in_hub(-25.0, 0.9)],
			["the slice of the hub of left-middle, which no option takes", _in_hub(180.0)],
			["the slot left-middle, which no option takes", _inside("left-middle")],
			["the band along left-middle's leader, which no option takes", _beside_leader("left-middle")],
			["the top stretch", ring_top], ["the hub under the top stretch", _in_hub(270.0)]]:
		_move(spot[1])
		_check("a point in %s at %s picks no option (got %s)" % [spot[0], spot[1], viewport.gui_get_hovered_control()],
			viewport.gui_get_hovered_control() == stage)
		_click(spot[1])
		_check("and a click there chooses nothing (got %s)" % [stub.calls], stub.calls.is_empty())
	await _free_stubbed(pair)


## The changes since 2026-12-07, Held between lines: when the next line's options come while the wheel's are shown,
## its wheel shows at full opacity at once, with no fade, and its options take the keys at once. The fade plays only as
## a wheel comes up: on a dialogue's first line, after a line with no options and after the list of seven or more,
## which fades on every line as before. A line Back brings back holds a shown wheel too, and so does a wheel whose fade
## is still running.
func _test_held_between_lines() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	var options := _part(ui, "Options")
	var three := ["A.", "B.", "C."]
	var seven := ["1.", "2.", "3.", "4.", "5.", "6.", "7."]
	stub.show_line(Stub.line("First.", three))
	_check("a dialogue's first wheel fades in (got alpha %s)" % options.modulate.a, options.modulate.a == 0.0 and ui._fading(options))
	await _settle(ui)
	stub.show_line(Stub.line("Next.", ["A.", "B.", "C.", "D.", "E.", "F."]))
	_check("the next line's wheel, with the wheel's options shown, is at full opacity at once (got alpha %s)" % options.modulate.a,
		options.modulate.a == 1.0 and not ui._fading(options))
	_key(KEY_5)
	_check("and its options take the keys at once (got %s)" % [stub.calls], stub.calls == [["choose", "option-5"]])

	stub.show_line(Stub.line("No options."))
	stub.show_line(Stub.line("Back up.", three))
	_check("a wheel after a line with no options fades in (got alpha %s)" % options.modulate.a, options.modulate.a == 0.0 and ui._fading(options))
	stub.show_line(Stub.line("Straight on.", ["A.", "B."]))
	_check("the next wheel while that one still fades is at full opacity at once (got alpha %s)" % options.modulate.a,
		options.modulate.a == 1.0 and not ui._fading(options))
	await _settle(ui)
	stub.restore(Stub.line("Brought back.", ["A.", "B.", "C.", "D."]))
	_check("a line Back brings back onto a shown wheel is at full opacity at once (got alpha %s)" % options.modulate.a,
		options.modulate.a == 1.0 and not ui._fading(options))
	await _settle(ui)

	stub.show_line(Stub.line("Listed.", seven))
	_check("the list after a wheel fades in (got alpha %s)" % options.modulate.a, options.modulate.a == 0.0 and ui._fading(options))
	await _settle(ui)
	stub.show_line(Stub.line("Listed again.", seven))
	_check("the list fades in on every line (got alpha %s)" % options.modulate.a, options.modulate.a == 0.0 and ui._fading(options))
	await _settle(ui)
	stub.show_line(Stub.line("Ring again.", three))
	_check("a wheel after the list fades in (got alpha %s)" % options.modulate.a, options.modulate.a == 0.0 and ui._fading(options))
	await _settle(ui)

	stub.stop_dialogue()
	stub.start()
	await _settle(ui)
	stub.show_line(Stub.line("A new dialogue.", three))
	_check("the first wheel of the next dialogue fades in (got alpha %s)" % options.modulate.a, options.modulate.a == 0.0 and ui._fading(options))
	await _free_stubbed(pair)


## A point on the 1920 stage in the hub, [param reach] of the way from its centre (cx, hy) to its edge along
## [param angle], in the ring's tilted plane.
func _in_hub(angle: float, reach := 0.6) -> Vector2:
	var g: Dictionary = WheelLayout.geometry(WHEEL.size.x, WHEEL.size.y, GAP)
	var rad := deg_to_rad(angle)
	return WHEEL.position + Vector2(g.cx + reach * g.inner * cos(rad), g.hy + WheelLayout.WHEEL.TILT * reach * g.inner * sin(rad))


## A point on the 1920 stage 5 px beside the middle of [param slot]'s leader where it slants: off the line, which is
## LEADER.WIDTH wide, and its edge, but inside the band LEADER.HIT wide that takes the mouse.
func _beside_leader(slot: String) -> Vector2:
	var leader: Dictionary = WheelLayout.geometry(WHEEL.size.x, WHEEL.size.y, GAP).slots[slot].leader
	var p: PackedVector2Array = leader.points
	var start: Vector2 = (p[0] + p[5]) / 2.0
	var bend: Vector2 = (p[1] + p[4]) / 2.0
	return WHEEL.position + leader.box.position + (start + bend) / 2.0 + (p[0] - p[5]).normalized() * 5.0


## A point on the 1920 stage halfway across the gap between [param slot]'s leader's end and its label, 5 px below the
## leader: in neither, but inside the band that takes the mouse.
func _before_label(slot: String) -> Vector2:
	var label: Dictionary = WheelLayout.geometry(WHEEL.size.x, WHEEL.size.y, GAP).slots[slot].label
	var x: float = label.x - GAP / 2.0 if label.align == "left" else label.x + label.width + GAP / 2.0
	return WHEEL.position + Vector2(x, label.y + 5.0)


## One option takes the right-middle slot (section 4.1), and the keys reach only it.
func _test_one_option() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Ready?", ["Go."]))
	await _settle(ui)
	_check_parts(ui, "one option", {"Line": LINE, "Wheel": WHEEL, "Option1": RIGHT_MIDDLE, "Leave": LEAVE})
	_check_labels(ui, "one option", ["Go."])
	_key(KEY_2)
	_check("2 does nothing with one option", stub.calls.is_empty())
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_UP)
	_key(KEY_ENTER)
	_check("Up and Down stay on the one option, which Enter chooses", stub.calls == [["choose", "option-1"]])
	await _free_stubbed(pair)


## Seven or more options list in place of the ring (section 4.8): rows Option1 to OptionN under the list, 1100 wide,
## the column's bottom at 1040 and the Line rising with it, the Wheel absent. Number keys past the count do nothing,
## the keys reach the last option and three options bring the ring back with the Line in its place.
func _test_listed_options() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	for count in [7, 10]:
		var texts := []
		for i in count:
			texts.append("Listed option %d." % (i + 1))
		stub.show_line(Stub.line("So many roads.", texts))
		await _settle(ui)
		var top: float = LIST_BOTTOM - count * ROW_HEIGHT - (count - 1) * ROW_GAP
		_check("%d options: the Wheel is absent" % count, not _shown(_part(ui, "Wheel")))
		for i in 6:
			_check("%d options: the Wheel's Option%d is absent" % [count, i + 1], not _shown(_part(ui, "Option%d" % (i + 1))))
		for i in count:
			var row := _row(ui, "Option%d" % (i + 1))
			var want := Rect2(WHEEL.position.x, top + i * (ROW_HEIGHT + ROW_GAP), WHEEL.size.x, ROW_HEIGHT)
			var rect := row.get_global_rect() if row else Rect2()
			_check("%d options: row Option%d reads its option at %s (got %s)" % [count, i + 1, _format(want), _format(rect)],
				row is Button and _shown(row) and _near(rect, want, 2.0) and _row_text(row).text == texts[i])
		_check("%d options: no row past the options" % count, _row(ui, "Option%d" % (count + 1)) == null)
		_check("%d options: every row's text wears the black outline" % count,
			range(count).all(func(i: int) -> bool: return _outlined(_row_text(_row(ui, "Option%d" % (i + 1))))))
		var line := _part(ui, "Line").get_global_rect()
		_check("%d options: the Line rises with the list, its bottom 26 above the list's top at %s (got %s)" % [count, top, _format(line)],
			absf(line.end.y - (top - LINE_ABOVE)) <= 2.0 and absf(line.position.x - LINE.position.x) <= 2.0 and absf(line.size.x - LINE.size.x) <= 2.0)

	_key(KEY_9)
	_check("9 chooses the ninth of ten options", stub.calls == [["choose", "option-9"]])
	_key(KEY_UP)
	_key(KEY_ENTER)
	_check("Up from no highlight takes the tenth, which Enter chooses", stub.calls.back() == ["choose", "option-10"])

	var seven := []
	for i in 7:
		seven.append("Road %d." % (i + 1))
	stub.show_line(Stub.line("Fewer roads.", seven))
	await _settle(ui)
	stub.calls.clear()
	_key(KEY_8)
	_key(KEY_9)
	_check("8 and 9 do nothing with seven options", stub.calls.is_empty())
	_key(KEY_7)
	_check("7 chooses the seventh", stub.calls == [["choose", "option-7"]])
	_click(_center(_row(ui, "Option3")))
	_check("a click on a row chooses its option", stub.calls.back() == ["choose", "option-3"])
	_check("the row the mouse lights keeps the outline in the hover text", _ink(_row_text(_row(ui, "Option3"))) == _part(ui, "Wheel").hover_text
		and _outlined(_row_text(_row(ui, "Option3"))))

	stub.show_line(Stub.line("Back to three.", ["A.", "B.", "C."]))
	await _settle(ui)
	_check_parts(ui, "three after seven", _with(THREE, {"Line": LINE, "Leave": LEAVE}))
	_check("three after seven: the list has no rows", _row(ui, "Option1") == null)
	stub.calls.clear()
	_key(KEY_7)
	_check("7 does nothing with three options", stub.calls.is_empty())
	await _free_stubbed(pair)


## Section 4.6 with E8: the pointer follows the highlight. A new wheel rests in the hub at angle 0; highlighting
## Option3 turns it out to right-bottom and lights that option's segment and label; a new line's wheel rests again.
func _test_pointer() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Pick one.", ["A.", "B.", "C."]))
	await _settle(ui)
	var wheel = _part(ui, "Wheel")
	var labels := [_part(ui, "OptionLabel1") as Label, _part(ui, "OptionLabel2") as Label, _part(ui, "OptionLabel3") as Label]
	_check("a new wheel's pointer rests in the hub at angle 0", wheel._angle == 0.0 and wheel._arrow == 0.0 and wheel._circle == 0.0)
	_check("and its labels wear the normal text colour", labels.all(func(label): return _ink(label) == wheel.normal_text))
	for i in 3:
		_key(KEY_DOWN)
	await _settle(ui)
	_check("highlighting Option3 turns the pointer out to right-bottom (got %s at %s)" % [wheel._angle, wheel._arrow],
		is_equal_approx(wheel._angle, WheelLayout.slot_angle("right-bottom")) and wheel._arrow == 1.0 and wheel._circle == 1.0)
	_check("and lights Option3 alone", wheel._is_lit(2) and not wheel._is_lit(0) and not wheel._is_lit(1))
	_check("its label in the hover text colour, the others in the normal one",
		_ink(labels[2]) == wheel.hover_text and _ink(labels[0]) == wheel.normal_text and _ink(labels[1]) == wheel.normal_text)
	stub.show_line(Stub.line("Pick again.", ["D.", "E.", "F."]))
	_check("a new line's wheel rests in the hub at angle 0 at once",
		wheel._angle == 0.0 and wheel._arrow == 0.0 and wheel._circle == 0.0 and not wheel._is_lit(2))
	await _settle(ui)
	_check("and its labels wear the normal text colour", labels.all(func(label): return _ink(label) == wheel.normal_text))
	await _free_stubbed(pair)


## Section 4.6's motion. Out already, the pointer turns the short way round, a half turn going negative and the angle
## never wrapped. When the highlight hover gave goes, it stays out for REST_DELAY_MS, then slides home at its angle.
## From rest onto another angle it faces the option at once, with no sweep, then slides out.
func _test_pointer_turns_and_rests() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Choose.", ["A.", "B.", "C.", "D.", "E.", "F."]))
	await _settle(ui)
	var wheel = _part(ui, "Wheel")
	for i in 3:
		_key(KEY_DOWN)
	await _settle(ui)
	_key(KEY_DOWN)
	await _settle(ui)
	_check("from right-bottom to left-top the pointer turns half a turn the negative way, to -130 (got %s)" % wheel._angle,
		is_equal_approx(wheel._angle, WheelLayout.pointer_turn(WheelLayout.slot_angle("right-bottom"), WheelLayout.slot_angle("left-top")))
		and is_equal_approx(wheel._angle, -130.0))
	_move(_inside("right-top"))
	await _settle(ui)
	_check("hovering Option1 turns the pointer the short way to -50 (got %s)" % wheel._angle, is_equal_approx(wheel._angle, -50.0) and wheel._arrow == 1.0)
	_move(EMPTY)
	_check("when the hover goes the pointer stays out a moment", wheel._arrow == 1.0 and not ui.is_settled())
	await _settle(ui)
	_check("then slides home at its angle while the circle comes back (got %s at %s)" % [wheel._angle, wheel._arrow],
		is_equal_approx(wheel._angle, -50.0) and wheel._arrow == 0.0 and wheel._circle == 0.0)
	_move(_inside("right-bottom"))
	_check("from rest it faces Option3 at once, with no sweep (got %s at %s)" % [wheel._angle, wheel._arrow],
		is_equal_approx(wheel._angle, 50.0) and wheel._arrow == 0.0)
	await _settle(ui)
	_check("then slides out to it", is_equal_approx(wheel._angle, 50.0) and wheel._arrow == 1.0 and wheel._circle == 1.0)
	await _free_stubbed(pair)


## The template kills the pointer's motion where it is when it lets its component go, so a second initialize puts the
## pointer where the highlight has it at once: out at the lit option when one is lit mid-turn, at rest at its angle
## when the highlight went and the rest was still to come.
func _test_pointer_on_a_second_initialize() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Choose.", ["A.", "B.", "C."]))
	await _settle(ui)
	var wheel = _part(ui, "Wheel")
	_key(KEY_DOWN)
	ui.initialize_with_component(stub)
	_check("initialized again mid-turn, the pointer is out at Option1 (got %s at %s, circle %s)" % [wheel._angle, wheel._arrow, wheel._circle],
		is_equal_approx(wheel._angle, -50.0) and wheel._arrow == 1.0 and wheel._circle == 1.0 and wheel._is_lit(0))
	await _settle(ui)
	_move(_inside("right-bottom"))
	await _settle(ui)
	_move(EMPTY)
	_check("when the hover goes the pointer waits out a moment", wheel._arrow == 1.0 and not ui.is_settled())
	ui.initialize_with_component(stub)
	_check("initialized again then, the pointer is at rest at its angle (got %s at %s, circle %s)" % [wheel._angle, wheel._arrow, wheel._circle],
		is_equal_approx(wheel._angle, 50.0) and wheel._arrow == 0.0 and wheel._circle == 0.0 and _lit_options(wheel).is_empty())
	await _settle(ui)
	_check("and stays there", is_equal_approx(wheel._angle, 50.0) and wheel._arrow == 0.0 and wheel._circle == 0.0)
	await _free_stubbed(pair)


## A change of the Wheel's label_gap at run time moves the labels at once, as the Inspector's moves the preview.
func _test_label_gap_at_run_time() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.show_line(Stub.line("Choose.", ["A.", "B.", "C."]))
	await _settle(ui)
	var wheel = _part(ui, "Wheel")
	var label := _part(ui, "OptionLabel1") as Label
	wheel.label_gap = 40.0
	var want: Dictionary = WheelLayout.geometry(wheel.size.x, wheel.size.y, 40.0).slots["right-top"].label
	_check("a label_gap of 40 moves Option1's label to x %s at once (got %s)" % [want.x, label.offset_left],
		is_equal_approx(label.offset_left, want.x) and is_equal_approx(label.offset_right, want.x + want.width))
	await _free_stubbed(pair)


## A press on a segment dragged off it with the button held, as Play has it: Godot sends the held motions to the
## segment even once the pointer has left it, yet the option goes unlit and the pointer comes to rest with the hover the
## highlight came from. The release away from it chooses nothing, and neither does Enter after it.
func _test_press_dragged_off() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Choose.", ["A.", "B.", "C.", "D.", "E.", "F."]))
	await _settle(ui)
	var wheel = _part(ui, "Wheel")
	var at := _inside("right-middle")
	_move(at)
	await _settle(ui)
	_check("hovering Option2 lights it and sends the pointer out to it", _lit_options(wheel) == [1] and wheel._arrow == 1.0)
	_button(at, true)
	_drag(EMPTY)
	await _settle(ui)
	_check("dragged off it with the button held, the press leaves no option lit, none highlighted and the pointer at rest (got lit %s, highlight %d, arrow %s)"
		% [_lit_options(wheel), ui._highlight, wheel._arrow],
		_lit_options(wheel).is_empty() and _unlit_labels(ui, wheel) and ui._highlight == -1 and wheel._arrow == 0.0 and wheel._circle == 0.0)
	_button(EMPTY, false)
	_move(EMPTY + Vector2(20, 10))
	await _settle(ui)
	_check("let go away from it, the press chooses nothing and leaves no option lit (got lit %s, arrow %s)" % [_lit_options(wheel), wheel._arrow],
		stub.calls.is_empty() and _lit_options(wheel).is_empty() and wheel._arrow == 0.0)
	_key(KEY_ENTER)
	_check("so Enter chooses nothing", stub.calls.is_empty())
	await _free_stubbed(pair)


## Section 7, item 2: the list wears the Wheel's colours, so one value restyles the ring and the list. With the Wheel's
## fills and hover text restyled, a list row's normal look is the Wheel's normal fill and text, and its highlight and
## hover wear the restyled ones, as the ring's labels do. The rims draw in the restyled normal fill and the pointer in
## the restyled hover text, as Play draws them.
func _test_shared_colours() -> void:
	var normal_fill := Color("#c0406080")
	var hover_fill := Color("#2080ffcc")
	var hover_text := Color("#40ff40")
	var restyle := func(root_node: Node):
		var wheel = _with_script(root_node.get_node("Stage").find_child("Wheel", true, false), InkedWheel)
		wheel.normal_fill = normal_fill
		wheel.hover_fill = hover_fill
		wheel.hover_text = hover_text
	var pair := _stubbed(restyle)
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var wheel = _part(ui, "Wheel")
	_move(EMPTY)
	var texts := []
	for i in 7:
		texts.append("Path %d." % (i + 1))
	stub.show_line(Stub.line("Which path?", texts))
	await _settle(ui)
	var rows := [_row(ui, "Option1"), _row(ui, "Option2"), _row(ui, "Option3")]
	_check("the rows wear the Wheel's normal fill and text",
		rows.all(func(row): return _fill(row) == wheel.normal_fill and _ink(_row_text(row)) == wheel.normal_text))
	_key(KEY_DOWN)
	_check("the highlighted row wears the Wheel's hover fill and text", _fill(rows[0]) == hover_fill and _ink(_row_text(rows[0])) == hover_text
		and _fill(rows[1]) == wheel.normal_fill and _ink(_row_text(rows[1])) == wheel.normal_text)
	_move(_center(rows[2]))
	await process_frame
	_check("the hovered row wears them too", _fill(rows[2]) == hover_fill and _ink(_row_text(rows[2])) == hover_text)
	_move(EMPTY)
	await process_frame
	stub.show_line(Stub.line("Which way?", ["Left.", "Right."]))
	await _settle(ui)
	_key(KEY_DOWN)
	_check("and so does the ring's highlighted label", _ink(_part(ui, "OptionLabel1") as Label) == hover_text)
	await _settle(ui)
	_check("the rims draw in the restyled normal fill, its alpha kept (got %s)" % [wheel.rim_inks],
		not wheel.rim_inks.is_empty() and wheel.rim_inks.all(func(ink: Color) -> bool: return ink == normal_fill))
	_check("and the pointer in the restyled hover text, at rest and out (got %s)" % [wheel.pointer_inks],
		not wheel.pointer_inks.is_empty() and wheel.pointer_inks.all(func(ink: Color) -> bool: return ink == hover_text)
		and wheel._arrow == 1.0)
	await _free_stubbed(pair)


## The sheet's changes since 2026-12-07, Back and Leader edge. Under every other part the back: the outer edge's
## ellipse filled in back_fill and round it, just outside, a line EDGE.WIDTH wide in edge_color, the line's inner edge
## running through the fill's own points so the two never overlap. Then each option's section followed by its leader's
## edge, in edge_color whether the option is lit or not; the slots no option takes and the stretches have no edge. The
## two colours default to the golden's dark, which the scene keeps.
func _test_back_and_edges() -> void:
	var golden = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))
	var dark: Dictionary = golden.get("dark", {}) if golden is Dictionary else {}
	var rgba := func(value) -> Color:
		return Color(value[0] / 255.0, value[1] / 255.0, value[2] / 255.0, value[3]) if value is Array else Color.TRANSPARENT
	var fresh := PaintedWheel.new()
	_check("back_fill defaults to the golden's dark back (got %s)" % fresh.back_fill,
		dark.has("back") and fresh.back_fill.is_equal_approx(rgba.call(dark.back)))
	_check("edge_color defaults to the golden's dark line round the back and leader edge, which are one (got %s)" % fresh.edge_color,
		dark.has("backEdge") and fresh.edge_color.is_equal_approx(rgba.call(dark.backEdge)) and fresh.edge_color.is_equal_approx(rgba.call(dark.leaderEdge)))
	var defaults := [fresh.back_fill, fresh.edge_color]
	fresh.free()
	var restyle := func(root_node: Node):
		_with_script(root_node.get_node("Stage").find_child("Wheel", true, false), PaintedWheel)
	var pair := _stubbed(restyle)
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var wheel = _part(ui, "Wheel")
	_check("the scene keeps both defaults (got %s, %s)" % [wheel.back_fill, wheel.edge_color], [wheel.back_fill, wheel.edge_color] == defaults)
	_move(EMPTY)
	stub.show_line(Stub.line("Which way?", ["A.", "B.", "C."]))
	await _settle(ui)
	var g := WheelLayout.geometry(WHEEL.size.x, WHEEL.size.y, GAP)
	var used: Array = WheelLayout.slots(3)
	for lit in [-1, 0]:
		var want := [["back", wheel.back_fill, wheel.edge_color]]
		for i in used.size():
			var part: Dictionary = g.slots[used[i]]
			want.append(["section", part.box, wheel.hover_fill if i == lit else wheel.normal_fill])
			want.append(["edge", part.edge.box, wheel.edge_color])
		for slot in WheelLayout.slots(6):
			if not used.has(slot):
				want.append(["section", g.slots[slot].box, wheel.disabled_fill])
		want.append(["section", g.stretches.top.box, wheel.disabled_fill])
		want.append(["section", g.stretches.bottom.box, wheel.disabled_fill])
		want.append(["hub"])
		wheel.painted.clear()
		wheel.queue_redraw()
		await process_frame
		# The pointer's motion can draw it more than once in the frame: every draw must be the same.
		var draws := []
		for i in maxi(1, wheel.painted.size() / want.size()):
			draws.append_array(want)
		_check("%s, the Wheel paints the back first, then each option's section and its leader's edge, the edge in edge_color, then the rest and the hub, each time it draws (got %s)"
			% ["with none lit" if lit < 0 else "with Option1 lit", wheel.painted], wheel.painted == draws)
		if lit < 0:
			_key(KEY_DOWN)
	var rings: Array = wheel._back_rings()
	var box := WheelLayout.back_rect(g)
	var width: float = WheelLayout.WHEEL.EDGE.WIDTH
	var centre := Vector2(g.cx, g.cy)
	var radii := Vector2(g.outer, WheelLayout.WHEEL.TILT * g.outer)
	var on := func(points: PackedVector2Array, grow: float) -> bool:
		return not points.is_empty() and Array(points).all(func(p: Vector2) -> bool: return absf(((p - centre) / (radii + Vector2(grow, grow))).length() - 1.0) < 0.0001)
	_check("the back's fill is the outer edge's ellipse about the ring's centre, and its line runs from there to that ellipse grown by EDGE.WIDTH, WheelLayout.back_rect's",
		rings.size() == 2 and rings[0].size() == rings[1].size() and on.call(rings[0], 0.0) and on.call(rings[1], width)
		and box.get_center().is_equal_approx(centre) and box.size.is_equal_approx(2.0 * (radii + Vector2(width, width))))
	await _free_stubbed(pair)


## [param node], a node of the scene out of the tree, running [param script] with every saved value it had.
func _with_script(node: Node, script: Script) -> Node:
	var exports := {}
	for property in node.get_property_list():
		if (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (property.usage & PROPERTY_USAGE_STORAGE) != 0:
			exports[property.name] = node.get(property.name)
	node.set_script(script)
	for property in exports:
		node.set(property, exports[property])
	return node


## Ledger 188: a row box that is not a StyleBoxFlat, a texture's nine-slice say, can't take the Wheel's fills. The rows
## then wear the OptionTemplate's own normal and hover boxes, with no error, and the highlighted row its hover box.
func _test_textured_rows() -> void:
	var normal := StyleBoxTexture.new()
	var hover := StyleBoxTexture.new()
	var restyle := func(root_node: Node):
		var template := root_node.get_node("Stage").find_child("OptionTemplate", true, false) as Button
		template.add_theme_stylebox_override("normal", normal)
		template.add_theme_stylebox_override("hover", hover)
	var pair := _stubbed(restyle)
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	var texts := []
	for i in 7:
		texts.append("Path %d." % (i + 1))
	stub.show_line(Stub.line("Which path?", texts))
	await _settle(ui)
	var rows := range(7).map(func(i: int) -> Control: return _row(ui, "Option%d" % (i + 1)))
	_check("with a textured OptionTemplate the list shows seven rows",
		rows.all(func(row: Control) -> bool: return _shown(row)))
	_check("each in the OptionTemplate's normal box", rows.all(func(row: Control) -> bool: return _box(row) == normal))
	_key(KEY_DOWN)
	_check("and the highlighted row in its hover box, the others in their normal one", _box(rows[0]) == hover
		and rows.slice(1).all(func(row: Control) -> bool: return _box(row) == normal))
	await _free_stubbed(pair)


## A LabelSettings colours its label over any theme colour, and the list's rows share the OptionTemplate's. With one
## LabelSettings on OptionLabel1 and OptionLabel2 and another on the OptionTemplate's Text, the highlighted label and
## row still wear the hover text and the others the normal text: each label colours a copy of its own, made once,
## which keeps the rest of the look. The LabelSettings the scene gave them stay as they were.
func _test_label_settings_colours() -> void:
	var labels_look := LabelSettings.new()
	labels_look.outline_size = 3
	var rows_look := LabelSettings.new()
	rows_look.outline_size = 3
	var restyle := func(root_node: Node):
		var stage := root_node.get_node("Stage")
		for label_name in ["OptionLabel1", "OptionLabel2"]:
			(stage.find_child(label_name, true, false) as Label).label_settings = labels_look
		(stage.find_child("OptionTemplate", true, false).get_node("Text") as Label).label_settings = rows_look
	var pair := _stubbed(restyle)
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var wheel = _part(ui, "Wheel")
	_move(EMPTY)
	stub.show_line(Stub.line("Which way?", ["Left.", "Right."]))
	await _settle(ui)
	var labels := [_part(ui, "OptionLabel1") as Label, _part(ui, "OptionLabel2") as Label]
	_check("with a LabelSettings on OptionLabel1 and OptionLabel2, both wear the normal text (got %s, %s)" % [_ink(labels[0]), _ink(labels[1])],
		_ink(labels[0]) == wheel.normal_text and _ink(labels[1]) == wheel.normal_text)
	_key(KEY_DOWN)
	var own: LabelSettings = labels[0].label_settings
	_check("the highlighted label wears the hover text and the other the normal text (got %s, %s)" % [_ink(labels[0]), _ink(labels[1])],
		_ink(labels[0]) == wheel.hover_text and _ink(labels[1]) == wheel.normal_text)
	_check("each through a copy of its own that keeps the rest of the look", own != labels_look
		and labels[1].label_settings != labels_look and labels[1].label_settings != own and own.outline_size == 3)
	_key(KEY_DOWN)
	_check("made once: the highlight moving on colours the same copy", labels[0].label_settings == own
		and _ink(labels[0]) == wheel.normal_text and _ink(labels[1]) == wheel.hover_text)
	var texts := []
	for i in 7:
		texts.append("Path %d." % (i + 1))
	stub.show_line(Stub.line("Which path?", texts))
	await _settle(ui)
	var rows := [_row(ui, "Option1"), _row(ui, "Option2")]
	_check("with a LabelSettings on the OptionTemplate's Text, the rows wear the normal text (got %s, %s)" % [_ink(_row_text(rows[0])), _ink(_row_text(rows[1]))],
		_ink(_row_text(rows[0])) == wheel.normal_text and _ink(_row_text(rows[1])) == wheel.normal_text)
	_key(KEY_DOWN)
	_check("the highlighted row wears the hover text and the others the normal text (got %s, %s)" % [_ink(_row_text(rows[0])), _ink(_row_text(rows[1]))],
		_ink(_row_text(rows[0])) == wheel.hover_text and _ink(_row_text(rows[1])) == wheel.normal_text)
	_check("the LabelSettings the scene gave the labels and the OptionTemplate's Text stay as they were",
		labels_look.font_color == Color.WHITE and rows_look.font_color == Color.WHITE
		and (_part(ui, "OptionTemplate").get_node("Text") as Label).label_settings == rows_look)
	await _free_stubbed(pair)


## A restyle that drops the OptionTemplate leaves the ring working, with no error on null: the base reports the missing
## OptionTemplate once, at the first line, and seven options show no rows.
func _test_missing_option_template() -> void:
	var restyle := func(root_node: Node):
		var template := root_node.get_node("Stage").find_child("OptionTemplate", true, false)
		template.get_parent().remove_child(template)
		template.free()
		_with_script(root_node, ReportingWheel)
	var pair := _stubbed(restyle)
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Pick one.", ["A.", "B.", "C."]))
	await _settle(ui)
	_check("with no OptionTemplate the ring still shows its options", _shown(_part(ui, "Option1"))
		and (_part(ui, "OptionLabel3") as Label).text == "C.")
	_check("and the base reports the missing OptionTemplate and its Text once (got %s)" % [ui.reports],
		ui.reports.size() == 1 and "OptionTemplate" in ui.reports[0] and "Text" in ui.reports[0])
	var texts := []
	for i in 7:
		texts.append("Path %d." % (i + 1))
	stub.show_line(Stub.line("Which path?", texts))
	await _settle(ui)
	_check("seven options show no rows and no second report", _row(ui, "Option1") == null and ui.reports.size() == 1)
	await _free_stubbed(pair)


## E13: story text shows exactly as written on the Line, a label and a row, even where a game's own translation
## catalog holds the same keys, and the Line and the labels collapse runs of white space to one space.
func _test_story_text() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	var markup := "[b]x[/b] {y} [url=a]b[/url]"
	var reply := "[i]Yes.[/i] {0}"
	var catalog := Translation.new()
	catalog.locale = TranslationServer.get_locale()
	catalog.add_message(markup, "Translated.")
	catalog.add_message(reply, "Translated.")
	TranslationServer.add_translation(catalog)
	stub.show_line(Stub.line(markup, [reply]))
	await _settle(ui)
	var line := _part(ui, "Line") as Label
	var label := _part(ui, "OptionLabel1") as Label
	_check("a line that looks like markup shows exactly its characters", line.text == markup and line.get_total_character_count() == markup.length())
	_check("so does an option's label", label.text == reply and label.get_total_character_count() == reply.length())
	var replies := []
	for i in 7:
		replies.append(reply)
	stub.show_line(Stub.line(markup, replies))
	await _settle(ui)
	var row := _row_text(_row(ui, "Option1"))
	_check("and a row of the list", row != null and row.text == reply and row.get_total_character_count() == reply.length())
	TranslationServer.remove_translation(catalog)

	stub.show_line(Stub.line("  One\n\ntwo   three\t\tfour \r\n", ["Go\n  on. "], "Mara"))
	await _settle(ui)
	_check("line breaks and runs of white space collapse to single spaces", line.text == "Mara: One two three four" and line.get_line_count() == 1)
	_check("in an option's label too", label.text == "Go on." and label.get_line_count() == 1)
	await _free_stubbed(pair)


## The ring the Godot editor shows: the scene's own Wheel, out of the template so no base runs and with no line shown,
## run as the editor runs it. It draws the six sample options' sections in the normal fill, then the two stretches
## in the disabled fill, with the pointer at rest. It makes no buttons, connects nothing and leaves its exports and its
## labels as the scene holds them, so saving the scene in the editor writes the same file. Changing an export the ring
## draws with redraws it at once, and nothing redraws it while nothing changes.
func _test_editor_preview() -> void:
	var ui := scene.instantiate()
	var wheel: Control = ui.get_node(^"Stage/Options/Wheel")
	wheel.get_parent().remove_child(wheel)
	ui.free()
	var held := _saved(wheel)
	var exports := {}
	for property in wheel.get_property_list():
		if (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (property.usage & PROPERTY_USAGE_STORAGE) != 0:
			exports[property.name] = wheel.get(property.name)
	wheel.set_script(EditorWheel)
	for property in exports:
		wheel.set(property, exports[property])
	_check("(the stand-in is the scene's Wheel with every saved value)", _saved(wheel) == held)
	var children := _child_names(wheel)
	viewport.add_child(wheel)
	await process_frame
	await process_frame
	var normal: Color = wheel.normal_fill
	var disabled: Color = wheel.disabled_fill
	var ring := [normal, normal, normal, normal, normal, normal, disabled, disabled]
	# Entering the tree can draw it more than once: every draw must be the ring.
	var draws: int = wheel.pointers.size()
	var drawn := []
	for i in draws:
		drawn.append_array(ring)
	_check("in the Godot editor the Wheel draws six options' sections in the normal fill, then the two stretches in the disabled fill, each time it draws (got %s)" % [wheel.fills],
		draws > 0 and wheel.fills == drawn)
	_check("the back under it in back_fill and edge_color, each time it draws (got %s)" % [wheel.backs],
		wheel.backs.size() == draws and wheel.backs.all(func(inks: Array) -> bool: return inks == [wheel.back_fill, wheel.edge_color]))
	_check("and the six leaders' edges in edge_color (got %s)" % [wheel.edges],
		wheel.edges.size() == 6 * draws and wheel.edges.all(func(ink: Color) -> bool: return ink == wheel.edge_color))
	_check("with the pointer at rest in the hub (got %s)" % [wheel.pointers],
		draws > 0 and wheel.pointers.all(func(state: Array) -> bool: return state == [0.0, 0.0, 0.0]))
	_check("it makes no buttons (got %s)" % [_child_names(wheel)], _child_names(wheel) == children)
	_check("and connects nothing", wheel.resized.get_connections().is_empty())
	_check("and leaves its exports and its labels as the scene holds them", _saved(wheel) == held)
	for property in ["normal_fill", "hover_fill", "disabled_fill", "hover_text", "hub_color", "label_gap", "back_fill", "edge_color"]:
		var was = wheel.get(property)
		wheel.fills.clear()
		wheel.set(property, Color("#20a0ff80") if was is Color else was + 4.0)
		await process_frame
		_check("changing %s in the Inspector redraws the ring at once" % property, wheel.fills.size() == ring.size())
		wheel.set(property, was)
		await process_frame
	wheel.fills.clear()
	await process_frame
	await process_frame
	_check("nothing redraws it while nothing changes", wheel.fills.is_empty())
	_check("and its exports and labels are as the scene holds them again", _saved(wheel) == held)
	viewport.remove_child(wheel)
	wheel.free()
	await process_frame


## Every saved property of [param node] and of each of its children by path from [param node], the script left out:
## what saving the scene writes for them.
func _saved(node: Node) -> Dictionary:
	var items: Array = [node]
	items.append_array(node.get_children())
	var saved := {}
	for item in items:
		var values := {}
		for property in item.get_property_list():
			if (property.usage & PROPERTY_USAGE_STORAGE) != 0 and property.name != "script":
				values[property.name] = item.get(property.name)
		saved[str(node.get_path_to(item))] = values
	return saved


func _child_names(node: Node) -> Array:
	return node.get_children().map(func(child: Node) -> StringName: return child.name)


## The pad on the ring, with A on ui_accept as a game maps it: D-pad down goes through the options by index from the
## first to the sixth, the last one lit and focused, and A chooses it. From none, D-pad up takes the last option.
func _test_pad() -> void:
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.pressed = true
	InputMap.action_add_event(&"ui_accept", accept)
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	stub.show_line(Stub.line("Pick one.", ["A.", "B.", "C.", "D.", "E.", "F."]))
	await _settle(ui)
	var wheel = _part(ui, "Wheel")
	var lit := []
	for i in 6:
		_pad(JOY_BUTTON_DPAD_DOWN)
		lit.append(_lit_options(wheel))
	_check("D-pad down goes through the six options in order (got %s)" % [lit], lit == [[0], [1], [2], [3], [4], [5]])
	_check("the sixth option's segment has the focus", viewport.gui_get_focus_owner() == _part(ui, "Option6"))
	_pad(JOY_BUTTON_DPAD_DOWN)
	_check("D-pad down stays on the last option", _lit_options(wheel) == [5])
	_pad(JOY_BUTTON_A)
	_check("pad A chooses the sixth option", stub.calls == [["choose", "option-6"]])
	stub.show_line(Stub.line("Pick again.", ["G.", "H.", "I.", "J.", "K."]))
	await _settle(ui)
	_pad(JOY_BUTTON_DPAD_UP)
	_check("with none lit D-pad up lights the last of five options", _lit_options(wheel) == [4])
	_pad(JOY_BUTTON_A)
	_check("which pad A chooses", stub.calls == [["choose", "option-6"], ["choose", "option-5"]])
	await _free_stubbed(pair)
	InputMap.action_erase_event(&"ui_accept", accept)


## Pushes a press of the pad's [param button], then its release.
func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		event.pressure = 1.0 if down else 0.0
		viewport.push_input(event)
