extends "res://addons/storyflow/ui/templates/shared/storyflow_template_ui.gd"
## The Side Log dialogue template of StoryFlow Editor's Library: a transcript of the conversation in a dark column at
## the stage's right edge, with Back and Leave in its header, the newest entry at the bottom of the log and the line's
## numbered options or the Continue chevron under it.
##
## The look lives in storyflow_side_log.tscn and this script holds behaviour only. The log's entries are copies of the
## Log's hidden LineTemplate and ReplyTemplate, and the option rows are copies of the Options' hidden OptionTemplate,
## named Option1, Option2 and so on, so restyling an entry or a row means editing its template. Each change to the
## component's log draws the log from it anew: an entry already on screen is kept and written again only when it
## changed. An entry is built with push_* and add_text alone, so story text never reads as markup: a line's speaker in
## upper case in the bold font and [member speaker_color], [member speaker_gap] before the text, then the text and the
## line's text blocks, each on a line of its own and keeping their line breaks; a reply's text alone. After each change
## the Scroll jumps to its end, so the newest entry and the options or the Continue after it show; the player may
## scroll back until the next change. A row the highlight moves to scrolls into view, as little as it takes. While the
## log can scroll, the wheel over it only scrolls it and never moves the highlight. The base,
## storyflow_template_ui.gd, does the keys, the highlight, the clicks, Back, Leave and the fades.

## The colour of a speaker's name in the log.
@export var speaker_color := Color("e2b04a")
## The space between a speaker's name and the line's text in the log, in design units.
@export var speaker_gap := 11

## The white space StoryFlow Editor collapses in an option's text (CSS white-space: normal).
var _white_space := RegEx.create_from_string("[ \\t\\n\\r\\f]+")
## The option rows on screen, Option1 first.
var _rows: Array = []
## The log's entries on screen, oldest first: {"entry": the log entry it shows, "label": its RichTextLabel}.
var _drawn: Array = []
## The invisible inline image that holds a speaker's name apart from the text.
var _gap: Texture2D

@onready var _scroll: ScrollContainer = %Scroll
@onready var _log: Container = %Log
@onready var _line_template: RichTextLabel = %Log.get_node(^"LineTemplate")
@onready var _reply_template: RichTextLabel = %Log.get_node(^"ReplyTemplate")
@onready var _options: Container = %Options
@onready var _option_template: Button = %Options.get_node(^"OptionTemplate")
@onready var _continue: Control = %Continue


func _ready() -> void:
	_gap = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	# What changed is laid out at the end of the frame, which changes the Scroll's range: the log then shows its end.
	_scroll.get_v_scroll_bar().changed.connect(_show_end)
	_scroll.gui_input.connect(_on_scroll_gui_input)


func _show_state(state: StoryFlowDialogueState, _how: String) -> void:
	_show_options(state.options)
	# The Options show while the line has options and the Continue while a click goes on from it (section 0.6).
	_options.visible = not state.options.is_empty()
	_continue.visible = can_advance_now()
	_show_end()


func _option_controls() -> Array:
	return _rows


## The highlighted row wears its hover look, as the pointer would give it, and scrolls into view. The others wear
## their own.
func _on_highlight_changed(index: int) -> void:
	for i in _rows.size():
		_dress(_rows[i], i == index)
	if index >= 0:
		_scroll_to(_rows[index])


## Draws the component's log: an entry already on screen is kept and written again only when it changed, an entry the
## log dropped goes and a new one comes, in the log's order.
func _on_log_changed() -> void:
	var shown := {}
	for drawn in _drawn:
		shown[drawn.entry.seq] = drawn
	var kept: Array = []
	for entry in _component.get_dialogue_log():
		var drawn: Dictionary = shown.get(entry.seq, {})
		if drawn.is_empty() or drawn.entry.kind != entry.kind:
			drawn = {"entry": {}, "label": _new_entry(entry.kind)}
		else:
			shown.erase(entry.seq)
		if drawn.entry != entry:
			_write(drawn.label, entry)
			drawn.entry = entry
		kept.append(drawn)
	for gone in shown.values():
		_log.remove_child(gone.label)
		gone.label.queue_free()
	# The entries are the Log's last children, after its templates.
	var first := _log.get_child_count() - kept.size()
	for i in kept.size():
		_log.move_child(kept[i].label, first + i)
	_drawn = kept
	_show_end()


## A new entry of [param kind], "line" or "reply", at the Log's end: a copy of its template.
func _new_entry(kind: String) -> RichTextLabel:
	var label := (_reply_template if kind == "reply" else _line_template).duplicate() as RichTextLabel
	label.visible = true
	_log.add_child(label)
	return label


## Writes [param entry] into [param label]: a reply's text, or a line's speaker and text.
func _write(label: RichTextLabel, entry: Dictionary) -> void:
	label.clear()
	if entry.kind == "reply":
		label.add_text(entry.text)
		return
	if not entry.speaker.is_empty():
		label.push_bold()
		label.push_color(speaker_color)
		label.add_text(entry.speaker.to_upper())
		label.pop()
		label.pop()
		label.add_image(_gap, speaker_gap, 1)
	# The line's text blocks follow its text, each on a line of its own; an empty part takes none.
	var parts := PackedStringArray()
	for part in PackedStringArray([entry.text]) + entry.blocks:
		if not part.is_empty():
			parts.append(part)
	label.add_text("\n".join(parts))


## Scrolls the log to its end, so the newest entry and the options or the Continue after it show.
func _show_end() -> void:
	var bar := _scroll.get_v_scroll_bar()
	bar.value = bar.max_value


## Scrolls the log as little as it takes to show [param row] whole; a row outside the Scroll needs none. The row's
## place is read inside the Scroll's content, which neither the scroll nor the Stage's scale moves, so the row shows
## whole at any scale. Godot 4.3's follow_focus measures it on screen instead and misses by the scale.
func _scroll_to(row: Control) -> void:
	if not _scroll.is_ancestor_of(row):
		return
	var top := 0.0
	var item := row
	while item.get_parent() != _scroll:
		top += item.position.y
		item = item.get_parent() as Control
	var bar := _scroll.get_v_scroll_bar()
	# The least scroll that shows the row's bottom and the most that shows its top.
	bar.value = clampf(bar.value, ceilf(top + row.size.y - bar.page), floorf(top))


## While the log can scroll, its bar shown, the wheel over it, rows included, only scrolls it. The Scroll's own
## handling runs after this: it scrolls the log and takes the turn, but a turn at either end it passes on, to the
## highlight (E8). Here the Scroll takes that turn and does nothing. Without a bar the wheel goes on to the highlight,
## and with Ctrl, Alt or Meta held it is left to the game, as the base leaves it.
func _on_scroll_gui_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	var bar := _scroll.get_v_scroll_bar()
	if wheel == null or not wheel.pressed or not bar.visible or wheel.ctrl_pressed or wheel.alt_pressed or wheel.meta_pressed:
		return
	var up_at_top := wheel.button_index == MOUSE_BUTTON_WHEEL_UP and bar.value <= bar.min_value
	var down_at_end := wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN and bar.value >= bar.max_value - bar.page
	if up_at_top or down_at_end:
		_scroll.accept_event()


## Keeps one row per option, each reading its number, then its option's text. A row the last line had is kept.
func _show_options(options: Array) -> void:
	while _rows.size() > options.size():
		var gone: Button = _rows.pop_back()
		_options.remove_child(gone)
		gone.queue_free()
	while _rows.size() < options.size():
		var row := _option_template.duplicate() as Button
		row.name = "Option%d" % (_rows.size() + 1)
		row.visible = true
		_dress(row, false)
		row.get_node(^"Text").minimum_size_changed.connect(_fit_row.bind(row))
		_options.add_child(row)
		_rows.append(row)
	for i in options.size():
		(_rows[i].get_node(^"Text") as Label).text = "%d. %s" % [i + 1, _collapse(options[i].text)]


## [param text] with each run of white space made one space and none at either end.
func _collapse(text: String) -> String:
	return _white_space.sub(text, " ", true).strip_edges()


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
