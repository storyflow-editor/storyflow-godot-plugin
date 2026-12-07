extends SceneTree
## The Visual Novel dialogue template (addons/storyflow/ui/templates/visual_novel/storyflow_visual_novel.tscn) against
## StoryFlow Editor's build sheet for it (docs/ui-parity/build-sheet-wheel-visual-novel.md in the editor's repository).
## The scene's Stage is the 1920x1080 frame before the base sizes it, so the Godot editor shows the template as it plays
## at 1080p. A real component plays the parity story (tests/fixtures/dialogue-log-v1/parity) inside a 1920x1080
## SubViewport, walked as the parity contract walks it with the template's own input: a click on the Continue twice, a
## click on the first option, the pointer's first motion over the next line's first option and Enter, then Back. At each
## state every part shown sits where the sheet's section 6 measured it, with Leave where ruling E7 puts it. Every other
## part is absent. The story there has no pictures, so the Background and the Portrait are absent throughout.
## Then, with tests/template_test_stub.gd and made-up pictures: the Background covering the stage; the Portrait
## contained in its square and standing on its bottom edge, gone for narration and for a speaker without a picture; the
## box and the name plate; story text that looks like markup, line breaks, text blocks, a long word, the wrap at
## W - 156 and the cut after seven lines (Review Focus 2, E13); the Continue by the line (E11); the rows' looks inside
## the box under the Line, with no icon (E10); the box growing upward for more options than its 300 hold; the Line
## showing at once while the options fade in (E12). Last, seven lines on a 720p stage and the parts on a 4:3 stage and
## on one narrower than the options' column.
##
## Run from the repository root:
##   godot --headless --audio-driver Dummy --script res://tests/test_template_visual_novel.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")
const Stub = preload("res://tests/template_test_stub.gd")
const TextBlock = preload("res://addons/storyflow/core/storyflow_text_block.gd")
const SCENE := "res://addons/storyflow/ui/templates/visual_novel/storyflow_visual_novel.tscn"
const PARITY := "res://tests/fixtures/dialogue-log-v1/parity"

## The parity story's lines, in the walk's order: narration, a speaker, three options, six options, the last line.
const NARRATION := "b9568c11723c4fe883682894e51e5c40"
const SPEAKER := "0dc413f68bdc4bc29f42dbce73719fdd"
const OPTIONS_3 := "3b13255852244761b557e85c684c5198"
const OPTIONS_6 := "82444aa3015e4e529f6e88441314c307"
const LAST := "a39ca5eb08c94383b689b035e2a3eb7e"
## A point of the 1920x1080 stage above the box and left of the Portrait: nothing but the Stage takes the mouse there.
const EMPTY := Vector2(240, 300)

## The parts the parity contract measures for the Visual Novel (tests/ui-parity/parity-contract.json in the editor's
## repository).
const PARTS := ["Background", "Portrait", "TextBox", "Speaker", "Line", "Options", "Option1", "Option2", "Option3", "Option4",
	"Option5", "Option6", "Continue", "Back", "Leave"]
## Boxes sized by their text, held to 4 du. Every other part is held to 2.
const TEXT_SIZED := ["Speaker", "Line"]
## StoryFlow Editor's capture at 1920x1080, with Back under Leave in the box's right column (E7). The box keeps its 300
## while what it holds fits and grows upward for more: the options sit in a column 900 wide under the Line, 14 below
## it, left aligned with it.
const STAGE := Rect2(0, 0, 1920, 1080)
const PORTRAIT := Rect2(447, 54, 1026, 1026)
const TEXT_BOX := Rect2(0, 780, 1920, 300)
const LINE := Rect2(48, 808, 1768, 34)
const MARA := Rect2(48, 758, 101, 44)
const REN := Rect2(48, 758, 87, 44)
const BACK := Rect2(1840, 856, 32, 32)
const LEAVE := Rect2(1840, 808, 32, 32)
const CONTINUE := Rect2(1840, 1020, 32, 32)
const THREE := {"Options": Rect2(48, 856, 900, 128), "Option1": Rect2(48, 856, 900, 40), "Option2": Rect2(48, 900, 900, 40),
	"Option3": Rect2(48, 944, 900, 40)}
## Six options grow the box 64 upward, the plate, the Line, Leave and Back with it.
const SIX_FRAME := {"TextBox": Rect2(0, 716, 1920, 364), "Speaker": Rect2(48, 694, 101, 44), "Line": Rect2(48, 744, 1768, 34),
	"Back": Rect2(1840, 792, 32, 32), "Leave": Rect2(1840, 744, 32, 32)}
const SIX := {"Options": Rect2(48, 792, 900, 260), "Option1": Rect2(48, 792, 900, 40), "Option2": Rect2(48, 836, 900, 40),
	"Option3": Rect2(48, 880, 900, 40), "Option4": Rect2(48, 924, 900, 40), "Option5": Rect2(48, 968, 900, 40),
	"Option6": Rect2(48, 1012, 900, 40)}
## The option rows' fills: normal, then hover, which the highlight (section 7 item 16) shares, then pressed.
const ROW_FILL := Color("#ffffff12")
const ROW_LIT := Color("#e2b04a")
const ROW_PRESSED := Color("#c99a3c")
## The rows' text colours: normal, then on a highlighted or pressed row.
const ROW_TEXT := Color("#f2f4f8")
const ROW_LIT_TEXT := Color("#14171c")
## A line of the Line's text, as Play's line box makes it (section 0.2).
const LINE_HEIGHT := 34.0
## Where the Line wraps on the 1920 stage: W - 156, 4 short of its box (section 3).
const WRAP := 1764.0

var checks := 0
var failures := 0
var manager: Node
var project
var viewport: SubViewport
var scene: PackedScene


func _initialize() -> void:
	await process_frame
	scene = load(SCENE) as PackedScene
	_check("the Visual Novel scene loads", scene != null)
	if scene:
		_test_stage_design_rect()
		manager = Manager.new()
		manager.name = "StoryFlowRuntime"
		root.add_child(manager)
		project = Importer.new().import_project(PARITY, "user://template_visual_novel/parity")
		manager.set_project(project)
		viewport = SubViewport.new()
		viewport.size = Vector2i(1920, 1080)
		root.add_child(viewport)
		# A game's window hears from the system that the pointer is over it. A SubViewport outside a container never
		# does, and until it does Godot hands a Control under the pointer none of its motions.
		viewport.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
		await _test_parity_walk()
		await _test_background()
		await _test_portrait()
		await _test_box_and_plate()
		await _test_line_text()
		await _test_continue()
		await _test_rows()
		await _test_fades()
		await _test_seven_lines_at_720()
		await _test_four_by_three()
		await _test_narrow_stage()
		root.remove_child(viewport)
		viewport.free()
		await process_frame
	print("Visual Novel template: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: %s" % label)


## Plays the parity story from its start in a new component inside the viewport, the Visual Novel its UI.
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


## A Visual Novel the stub drives, in the viewport, with a dialogue started.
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


## A picture [param width] by [param height], as the component hands a template a resolved image.
static func _picture(width: int, height: int) -> Texture2D:
	return ImageTexture.create_from_image(Image.create_empty(width, height, false, Image.FORMAT_RGBA8))


## A line [param speaker] says with [param picture] as the speaker's portrait.
static func _speaking(text: String, speaker: String, picture: Texture2D, options: Array = []) -> Object:
	var state: Object = Stub.line(text, options, speaker)
	state.character.image = picture
	return state


## A text block reading [param text].
static func _block(text: String) -> Object:
	var block := TextBlock.new()
	block.text = text
	return block


## [param count] short lines, one under the other: "Line 1", "Line 2" and so on.
static func _lines(count: int) -> String:
	return "\n".join(PackedStringArray(range(1, count + 1).map(func(n: int) -> String: return "Line %d" % n)))


## A word of i's and W's that [param font] at [param size] draws wider than [param low] and no wider than [param high],
## or "" when none of those tried is.
static func _word(font: Font, size: int, low: float, high: float) -> String:
	for wide in 30:
		var word := "W".repeat(wide)
		while font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= low:
			word = "i" + word
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= high:
			return word
	return ""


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


## The file of [param font]'s face: its own, or its base font's for a variation.
func _face(font: Font) -> String:
	var variation := font as FontVariation
	if variation:
		return _face(variation.base_font)
	return font.resource_path if font else ""


## Whether [param box] is a flat box of [param color] rounded by [param radius] at every corner, with no border.
func _flat(box: StyleBox, color: Color, radius: int) -> bool:
	var flat := box as StyleBoxFlat
	return flat != null and flat.bg_color.is_equal_approx(color) and flat.corner_radius_top_left == radius \
		and flat.corner_radius_top_right == radius and flat.corner_radius_bottom_right == radius \
		and flat.corner_radius_bottom_left == radius and flat.border_width_left == 0 and flat.border_width_top == 0 \
		and flat.border_width_right == 0 and flat.border_width_bottom == 0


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


## Every part [param want] names is shown where it says, in the Stage's design units, within 2 du or 4 du for a
## text-sized box. Every other part the contract measures is absent.
func _check_parts(ui: Node, state: String, want: Dictionary) -> void:
	var to_stage := (ui.get_node(^"Stage") as Control).get_global_transform().affine_inverse()
	for part_name in PARTS:
		var control := _part(ui, part_name)
		if want.has(part_name):
			var tolerance := 4.0 if part_name in TEXT_SIZED else 2.0
			var rect := to_stage * control.get_global_rect() if control else Rect2()
			_check("%s: %s at %s within %d du (got %s)" % [state, part_name, _format(want[part_name]), tolerance, _format(rect)],
				_shown(control) and _near(rect, want[part_name], tolerance))
		else:
			_check("%s: %s is absent" % [state, part_name], not _shown(control))


func _with(parts: Dictionary, more: Dictionary) -> Dictionary:
	var all := parts.duplicate()
	all.merge(more, true)
	return all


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


## The colour each option row's text draws in now, Option1 first.
func _inks(ui: Node) -> Array:
	var inks := []
	var index := 1
	while _part(ui, "Option%d" % index):
		var text := _inner(_part(ui, "Option%d" % index), "Label") as Label
		inks.append(text.label_settings.font_color if text and text.label_settings else Color.TRANSPARENT)
		index += 1
	return inks


## Whether [param colors] are [param want], each nearly equal.
func _same(colors: Array, want: Array) -> bool:
	return colors.size() == want.size() and range(want.size()).all(func(i: int) -> bool: return colors[i].is_equal_approx(want[i]))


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


## The parity contract's walk with the parts at each state, each step taken through the template's own input. The
## Continue is an image, so a click on it reaches the Stage and goes on (E11). The row the click chose is kept for the
## next line: it draws the normal fill until the pointer moves, and Enter chooses the next line's Option1 once the
## pointer's first motion over it has highlighted it.
func _test_parity_walk() -> void:
	var component := _start()
	var ui := _ui(component)
	var go_on := _part(ui, "Continue")
	var line := _part(ui, "Line") as Label
	var speaker_name := _part(ui, "SpeakerName") as Label
	_check("the Visual Novel has a Continue, a Line that is a Label and a SpeakerName that is a Label",
		go_on != null and line != null and speaker_name != null)
	if go_on == null or line == null or speaker_name == null:
		await _dispose(component)
		return
	for button_name in ["Back", "Leave"]:
		var button := _part(ui, button_name) as Button
		_check("%s is %s.png on a button that draws nothing until hovered and looks as normal when pressed (E10)"
			% [button_name, button_name.to_lower()],
			button != null and button.icon != null and button.icon.resource_path.ends_with("/%s.png" % button_name.to_lower())
			and button.get_theme_stylebox("normal") is StyleBoxEmpty and button.get_theme_stylebox("pressed") is StyleBoxEmpty
			and _flat(button.get_theme_stylebox("hover"), Color("#ffffff1a"), 4))
	var frame := {"TextBox": TEXT_BOX, "Line": LINE, "Leave": LEAVE}
	await _settle(ui)
	_check("the walk starts on the narration", _node(component) == NARRATION)
	_check_parts(ui, "narration", _with(frame, {"Continue": CONTINUE}))
	_check("narration: the Line reads the line", line.text == "The rain had not stopped since morning.")

	_click(_center(go_on))
	_check("a click on the Continue goes on (E11)", _node(component) == SPEAKER)
	await _settle(ui)
	_check_parts(ui, "speaker", _with(frame, {"Speaker": MARA, "Continue": CONTINUE, "Back": BACK}))
	_check("speaker: the plate reads Mara and the Line her line",
		speaker_name.text == "Mara" and line.text == "You came back. I was starting to think you wouldn't.")

	_click(_center(go_on))
	_check("a click on the Continue goes on to the three options", _node(component) == OPTIONS_3)
	await _settle(ui)
	_check_parts(ui, "options-3", _with(_with(frame, THREE), {"Speaker": MARA, "Back": BACK}))
	_check("options-3: the rows draw the normal fill in the normal text colour (got %s, %s)" % [_fills(ui), _inks(ui)],
		_fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL))
		and _inks(ui).all(func(ink: Color) -> bool: return ink.is_equal_approx(ROW_TEXT)))
	_check("options-3: the Line reads Mara's question", line.text == "So, what now?")
	_check("options-3: the rows read the options in order",
		_row_texts(ui) == ["Tell me what happened.", "I brought what you asked for.", "We should leave before dark."])
	_click(_center(line))
	_check("a click on the box does not go on from a line with options", _node(component) == OPTIONS_3)

	_click(_center(_part(ui, "Option1")))
	_check("a click on Option1 chooses it", _node(component) == OPTIONS_6)
	await _settle(ui)
	_check_parts(ui, "options-6", _with(_with(frame, SIX), SIX_FRAME))
	_check("options-6: the Line reads Mara's warning", line.text == "Then choose carefully.")
	_check("options-6: the rows read the options in order",
		_row_texts(ui) == ["Stay here.", "Head for the river.", "Ask about the letter.", "Check the door.", "Wait for Ren.", "Say nothing."])
	# The click left the pointer where Option1 was. The next line keeps that row, which Godot still counts as hovered
	# though the grown box hangs it higher, and puts the gap under Option2 under the pointer.
	_check("options-6: with the pointer where the click left it, every row draws the normal fill and none is highlighted (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		_fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)) and ui._highlight == -1)
	var first := _part(ui, "Option1")
	_move(_center(first))
	_check("the pointer's first motion over Option1 highlights it and it alone draws the hover fill (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		ui._highlight == 0 and first.has_focus() and _fill(first).is_equal_approx(ROW_LIT)
		and _fills(ui).slice(1).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL)))
	_check("and dark text on it alone (got %s)" % [_inks(ui)], _inks(ui)[0].is_equal_approx(ROW_LIT_TEXT)
		and _inks(ui).slice(1).all(func(ink: Color) -> bool: return ink.is_equal_approx(ROW_TEXT)))
	_key(KEY_ENTER)
	_check("Enter then chooses it", _node(component) == LAST and _last_reply(component) == "Stay here.")
	await _settle(ui)
	_check_parts(ui, "log", _with(frame, {"Speaker": REN, "Continue": CONTINUE, "Back": BACK}))
	_check("log: the plate reads Ren and the Line his line", speaker_name.text == "Ren" and line.text == "Whatever you decide, decide it now.")

	_click(_center(_part(ui, "Back")))
	_check("a click on Back goes back to the six options", _node(component) == OPTIONS_6)
	await _settle(ui)
	_check_parts(ui, "back", _with(_with(frame, SIX), SIX_FRAME))
	_check("back: the Line reads Mara's warning again", line.text == "Then choose carefully.")

	_click(_center(_part(ui, "Leave")))
	_check("a click on Leave ends the dialogue", not component.is_dialogue_active())
	await _dispose(component)


## Section 3's Background: the line's picture or the last one the story set, drawn under everything over the whole
## stage, scaled to cover it and centred. It passes clicks to the stage. Without a picture it is absent and the game
## shows through (section 7 item 14).
func _test_background() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var background := _part(ui, "Background") as TextureRect
	if background == null:
		_check("the Background is a TextureRect", false)
		await _free_stubbed(pair)
		return
	var backdrop := _picture(1600, 1200)
	var shown: Object = Stub.line("The rain had not stopped since morning.")
	shown.image = backdrop
	stub.show_line(shown)
	await _settle(ui)
	_check("a line with a picture shows the Background over the whole stage (got %s)" % _format(background.get_global_rect()),
		_shown(background) and _near(background.get_global_rect(), STAGE, 0.01))
	_check("drawing the picture scaled to cover it, centred", background.texture == backdrop
		and background.expand_mode == TextureRect.EXPAND_IGNORE_SIZE and background.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	_check("under everything else", background.get_index() == 0)
	_click(EMPTY)
	_check("a click on it goes on", stub.calls == [["advance"]])
	stub.show_line(Stub.line("Nothing behind."))
	await _settle(ui)
	_check("a line without a picture shows no Background", not _shown(background))
	await _free_stubbed(pair)


## Section 3's Portrait and section 7 item 2: the speaker's picture contained in the 1026 square at the bottom centre
## (its bottom on the stage's bottom edge) and standing on the square's bottom edge, centred across. A tall picture fills the
## square's height; a wide one fills its width and sits on its bottom edge. It passes clicks to the stage. Narration
## hides the plate and the Portrait; a speaker without a picture hides only the Portrait.
func _test_portrait() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var portrait := _part(ui, "Portrait")
	var picture := _inner(portrait, "TextureRect") as TextureRect
	if picture == null:
		_check("the Portrait holds a TextureRect", false)
		await _free_stubbed(pair)
		return
	var tall := _picture(800, 1200)
	stub.show_line(_speaking("You came back.", "Mara", tall))
	await _settle(ui)
	_check("a speaker with a picture shows the Portrait at %s (got %s)" % [_format(PORTRAIT), _format(portrait.get_global_rect())],
		_shown(portrait) and _near(portrait.get_global_rect(), PORTRAIT, 0.01))
	_check("a tall picture fills its height, centred across: 684x1026 at x 618 (got %s)" % _format(picture.get_global_rect()),
		_shown(picture) and picture.texture == tall and _near(picture.get_global_rect(), Rect2(618, 54, 684, 1026), 0.01))
	_click(Vector2(960, 400))
	_check("a click on it goes on", stub.calls == [["advance"]])

	var wide := _picture(1200, 600)
	stub.show_line(_speaking("Over here.", "Mara", wide))
	await _settle(ui)
	_check("a wide picture fills the square's width and sits on its bottom edge: 1026x513 at y 567 (got %s)" % _format(picture.get_global_rect()),
		_shown(picture) and picture.texture == wide and _near(picture.get_global_rect(), Rect2(447, 567, 1026, 513), 0.01)
		and absf(picture.get_global_rect().end.y - PORTRAIT.end.y) <= 0.01)

	stub.show_line(Stub.line("The rain had not stopped since morning."))
	await _settle(ui)
	_check("narration hides the plate and the Portrait", not _shown(_part(ui, "Speaker")) and not _shown(portrait))
	_check("and keeps the box and the Line", _shown(_part(ui, "TextBox")) and _shown(_part(ui, "Line")))

	stub.show_line(Stub.line("Whatever you decide, decide it now.", [], "Ren"))
	await _settle(ui)
	_check("a speaker without a picture hides only the Portrait", not _shown(portrait) and _shown(_part(ui, "Speaker"))
		and _shown(_part(ui, "TextBox")) and _shown(_part(ui, "Line")))
	await _free_stubbed(pair)


## Section 3's box and name plate. The box is #080a0ed1 with no border or rounding, clips what it holds and keeps
## 28 above and below and 48 at the sides. The plate is gold #e2b04a, its top left at (48, 758), half over the box's
## top edge, 44 tall and as wide as the name plus 36. The name is Rubik-Bold 27 in #14171c on one 32 tall line, 18 in
## from the plate's left and 6 down, its white space collapsed (section 7 item 5): a longer name widens the plate. The
## plate passes clicks to the stage.
func _test_box_and_plate() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.show_line(Stub.line("You came back.", [], "Mara"))
	await _settle(ui)
	var box := _part(ui, "TextBox")
	var plate := _part(ui, "Speaker")
	var speaker_name := _part(ui, "SpeakerName") as Label
	if box == null or plate == null or speaker_name == null:
		_check("the Visual Novel has a TextBox, a Speaker and a SpeakerName that is a Label", false)
		await _free_stubbed(pair)
		return
	_check("the box is #080a0ed1 with no border or rounding and clips what it holds",
		_flat(box.get_theme_stylebox("panel"), Color("#080a0ed1"), 0) and box.clip_contents)
	_check("the plate is gold #e2b04a with no border or rounding", _flat(plate.get_theme_stylebox("panel"), Color("#e2b04a"), 0))
	var settings := speaker_name.label_settings
	_check("the name is Rubik-Bold 27 in #14171c", settings != null and settings.font_size == 27
		and _face(settings.font).ends_with("/Rubik-Bold.ttf") and settings.font_color.is_equal_approx(Color("#14171c")))
	var plate_rect := plate.get_global_rect()
	var name_rect := speaker_name.get_global_rect()
	_check("on one 32 tall line, 18 in from the plate's left and 6 down (got %s in %s)" % [_format(name_rect), _format(plate_rect)],
		speaker_name.get_line_count() == 1 and _near(name_rect, Rect2(plate_rect.position + Vector2(18, 6), Vector2(name_rect.size.x, 32)), 0.01))
	_check("so the plate is the name's width plus 36 and 44 tall (got %s)" % _format(plate_rect),
		absf(plate_rect.size.x - name_rect.size.x - 36.0) <= 0.01 and absf(plate_rect.size.y - 44.0) <= 0.01
		and absf(plate_rect.position.x - 48.0) <= 0.01 and absf(plate_rect.position.y - 758.0) <= 0.01)
	_click(_center(plate))
	_check("a click on the plate goes on", stub.calls == [["advance"]])
	var short := plate_rect.size.x
	stub.show_line(Stub.line("Hello.", [], " Mara  of the\nRiver "))
	await _settle(ui)
	_check("a longer name widens the plate, its white space collapsed onto one line (got %s, %s)"
		% [JSON.stringify(speaker_name.text), _format(plate.get_global_rect())],
		speaker_name.text == "Mara of the River" and speaker_name.get_line_count() == 1 and plate.size.x > short
		and absf(plate.size.y - 44.0) <= 0.01)
	await _free_stubbed(pair)


## Review Focus 2 with E13: the Line shows story text exactly as written, even where a game's own translation catalog
## holds the same keys, and so do the rows and the name. The Line is Rubik-Regular 29 in #f2f4f8, 34 a line with the
## first baseline at y 835 as in Play. It keeps line breaks and runs of spaces, then each text block on a line of its
## own; an empty one takes none. It wraps 4 short of its box, at W - 156: a word 1764 wide fits on one line, one a
## little wider breaks. A 300-character word breaks onto several lines inside the box, the Line as tall as they are.
## Seven lines show and the rest are cut, the Line as tall as the seven and the box keeping its 300.
func _test_line_text() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var line := _part(ui, "Line") as Label
	if line == null:
		_check("the Line is a Label", false)
		await _free_stubbed(pair)
		return
	var markup := "[b]x[/b] {y} [url=x]b[/url]"
	var reply := "[i]Yes.[/i] {0}"
	var speaker := "[b]Mara[/b]"
	# A game's own translation catalog holding the same keys must not change what the story says.
	var catalog := Translation.new()
	catalog.locale = TranslationServer.get_locale()
	for key in [markup, reply, speaker]:
		catalog.add_message(key, "Translated.")
	TranslationServer.add_translation(catalog)
	stub.show_line(Stub.line(markup, [reply], speaker))
	await _settle(ui)
	_check("a line that looks like markup shows exactly its characters", line.text == markup and line.get_total_character_count() == markup.length())
	var row := _inner(_part(ui, "Option1"), "Label") as Label
	_check("so does an option", row != null and row.text == reply and row.get_total_character_count() == reply.length())
	var speaker_name := _part(ui, "SpeakerName") as Label
	_check("and the name", speaker_name != null and speaker_name.text == speaker and speaker_name.get_total_character_count() == speaker.length())
	TranslationServer.remove_translation(catalog)

	var settings := line.label_settings
	_check("the Line is Rubik-Regular 29 in #f2f4f8", settings != null and settings.font_size == 29
		and _face(settings.font).ends_with("/Rubik-Regular.ttf") and settings.font_color.is_equal_approx(Color("#f2f4f8")))
	if settings == null or settings.font == null:
		await _free_stubbed(pair)
		return
	_check("34 a line, the first baseline at y 835 (got %d, %s)" % [line.get_line_height(0), line.get_global_rect().position.y + settings.font.get_ascent(29)],
		line.get_line_height(0) == LINE_HEIGHT and absf(line.get_global_rect().position.y + settings.font.get_ascent(29) - 835.0) <= 0.01)

	# A CRLF is one break, as in StoryFlow Editor: Godot 4.6 breaks a Label at its CR too.
	var breaks := "One\nTwo\n\nThree  four\t five\r\nsix"
	stub.show_line(Stub.line(breaks))
	await _settle(ui)
	_check("the Line keeps its line breaks and runs of spaces, a CRLF as one break (E13) (got %s, %d lines)" % [JSON.stringify(line.text), line.get_line_count()],
		line.text == breaks.replace("\r\n", "\n") and line.get_line_count() == 5 and line.get_visible_line_count() == 5)

	var with_blocks: Object = Stub.line("The rain had not stopped.")
	for text in ["A door creaks.", "", "Somewhere, a bell."]:
		with_blocks.text_blocks.append(_block(text))
	stub.show_line(with_blocks)
	await _settle(ui)
	_check("the text blocks follow the line, each on a line of its own, an empty one taking none (got %s)" % JSON.stringify(line.text),
		line.text == "The rain had not stopped.\nA door creaks.\nSomewhere, a bell." and line.get_line_count() == 3)
	var only_blocks: Object = Stub.line("")
	only_blocks.text_blocks.append(_block("A door creaks."))
	stub.show_line(only_blocks)
	await _settle(ui)
	_check("with no text the first block starts the Line (got %s)" % JSON.stringify(line.text), line.text == "A door creaks.")

	var fits := _word(settings.font, 29, WRAP - 1.0, WRAP)
	var over := _word(settings.font, 29, WRAP, WRAP + 1.0)
	_check("words 1764 and 1765 wide can be made", not fits.is_empty() and not over.is_empty())
	stub.show_line(Stub.line(fits))
	await _settle(ui)
	_check("a word 1764 wide fits on one line (got %d lines)" % line.get_line_count(), not fits.is_empty() and line.get_line_count() == 1)
	stub.show_line(Stub.line(over))
	await _settle(ui)
	_check("a word 1765 wide, which the box would hold, breaks onto two lines at W - 156 (got %d lines)" % line.get_line_count(),
		not over.is_empty() and line.get_line_count() == 2)

	var word := "W".repeat(300)
	stub.show_line(Stub.line(word))
	await _settle(ui)
	_check("a 300-character word shows whole", line.text == word)
	_check("and breaks onto several lines, every one of them shown (got %d of %d)" % [line.get_visible_line_count(), line.get_line_count()],
		line.get_line_count() > 1 and line.get_visible_line_count() == line.get_line_count())
	_check("inside the box, the Line as tall as its lines (got %s)" % _format(line.get_global_rect()),
		_near(line.get_global_rect(), Rect2(LINE.position, Vector2(LINE.size.x, LINE_HEIGHT * line.get_line_count())), 0.01)
		and _near(_part(ui, "TextBox").get_global_rect(), TEXT_BOX, 0.01))

	stub.show_line(Stub.line(_lines(9)))
	await _settle(ui)
	_check("a nine-line text shows seven lines and cuts the rest (got %d of %d)" % [line.get_visible_line_count(), line.get_line_count()],
		line.get_line_count() == 9 and line.get_visible_line_count() == 7)
	_check("the Line as tall as the seven and the box keeping its 300 (got %s, %s)"
		% [_format(line.get_global_rect()), _format(_part(ui, "TextBox").get_global_rect())],
		_near(line.get_global_rect(), Rect2(48, 808, 1768, 7 * LINE_HEIGHT), 0.01)
		and _near(_part(ui, "TextBox").get_global_rect(), TEXT_BOX, 0.01))
	await _free_stubbed(pair)


## Section 3 and E11: the Continue, continue.png drawn 32x32 at the box's bottom right, shows only on a line with no
## options that a click goes on from, and the Options show only while the line has options. The Continue is a cue, not
## a button: a click on it, on the box or anywhere on the stage away from a button goes on, as Space does.
func _test_continue() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	var go_on := _part(ui, "Continue")
	if go_on == null:
		_check("the Visual Novel has a Continue", false)
		await _free_stubbed(pair)
		return
	_move(EMPTY)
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
	_click(_center(_part(ui, "Line")))
	_key(KEY_SPACE)
	_check("and neither a click nor Space goes on", stub.calls.is_empty())
	voiced.audio_allow_skip = true
	stub.refresh()
	await process_frame
	_check("once its voice may be skipped the Continue shows at the box's bottom right (got %s)" % _format(go_on.get_global_rect()),
		_shown(go_on) and _near(go_on.get_global_rect(), CONTINUE, 0.01))
	var image := go_on as TextureRect
	_check("it is continue.png drawn 32x32, whole", image != null and image.texture != null
		and image.texture.resource_path.ends_with("/continue.png") and image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	_click(_center(go_on))
	_check("a click on it goes on", stub.calls == [["advance"]])
	_click(_center(_part(ui, "Line")))
	_check("so does a click on the box", stub.calls == [["advance"], ["advance"]])
	_click(EMPTY)
	_check("and one on the stage away from the box", stub.calls == [["advance"], ["advance"], ["advance"]])
	_key(KEY_SPACE)
	_check("and Space", stub.calls == [["advance"], ["advance"], ["advance"], ["advance"]])
	stub.show_line(Stub.line("Which?", ["Left.", "Right."]))
	await _settle(ui)
	_check("a line with options shows the Options and no Continue", _shown(_part(ui, "Options")) and not _shown(go_on))
	_click(_center(_part(ui, "Line")))
	_click(EMPTY)
	_check("and a click away from its rows goes nowhere", stub.calls.size() == 4)
	await _free_stubbed(pair)


## The rows, inside the box under the Line: 900 wide and 40 tall, 4 apart, in a column 14 under the Line and left
## aligned with it. Each draws #ffffff12 with corner radius 2 and no border until the pointer or the highlight (section 7
## item 16) light it with the gold #e2b04a, with nothing drawn over the highlighted row; a press draws #c99a3c (E10). No
## icon. The label, the option's text with its white space collapsed (section 7 item 5), is Rubik-Regular 24 in #f2f4f8,
## #14171c on a lit row, from 16 in to 16 short of the row's right edge, centred: a long option wraps and grows its row.
## A press dragged off its row leaves every row unlit.
func _test_rows() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	_move(EMPTY)
	var long := "I brought what you asked for, though it cost me far more than I want to say out loud to anyone here, and more."
	stub.show_line(Stub.line("Pick one.", ["A.", long, "  C.\n  "]))
	await _settle(ui)
	var rows := [_part(ui, "Option1"), _part(ui, "Option2"), _part(ui, "Option3")]
	if rows.has(null):
		_check("three options make three rows", false)
		await _free_stubbed(pair)
		return
	_check("the rows draw the normal fill, rounded by 2", rows.all(func(row): return _fill(row).is_equal_approx(ROW_FILL))
		and _flat(rows[0].get_theme_stylebox("normal"), ROW_FILL, 2))
	_check("their boxes take no room of their own", [0, 1, 2, 3].all(func(side: int) -> bool:
		return rows[0].get_theme_stylebox("normal").get_margin(side) == 0.0))
	var label := _inner(rows[0], "Label") as Label
	var settings := label.label_settings if label else null
	_check("a row's label is Rubik-Regular 24 in #f2f4f8", settings != null and settings.font_size == 24
		and _face(settings.font).ends_with("/Rubik-Regular.ttf") and settings.font_color.is_equal_approx(ROW_TEXT))
	var first: Rect2 = rows[0].get_global_rect()
	_check("from 16 in to 16 short of its row's right edge, centred in the row, left aligned (got %s)" % _format(label.get_global_rect()),
		_near(label.get_global_rect(), Rect2(first.position.x + 16, first.position.y, 868, 40), 0.01)
		and label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER and label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT)
	_check("a row has no icon", rows.all(func(row: Control) -> bool: return _inner(row, "TextureRect") == null))
	_check("a row collapses its option's white space (got %s)" % [_row_texts(ui)], _row_texts(ui)[2] == "C.")
	var wrapped := _inner(rows[1], "Label") as Label
	var tall := wrapped.get_combined_minimum_size().y
	_check("a long option wraps onto two lines and grows its row to fit them (got %d lines, %s)"
		% [wrapped.get_line_count(), _format(rows[1].get_global_rect())],
		wrapped.get_line_count() == 2 and tall > 40.0 and absf(rows[1].size.y - tall) <= 0.01)
	_check("the rows are 900 wide and 4 apart", rows.all(func(each: Control) -> bool: return absf(each.size.x - 900.0) <= 0.01)
		and absf(rows[1].position.y - rows[0].get_rect().end.y - 4.0) <= 0.01 and absf(rows[2].position.y - rows[1].get_rect().end.y - 4.0) <= 0.01)
	var list := _part(ui, "Options").get_global_rect()
	_check("in a column 14 under the Line, left aligned with it (got %s)" % _format(list),
		_near(list, Rect2(48, 856, 900, 88 + tall), 0.01))
	_key(KEY_DOWN)
	_check("the highlighted row draws the hover fill in dark text", _fill(rows[0]).is_equal_approx(ROW_LIT) and _fill(rows[1]).is_equal_approx(ROW_FILL)
		and _same(_inks(ui), [ROW_LIT_TEXT, ROW_TEXT, ROW_TEXT]))
	_check("and nothing over it", rows[0].has_focus() and rows[0].get_theme_stylebox("focus") is StyleBoxEmpty)
	_key(KEY_DOWN)
	_check("the look follows the highlight", _fill(rows[0]).is_equal_approx(ROW_FILL) and _fill(rows[1]).is_equal_approx(ROW_LIT)
		and _same(_inks(ui), [ROW_TEXT, ROW_LIT_TEXT, ROW_TEXT]))
	_move(_center(rows[2]))
	_check("the row under the pointer draws the hover fill", _fill(rows[2]).is_equal_approx(ROW_LIT) and _fill(rows[1]).is_equal_approx(ROW_FILL))
	_button(_center(rows[2]), true, false)
	_check("a pressed row draws the pressed fill in dark text (E10)", (rows[2] as Button).get_draw_mode() == BaseButton.DRAW_PRESSED
		and _fill(rows[2]).is_equal_approx(ROW_PRESSED) and _inks(ui)[2].is_equal_approx(ROW_LIT_TEXT))
	# Godot sends the held motions to the pressed row even once the pointer has left it.
	_drag(EMPTY)
	_check("dragged off its row with the button held, the press leaves nothing highlighted and every row draws the normal fill (got %s, highlight %d)"
		% [_fills(ui), ui._highlight],
		ui._highlight == -1 and _fills(ui).all(func(fill: Color) -> bool: return fill.is_equal_approx(ROW_FILL))
		and _inks(ui).all(func(ink: Color) -> bool: return ink.is_equal_approx(ROW_TEXT)))
	_button(EMPTY, false, true)
	_check("released away from its row the press chooses nothing", stub.calls.is_empty())
	_key(KEY_ENTER)
	_check("so Enter chooses nothing", stub.calls.is_empty())
	_key(KEY_2)
	_check("2 chooses the second option", stub.calls == [["choose", "option-2"]])
	_click(_center(rows[0]))
	_check("a click on a row chooses its option", stub.calls.back() == ["choose", "option-1"])
	await _free_stubbed(pair)


## E12 with section 1: Play draws no fade on a line, so a new line's Line shows at once, while its options fade in as
## one group over 0.18 s. Read from the fade itself, never a clock, so a slow frame can't fail it.
func _test_fades() -> void:
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	await _settle(ui)
	_check("the options fade over 0.18 s (got %s)" % ui.options_fade, is_equal_approx(ui.options_fade, 0.18))
	stub.show_line(Stub.line("Pick one.", ["A.", "B."]))
	var line := _part(ui, "Line")
	var options := _part(ui, "Options")
	_check("a new line shows the Line at once", line != null and line.modulate.a == 1.0)
	_check("while its options start clear and fade in", options != null and options.modulate.a == 0.0 and ui._fading(options)
		and not ui.is_settled())
	await _settle(ui)
	_check("and are whole once the fade ends", options != null and options.modulate.a == 1.0)
	await _free_stubbed(pair)


## The Line cuts by its line count: on a 1280x720 viewport, where the fonts are drawn oversampled, a nine-line text
## still shows seven lines inside the Line's box. Rects in design units, the Stage's own.
func _test_seven_lines_at_720() -> void:
	viewport.size = Vector2i(1280, 720)
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.show_line(Stub.line(_lines(9)))
	await _settle(ui)
	var line := _part(ui, "Line") as Label
	var to_stage := (ui.get_node(^"Stage") as Control).get_global_transform().affine_inverse()
	var box := to_stage * line.get_global_rect() if line else Rect2()
	_check("at 1280x720 a nine-line text shows seven lines (got %d of %d)"
		% [line.get_visible_line_count() if line else 0, line.get_line_count() if line else 0],
		line != null and line.get_line_count() == 9 and line.get_visible_line_count() == 7)
	_check("the Line as tall as the seven (got %s)" % _format(box), _near(box, Rect2(48, 808, 1768, 7 * LINE_HEIGHT), 0.01))
	await _free_stubbed(pair)
	viewport.size = Vector2i(1920, 1080)


## Section 3's rules in W on a 4:3 stage: a 1440x1080 viewport makes the stage 1440 wide. The Background and the box
## span it, the Portrait stays centred, the options keep their column under the Line and the box's right column follows
## its right edge.
func _test_four_by_three() -> void:
	viewport.size = Vector2i(1440, 1080)
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.set_back(true)
	var speaking: Object = _speaking("You came back.", "Mara", _picture(800, 1200))
	speaking.image = _picture(1920, 1080)
	stub.show_line(speaking)
	await _settle(ui)
	var frame := {"Background": Rect2(0, 0, 1440, 1080), "Portrait": Rect2(207, 54, 1026, 1026), "TextBox": Rect2(0, 780, 1440, 300),
		"Speaker": MARA, "Line": Rect2(48, 808, 1288, 34), "Back": Rect2(1360, 856, 32, 32), "Leave": Rect2(1360, 808, 32, 32)}
	_check_parts(ui, "4:3 speaker", _with(frame, {"Continue": Rect2(1360, 1020, 32, 32)}))
	var asking: Object = _speaking("So, what now?", "Mara", _picture(800, 1200), ["A.", "B.", "C."])
	asking.image = speaking.image
	stub.show_line(asking)
	await _settle(ui)
	_check_parts(ui, "4:3 options-3", _with(frame, THREE))
	await _free_stubbed(pair)
	viewport.size = Vector2i(1920, 1080)


## Section 3's rules in W on a stage narrower than the options' 900: a 1080x1920 viewport makes the stage 607.5 wide.
## The Background and the box span it, the box's right column follows its right edge and the plate keeps its place,
## while the Portrait's square stays centred and the options' column keeps its 900, both overflowing the stage as in
## Play, the box keeping the stage's width.
func _test_narrow_stage() -> void:
	viewport.size = Vector2i(1080, 1920)
	var pair := _stubbed()
	var stub: Node = pair[0]
	var ui: Node = pair[1]
	stub.set_back(true)
	var speaking: Object = _speaking("You came back.", "Mara", _picture(800, 1200))
	speaking.image = _picture(1920, 1080)
	stub.show_line(speaking)
	await _settle(ui)
	var stage := ui.get_node(^"Stage") as Control
	_check("a 1080x1920 viewport makes the stage 607.5 wide (got %s)" % snappedf(stage.size.x, 0.01), absf(stage.size.x - 607.5) <= 0.01)
	var frame := {"Background": Rect2(0, 0, 607.5, 1080), "Portrait": Rect2(-209.25, 54, 1026, 1026),
		"TextBox": Rect2(0, 780, 607.5, 300), "Speaker": MARA, "Line": Rect2(48, 808, 455.5, 34), "Back": Rect2(527.5, 856, 32, 32),
		"Leave": Rect2(527.5, 808, 32, 32)}
	_check_parts(ui, "9:16 speaker", _with(frame, {"Continue": Rect2(527.5, 1020, 32, 32)}))
	var asking: Object = _speaking("So, what now?", "Mara", _picture(800, 1200), ["A.", "B.", "C."])
	asking.image = speaking.image
	stub.show_line(asking)
	await _settle(ui)
	_check_parts(ui, "9:16 options-3", _with(frame, THREE))
	await _free_stubbed(pair)
	viewport.size = Vector2i(1920, 1080)
