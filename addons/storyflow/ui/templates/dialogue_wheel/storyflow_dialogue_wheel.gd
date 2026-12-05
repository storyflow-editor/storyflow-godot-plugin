extends "res://addons/storyflow/ui/templates/shared/storyflow_template_ui.gd"
## The Dialogue Wheel dialogue template of StoryFlow Editor's Library: the line as one centred subtitle above a ring
## of up to six options lying tilted back near the bottom of the screen, Back at the bottom left and Leave at the
## bottom right, drawn over the game with no background.
##
## The look lives in storyflow_dialogue_wheel.tscn and this script holds behaviour only. The Wheel,
## storyflow_wheel_view.gd, draws the ring and holds the options' colours. Seven options or more fit no ring: they
## are listed in its place, in rows that are copies of the scene's hidden OptionTemplate named Option1, Option2 and so
## on. A row takes its shape from the OptionTemplate and its fills and text colours from the Wheel, so one value
## restyles the ring and the list. Only a StyleBoxFlat takes a fill: with another box, a texture's nine-slice say, the
## rows wear the OptionTemplate's own normal and hover boxes, as the base dresses rows. Only their text colours then
## come from the Wheel. The Line hangs above the Wheel's top, which stays put while the Wheel hides, or above the list's
## top, rising with it, as far above either as the scene puts it above the Wheel. The base, storyflow_template_ui.gd,
## makes the rows and does the keys, the highlight, the clicks, Back, Leave and the fades.

const WheelView = preload("res://addons/storyflow/ui/templates/dialogue_wheel/storyflow_wheel_view.gd")

## The highlighted option, -1 for none.
var _lit := -1
## How far the scene puts the Line's bottom above the Wheel's top.
var _line_gap := 0.0
## A row's box in the Wheel's normal fill and in its hover fill, which the highlighted row wears: copies of the
## OptionTemplate's normal box, null when that is not a StyleBoxFlat.
var _row_normal: StyleBoxFlat
var _row_lit: StyleBoxFlat

@onready var _line: Label = %Line
@onready var _wheel: WheelView = %Wheel
@onready var _list: Container = %List


func _ready() -> void:
	_line_gap = _wheel.offset_top - _line.offset_bottom
	var shape := (_list.get_node(^"OptionTemplate") as Button).get_theme_stylebox("normal") as StyleBoxFlat
	if shape:
		_row_normal = _filled(shape, _wheel.normal_fill)
		_row_lit = _filled(shape, _wheel.hover_fill)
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
	for row in _rows:
		_ink_row(row)
	_list.visible = listed
	_hang_line()


func _option_controls() -> Array:
	return _rows if not _rows.is_empty() else _wheel.options()


## The highlighted option wears the hover look: on the ring its segment, leader and label, the pointer turning to
## it; in the list its row's box and text. The others wear their own.
func _on_highlight_changed(index: int) -> void:
	_lit = index
	for i in _rows.size():
		_dress(_rows[i], i == index)
		_ink_row(_rows[i])
	register_tween(_wheel.highlight(index))


## The line as StoryFlow Editor's subtitle shows it: "Speaker: text", the text alone for narration and nothing
## while the line has no text.
static func _subtitle(state: StoryFlowDialogueState) -> String:
	if state.text.is_empty():
		return ""
	var speaker := state.character.name if state.character else ""
	return state.text if speaker.is_empty() else "%s: %s" % [speaker, state.text]


## Dresses [param row] in the Wheel's hover fill while [param lit] and in its normal fill otherwise, in place of the
## OptionTemplate's looks, in every state Godot draws a button in, so its box follows the highlight alone: a row a new
## line keeps under a still mouse stays hovered for Godot with no highlight. A box that takes no fill leaves the row to
## the base, which dresses it in the OptionTemplate's own looks.
func _dress(row: Button, lit: bool) -> void:
	if _row_normal == null:
		super(row, lit)
		return
	var box := _row_lit if lit else _row_normal
	for state in ["normal", "hover", "pressed"]:
		row.add_theme_stylebox_override(state, box)


## Colours [param row]'s text in the Wheel's hover text colour while the row is highlighted and in its normal text
## colour otherwise.
func _ink_row(row: Button) -> void:
	var index := _rows.find(row)
	var ink := _wheel.hover_text if index >= 0 and index == _lit else _wheel.normal_text
	var text := row.get_node(^"Text") as Label
	if text.get_theme_color("font_color") != ink:
		text.add_theme_color_override("font_color", ink)


## Hangs the Line above the options: the list's top while the list shows, else the Wheel's, which stays put while
## the Wheel hides. All three hang from the stage's bottom, so their offsets compare.
func _hang_line() -> void:
	var top := _list.offset_bottom - _list.size.y if _list.visible else _wheel.offset_top
	_line.offset_top = top - _line_gap
	_line.offset_bottom = top - _line_gap


## A copy of [param shape], the OptionTemplate's box, filled with [param fill].
static func _filled(shape: StyleBoxFlat, fill: Color) -> StyleBoxFlat:
	var box := shape.duplicate() as StyleBoxFlat
	box.bg_color = fill
	return box
