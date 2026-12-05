extends SceneTree
## The dialogue templates' base (addons/storyflow/ui/templates/shared/storyflow_template_ui.gd) on a minimal template
## built in code: a Stage holding a Line, option rows it builds for each line, a scroll box, Back and Leave. First the
## shared theme and assets. Then a real component plays the parity story (tests/fixtures/dialogue-log-v1/parity)
## inside a 1920x1080 SubViewport, and input goes in through SubViewport.push_input as a player's would. The scale at
## other window shapes. The line heights of text in the templates' fonts at each scale and in MSDF and fixed size
## copies of them, with no oversampling for an MSDF font. Measuring them reads none of the glyphs the fonts hold (on
## templates of text alone). Back and Leave, the keys and the highlight, the pointer and the wheel and clicks on the
## Stage. Input while the options or the Stage fade in. Keys pressed or the wheel turned with Ctrl, Alt or Meta held.
## Keys read by their label or their place, the keypad's by NumLock. A second initialize and the log's redraws. Leave,
## Back or a restart in the middle of a fade. The focus going back to the game's control when the dialogue ends.
## tests/template_test_stub.gd stands in for the component where a test sets what the story can't give: audio flags, a
## restore nobody announced Back's availability for, a burst of log changes and the template's own tweens. Then rows a
## template keeps from line to line: a press on a kept row while the next line's options fade in and the pointer's
## first motion over a kept row. Then a press dragged off an option, a press dragged onto another option and a
## template without its OptionTemplate or the Text in it.
##
## Run from the repository root:
##   godot --headless --audio-driver Dummy --script res://tests/test_template_base.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const Component = preload("res://addons/storyflow/core/storyflow_component.gd")
const Importer = preload("res://addons/storyflow/editor/storyflow_importer.gd")
const Manager = preload("res://addons/storyflow/core/storyflow_manager.gd")
const Stub = preload("res://tests/template_test_stub.gd")
const SHARED := "res://addons/storyflow/ui/templates/shared/"
const PARITY := "res://tests/fixtures/dialogue-log-v1/parity"

## The parity story's lines, in the walk's order: narration, a speaker, three options, six options, the last line.
const NARRATION := "b9568c11723c4fe883682894e51e5c40"
const SPEAKER := "0dc413f68bdc4bc29f42dbce73719fdd"
const OPTIONS_3 := "3b13255852244761b557e85c684c5198"
const OPTIONS_6 := "82444aa3015e4e529f6e88441314c307"
const LAST := "a39ca5eb08c94383b689b035e2a3eb7e"
## A point of the 1920x1080 stage that holds nothing but the Stage itself.
const EMPTY := Vector2(1500, 300)

var checks := 0
var failures := 0
var manager: Node
var project
var viewport: SubViewport
var template_scene: PackedScene


## The smallest template: the parts the base finds by name, a row per option rebuilt on every line and a scroll
## box to take the wheel. Its Line is set to stop the mouse, as a Control in a scene could be: the base lets it
## through. It records what the base asks of it.
class MinimalTemplate extends "res://addons/storyflow/ui/templates/shared/storyflow_template_ui.gd":
	const DialogueState = preload("res://addons/storyflow/core/storyflow_dialogue_state.gd")
	const SHARED_ASSETS := "res://addons/storyflow/ui/templates/shared/"
	## [how, node id] for each _show_state.
	var shown: Array = []
	## Each index _on_highlight_changed was given.
	var highlights: Array = []
	var log_redraws := 0
	## Keep the rows from line to line while the count of options stays, as a template with fixed slots does.
	var keep_rows := false
	var rows: Array = []
	var line: Label
	var options: VBoxContainer
	var scroll: ScrollContainer

	func _init() -> void:
		theme = load(SHARED_ASSETS + "storyflow_template_theme.tres")
		set_anchors_preset(PRESET_FULL_RECT)
		sharp_fonts.append(load(SHARED_ASSETS + "fonts/Rubik-Regular.ttf"))
		var bold := FontVariation.new()
		bold.base_font = load(SHARED_ASSETS + "fonts/Rubik-Bold.ttf")
		sharp_fonts.append(bold)
		var stage := Control.new()
		stage.name = "Stage"
		add_child(stage)
		line = Label.new()
		line.name = "Line"
		line.mouse_filter = MOUSE_FILTER_STOP
		line.position = Vector2(510, 971)
		line.size = Vector2(900, 47)
		stage.add_child(line)
		options = VBoxContainer.new()
		options.name = "Options"
		options.position = Vector2(680, 640)
		options.size = Vector2(560, 265)
		options.add_theme_constant_override("separation", 5)
		stage.add_child(options)
		scroll = ScrollContainer.new()
		scroll.name = "Log"
		scroll.position = Vector2(24, 24)
		scroll.size = Vector2(400, 200)
		stage.add_child(scroll)
		var entries := VBoxContainer.new()
		scroll.add_child(entries)
		for i in 40:
			var entry := Label.new()
			entry.text = "Entry %d" % i
			entries.add_child(entry)
		stage.add_child(_corner_button("Back", 24.0, false))
		stage.add_child(_corner_button("Leave", 56.0, true))

	## A 32x32 icon button 24 above the Stage's bottom edge, [param inset] in from its left or right edge.
	func _corner_button(button_name: String, inset: float, right: bool) -> Button:
		var button := Button.new()
		button.name = button_name
		button.theme_type_variation = &"TemplateIconButton"
		var edge := 1.0 if right else 0.0
		var left := -inset if right else inset
		button.set_anchor_and_offset(SIDE_RIGHT, edge, left + 32.0)
		button.set_anchor_and_offset(SIDE_LEFT, edge, left)
		button.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -24.0)
		button.set_anchor_and_offset(SIDE_TOP, 1.0, -56.0)
		return button

	func _show_state(state: DialogueState, how: String) -> void:
		shown.append([how, state.node_id])
		line.text = state.text
		if keep_rows and rows.size() == state.options.size():
			for i in rows.size():
				rows[i].text = state.options[i].text
			return
		for row in rows:
			options.remove_child(row)
			row.queue_free()
		rows.clear()
		for i in state.options.size():
			var row := Button.new()
			row.name = "Option%d" % (i + 1)
			row.text = state.options[i].text
			row.custom_minimum_size = Vector2(0, 40)
			options.add_child(row)
			rows.append(row)

	func _option_controls() -> Array:
		return rows

	func _on_highlight_changed(index: int) -> void:
		highlights.append(index)

	func _on_log_changed() -> void:
		log_redraws += 1


## Text alone on a Stage, in the templates' fonts and sizes: Subtitles' and the wheel's Line (Rubik Regular 23), the
## Side Log's and the Visual Novel's rows (Regular with spacing_top -1, 23, hidden as a template's OptionTemplate is),
## the Visual Novel's Line (Regular with spacing_top and spacing_bottom -1, 29, two lines) and its plate (Rubik Bold
## with spacing_top -1, 27), a Side Log entry (a RichTextLabel of two lines, a bold name first), a Side Log reply
## (Regular slanted by a skew, with spacing_top -1, 23) and Subtitles' footer text (a Button, Regular 16).
class TextTemplate extends "res://addons/storyflow/ui/templates/shared/storyflow_template_ui.gd":
	const FONTS := "res://addons/storyflow/ui/templates/shared/fonts/"
	## The texts, in the order [method heights] measures them.
	var texts: Array[Control] = []

	## In [param regular] and [param bold], or Rubik Regular and Bold as the templates ship them. The Button keeps the
	## theme's font.
	func _init(regular: FontFile = null, bold: FontFile = null) -> void:
		regular = regular if regular else load(FONTS + "Rubik-Regular.ttf") as FontFile
		bold = bold if bold else load(FONTS + "Rubik-Bold.ttf") as FontFile
		theme = load("res://addons/storyflow/ui/templates/shared/storyflow_template_theme.tres")
		set_anchors_preset(PRESET_FULL_RECT)
		sharp_fonts.append(regular)
		sharp_fonts.append(bold)
		var stage := Control.new()
		stage.name = "Stage"
		add_child(stage)
		var row_font := _spaced(regular, -1, 0)
		var name_font := _spaced(bold, -1, 0)
		_label(stage, "Mara: So, what now?", regular, 23)
		_label(stage, "1. Tell me what happened.", row_font, 23).visible = false
		_label(stage, "The rain had not stopped\nsince morning.", _spaced(regular, -1, -1), 29)
		_label(stage, "Mara", name_font, 27)
		var entry := RichTextLabel.new()
		entry.fit_content = true
		entry.autowrap_mode = TextServer.AUTOWRAP_OFF
		entry.custom_minimum_size = Vector2(576, 0)
		entry.add_theme_font_override("normal_font", row_font)
		entry.add_theme_font_override("bold_font", name_font)
		entry.add_theme_font_size_override("normal_font_size", 23)
		entry.add_theme_font_size_override("bold_font_size", 23)
		entry.add_theme_constant_override("line_separation", 0)
		entry.push_bold()
		entry.add_text("MARA")
		entry.pop()
		entry.add_text(" You came back.\nI was starting to think you wouldn't.")
		_place(stage, entry)
		var reply := RichTextLabel.new()
		reply.fit_content = true
		reply.autowrap_mode = TextServer.AUTOWRAP_OFF
		reply.custom_minimum_size = Vector2(576, 0)
		var slanted := _spaced(regular, -1, 0)
		slanted.variation_transform = Transform2D(Vector2(1, 0.25), Vector2(0, 1), Vector2.ZERO)
		reply.add_theme_font_override("normal_font", slanted)
		reply.add_theme_font_size_override("normal_font_size", 23)
		reply.add_theme_constant_override("line_separation", 0)
		reply.add_text("Tell me what happened.")
		_place(stage, reply)
		var button := Button.new()
		button.text = "Show replies"
		button.theme_type_variation = &"TemplateIconButton"
		button.add_theme_font_size_override("font_size", 16)
		_place(stage, button)

	## Each text's height in design units: the least a Label or the Button takes, a RichTextLabel's content.
	func heights() -> Array:
		return texts.map(func(text: Control) -> float:
			return float((text as RichTextLabel).get_content_height()) if text is RichTextLabel else text.get_minimum_size().y)

	func _label(stage: Control, text: String, font: Font, font_size: int) -> Label:
		var label := Label.new()
		label.text = text
		label.label_settings = LabelSettings.new()
		label.label_settings.font = font
		label.label_settings.font_size = font_size
		label.label_settings.line_spacing = 0.0
		_place(stage, label)
		return label

	## Puts [param text] on the Stage below the texts before it.
	func _place(stage: Control, text: Control) -> void:
		text.position = Vector2(24, 24 + 100 * texts.size())
		stage.add_child(text)
		texts.append(text)

	static func _spaced(font: FontFile, top: int, bottom: int) -> FontVariation:
		var variation := FontVariation.new()
		variation.base_font = font
		variation.spacing_top = top
		variation.spacing_bottom = bottom
		return variation


## A FontFile that counts the reads of its glyph cache through its storage properties (cache/...), which a duplicate()
## of it makes for every glyph it holds.
class CountingFont extends FontFile:
	var cache_reads := 0

	func _get(property: StringName) -> Variant:
		if String(property).begins_with("cache/"):
			cache_reads += 1
		return null


## A template that lists its options with the base's rows but is built without their hidden OptionTemplate, or with
## one that holds no Label named Text. It notes what the base reports instead of printing it, which fails the run.
class RowlessTemplate extends "res://addons/storyflow/ui/templates/shared/storyflow_template_ui.gd":
	const DialogueState = preload("res://addons/storyflow/core/storyflow_dialogue_state.gd")
	## Each message the base reported.
	var reports: Array = []

	## With [param button], the Stage holds a hidden OptionTemplate with no Label named Text.
	func _init(button: bool) -> void:
		var stage := Control.new()
		stage.name = "Stage"
		add_child(stage)
		if button:
			var template := Button.new()
			template.name = "OptionTemplate"
			template.visible = false
			stage.add_child(template)

	func _show_state(state: DialogueState, _how: String) -> void:
		_show_rows(state.options.map(func(option): return option.text))

	func _report(message: String) -> void:
		reports.append(message)


func _initialize() -> void:
	await process_frame
	manager = Manager.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	project = Importer.new().import_project(PARITY, "user://template_base/parity")
	manager.set_project(project)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	root.add_child(viewport)
	# A game's window hears from the system that the pointer is over it. A SubViewport outside a container never
	# does, and until it does Godot hands a Control under the pointer none of its motions.
	viewport.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	template_scene = _template_scene()
	_test_theme_and_assets()
	await _test_scale()
	await _test_line_heights()
	await _test_msdf_and_fixed_size_fonts()
	await _test_glyph_caches_stay_put()
	await _test_back_and_leave()
	await _test_keys()
	await _test_pointer_and_wheel()
	await _test_clicks()
	await _test_options_fade()
	await _test_modified_keys()
	await _test_digits_by_position()
	await _test_initialize_twice()
	await _test_log_redraws()
	await _test_leave_back_and_restart_mid_fade()
	await _test_focus_hand_back()
	await _test_with_stub()
	await _test_press_on_a_kept_row_mid_fade()
	await _test_first_motion_over_a_kept_row()
	await _test_press_dragged_off_an_option()
	await _test_press_dragged_onto_another_option()
	await _test_missing_option_template()
	root.remove_child(viewport)
	viewport.free()
	await process_frame
	print("Template base: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: %s" % label)


func _template_scene() -> PackedScene:
	var prototype := MinimalTemplate.new()
	var scene := PackedScene.new()
	scene.pack(prototype)
	prototype.free()
	return scene


## Plays the parity story from its start in a new component inside the viewport, the minimal template its UI.
func _start() -> Node:
	var component := Component.new()
	component.trace_enabled = false
	component.dialogue_ui_scene = template_scene
	viewport.add_child(component)
	component.start_dialogue_with_script(project.startup_script)
	return component


func _dispose(component: Node) -> void:
	component.stop_dialogue()
	viewport.remove_child(component)
	component.free()
	await process_frame


func _ui(component: Node) -> Node:
	return component._dialogue_ui_instance


func _node(component: Node) -> String:
	var state = component.get_current_dialogue()
	return state.node_id if state else ""


func _option_texts(component: Node) -> Array:
	return component.get_current_dialogue().options.map(func(option): return option.text)


## The text of the newest reply in the log, the option the last choice took.
func _last_reply(component: Node) -> String:
	var replies: Array = component.get_dialogue_log().filter(func(entry): return entry.kind == "reply")
	return replies.back().text if not replies.is_empty() else ""


## The template told of [param index] last, and the row at that index holds the focus.
func _highlight_is(ui: Node, index: int) -> bool:
	var focus := viewport.gui_get_focus_owner()
	if index < 0:
		return not ui.highlights.is_empty() and ui.highlights.back() == -1 and focus == null
	return not ui.highlights.is_empty() and ui.highlights.back() == index and index < ui.rows.size() and focus == ui.rows[index]


## Waits for the template's fades and deferred redraws to finish.
func _settle(ui: Node) -> void:
	for i in 600:
		await process_frame
		if not is_instance_valid(ui) or ui.is_settled():
			return
	_check("the template settles", false)


## Pushes the press of the key labelled [param keycode], then its release, as [param pressed] and
## [param released] ask. The key sits where [param physical] says, where its label says when that is KEY_NONE,
## and [param modifier] ("ctrl", "alt", "meta" or "shift") is held.
func _key(keycode: Key, pressed := true, released := true, physical := KEY_NONE, modifier := "") -> void:
	for down in [true, false]:
		if (down and not pressed) or (not down and not released):
			continue
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode if physical == KEY_NONE else physical
		event.pressed = down
		if modifier != "":
			event.set(modifier + "_pressed", true)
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


## The rect is inside the viewport, to a hair.
func _inside(rect: Rect2) -> bool:
	return Rect2(Vector2.ZERO, Vector2(viewport.size)).grow(0.01).encloses(rect)


func _test_theme_and_assets() -> void:
	var theme := load(SHARED + "storyflow_template_theme.tres") as Theme
	_check("the shared theme loads", theme != null)
	if theme:
		_check("its default font is Rubik Regular", theme.default_font != null and theme.default_font.resource_path == SHARED + "fonts/Rubik-Regular.ttf")
		_check("its default font size is 20", theme.default_font_size == 20)
		_check("TemplateIconButton is a Button variation", theme.get_type_variation_base(&"TemplateIconButton") == &"Button")
		for style in ["normal", "pressed", "disabled", "focus"]:
			_check("TemplateIconButton's %s style is empty" % style, theme.has_stylebox(style, &"TemplateIconButton") and theme.get_stylebox(style, &"TemplateIconButton") is StyleBoxEmpty)
		var hover := theme.get_stylebox("hover", &"TemplateIconButton") as StyleBoxFlat if theme.has_stylebox("hover", &"TemplateIconButton") else null
		_check("TemplateIconButton's hover is #ffffff1a", hover != null and hover.bg_color.is_equal_approx(Color("#ffffff1a")))
		_check("TemplateIconButton's hover has corner radius 4", hover != null and [hover.corner_radius_top_left, hover.corner_radius_top_right, hover.corner_radius_bottom_right, hover.corner_radius_bottom_left] == [4, 4, 4, 4])
	for image in [["back.png", Vector2(48, 48)], ["continue.png", Vector2(48, 48)], ["keycap-space.png", Vector2(40, 22)], ["keycap-esc.png", Vector2(40, 22)], ["option-icon.png", Vector2(20, 20)], ["leave.png", Vector2(48, 48)]]:
		var texture := load(SHARED + "images/" + image[0]) as Texture2D
		_check("images/%s loads at its size" % image[0], texture != null and texture.get_size() == image[1])
	for font in ["Rubik-Regular.ttf", "Rubik-Bold.ttf"]:
		_check("fonts/%s loads" % font, load(SHARED + "fonts/" + font) is FontFile)
	_check("the fonts' licence ships beside them", FileAccess.file_exists(SHARED + "fonts/Rubik-LICENSE.txt"))


## Review Focus 1: the window changes shape mid-dialogue, and grows.
func _test_scale() -> void:
	var component := _start()
	var ui := _ui(component)
	var stage: Control = ui.get_node("Stage")
	var regular := load(SHARED + "fonts/Rubik-Regular.ttf") as FontFile
	var bold := load(SHARED + "fonts/Rubik-Bold.ttf") as FontFile
	_check("at 1920x1080 the stage is not scaled", stage.scale.is_equal_approx(Vector2.ONE) and stage.size.is_equal_approx(Vector2(1920, 1080)))
	_check("at 1080 a sharp font is drawn at its size", regular != null and is_equal_approx(regular.oversampling, 1.0))
	for shape in [[Vector2i(1280, 720), 2.0 / 3.0, Vector2(1920, 1080)], [Vector2i(1024, 768), 768.0 / 1080.0, Vector2(1440, 1080)], [Vector2i(2560, 1080), 1.0, Vector2(2560, 1080)]]:
		viewport.size = shape[0]
		var at := "at %dx%d" % [shape[0].x, shape[0].y]
		_check(at + " the stage scales at once", is_equal_approx(stage.scale.x, shape[1]) and is_equal_approx(stage.scale.y, shape[1]))
		_check(at + " the stage is %s design units" % shape[2], stage.size.distance_to(shape[2]) < 0.01)
		_check(at + " the stage covers the viewport", stage.get_global_rect().position.is_zero_approx() and stage.get_global_rect().size.distance_to(Vector2(shape[0])) < 0.01)
		if shape[0].y == 720:
			_check("at 720 a sharp font's oversampling is 0.6667", regular != null and absf(regular.oversampling - 2.0 / 3.0) < 0.0001)
			_check("at 720 a FontVariation passes it to its base font", bold != null and absf(bold.oversampling - 2.0 / 3.0) < 0.0001)
		await process_frame
		_check(at + " Back stays inside the viewport", _inside(ui.get_node("Stage/Back").get_global_rect()))
		_check(at + " Leave stays inside the viewport", _inside(ui.get_node("Stage/Leave").get_global_rect()))
	viewport.size = Vector2i(1920, 1080)
	await _dispose(component)


## Godot measures a font at the whole pixel size it draws it, so a sharp font (E18) would take another height in
## design units at each scale: Rubik Regular 23 is 28 tall at 1080p and 30 at 720p. Each text keeps its 1080p height
## at every scale, as in Play, where the Stage is laid out once and scaled; the fonts are still drawn at the size they
## have on screen. A second template in the same fonts, with text in fewer sizes, leaves the first one's heights alone.
func _test_line_heights() -> void:
	var text := TextTemplate.new()
	viewport.add_child(text)
	# No component shows the template, so the base hides it.
	text.visible = true
	var fonts: Array = text.sharp_fonts
	await process_frame
	await process_frame
	var at_1080: Array = text.heights()
	_check("at 1080 the texts are 28, 27, 68, 32, 54, 27 and 19 tall (got %s)" % [at_1080], at_1080 == [28.0, 27.0, 68.0, 32.0, 54.0, 27.0, 19.0])
	for shape in [[Vector2i(1280, 720), 2.0 / 3.0], [Vector2i(2560, 1440), 4.0 / 3.0], [Vector2i(1024, 768), 768.0 / 1080.0]]:
		viewport.size = shape[0]
		await process_frame
		await process_frame
		var at := "at %dx%d" % [shape[0].x, shape[0].y]
		_check(at + " every text is as tall as at 1080 (got %s)" % [text.heights()], text.heights() == at_1080)
		_check(at + " the fonts are drawn at the size they have on screen", fonts.all(func(font: FontFile) -> bool: return absf(font.oversampling - shape[1]) < 0.0001))
	# Another template in the same fonts comes in at 720p with text in one size only.
	viewport.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	var other := TextTemplate.new()
	for gone in other.texts.slice(1):
		gone.free()
	other.texts.resize(1)
	viewport.add_child(other)
	other.visible = true
	await process_frame
	await process_frame
	_check("at 1280x720 another template's text is as tall as at 1080 (got %s)" % [other.heights()], other.heights() == at_1080.slice(0, 1))
	# Every text in the fonts is measured again.
	for font in fonts:
		font.emit_changed()
	await process_frame
	_check("and the first template's texts stay as tall (got %s)" % [text.heights()], text.heights() == at_1080)
	viewport.remove_child(other)
	other.free()
	viewport.size = Vector2i(1920, 1080)
	await process_frame
	await process_frame
	_check("back at 1080 every text is as tall as before (got %s)" % [text.heights()], text.heights() == at_1080)
	_check("and the fonts are drawn at their size", fonts.all(func(font: FontFile) -> bool: return is_equal_approx(font.oversampling, 1.0)))
	viewport.remove_child(text)
	text.free()
	await process_frame


## An MSDF font or a font of fixed size measures every size from one entry in the text server and scales it, so a
## height set for one size would reach every other: the base leaves their heights as Godot gives them. An MSDF font's
## heights never move with the oversampling, so text in Rubik imported as MSDF keeps its 1080p heights at every scale.
## An MSDF font draws sharp at any size, so the base gives it no oversampling, which would only draw its glyphs again.
func _test_msdf_and_fixed_size_fonts() -> void:
	var regular := load(SHARED + "fonts/Rubik-Regular.ttf") as FontFile
	var bold := load(SHARED + "fonts/Rubik-Bold.ttf") as FontFile
	var msdf := TextTemplate.new(_imported(regular, "msdf"), _imported(bold, "msdf"))
	viewport.add_child(msdf)
	# No component shows the template, so the base hides it.
	msdf.visible = true
	await process_frame
	await process_frame
	var at_1080: Array = msdf.heights()
	for shape in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1024, 768)]:
		viewport.size = shape
		await process_frame
		await process_frame
		_check("at %dx%d every text in an MSDF font is as tall as at 1080 (got %s, %s at 1080)" % [shape.x, shape.y, msdf.heights(), at_1080], msdf.heights() == at_1080)
	var oversamplings := msdf.sharp_fonts.map(func(font: FontFile) -> float: return font.oversampling)
	_check("and no MSDF font was given an oversampling (got %s)" % [oversamplings], oversamplings == [0.0, 0.0])
	viewport.remove_child(msdf)
	msdf.free()
	viewport.size = Vector2i(1280, 720)
	var fixed := TextTemplate.new(_imported(regular, "fixed"), _imported(bold, "fixed"))
	viewport.add_child(fixed)
	fixed.visible = true
	await process_frame
	await process_frame
	var got := []
	var own := []
	for i in 2:
		var godot := _imported([regular, bold][i], "fixed")
		godot.oversampling = 2.0 / 3.0
		for size in [16, 23, 27, 29]:
			got.append(fixed.sharp_fonts[i].get_height(size))
			own.append(godot.get_height(size))
	_check("at 1280x720 a font of fixed size keeps the heights Godot gives it (got %s, Godot's %s)" % [got, own], got == own)
	viewport.remove_child(fixed)
	fixed.free()
	viewport.size = Vector2i(1920, 1080)
	await process_frame


## The component makes a template for each dialogue, so each dialogue that starts at a scale other than 1080p measures
## its fonts at oversampling 1 again, while they hold every glyph drawn in them so far. That reads none of those glyphs,
## and the texts keep their 1080p heights.
func _test_glyph_caches_stay_put() -> void:
	var fonts: Array[CountingFont] = []
	for file in ["Rubik-Regular.ttf", "Rubik-Bold.ttf"]:
		var font := CountingFont.new()
		font.data = (load(SHARED + "fonts/" + file) as FontFile).data
		fonts.append(font)
	var earlier := TextTemplate.new(fonts[0], fonts[1])
	viewport.add_child(earlier)
	# No component shows the template, so the base hides it.
	earlier.visible = true
	await process_frame
	await process_frame
	var at_1080: Array = earlier.heights()
	# The earlier dialogue goes on at 720p, where its glyphs are drawn again, and ends.
	viewport.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	viewport.remove_child(earlier)
	earlier.free()
	for font in fonts:
		font.cache_reads = 0
	var text := TextTemplate.new(fonts[0], fonts[1])
	viewport.add_child(text)
	text.visible = true
	await process_frame
	await process_frame
	var reads := fonts.map(func(font: CountingFont) -> int: return font.cache_reads)
	_check("a dialogue that starts at 1280x720 reads none of the glyphs its fonts hold (got %s reads)" % [reads], reads == [0, 0])
	_check("and its texts are as tall as at 1080 (got %s, %s at 1080)" % [text.heights(), at_1080], text.heights() == at_1080)
	viewport.remove_child(text)
	text.free()
	viewport.size = Vector2i(1920, 1080)
	await process_frame


## [param font]'s data set up as a game's import dock could: "msdf", or "fixed" at size 23, scaled to other sizes.
static func _imported(font: FontFile, kind: String) -> FontFile:
	var copy := FontFile.new()
	copy.data = font.data
	if kind == "msdf":
		copy.multichannel_signed_distance_field = true
	else:
		copy.fixed_size = 23
		copy.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	return copy


func _test_back_and_leave() -> void:
	var component := _start()
	var ui := _ui(component)
	var back: Button = ui.get_node("Stage/Back")
	await _settle(ui)
	_check("Back is hidden on the first line", back.modulate.a == 0.0 and back.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_check("hidden Back keeps its space", back.visible and back.size == Vector2(32, 32))
	component.advance_dialogue()
	_check("Back shows after an advance", back.modulate.a == 1.0 and back.mouse_filter == Control.MOUSE_FILTER_STOP)
	await _settle(ui)
	_click(_center(back))
	_check("a click on Back goes back", _node(component) == NARRATION and ui.shown.back() == ["restored", NARRATION])
	await _settle(ui)
	_check("Back hides again on the first line", back.modulate.a == 0.0 and back.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_click(_center(back))
	_check("hidden Back takes no click: the stage does, and the line goes on", _node(component) == SPEAKER)
	_click(_center(ui.get_node("Stage/Leave")))
	_check("Leave ends the dialogue", not component.is_dialogue_active() and ui.is_queued_for_deletion())
	await process_frame
	component.start_dialogue_with_script(project.startup_script)
	_key(KEY_ESCAPE)
	_check("Escape ends the dialogue", not component.is_dialogue_active())
	await _dispose(component)


func _test_keys() -> void:
	var component := _start()
	var ui := _ui(component)
	await _settle(ui)
	_key(KEY_SPACE)
	_check("Space goes on from a line that can", _node(component) == SPEAKER)
	_key(KEY_SPACE)
	_check("Space goes on to the options", _node(component) == OPTIONS_3)
	var three := _option_texts(component)
	_key(KEY_1)
	_key(KEY_DOWN)
	_check("keys do nothing while the options fade in", _node(component) == OPTIONS_3 and ui.highlights.is_empty() and viewport.gui_get_focus_owner() == null)
	await _settle(ui)
	_key(KEY_ENTER)
	_check("Enter with no highlight does nothing", _node(component) == OPTIONS_3)
	_key(KEY_7)
	_check("7 on a line with 3 options does nothing", _node(component) == OPTIONS_3)
	_key(KEY_SPACE, true, false)
	_check("Space does nothing on a line with options", _node(component) == OPTIONS_3)
	_check("a key the dialogue uses is marked handled", viewport.is_input_handled())
	_key(KEY_SPACE, false, true)
	_key(KEY_A, true, false)
	_check("a key it doesn't use is left to the game", not viewport.is_input_handled())
	_key(KEY_A, false, true)
	_key(KEY_DOWN)
	_check("with no highlight Down highlights the first option", _highlight_is(ui, 0))
	_key(KEY_DOWN)
	_check("Down moves the highlight down", _highlight_is(ui, 1))
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_check("Down stops at the last option, no wrap", _highlight_is(ui, 2))
	_key(KEY_UP)
	_check("Up moves the highlight up", _highlight_is(ui, 1))
	_key(KEY_UP)
	_key(KEY_UP)
	_check("Up stops at the first option, no wrap", _highlight_is(ui, 0))
	_key(KEY_1)
	_check("1 chooses the first option", _node(component) == OPTIONS_6 and _last_reply(component) == three[0])
	_check("a new line has no highlight", _highlight_is(ui, -1))
	var six := _option_texts(component)
	await _settle(ui)
	_key(KEY_UP)
	_check("with no highlight Up highlights the last option", _highlight_is(ui, 5))
	_key(KEY_UP)
	_key(KEY_F)
	_check("F chooses the highlighted option", _node(component) == LAST and _last_reply(component) == six[4])
	await _settle(ui)
	component.go_back()
	_check("Back returns to the six options", _node(component) == OPTIONS_6 and ui.shown.back() == ["restored", OPTIONS_6])
	await _settle(ui)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check("Enter chooses the highlighted option of a restored line", _node(component) == LAST and _last_reply(component) == six[1])
	await _settle(ui)
	_key(KEY_SPACE)
	_check("Space goes on from the last line, which ends the dialogue", not component.is_dialogue_active())
	await _dispose(component)


func _test_pointer_and_wheel() -> void:
	var component := _start()
	var ui := _ui(component)
	component.advance_dialogue()
	component.advance_dialogue()
	await _settle(ui)
	_move(_center(ui.rows[1]))
	_check("hover highlights the option under the pointer", _highlight_is(ui, 1))
	_move(EMPTY)
	_check("the highlight hover gave goes when the pointer leaves", _highlight_is(ui, -1))
	_move(_center(ui.rows[0]))
	_check("hover highlights the first option", _highlight_is(ui, 0))
	_key(KEY_DOWN)
	_move(EMPTY)
	_check("a highlight keys moved stays after the pointer leaves", _highlight_is(ui, 1))
	_button(EMPTY, MOUSE_BUTTON_WHEEL_DOWN)
	_check("the mouse wheel moves the highlight down", _highlight_is(ui, 2))
	_button(EMPTY, MOUSE_BUTTON_WHEEL_UP)
	_check("the mouse wheel moves the highlight up", _highlight_is(ui, 1))
	_button(EMPTY, MOUSE_BUTTON_WHEEL_DOWN, true, false, "ctrl")
	_check("Ctrl+wheel down is left to the game: unhandled, the highlight stays", not viewport.is_input_handled() and _highlight_is(ui, 1))
	_button(EMPTY, MOUSE_BUTTON_WHEEL_DOWN, false, true, "ctrl")
	_button(_center(ui.scroll), MOUSE_BUTTON_WHEEL_DOWN)
	_check("a scroll box takes the wheel first", ui.scroll.scroll_vertical > 0 and _highlight_is(ui, 1))
	await _dispose(component)


func _test_clicks() -> void:
	var component := _start()
	var ui := _ui(component)
	await _settle(ui)
	_click(EMPTY)
	_check("a click on empty stage goes on", _node(component) == SPEAKER)
	_click(_center(ui.line))
	_check("a click on the Line goes on", _node(component) == OPTIONS_3)
	_check("the base lets the Line's clicks through to the stage", ui.line.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var three := _option_texts(component)
	await process_frame
	_check("the options still fade in", not ui.is_settled())
	_click(_center(ui.rows[0]))
	_check("a click on an option while the options fade does nothing", _node(component) == OPTIONS_3)
	_click(EMPTY)
	_check("a click on the stage does nothing on a line with options", _node(component) == OPTIONS_3)
	await _settle(ui)
	_click(_center(ui.rows[2]))
	_check("a click on an option chooses it", _node(component) == OPTIONS_6 and _last_reply(component) == three[2])
	await _dispose(component)


## Ruling 3, while a line's options fade in: the keys, the wheel and a row taking the focus leave the options
## and the highlight alone, though hover still moves the highlight. Back, Escape and Leave still act. The Stage's
## own fade-in at a dialogue's start holds the options the same way, while a line without options still goes on.
func _test_options_fade() -> void:
	var component := _start()
	var ui := _ui(component)
	await _settle(ui)
	component.advance_dialogue()
	component.advance_dialogue()
	await process_frame
	_check("the options line's options fade in", _node(component) == OPTIONS_3 and ui.options.modulate.a < 1.0)
	_move(_center(ui.rows[1]))
	_check("hover highlights an option while the options fade in", _highlight_is(ui, 1))
	# The second way of each pair goes twice, so a move the fade let through is never undone by the next one.
	_key(KEY_UP)
	_check("Up does nothing while the options fade in", _highlight_is(ui, 1))
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_check("Down does nothing while the options fade in", _highlight_is(ui, 1))
	_button(_center(ui.rows[1]), MOUSE_BUTTON_WHEEL_DOWN)
	_check("the mouse wheel down does nothing while the options fade in", _highlight_is(ui, 1))
	_button(_center(ui.rows[1]), MOUSE_BUTTON_WHEEL_UP)
	_button(_center(ui.rows[1]), MOUSE_BUTTON_WHEEL_UP)
	_check("the mouse wheel up does nothing while the options fade in", _highlight_is(ui, 1))
	_key(KEY_ENTER)
	_check("Enter does nothing while the options fade in", _node(component) == OPTIONS_3)
	_key(KEY_F)
	_check("F does nothing while the options fade in", _node(component) == OPTIONS_3)
	_key(KEY_TAB)
	_check("a row taking the focus while the options fade in leaves the highlight where it was", _highlight_is(ui, 1))
	_check("all of that while the options still fade in", ui.options.modulate.a < 1.0)
	_click(_center(ui.get_node("Stage/Back")))
	_check("Back goes back while the options fade in", _node(component) == SPEAKER and ui.shown.back() == ["restored", SPEAKER])
	await _settle(ui)
	component.advance_dialogue()
	_check("the options fade in again", _node(component) == OPTIONS_3 and ui.options.modulate.a < 1.0)
	_key(KEY_ESCAPE)
	_check("Escape ends the dialogue while the options fade in", not component.is_dialogue_active())
	await process_frame
	component.start_dialogue_with_script(project.startup_script)
	ui = _ui(component)
	component.advance_dialogue()
	component.advance_dialogue()
	await process_frame
	_check("the next dialogue's options fade in", _node(component) == OPTIONS_3 and ui.options.modulate.a < 1.0)
	_click(_center(ui.get_node("Stage/Leave")))
	_check("Leave ends the dialogue while the options fade in", not component.is_dialogue_active())
	await _dispose(component)
	# A Stage kept clear for a minute at the start still fades in after the options have.
	var slow := MinimalTemplate.new()
	slow.fade_in_delay = 60.0
	var slow_scene := PackedScene.new()
	slow_scene.pack(slow)
	slow.free()
	component = Component.new()
	component.trace_enabled = false
	component.dialogue_ui_scene = slow_scene
	viewport.add_child(component)
	component.start_dialogue_with_script(project.startup_script)
	ui = _ui(component)
	var stage: Control = ui.get_node("Stage")
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	_check("Space goes on while the Stage fades in", _node(component) == OPTIONS_3 and stage.modulate.a == 0.0)
	for i in 600:
		await process_frame
		if not ui._fading(ui.options):
			break
	_check("the options have faded in while the Stage still fades in", ui.options.modulate.a == 1.0 and ui._fading(stage))
	_key(KEY_1)
	_key(KEY_DOWN)
	_button(EMPTY, MOUSE_BUTTON_WHEEL_DOWN)
	_check("1, Down and the mouse wheel do nothing while the Stage fades in",
		_node(component) == OPTIONS_3 and ui.highlights.is_empty() and viewport.gui_get_focus_owner() == null)
	_move(_center(ui.rows[1]))
	_check("hover highlights an option while the Stage fades in", _highlight_is(ui, 1))
	_key(KEY_ENTER)
	_key(KEY_F)
	_click(_center(ui.rows[1]))
	_check("Enter, F and a click on an option do nothing while the Stage fades in", _node(component) == OPTIONS_3)
	_key(KEY_TAB)
	_check("a row taking the focus while the Stage fades in leaves the highlight where it was", _highlight_is(ui, 1))
	ui._finish_fade(stage)
	_key(KEY_2)
	_check("once the Stage is in, the keys choose", _node(component) == OPTIONS_6)
	await _dispose(component)


## Ruling K4: a key pressed with Ctrl, Alt or Meta held is the game's, a key the dialogue uses too. Shift is no
## command modifier.
func _test_modified_keys() -> void:
	var component := _start()
	var ui := _ui(component)
	component.advance_dialogue()
	component.advance_dialogue()
	await _settle(ui)
	_key(KEY_DOWN)
	_check("Down highlights the first option", _highlight_is(ui, 0))
	for held in [[KEY_1, "ctrl"], [KEY_ENTER, "alt"], [KEY_F, "ctrl"]]:
		var label := "%s+%s" % [String(held[1]).capitalize(), OS.get_keycode_string(held[0])]
		_key(held[0], true, false, KEY_NONE, held[1])
		_check(label + " is left to the game", not viewport.is_input_handled())
		_key(held[0], false, true, KEY_NONE, held[1])
		_check(label + " neither chooses nor moves the highlight", _node(component) == OPTIONS_3 and _highlight_is(ui, 0))
	_key(KEY_DOWN, true, true, KEY_NONE, "shift")
	_check("Shift is no command modifier: Shift+Down moves the highlight", _highlight_is(ui, 1))
	await _dispose(component)


## Ruling K5: a key labelled as a key the dialogue uses goes by its label, and so does every key of the keypad. Its
## digits choose only with NumLock on; with NumLock off its 2 and 8 (labelled Down and Up) move the highlight and its
## other keys (labelled Left, Home and so on) are the game's. Any other key is read as a digit by its place on the
## top row, so a layout whose top row gives & and other symbols unshifted (AZERTY) chooses too.
func _test_digits_by_position() -> void:
	var component := _start()
	var ui := _ui(component)
	component.advance_dialogue()
	component.advance_dialogue()
	await _settle(ui)
	var three := _option_texts(component)
	_key(KEY_AMPERSAND, true, true, KEY_1)
	_check("the top row's first key chooses the first option whatever its label", _node(component) == OPTIONS_6 and _last_reply(component) == three[0])
	var six := _option_texts(component)
	await _settle(ui)
	_key(KEY_DOWN)
	_key(KEY_U, true, true, KEY_F)
	_check("a key in F's place labelled otherwise does nothing", _node(component) == OPTIONS_6 and _highlight_is(ui, 0))
	_key(KEY_DOWN, true, true, KEY_KP_2)
	_check("keypad 2 with NumLock off, labelled Down, moves the highlight and chooses nothing", _node(component) == OPTIONS_6 and _highlight_is(ui, 1))
	_key(KEY_UP, true, true, KEY_KP_8)
	_check("keypad 8 with NumLock off, labelled Up, moves the highlight up", _node(component) == OPTIONS_6 and _highlight_is(ui, 0))
	_key(KEY_LEFT, true, false, KEY_KP_4)
	_check("keypad 4 with NumLock off, labelled Left, is left to the game", not viewport.is_input_handled())
	_key(KEY_LEFT, false, true, KEY_KP_4)
	_check("and neither chooses nor moves the highlight", _node(component) == OPTIONS_6 and _highlight_is(ui, 0))
	_key(KEY_KP_4, true, true, KEY_KP_4)
	_check("keypad 4 with NumLock on chooses the fourth option", _node(component) == LAST and _last_reply(component) == six[3])
	await _settle(ui)
	component.go_back()
	await _settle(ui)
	_key(KEY_APOSTROPHE, true, true, KEY_4)
	_check("the top row's 4, labelled ' as on AZERTY, chooses the fourth option", _node(component) == LAST and _last_reply(component) == six[3])
	await _dispose(component)


func _test_initialize_twice() -> void:
	var component := _start()
	var ui := _ui(component)
	ui.initialize_with_component(component)
	_check("initialize in the frame fade leaves nothing half faded", ui.get_node("Stage").modulate.a == 1.0 and ui.line.modulate.a == 1.0)
	ui.initialize_with_component(component)
	_check("initialize again redraws the line on screen as an update", ui.shown.back() == ["update", NARRATION])
	for signal_name in ["dialogue_started", "dialogue_updated", "dialogue_ended", "dialogue_restored", "rollback_availability_changed", "dialogue_log_changed"]:
		var connections: Array = component.get_signal_connection_list(signal_name).filter(func(connection): return connection.callable.get_object() == ui)
		_check("initialize twice connects %s once" % signal_name, connections.size() == 1)
	var before: int = ui.shown.size()
	component.advance_dialogue()
	_check("one redraw per dialogue_updated", ui.shown.size() == before + 1 and ui.shown.back() == ["new", SPEAKER])
	await _dispose(component)


func _test_log_redraws() -> void:
	var component := _start()
	var ui := _ui(component)
	_check("the log redraw waits for the end of the frame", ui.log_redraws == 0 and not ui.is_settled())
	await process_frame
	_check("one log redraw for the start", ui.log_redraws == 1)
	component.advance_dialogue()
	component.advance_dialogue()
	await process_frame
	_check("one log redraw for two lines in one frame", ui.log_redraws == 2)
	await _dispose(component)


## Review Focus 4: no tween touches a freed node and an old UI never acts on the new session. The runner fails
## the run on any SCRIPT ERROR or ERROR line.
func _test_leave_back_and_restart_mid_fade() -> void:
	var component := _start()
	var first := _ui(component)
	_check("the frame starts transparent", first.get_node("Stage").modulate.a == 0.0)
	await process_frame
	_check("and stays so for the delay", first.get_node("Stage").modulate.a == 0.0)
	_click(_center(first.get_node("Stage/Leave")))
	_check("Leave during the frame fade ends the dialogue", not component.is_dialogue_active())
	component.start_dialogue_with_script(project.startup_script)
	var second := _ui(component)
	_check("the UI Leave ended takes nothing of the next dialogue", first.shown == [["new", NARRATION]])
	_check("the next dialogue's UI shows its line", second.shown == [["new", NARRATION]])
	await _settle(second)
	_check("the next dialogue's frame fades in", second.get_node("Stage").modulate.a == 1.0 and not is_instance_valid(first))
	component.advance_dialogue()
	_check("the line fades in", second.line.modulate.a < 1.0)
	_click(_center(second.get_node("Stage/Back")))
	_check("Back during the line fade goes back", _node(component) == NARRATION and second.shown.back() == ["restored", NARRATION])
	await _settle(second)
	_check("the restored line ends fully shown", second.line.modulate.a == 1.0)
	component.start_dialogue_with_script(project.startup_script)
	var older := _ui(component)
	component.start_dialogue_with_script(project.startup_script)
	var newest := _ui(component)
	_check("two starts in one frame: the first UI takes only its own start", older.shown == [["new", NARRATION]])
	_check("two starts in one frame: the newest UI shows the line", newest.shown == [["new", NARRATION]])
	_key(KEY_SPACE)
	_check("with both UIs alive one Space goes on once", _node(component) == SPEAKER)
	await _settle(newest)
	_check("the replaced UIs are freed", not is_instance_valid(older) and not is_instance_valid(second))
	await _dispose(component)


## The template takes the focus for the highlight and gives it back. A control the game focused before the dialogue
## started has the focus again once the dialogue ends, by Leave and by the story's end, as the component frees the
## template. So has one when a template the game holds ends and hides, and freeing that template later moves the focus
## no more. A control the game focused during the dialogue keeps the focus.
func _test_focus_hand_back() -> void:
	var game := Button.new()
	game.text = "Talk"
	game.position = Vector2(1600, 300)
	viewport.add_child(game)
	var other := Button.new()
	other.text = "Map"
	other.position = Vector2(1600, 400)
	viewport.add_child(other)
	game.grab_focus()
	var component := _start()
	var ui := _ui(component)
	await _settle(ui)
	_check("the dialogue starts with the focus where the game put it", viewport.gui_get_focus_owner() == game)
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	await _settle(ui)
	_key(KEY_DOWN)
	_check("the highlight takes the focus", _highlight_is(ui, 0))
	_click(_center(ui.get_node("Stage/Leave")))
	await process_frame
	_check("ended by Leave, the template is freed and the control the game focused before the start has the focus again",
		not is_instance_valid(ui) and viewport.gui_get_focus_owner() == game)
	component.start_dialogue_with_script(project.startup_script)
	ui = _ui(component)
	await _settle(ui)
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	await _settle(ui)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _settle(ui)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _settle(ui)
	_key(KEY_SPACE)
	_check("the last line goes on to the story's end", not component.is_dialogue_active())
	await process_frame
	_check("ended by the story's end, the control the game focused before the start has the focus again",
		not is_instance_valid(ui) and viewport.gui_get_focus_owner() == game)
	component.start_dialogue_with_script(project.startup_script)
	ui = _ui(component)
	await _settle(ui)
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	await _settle(ui)
	_key(KEY_DOWN)
	other.grab_focus()
	_key(KEY_ESCAPE)
	await process_frame
	_check("a control the game focused during the dialogue keeps the focus as the dialogue ends",
		not is_instance_valid(ui) and viewport.gui_get_focus_owner() == other)
	await _dispose(component)
	var stub: Node = Stub.new()
	viewport.add_child(stub)
	var held := template_scene.instantiate()
	held.initialize_with_component(stub)
	viewport.add_child(held)
	game.grab_focus()
	stub.start()
	stub.show_line(Stub.line("Pick one.", ["A.", "B."]))
	await _settle(held)
	_key(KEY_DOWN)
	_check("on a template the game holds the highlight takes the focus", _highlight_is(held, 0))
	stub.stop_dialogue()
	_check("its dialogue's end hides it and gives the focus back to the control the game focused before the start",
		not held.visible and viewport.gui_get_focus_owner() == game)
	viewport.gui_release_focus()
	viewport.remove_child(held)
	held.free()
	_check("freed later, with the focus on nothing, it gives the focus to no control", viewport.gui_get_focus_owner() == null)
	for node in [stub, game, other]:
		viewport.remove_child(node)
		node.free()


func _test_with_stub() -> void:
	var stub: Node = Stub.new()
	viewport.add_child(stub)
	var ui := template_scene.instantiate()
	ui.initialize_with_component(stub)
	viewport.add_child(ui)
	stub.start()
	var said: Object = Stub.line("A line.")
	stub.show_line(said)
	_check("a new line shows as new", ui.shown.back() == ["new", "A line."])
	_check("a line with no options that can advance can advance now", ui.can_advance_now())
	said.can_advance = false
	_check("not when nothing leads on", not ui.can_advance_now())
	said.can_advance = true
	said.audio_advance_on_end = true
	_check("not while its voice must play to the end", not ui.can_advance_now())
	said.audio_allow_skip = true
	_check("but when the voice may be skipped", ui.can_advance_now())
	stub.refresh()
	_check("the same line again shows as an update", ui.shown.back() == ["update", "A line."])
	ui.advance()
	_check("advance goes on", stub.calls == [["advance"]])
	stub.show_line(Stub.line("A choice.", ["Yes.", "No."]))
	_check("a line with options can't advance now", not ui.can_advance_now())
	await _settle(ui)
	ui.advance()
	_check("advance asks nothing of a line with options", stub.calls.size() == 1)
	ui.choose(1)
	_check("choose asks for the option's id", stub.calls.back() == ["choose", "option-2"])
	ui.choose(2)
	_check("choose ignores an index past the options", stub.calls.size() == 2)
	stub.back_available = true
	stub.restore(Stub.line("Before."))
	_check("a restored line shows as restored", ui.shown.back() == ["restored", "Before."])
	var back: Button = ui.get_node("Stage/Back")
	_check("after a restore Back waits for the end of the frame", back.modulate.a == 0.0 and not ui.is_settled())
	await process_frame
	_check("then Back follows the restored line's availability", back.modulate.a == 1.0 and back.mouse_filter == Control.MOUSE_FILTER_STOP)
	ui.back()
	_check("back asks the component to go back", stub.calls.back() == ["back"])
	await _settle(ui)
	var redraws: int = ui.log_redraws
	for i in 3:
		stub.set_log([{"seq": i + 1, "kind": "reply", "text": "Reply %d." % i}])
	_check("a burst of log changes waits for the end of the frame", ui.log_redraws == redraws and not ui.is_settled())
	await process_frame
	_check("then redraws the log once", ui.log_redraws == redraws + 1 and ui.is_settled())
	var tween: Tween = ui.fade(ui.line, 0.5, 0.0)
	_check("fade with no duration sets the alpha at once", tween == null and is_equal_approx(ui.line.modulate.a, 0.5))
	ui.line.modulate.a = 0.0
	tween = ui.fade(ui.line, 1.0, 0.4, 0.1)
	_check("fade runs a tween", tween != null and not ui.is_settled())
	if tween:
		tween.custom_step(0.1)
		_check("fade waits for its delay", is_zero_approx(ui.line.modulate.a))
		tween.custom_step(0.2)
		_check("fade is a quadratic ease-out: 0.75 at half time", absf(ui.line.modulate.a - 0.75) < 0.001)
		tween.custom_step(0.2)
		_check("fade ends at its target", is_equal_approx(ui.line.modulate.a, 1.0))
	var own: Tween = ui.create_tween()
	own.tween_property(ui.line, "modulate:a", 0.5, 0.4)
	_check("register_tween gives the tween back", ui.register_tween(own) == own)
	_check("a tween the template registered keeps it unsettled", not ui.is_settled())
	own.custom_step(0.2)
	_check("until the tween ends", not ui.is_settled())
	own.custom_step(0.2)
	_check("then the template is settled", ui.is_settled())
	var cut: Tween = ui.register_tween(ui.create_tween())
	cut.tween_interval(10.0)
	ui.initialize_with_component(stub)
	_check("handing the template its component again kills the tweens it registered", not cut.is_running())
	await process_frame
	var ended: Tween = ui.register_tween(ui.create_tween())
	ended.tween_interval(10.0)
	ui.leave()
	_check("leave stops the dialogue", stub.calls.back() == ["stop"])
	_check("the dialogue's end kills the tweens the template registered", not ended.is_running() and ui.is_settled())
	_check("a template its host keeps hides when the dialogue ends", not ui.visible)
	viewport.remove_child(ui)
	ui.free()
	viewport.remove_child(stub)
	stub.free()


## Ruling 3 on a template that keeps its rows from line to line, as one with fixed slots does. The pointer still
## rests on a row of the last line, so a press there while the next line's options fade in reaches the row with
## no hover first and takes the focus. The highlight stays as it was.
func _test_press_on_a_kept_row_mid_fade() -> void:
	var stub: Node = Stub.new()
	viewport.add_child(stub)
	var ui := template_scene.instantiate()
	ui.keep_rows = true
	ui.initialize_with_component(stub)
	viewport.add_child(ui)
	stub.start()
	stub.show_line(Stub.line("Pick one.", ["A.", "B.", "C."]))
	await _settle(ui)
	_move(_center(ui.rows[1]))
	_check("hover highlights the row under the pointer", _highlight_is(ui, 1))
	stub.show_line(Stub.line("Pick again.", ["D.", "E.", "F."]))
	_check("the next line keeps the rows, fades them in and has no highlight", ui.rows[1].text == "E." and ui.options.modulate.a < 1.0 and _highlight_is(ui, -1))
	_button(_center(ui.rows[1]), MOUSE_BUTTON_LEFT)
	_check("a press on an option while the options fade in leaves the highlight as it was", _highlight_is(ui, -1))
	_check("and chooses nothing", stub.calls.is_empty())
	await _settle(ui)
	_button(_center(ui.rows[1]), MOUSE_BUTTON_LEFT)
	_check("once the options have faded in a press chooses", stub.calls == [["choose", "option-2"]])
	viewport.remove_child(ui)
	ui.free()
	viewport.remove_child(stub)
	stub.free()


## A row a template keeps from line to line stays under the still pointer as the next line shows, so Godot sends it no
## mouse_entered. The new line has no highlight and Enter chooses nothing until the pointer moves. Its first motion
## over the row highlights it, as entering does; a later motion over the same row leaves a highlight the keys moved.
func _test_first_motion_over_a_kept_row() -> void:
	var stub: Node = Stub.new()
	viewport.add_child(stub)
	var ui := template_scene.instantiate()
	ui.keep_rows = true
	ui.initialize_with_component(stub)
	viewport.add_child(ui)
	stub.start()
	stub.show_line(Stub.line("Pick one.", ["A.", "B.", "C."]))
	await _settle(ui)
	_move(_center(ui.rows[1]))
	_check("hover highlights the row under the pointer", _highlight_is(ui, 1))
	stub.show_line(Stub.line("Pick again.", ["D.", "E.", "F."]))
	await _settle(ui)
	_check("the next line keeps the row under the still pointer and has no highlight", ui.rows[1].text == "E." and _highlight_is(ui, -1))
	_key(KEY_ENTER)
	_check("so Enter chooses nothing", stub.calls.is_empty())
	_move(_center(ui.rows[1]) + Vector2(3, 1))
	_check("the pointer's first motion over the kept row highlights it, as entering does", _highlight_is(ui, 1))
	_key(KEY_DOWN)
	_move(_center(ui.rows[1]) + Vector2(6, 2))
	_check("a later motion over it leaves the highlight the keys moved", _highlight_is(ui, 2))
	_key(KEY_ENTER)
	_check("and Enter chooses the highlighted option", stub.calls == [["choose", "option-3"]])
	viewport.remove_child(ui)
	ui.free()
	viewport.remove_child(stub)
	stub.free()


## While the button is held Godot sends every motion to the pressed row, even once the pointer has left it. A press
## dragged off its option still loses the highlight hover gave as the pointer leaves, its release away from the row
## chooses nothing and Enter after it chooses nothing.
func _test_press_dragged_off_an_option() -> void:
	var stub: Node = Stub.new()
	viewport.add_child(stub)
	var ui := template_scene.instantiate()
	ui.initialize_with_component(stub)
	viewport.add_child(ui)
	stub.start()
	stub.show_line(Stub.line("Pick one.", ["A.", "B.", "C."]))
	await _settle(ui)
	_move(_center(ui.rows[1]))
	_button(_center(ui.rows[1]), MOUSE_BUTTON_LEFT, true, false)
	_check("a press on the hovered row keeps it highlighted", _highlight_is(ui, 1))
	_drag(EMPTY)
	_check("dragged off it with the button held, the press leaves nothing highlighted", _highlight_is(ui, -1))
	_drag(EMPTY + Vector2(6, 3))
	_check("and so does the next held motion away from it", _highlight_is(ui, -1))
	_button(EMPTY + Vector2(6, 3), MOUSE_BUTTON_LEFT, false, true)
	_move(EMPTY + Vector2(12, 6))
	_check("let go away from the row, the press chooses nothing and nothing is highlighted", stub.calls.is_empty() and _highlight_is(ui, -1))
	_key(KEY_ENTER)
	_check("so Enter chooses nothing", stub.calls.is_empty())
	viewport.remove_child(ui)
	ui.free()
	viewport.remove_child(stub)
	stub.free()


## A press dragged from one option onto another highlights the one under the pointer, as hover does, though Godot
## sends the held motions to the pressed row. Its release there chooses nothing, and Enter then chooses the option
## under the pointer.
func _test_press_dragged_onto_another_option() -> void:
	var stub: Node = Stub.new()
	viewport.add_child(stub)
	var ui := template_scene.instantiate()
	ui.initialize_with_component(stub)
	viewport.add_child(ui)
	stub.start()
	stub.show_line(Stub.line("Pick one.", ["A.", "B.", "C."]))
	await _settle(ui)
	_move(_center(ui.rows[0]))
	_button(_center(ui.rows[0]), MOUSE_BUTTON_LEFT, true, false)
	_drag(_center(ui.rows[2]))
	_check("a press dragged onto another row highlights the row under the pointer", _highlight_is(ui, 2))
	_drag(_center(ui.rows[2]) + Vector2(5, 2))
	_check("and keeps it there as the held pointer moves over it", _highlight_is(ui, 2))
	_button(_center(ui.rows[2]) + Vector2(5, 2), MOUSE_BUTTON_LEFT, false, true)
	_check("let go there, the press chooses nothing", stub.calls.is_empty() and _highlight_is(ui, 2))
	_key(KEY_ENTER)
	_check("and Enter chooses the option under the pointer", stub.calls == [["choose", "option-3"]])
	viewport.remove_child(ui)
	ui.free()
	viewport.remove_child(stub)
	stub.free()


## A template that lists its options with the base's rows but lacks the hidden Button named OptionTemplate, or its
## Label named Text, gets one error naming both and no rows, line after line, instead of errors on null.
func _test_missing_option_template() -> void:
	for button in [false, true]:
		var what := "an OptionTemplate holding no Label named Text" if button else "no OptionTemplate"
		var stub: Node = Stub.new()
		viewport.add_child(stub)
		var ui := RowlessTemplate.new(button)
		ui.initialize_with_component(stub)
		viewport.add_child(ui)
		stub.start()
		stub.show_line(Stub.line("A choice.", ["Yes.", "No."]))
		stub.show_line(Stub.line("Another.", ["Maybe."]))
		_check("with %s the base reports it once, naming the OptionTemplate and its Text (got %s)" % [what, ui.reports],
			ui.reports.size() == 1 and "OptionTemplate" in ui.reports[0] and "Text" in ui.reports[0])
		_check("with %s the template shows no rows" % what, ui._rows.is_empty())
		for node in [ui, stub]:
			viewport.remove_child(node)
			node.free()
		await process_frame
