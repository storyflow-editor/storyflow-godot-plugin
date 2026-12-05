extends "res://addons/storyflow/ui/templates/shared/storyflow_template_ui.gd"
## The Dialogue Wheel dialogue template of StoryFlow Editor's Library: the line as one centred subtitle above a ring
## of up to six options lying tilted back near the bottom of the screen, Back at the bottom left and Leave at the
## bottom right, drawn over the game with no background.
##
## The look lives in storyflow_dialogue_wheel.tscn and this script holds behaviour only. The Wheel,
## storyflow_wheel_view.gd, draws the ring and holds the options' colours. Seven options or more fit no ring: they
## are listed in its place, in rows that are copies of the scene's hidden OptionTemplate named Option1, Option2 and so
## on. A row takes its shape from the OptionTemplate and its fills and text colours from the Wheel, so one value
## restyles the ring and the list. The Line hangs above the Wheel's top, which stays put while the Wheel hides, or
## above the list's top, rising with it, as far above either as the scene puts it above the Wheel. The base,
## storyflow_template_ui.gd, does the keys, the highlight, the clicks, Back, Leave and the fades.

const WheelView = preload("res://addons/storyflow/ui/templates/dialogue_wheel/storyflow_wheel_view.gd")

## The white space StoryFlow Editor collapses in a text (CSS white-space: normal).
var _white_space := RegEx.create_from_string("[ \\t\\n\\r\\f]+")
## The rows of the list on screen, Option1 first: none while the options fit the ring.
var _rows: Array = []
## The highlighted option, -1 for none.
var _lit := -1
## How far the scene puts the Line's bottom above the Wheel's top.
var _line_gap := 0.0
## A row's box in the Wheel's normal fill and in its hover fill, which hover, pressed and the highlight wear.
var _row_normal: StyleBoxFlat
var _row_lit: StyleBoxFlat

@onready var _line: Label = %Line
@onready var _wheel: WheelView = %Wheel
@onready var _list: Container = %List
@onready var _option_template: Button = %List.get_node(^"OptionTemplate")


func _ready() -> void:
	_line_gap = _wheel.offset_top - _line.offset_bottom
	_row_normal = _filled(_option_template.get_theme_stylebox("normal"), _wheel.normal_fill)
	_row_lit = _filled(_option_template.get_theme_stylebox("normal"), _wheel.hover_fill)
	_option_template.add_theme_stylebox_override("normal", _row_normal)
	_option_template.add_theme_stylebox_override("hover", _row_lit)
	_option_template.add_theme_stylebox_override("pressed", _row_lit)
	_list.resized.connect(_hang_line)
	_hang_line()


func _show_state(state: StoryFlowDialogueState, how: String) -> void:
	_line.text = _collapse(_subtitle(state))
	# An empty line shows no text, so the Line takes no room.
	_line.visible = not _line.text.is_empty()
	var texts := []
	for option in state.options:
		texts.append(_collapse(option.text))
	var listed := not WheelView.holds(texts.size())
	# With no options the Wheel hides and keeps its place, so the Line stays where it is.
	_wheel.visible = not texts.is_empty() and not listed
	_wheel.show_options(texts, how != "update")
	_show_rows(texts if listed else [])
	_list.visible = listed
	_hang_line()


func _option_controls() -> Array:
	return _rows if not _rows.is_empty() else _wheel.options()


## The highlighted option wears the hover look: on the ring its segment, leader and label, the pointer turning to
## it; in the list its row's box and text. The others wear their own.
func _on_highlight_changed(index: int) -> void:
	_lit = index
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("normal", _row_lit if i == index else _row_normal)
		_ink_row(_rows[i])
	register_tween(_wheel.highlight(index))


## The line as StoryFlow Editor's subtitle shows it: "Speaker: text", the text alone for narration and nothing
## while the line has no text.
static func _subtitle(state: StoryFlowDialogueState) -> String:
	if state.text.is_empty():
		return ""
	var speaker := state.character.name if state.character else ""
	return state.text if speaker.is_empty() else "%s: %s" % [speaker, state.text]


## [param text] with each run of white space made one space and none at either end.
func _collapse(text: String) -> String:
	return _white_space.sub(text, " ", true).strip_edges()


## Keeps one row per text in [param texts], each showing its text. A row the last line had is kept.
func _show_rows(texts: Array) -> void:
	while _rows.size() > texts.size():
		var gone: Button = _rows.pop_back()
		_list.remove_child(gone)
		gone.queue_free()
	while _rows.size() < texts.size():
		var row := _option_template.duplicate() as Button
		row.name = "Option%d" % (_rows.size() + 1)
		row.visible = true
		row.get_node(^"Text").minimum_size_changed.connect(_fit_row.bind(row))
		# A row redraws as it is hovered, pressed or let go: its text follows.
		row.draw.connect(_ink_row.bind(row))
		_list.add_child(row)
		_rows.append(row)
	for i in texts.size():
		(_rows[i].get_node(^"Text") as Label).text = texts[i]


## Colours [param row]'s text in the Wheel's hover text colour while the row is highlighted, hovered or pressed, and
## in its normal text colour otherwise.
func _ink_row(row: Button) -> void:
	var index := _rows.find(row)
	var mode := row.get_draw_mode()
	var lit := (index >= 0 and index == _lit) or mode == BaseButton.DRAW_HOVER or mode == BaseButton.DRAW_PRESSED
	var ink := _wheel.hover_text if lit else _wheel.normal_text
	var text := row.get_node(^"Text") as Label
	if text.get_theme_color("font_color") != ink:
		text.add_theme_color_override("font_color", ink)


## Hangs the Line above the options: the list's top while the list shows, else the Wheel's, which stays put while
## the Wheel hides. All three hang from the stage's bottom, so their offsets compare.
func _hang_line() -> void:
	var top := _list.offset_bottom - _list.size.y if _list.visible else _wheel.offset_top
	_line.offset_top = top - _line_gap
	_line.offset_bottom = top - _line_gap


## Makes [param row] as tall as its wrapped text needs, never shorter than the OptionTemplate.
func _fit_row(row: Button) -> void:
	var text := row.get_node(^"Text") as Control
	var needed := text.get_combined_minimum_size().y + text.offset_top - text.offset_bottom
	row.custom_minimum_size.y = maxf(_option_template.custom_minimum_size.y, needed)


## A copy of [param shape], the OptionTemplate's box, filled with [param fill].
static func _filled(shape: StyleBox, fill: Color) -> StyleBoxFlat:
	var box := shape.duplicate() as StyleBoxFlat
	box.bg_color = fill
	return box
