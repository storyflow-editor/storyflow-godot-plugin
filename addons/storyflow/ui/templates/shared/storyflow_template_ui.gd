class_name StoryFlowTemplateUI
extends Control
## The base of the dialogue UI templates StoryFlow Editor's Library ships (Subtitles, Dialogue Wheel,
## Side Log, Visual Novel): what every template does the same way, so a template's script only fills
## its parts. A template's scene root extends this script by path and holds a Control named Stage with
## the parts, named as StoryFlow Editor's parity contract (tests/ui-parity/parity-contract.json) names them.
##
## [b]Scale.[/b] The Stage is laid out in design units, [member reference_height] tall and as wide as
## the viewport's shape makes it. The base owns its anchors, position, size and scale: it sizes it to
## the viewport's size over s and scales it by s, viewport height / [member reference_height], when
## ready and whenever the viewport's size changes. Each font in [member sharp_fonts] is then drawn at
## the size it has on screen, while the lines of text in the fonts and sizes on the Stage, when the scale
## changes, keep the height they have at oversampling 1, one pixel to a design unit, so the layout in
## design units is the same at every scale. A hidden Label, Button or RichTextLabel counts, so a template
## keeps the texts it copies under the Stage. Text in an MSDF font or a font of fixed size takes the
## heights Godot gives it instead.
##
## [b]Back and Leave.[/b] Buttons named Back and Leave, anywhere under the Stage. Back goes back a line
## and is hidden, keeping its space, while there is none to go back to. Leave and Escape end the dialogue.
##
## [b]The highlight.[/b] No option is highlighted until the player hovers one or uses the keys, a gamepad or
## the mouse wheel. The highlight is keyboard focus on the option's row. Hover moves it, and a highlight hover
## gave goes when the pointer leaves. A row a new line shows under a still pointer, such as a row a template
## keeps from line to line, is not hovered until the pointer moves: its first motion over the row highlights
## it, as entering does. Godot can count such a row as hovered with no highlight, so a template shows the
## highlight from [method _on_highlight_changed] alone, never from a row's own hover or press look. At a dialogue's
## start a control outside the template that holds the focus lets it go, so the pad never presses it. When the
## dialogue ends or the template is freed, the control that had the focus as the dialogue started takes it
## back, if it is still in the tree and visible and the focus is now on one of the template's controls or on
## nothing. A control the game focused during the dialogue keeps it. While a dialogue runs, keys are read in
## _input and marked handled:
## 1 to 9 choose, Up and Down move the highlight (with none, Down takes the first option and Up the last;
## neither wraps), F chooses the highlighted option, Enter chooses it too or with none does what Space does,
## Space goes on from a line that can and Escape leaves. A key labelled Up, Down, Enter, F, Space or Escape
## goes by its label, and so does every key of the keypad: its digits choose only while NumLock is on, and
## with NumLock off its 8, 2 and Enter act as Up, Down and Enter while its other keys are left to the game.
## Any other key is read as a digit by its place on the top row, so the digits work on any layout. A key
## pressed or the wheel turned with Ctrl, Alt or Meta held is left to the game, unhandled; Shift changes
## nothing. A gamepad goes by the InputMap,
## where Godot's default puts the D-pad and the left stick on ui_up and ui_down. While ui_accept holds no pad
## button, as by default, the pad's A (its south button) is ui_accept too; a game that maps a pad button there
## gets that button alone. While a dialogue runs its pad events are read in _input too: ui_up and ui_down
## move the highlight as Up and Down do, and ui_accept chooses the highlighted option or, with none, goes on
## from a line that can. Each is marked handled. A button acts on its press and an analog axis once each time
## it crosses the action's deadzone, a stick held past it as the dialogue starts only once it crosses again; a
## release never acts. ui_accept is ignored and left unhandled in the process frame the dialogue started in, as it
## may be the press that started it. Every other pad input, ui_cancel, ui_left and ui_right too, is left to the
## game. The wheel moves the highlight in _unhandled_input, so a scroll container takes it first. A template that
## overrides _input or _unhandled_input calls super.
##
## [b]Clicks.[/b] A click on the Stage that lands on no button goes on from a line that can
## ([method can_advance_now]). So that clicks reach the Stage, every Control under it that is not a
## button, an option row or a scroll container ignores the mouse.
##
## [b]Fades.[/b] At each dialogue start the Stage stays clear for [member fade_in_delay], then fades in
## linearly over [member fade_in_duration]. Each new or restored line fades the Line in over
## [member line_fade] and the options group, the Stage's Options or else its Wheel, over
## [member options_fade]. While the Stage or the options fade in, the keys, the pad, the wheel and clicks leave
## the options alone and a row taking the focus leaves the highlight where it was; hover still moves it.
## Escape, Leave and Back still act, and a line without options still goes on. An update of the line on
## screen never fades again, and neither do options a template holds ([method _options_held]).
##
## [b]Hooks.[/b] A template overrides [method _show_state] and [method _on_log_changed]. By default its
## options are [member _rows] and the highlighted row wears its hover look. A template whose options are
## other controls, or that shows the highlight otherwise, overrides [method _option_controls] or
## [method _on_highlight_changed] too, calling super where it adds to the default. It acts through
## [method choose], [method advance], [method leave], [method back], [method highlight] and [method fade],
## and passes each tween of its own to [method register_tween], so that [method is_settled] waits for it.
## It types a state with the inherited [code]StoryFlowDialogueState[/code]. The base sets itself up on
## NOTIFICATION_READY, after the template's own _ready, which need not call super.
##
## [b]Option rows.[/b] A template that lists its options as buttons makes them with [method _show_rows]:
## copies of the hidden Button named OptionTemplate under the Stage, added beside it and named Option1,
## Option2 and so on. Each shows its text in its Label named Text and is as tall as that text needs once
## wrapped, never shorter than the OptionTemplate. The rows exist only after the base's set-up, so not in
## a template's _ready. Without the OptionTemplate or its Text, [method _show_rows] makes no rows and
## reports it once. The rows are [member _rows], Option1 first, which [method _option_controls] gives
## unless the template overrides it. [method _on_highlight_changed] dresses each row with [method _dress],
## which gives the highlighted row the OptionTemplate's hover look and the others its normal one; a
## template whose rows look otherwise overrides [method _dress]. [method _collapse] collapses white space
## in a text and [method _subtitle] gives a line as one text, both as StoryFlow Editor does.

# Preloaded by path so parsing never depends on the global class name cache,
# which can be stale or mid-rewrite when the game launches (godotengine/godot#75388).
const StoryFlowDialogueState = preload("res://addons/storyflow/core/storyflow_dialogue_state.gd")

## The keys the dialogue uses besides the digits, by their label. A key with one of these labels is never
## read as a digit. Marked handled while a dialogue runs, unless Ctrl, Alt or Meta is held.
const DIALOGUE_KEYS := [KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER, KEY_F, KEY_SPACE, KEY_ESCAPE]
## The InputMap actions the dialogue reads from a gamepad. Every other pad input is the game's.
const PAD_ACTIONS := [&"ui_accept", &"ui_up", &"ui_down"]
## The meta of an option row the base has bound, so a row a template keeps from line to line is bound once.
const BOUND_ROW := &"storyflow_template_option"

## Seconds the Stage stays clear at a dialogue's start before it fades in.
@export var fade_in_delay := 0.22
## Seconds the Stage takes to fade in, linearly, at a dialogue's start.
@export var fade_in_duration := 0.22
## Seconds a new or restored line takes to fade in.
@export var line_fade := 0.12
## Seconds the options take to fade in, as one group. The keys, the pad, the wheel and clicks on them wait for it;
## 0 shows them at once.
@export var options_fade := 0.18
## The Stage's height in design units: the Stage is scaled by viewport height / this.
@export var reference_height := 1080.0
## Fonts drawn at the size they have on screen. Each but an MSDF font, which draws sharp at any size, gets
## the Stage's scale times the viewport's final scale as its oversampling whenever that changes; a
## FontVariation passes it to its base font. The Stage's text in them keeps the line heights it has at
## oversampling 1, except in an MSDF font or a font of fixed size, where it takes the heights Godot gives it.
@export var sharp_fonts: Array[Font] = []

## The component this template follows. A template reads it (get_dialogue_log() in
## [method _on_log_changed]) and acts on it only through [method choose], [method advance],
## [method leave] and [method back].
var _component: Node = null
## Bumped whenever the component is let go, so a redraw queued before it does nothing.
var _session := 0
## The entry serial of the line on screen: a dialogue_updated of the same entry is an update.
var _shown_serial := -1
## What the redraw queued for the end of the frame does: "back", "log".
var _pending := {}
## The fades the base started that may still run, by their item's instance id: {tween, item, to}.
var _fades := {}
## The tweens the template registered that may still run, by their instance id.
var _tweens := {}
var _highlight := -1
var _highlight_source := "keys"
## True while _show_state runs, when rows leaving and arriving under the pointer are not the player's doing.
var _showing := false
## The row the pointer entered or first moved over since the line on screen showed, by instance id, 0 for none.
var _pointer_row := 0
## The left button went down on the Stage itself. A button's release can reach the Stage too, when the
## button stops taking the mouse in its own handler (Back hides on the first line), so only a click
## that began on the Stage goes on.
var _stage_pressed := false
## The control that had the focus when the dialogue started, by instance id, 0 for none: [method _hand_back_focus]
## gives it the focus back.
var _focus_before := 0
## The process frame the dialogue started in, when the pad's ui_accept is ignored: the press may be the one the game
## started the dialogue with.
var _start_frame := -1
## Each pad action an analog axis holds past its deadzone, by "device/action", so an axis acts once per crossing.
var _axis_held := {}
var _oversampling := 0.0
var _stage: Control = null
var _back_part: BaseButton = null
var _leave_part: BaseButton = null
var _line_part: CanvasItem = null
var _options_part: CanvasItem = null
## The hidden Button under the Stage each option row copies.
var _option_template: Button = null
## The option rows [method _show_rows] keeps, Option1 first.
var _rows: Array = []
## Whether [method _show_rows] has reported a missing OptionTemplate or Text, which it reports once.
var _rows_reported := false
## The white space StoryFlow Editor collapses in a text (CSS white-space: normal).
var _white_space := RegEx.create_from_string("[ \\t\\n\\r\\f]+")


## Hands the template its component. Safe to call again, with the same component or another: the
## previous connections are dropped, and what was queued or fading for them does nothing more.
func initialize_with_component(component: Node) -> void:
	if component != _component:
		_shown_serial = -1
	_disconnect_component()
	if is_instance_valid(component):
		_component = component
		for binding in _component_bindings():
			component.connect(binding[0], binding[1])
	if is_node_ready():
		_sync()


# =============================================================================
# Hooks
# =============================================================================

## Shows [param state]. [param how] is "new" for a line entered anew, "update" for the line on screen
## drawn again (a value it shows changed, or the template was handed its component again) and
## "restored" for a line Back brought back. After a new or restored line the base fades the Line and
## the options in; after an update it marks the highlighted row again.
func _show_state(_state: StoryFlowDialogueState, _how: String) -> void:
	pass


## Whether the options of [param state], a new or restored line, take the place of the options on screen at full
## opacity at once, with no fade. Asked before [method _show_state] shows it, and only while a line of the same
## dialogue is on screen. By default never.
func _options_held(_state: StoryFlowDialogueState) -> bool:
	return false


## The option rows on screen, one per shown option, in the state's order: by default [member _rows]. The base
## binds each row's hover and focus to the highlight, and a BaseButton's press to [method choose].
func _option_controls() -> Array:
	return _rows


## The highlight moved to the option at [param index], -1 for none. Called again after an update redraws
## the line, for a template that rebuilt its rows. The only source of an option's lit look: a row's own
## hover state can outlast the highlight. By default the highlighted row of [member _rows] wears its hover
## look, as the pointer would give it, and the others their own.
func _on_highlight_changed(index: int) -> void:
	for i in _rows.size():
		_dress(_rows[i], i == index)


## The dialogue log changed. Called once at the end of any frame in which it changed and when the
## template is handed its component. Read-only: read the component's get_dialogue_log() and redraw,
## never choose, advance, go back or leave from here.
func _on_log_changed() -> void:
	pass


# =============================================================================
# Helpers
# =============================================================================

## Chooses the option at [param index] of the line on screen. Does nothing past its options or while
## they wait ([method _options_wait]).
func choose(index: int) -> void:
	if not _active() or _options_wait():
		return
	var state: StoryFlowDialogueState = _component.get_current_dialogue()
	if state and index >= 0 and index < state.options.size():
		_component.select_option(state.options[index].id)


## Goes on from the line on screen when it can ([method can_advance_now]).
func advance() -> void:
	if can_advance_now():
		_component.advance_dialogue()


## Ends the dialogue.
func leave() -> void:
	if _acts():
		_component.stop_dialogue()


## Goes back a line when there is one to go back to.
func back() -> void:
	if _acts() and _component.can_go_back():
		_component.go_back()


## Whether the line on screen goes on now: it shows no options, it can advance and its voice need not
## play to the end first.
func can_advance_now() -> bool:
	if not _active():
		return false
	var state: StoryFlowDialogueState = _component.get_current_dialogue()
	return state != null and state.options.is_empty() and state.can_advance \
		and not (state.audio_advance_on_end and not state.audio_allow_skip)


## Highlights the option at [param index], -1 or an index past the options for none. [param source] is
## "keys" or "hover": a highlight hover gave goes when the pointer leaves its row.
func highlight(index: int, source: String) -> void:
	var rows := _option_controls()
	if index < 0 or index >= rows.size():
		index = -1
	_highlight_source = source
	if index == _highlight:
		return
	_highlight = index
	_focus_highlight(rows)
	_on_highlight_changed(index)


## Fades [param item]'s alpha to [param to] over [param duration] seconds after [param delay], easing out
## quadratically, in place of any fade of it started before. With no duration and no delay it sets the
## alpha at once and gives null.
func fade(item: CanvasItem, to: float, duration: float, delay := 0.0) -> Tween:
	return _fade(item, to, duration, delay, Tween.TRANS_QUAD)


## Registers [param tween], one of the template's own, and gives it back. [method is_settled] counts it
## until it finishes, and the base kills it where it is when the template lets its component go or the
## dialogue ends, as it ends its own fades then. Register only a tween that ends: a looping one keeps the
## template unsettled until it is killed.
func register_tween(tween: Tween) -> Tween:
	if tween == null or not tween.is_valid() or _tweens.has(tween.get_instance_id()):
		return tween
	for kept in _tweens.keys():
		if not _tweens[kept].is_valid():
			_tweens.erase(kept)
	var id := tween.get_instance_id()
	_tweens[id] = tween
	# By id, not the tween itself: a tween holding itself in its own connection would never be freed.
	tween.finished.connect(_forget_tween.bind(id))
	return tween


## Whether nothing is left to happen: no fade the base started and no tween the template registered runs,
## and no redraw waits for the end of the frame.
func is_settled() -> bool:
	if not _pending.is_empty():
		return false
	for entry in _fades.values():
		if entry.tween.is_valid() and entry.tween.is_running():
			return false
	for tween in _tweens.values():
		if tween.is_valid() and tween.is_running():
			return false
	return true


# =============================================================================
# Set-up and scale
# =============================================================================

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			if not get_viewport().size_changed.is_connected(_apply_scale):
				get_viewport().size_changed.connect(_apply_scale)
			_apply_scale()
		NOTIFICATION_READY:
			_set_up()
		NOTIFICATION_EXIT_TREE:
			if get_viewport().size_changed.is_connected(_apply_scale):
				get_viewport().size_changed.disconnect(_apply_scale)
			_hand_back_focus()
			_disconnect_component()


func _set_up() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_stage = get_node_or_null(^"Stage") as Control
	if _stage == null:
		_report("StoryFlow Editor dialogue template '%s' has no Control named Stage." % name)
		return
	_stage.mouse_filter = MOUSE_FILTER_STOP
	_stage.set_anchors_preset(PRESET_TOP_LEFT)
	_stage.pivot_offset = Vector2.ZERO
	_stage.gui_input.connect(_on_stage_gui_input)
	_back_part = _stage.find_child("Back", true, false) as BaseButton
	_leave_part = _stage.find_child("Leave", true, false) as BaseButton
	_line_part = _stage.find_child("Line", true, false) as CanvasItem
	_options_part = _stage.find_child("Options", true, false) as CanvasItem
	if _options_part == null:
		_options_part = _stage.find_child("Wheel", true, false) as CanvasItem
	_option_template = _stage.find_child("OptionTemplate", true, false) as Button
	if _back_part:
		_back_part.focus_mode = FOCUS_NONE
		_back_part.pressed.connect(back)
	if _leave_part:
		_leave_part.focus_mode = FOCUS_NONE
		_leave_part.pressed.connect(leave)
	_apply_scale()
	_let_clicks_through()
	_sync()


## Reports [param message], about a template built wrong, as an error. A test overrides it to read the message.
func _report(message: String) -> void:
	push_error(message)


func _apply_scale() -> void:
	if _stage == null or not is_inside_tree():
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.y <= 0.0 or reference_height <= 0.0:
		return
	var stage_scale := viewport_size.y / reference_height
	_stage.position = Vector2.ZERO
	_stage.scale = Vector2(stage_scale, stage_scale)
	_stage.size = viewport_size / stage_scale
	var oversampling := stage_scale * get_viewport().get_final_transform().get_scale().y
	if oversampling != _oversampling:
		_oversampling = oversampling
		var texts := _text_fonts()
		for font in sharp_fonts:
			_oversample(font, oversampling, texts)


## Draws [param font] at [param oversampling] and keeps the lines of each font over it in [param texts] as tall as at
## oversampling 1 at each of their sizes. Godot measures a font at the whole pixel size it draws it, so at another
## oversampling each line would come out a little taller or shorter in design units (Rubik 23 is 28 at 1080p and 30 at
## 720p) and the layout would move. Those heights come from a new font of the file's data and face at oversampling 1,
## which holds none of the glyphs drawn in the file, so the lines another template keeps in it stay as they are. An MSDF
## font or a font of fixed size measures every size from one entry and scales it, so a height set for one size would
## reach every other: its lines keep the heights Godot gives them, which never move with the oversampling for an MSDF
## font. An MSDF font draws sharp at any size, so it gets no oversampling at all.
static func _oversample(font: Font, oversampling: float, texts: Dictionary) -> void:
	var variation := font as FontVariation
	if variation:
		if variation.base_font:
			_oversample(variation.base_font, oversampling, texts)
		return
	var file := font as FontFile
	# An MSDF font draws sharp at any size: an oversampling would only make it draw its glyphs again.
	if file == null or file.multichannel_signed_distance_field:
		return
	file.oversampling = oversampling
	if oversampling == 1.0 or not texts.has(file) or file.fixed_size > 0:
		return
	# Not a duplicate(): that would copy every glyph the file holds, which is every glyph drawn in it so far.
	var unscaled := FontFile.new()
	unscaled.data = file.data
	unscaled.set_face_index(0, file.get_face_index(0))
	unscaled.oversampling = 1.0
	var server := TextServerManager.get_primary_interface()
	for used in texts[file]:
		# Through each font's own entry in the text server: a FontVariation that changes the glyphs, such as a skew,
		# measures its lines apart from the file's.
		var rid: RID = (used as Font).get_rids()[0]
		var reference: RID = _over(used, file, unscaled).get_rids()[0]
		for size in texts[file][used]:
			server.font_set_ascent(rid, size, server.font_get_ascent(reference, size))
			server.font_set_descent(rid, size, server.font_get_descent(reference, size))


## [param font] with [param copy] in place of [param file] under it.
static func _over(font: Font, file: FontFile, copy: FontFile) -> Font:
	if font == file:
		return copy
	var variation := font.duplicate() as FontVariation
	variation.base_font = _over(variation.base_font, file, copy)
	return variation


## The fonts the Stage's text is drawn in, with the sizes each is drawn at, by the FontFile under each: the font and
## size of every Label, Button and RichTextLabel, hidden ones included, since a template copies its rows and entries
## from hidden ones. {FontFile: {Font: {size: true}}}.
func _text_fonts() -> Dictionary:
	var texts := {}
	var nodes: Array[Node] = [_stage]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		nodes.append_array(node.get_children())
		var label := node as Label
		if label and label.label_settings:
			var settings := label.label_settings
			_add_text(texts, settings.font if settings.font else label.get_theme_font(&"font"), settings.font_size)
		elif node is RichTextLabel:
			for kind in ["normal", "bold", "italics", "bold_italics", "mono"]:
				_add_text(texts, node.get_theme_font(kind + "_font"), node.get_theme_font_size(kind + "_font_size"))
		elif node is Label or node is Button:
			_add_text(texts, node.get_theme_font(&"font"), node.get_theme_font_size(&"font_size"))
	return texts


static func _add_text(texts: Dictionary, font: Font, size: int) -> void:
	var file: Font = font
	while file is FontVariation:
		file = (file as FontVariation).base_font
	if not (file is FontFile):
		return
	if not texts.has(file):
		texts[file] = {}
	if not texts[file].has(font):
		texts[file][font] = {}
	texts[file][font][size] = true


## Lets every Control under the Stage that is not a button, an option row or a scroll container pass
## the mouse, so a click that lands on no button reaches the Stage.
func _let_clicks_through() -> void:
	if _stage == null:
		return
	var rows := _option_controls()
	var nodes: Array[Node] = _stage.get_children()
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		nodes.append_array(node.get_children())
		var control := node as Control
		if control and not (control is BaseButton or control is ScrollContainer or rows.has(control)):
			control.mouse_filter = MOUSE_FILTER_IGNORE


# =============================================================================
# The component
# =============================================================================

func _component_bindings() -> Array:
	return [["dialogue_started", _on_component_started], ["dialogue_updated", _on_component_updated],
		["dialogue_restored", _on_component_restored], ["dialogue_ended", _on_component_ended],
		["rollback_availability_changed", _on_component_back_availability], ["dialogue_log_changed", _on_component_log]]


func _disconnect_component() -> void:
	_session += 1
	_pending.clear()
	_end_animations()
	if is_instance_valid(_component):
		for binding in _component_bindings():
			if _component.is_connected(binding[0], binding[1]):
				_component.disconnect(binding[0], binding[1])
	_component = null


## The component is there and this template is not on its way out. The component frees a template it
## replaces or ends without disconnecting it, so its signals still arrive until the end of the frame.
func _acts() -> bool:
	return is_instance_valid(_component) and not is_queued_for_deletion()


func _active() -> bool:
	return _acts() and _component.is_dialogue_active()


## Shows what the component holds now: when the template is ready and whenever it is handed a component.
func _sync() -> void:
	visible = _active()
	_update_back()
	if not visible:
		return
	var state: StoryFlowDialogueState = _component.get_current_dialogue()
	if state:
		if _component.get_dialogue_entry_serial() == _shown_serial:
			_present(state, "update")
		else:
			_present(state, "restored" if state.is_restored else "new")
	_queue_redraw("log")


func _on_component_started() -> void:
	if not _acts():
		return
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	_focus_before = focused.get_instance_id() if focused else 0
	# A game control keeping the focus would take the pad's ui_accept and move under the dialogue: it gets it back at
	# the end (_hand_back_focus).
	if focused and focused != self and not is_ancestor_of(focused):
		focused.release_focus()
	_start_frame = Engine.get_process_frames()
	_seed_axes()
	visible = true
	_shown_serial = -1
	highlight(-1, "keys")
	_update_back()
	if _stage:
		_stage.modulate.a = 0.0
		_fade(_stage, 1.0, fade_in_duration, fade_in_delay, Tween.TRANS_LINEAR)


func _on_component_updated(state: StoryFlowDialogueState) -> void:
	if not _acts() or state == null or state != _component.get_current_dialogue():
		return
	_present(state, "update" if _component.get_dialogue_entry_serial() == _shown_serial else "new")


func _on_component_restored(state: StoryFlowDialogueState) -> void:
	if not _acts() or state == null or not state.is_restored or state != _component.get_current_dialogue():
		return
	_present(state, "restored")
	# Back is busy while the restored line is drawn, and the component publishes its availability only
	# when that changed, so Back is looked at again once the Back is over.
	_queue_redraw("back")


func _on_component_ended() -> void:
	if not _acts():
		return
	highlight(-1, "keys")
	_end_animations()
	visible = false
	_hand_back_focus()


## The dialogue ended or the template leaves the tree: the control that had the focus when the dialogue started takes
## it back, if that control is still in the tree, visible and able to take it and the focus is now on one of this
## template's controls or on nothing. A control the game focused since keeps it.
func _hand_back_focus() -> void:
	if _focus_before == 0:
		return
	var control := instance_from_id(_focus_before) as Control
	_focus_before = 0
	if control == null or not is_inside_tree() or not control.is_inside_tree() or not control.is_visible_in_tree() \
			or control.focus_mode == FOCUS_NONE:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or focused == self or is_ancestor_of(focused):
		control.grab_focus()


func _on_component_back_availability(_availability: Dictionary) -> void:
	if _acts():
		_update_back()


func _on_component_log() -> void:
	if _acts():
		_queue_redraw("log")


func _present(state: StoryFlowDialogueState, how: String) -> void:
	var fresh := how != "update"
	var held := fresh and _shown_serial != -1 and not state.options.is_empty() and _options_held(state)
	_shown_serial = _component.get_dialogue_entry_serial()
	if fresh:
		highlight(-1, "keys")
		# A row under the still pointer now stands for another option: it waits for the pointer's first motion.
		_pointer_row = 0
	_showing = true
	_show_state(state, how)
	_showing = false
	_bind_options()
	_let_clicks_through()
	if not fresh:
		_rehighlight()
		return
	_fade_in(_line_part, line_fade)
	if held:
		_finish_fade(_options_part)
		if _options_part:
			_options_part.modulate.a = 1.0
	elif state.options.is_empty():
		_finish_fade(_options_part)
	else:
		_fade_in(_options_part, options_fade)


func _update_back() -> void:
	if _back_part == null:
		return
	var shown: bool = _acts() and _component.can_go_back()
	_back_part.modulate.a = 1.0 if shown else 0.0
	_back_part.mouse_filter = MOUSE_FILTER_STOP if shown else MOUSE_FILTER_IGNORE


## Queues [param what] ("back" or "log") for one redraw at the end of the frame, however often it is asked.
func _queue_redraw(what: String) -> void:
	if _pending.is_empty():
		_redraw.call_deferred(_session)
	_pending[what] = true


func _redraw(session: int) -> void:
	if session != _session:
		return
	var what := _pending
	_pending = {}
	if not _acts():
		return
	if what.has("back"):
		_update_back()
	if what.has("log"):
		_on_log_changed()
		_let_clicks_through()


# =============================================================================
# Options and the highlight
# =============================================================================

func _bind_options() -> void:
	for row in _option_controls():
		var control := row as Control
		if control == null or control.has_meta(BOUND_ROW):
			continue
		control.set_meta(BOUND_ROW, true)
		if control.focus_mode == FOCUS_NONE:
			control.focus_mode = FOCUS_ALL
		control.mouse_entered.connect(_on_option_hovered.bind(control))
		control.mouse_exited.connect(_on_option_left.bind(control))
		control.gui_input.connect(_on_option_input.bind(control))
		control.focus_entered.connect(_on_option_focused.bind(control))
		if control is BaseButton:
			(control as BaseButton).pressed.connect(_on_option_pressed.bind(control))


## The row's index among the options on screen; -1 for a row that is gone, while the template draws its
## rows or when no dialogue runs.
func _option_index(row: Control) -> int:
	if _showing or not _active():
		return -1
	return _option_controls().find(row)


func _on_option_hovered(row: Control) -> void:
	var index := _option_index(row)
	if index >= 0:
		_pointer_row = row.get_instance_id()
		highlight(index, "hover")


func _on_option_left(row: Control) -> void:
	if row.get_instance_id() == _pointer_row:
		_pointer_row = 0
	var index := _option_index(row)
	if index >= 0 and index == _highlight and _highlight_source == "hover":
		highlight(-1, "hover")


## The pointer's first motion over a row it has not entered since the line showed, one a new line put under the still
## pointer, highlights it as entering does. Later motions over it leave the highlight alone, as hover does. A motion
## counts only while the row is the control under the pointer: with a button held, Godot sends every motion to the
## pressed row, even once the pointer has left it.
func _on_option_input(event: InputEvent, row: Control) -> void:
	if event is InputEventMouseMotion and row.get_instance_id() != _pointer_row \
			and get_viewport().gui_get_hovered_control() == row:
		_on_option_hovered(row)


## A row took the focus: Tab, a press or the game. While the options wait ([method _options_wait]), the focus
## goes back to the highlighted row, or nowhere, and the highlight stays.
func _on_option_focused(row: Control) -> void:
	var index := _option_index(row)
	if index < 0 or index == _highlight:
		return
	if _options_wait():
		_focus_highlight(_option_controls())
	else:
		highlight(index, "keys")


func _on_option_pressed(row: Control) -> void:
	choose(_option_index(row))


func _focus_highlight(rows: Array) -> void:
	if _highlight >= 0:
		var row := rows[_highlight] as Control
		if row and row.is_inside_tree() and row.focus_mode != FOCUS_NONE and not row.has_focus():
			row.grab_focus()
	elif is_inside_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused and rows.has(focused):
			focused.release_focus()


## After an update, which may have rebuilt the rows: the highlighted row takes the focus again.
func _rehighlight() -> void:
	var rows := _option_controls()
	if _highlight >= rows.size():
		highlight(-1, _highlight_source)
	elif _highlight >= 0:
		_focus_highlight(rows)
		_on_highlight_changed(_highlight)


func _move_highlight(step: int) -> void:
	var count := _option_controls().size()
	if count == 0:
		return
	if _highlight < 0:
		highlight(0 if step > 0 else count - 1, "keys")
	else:
		highlight(clampi(_highlight + step, 0, count - 1), "keys")


# =============================================================================
# Option rows
# =============================================================================

## Keeps one row in [member _rows] per text in [param texts], each showing its text. A row the last line had is kept.
## Without the hidden Button named OptionTemplate holding a Label named Text it keeps no rows and reports that once.
func _show_rows(texts: Array) -> void:
	if _option_template == null or not (_option_template.get_node_or_null(^"Text") is Label):
		if not _rows_reported:
			_rows_reported = true
			_report(("StoryFlow Editor dialogue template '%s' has no hidden Button named OptionTemplate under its Stage "
				+ "holding a Label named Text, which its option rows copy.") % name)
		return
	var list := _option_template.get_parent()
	while _rows.size() > texts.size():
		var gone: Button = _rows.pop_back()
		list.remove_child(gone)
		gone.queue_free()
	while _rows.size() < texts.size():
		var row := _option_template.duplicate() as Button
		row.name = "Option%d" % (_rows.size() + 1)
		row.visible = true
		_dress(row, false)
		row.get_node(^"Text").minimum_size_changed.connect(_fit_row.bind(row))
		list.add_child(row)
		_rows.append(row)
	for i in texts.size():
		(_rows[i].get_node(^"Text") as Label).text = texts[i]


## Dresses [param row] in the OptionTemplate's hover look while [param lit] and in its normal look otherwise, in every
## state Godot draws a button in, so the look follows the highlight alone: a row a new line keeps under a still pointer
## stays hovered for Godot with no highlight.
func _dress(row: Button, lit: bool) -> void:
	var box := _option_template.get_theme_stylebox("hover" if lit else "normal")
	for state in ["normal", "hover", "pressed"]:
		row.add_theme_stylebox_override(state, box)


## Makes [param row] as tall as its wrapped text needs, never shorter than the OptionTemplate.
func _fit_row(row: Button) -> void:
	var text := row.get_node(^"Text") as Control
	var needed := text.get_combined_minimum_size().y + text.offset_top - text.offset_bottom
	row.custom_minimum_size.y = maxf(_option_template.custom_minimum_size.y, needed)


## [param text] with each run of white space made one space and none at either end.
func _collapse(text: String) -> String:
	return _white_space.sub(text, " ", true).strip_edges()


## The line as StoryFlow Editor's subtitle shows it: "Speaker: text", the text alone for narration and nothing
## while the line has no text.
static func _subtitle(state: StoryFlowDialogueState) -> String:
	if state.text.is_empty():
		return ""
	var speaker := state.character.name if state.character else ""
	return state.text if speaker.is_empty() else "%s: %s" % [speaker, state.text]


# =============================================================================
# Input
# =============================================================================

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_pad_input(event)
		return
	var key := event as InputEventKey
	if key == null or not _active() or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	var code := key.keycode
	# A key labelled as a dialogue key goes by its label: the keypad's 2 and 8 with NumLock off are Down and Up.
	var digit := 0 if code in DIALOGUE_KEYS else _digit(code, key.physical_keycode)
	if digit == 0 and code not in DIALOGUE_KEYS:
		return
	get_viewport().set_input_as_handled()
	if not key.pressed or (key.echo and code != KEY_UP and code != KEY_DOWN):
		return
	if code == KEY_ESCAPE:
		leave()
	elif code == KEY_SPACE or ((code == KEY_ENTER or code == KEY_KP_ENTER) and (_highlight < 0 or _options_wait())):
		# Enter with no option to choose does what Space does.
		advance()
	elif _options_wait():
		return
	elif digit > 0:
		choose(digit - 1)
	elif code == KEY_UP or code == KEY_DOWN:
		_move_highlight(-1 if code == KEY_UP else 1)
	elif _highlight >= 0:
		choose(_highlight)


## A pad event, read by the InputMap actions in [constant PAD_ACTIONS]. A button acts on its press, an axis each time
## it crosses the action's deadzone; a release never acts. One the dialogue reads is marked handled.
func _pad_input(event: InputEvent) -> void:
	var acted: StringName = &""
	var read := false
	for action in PAD_ACTIONS:
		var south: bool = action == &"ui_accept" and _south_accepts(event)
		if not south and (not InputMap.has_action(action) or not event.is_action(action)):
			continue
		var pressed: bool = event.pressed if south else event.is_action_pressed(action, action != &"ui_accept")
		if event is InputEventJoypadMotion:
			var held := "%d/%s" % [event.device, action]
			var was: bool = _axis_held.get(held, false)
			_axis_held[held] = pressed
			pressed = pressed and not was
		# The press the game may have started the dialogue with.
		if action == &"ui_accept" and Engine.get_process_frames() == _start_frame:
			continue
		read = true
		if pressed:
			acted = action
	if not read or not _active():
		return
	get_viewport().set_input_as_handled()
	if acted == &"ui_accept":
		if _highlight >= 0:
			choose(_highlight)
		else:
			advance()
	elif acted != &"" and not _options_wait():
		_move_highlight(-1 if acted == &"ui_up" else 1)


## Whether [param event] is the pad's south button (A) standing in for ui_accept, which it does only while ui_accept
## holds no pad button, as in Godot's default InputMap.
static func _south_accepts(event: InputEvent) -> bool:
	var button := event as InputEventJoypadButton
	if button == null or button.button_index != JOY_BUTTON_A:
		return false
	if not InputMap.has_action(&"ui_accept"):
		return true
	for mapped in InputMap.action_get_events(&"ui_accept"):
		if mapped is InputEventJoypadButton:
			return false
	return true


## Marks each pad action an axis of a connected pad already holds past its deadzone, from where Input has the axis,
## so a stick held as the dialogue starts acts only once it crosses again: a template made at the start never saw it
## cross.
func _seed_axes() -> void:
	for device in _joypads():
		for action in PAD_ACTIONS:
			if not InputMap.has_action(action):
				continue
			var held := false
			for mapped in InputMap.action_get_events(action):
				var motion := mapped as InputEventJoypadMotion
				if motion == null or (motion.device != -1 and motion.device != device):
					continue
				var value := Input.get_joy_axis(device, motion.axis)
				var past := absf(value) >= InputMap.action_get_deadzone(action)
				held = held or (past and signf(value) == signf(motion.axis_value))
			_axis_held["%d/%s" % [device, action]] = held


## The connected pads' devices. A test overrides it to stand in for a pad.
func _joypads() -> Array:
	return Input.get_connected_joypads()


func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed or not _active() or _option_controls().is_empty():
		return
	if wheel.button_index != MOUSE_BUTTON_WHEEL_UP and wheel.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	if wheel.ctrl_pressed or wheel.alt_pressed or wheel.meta_pressed:
		return
	get_viewport().set_input_as_handled()
	if not _options_wait():
		_move_highlight(-1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1)


func _on_stage_gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_stage_pressed = true
	elif _stage_pressed:
		_stage_pressed = false
		advance()


## The digit 1 to 9 the key labelled [param code] at [param place] chooses, else 0. A key of the keypad goes by its
## label, so its digits choose only while NumLock is on: with NumLock off they are labelled Left, Home and the like,
## which are the game's. Any other key goes by its place on the top row, so the digits work on any layout. An event
## made in code may carry only a label, with KEY_NONE for its place.
static func _digit(code: Key, place: Key) -> int:
	if place == KEY_NONE:
		place = code
	if _on_keypad(place) or _on_keypad(code):
		return code - KEY_KP_0 if code >= KEY_KP_1 and code <= KEY_KP_9 else 0
	return place - KEY_0 if place >= KEY_1 and place <= KEY_9 else 0


## Whether [param code] is a key of the keypad: its digits, its point, its four operators and its Enter.
static func _on_keypad(code: Key) -> bool:
	return code == KEY_KP_ENTER or (code >= KEY_KP_MULTIPLY and code <= KEY_KP_9)


# =============================================================================
# Fades
# =============================================================================

func _fade(item: CanvasItem, to: float, duration: float, delay: float, transition: Tween.TransitionType) -> Tween:
	if item == null:
		return null
	var id := item.get_instance_id()
	var previous: Dictionary = _fades.get(id, {})
	_fades.erase(id)
	if not previous.is_empty() and previous.tween.is_valid():
		previous.tween.kill()
	if (duration <= 0.0 and delay <= 0.0) or not is_inside_tree():
		item.modulate.a = to
		return null
	var tween := create_tween()
	tween.tween_property(item, "modulate:a", to, maxf(duration, 0.0)).set_trans(transition).set_ease(Tween.EASE_OUT).set_delay(delay)
	# By id, not the tween itself: a tween holding itself in its own connection would never be freed.
	tween.finished.connect(_forget_fade.bind(id, tween.get_instance_id()))
	_fades[id] = {"tween": tween, "item": item, "to": to}
	return tween


func _forget_fade(item_id: int, tween_id: int) -> void:
	var entry: Dictionary = _fades.get(item_id, {})
	if not entry.is_empty() and entry.tween.get_instance_id() == tween_id:
		_fades.erase(item_id)


func _fade_in(item: CanvasItem, duration: float) -> void:
	if item:
		item.modulate.a = 0.0
		fade(item, 1.0, duration)


## Whether the options wait for a fade: the Stage's at a dialogue's start or their own. Till both end the keys, the
## pad, the wheel and clicks leave the options alone.
func _options_wait() -> bool:
	return _fading(_stage) or _fading(_options_part)


func _fading(item: CanvasItem) -> bool:
	if item == null:
		return false
	var entry: Dictionary = _fades.get(item.get_instance_id(), {})
	return not entry.is_empty() and entry.tween.is_valid() and entry.tween.is_running()


## Ends [param item]'s fade where it was going.
func _finish_fade(item: CanvasItem) -> void:
	if item == null:
		return
	var entry: Dictionary = _fades.get(item.get_instance_id(), {})
	_fades.erase(item.get_instance_id())
	if entry.is_empty():
		return
	if entry.tween.is_valid():
		entry.tween.kill()
	item.modulate.a = entry.to


func _forget_tween(id: int) -> void:
	_tweens.erase(id)


## Ends every fade where it was going and kills every tween the template registered where it is.
func _end_animations() -> void:
	var entries := _fades.values()
	_fades.clear()
	for entry in entries:
		if entry.tween.is_valid():
			entry.tween.kill()
		if is_instance_valid(entry.item):
			entry.item.modulate.a = entry.to
	var tweens := _tweens.values()
	_tweens.clear()
	for tween in tweens:
		if tween.is_valid():
			tween.kill()
