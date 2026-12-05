extends "res://addons/storyflow/ui/templates/shared/storyflow_template_ui.gd"
## The Subtitles dialogue template of StoryFlow Editor's Library: the line at the bottom centre, the replies
## above it and a footer at the bottom right holding ShowReplies, Leave and Back, drawn over the game with no
## background.
##
## The look lives in storyflow_subtitles.tscn and this script holds behaviour only. The option rows are copies
## of the scene's hidden OptionTemplate, named Option1, Option2 and so on, so restyling a row means editing that
## row. The Line is as wide as the scene draws it, centred in the Column, whose offsets are the margins the Line
## keeps from the stage's edges: on a stage too narrow for the Line and its margins it narrows to the Column. The
## replies hang above the Line at their own width, however tall its text makes it. The base,
## storyflow_template_ui.gd, makes the rows and does the keys, the highlight, the clicks, Back, Leave and the fades.

## What ShowReplies reads on a line it goes on from.
@export var skip_line_text := "Skip line"

## The Line's width as the scene draws it: the widest it gets.
var _line_width := 0.0

@onready var _column: Control = %Column
@onready var _line: Control = %Line
@onready var _line_text: Label = %LineText
@onready var _replies: Control = %Replies
@onready var _show_replies: Button = %ShowReplies


func _ready() -> void:
	_show_replies.pressed.connect(advance)
	_line_width = _line.offset_right - _line.offset_left
	_column.resized.connect(_fit_line)
	_line.resized.connect(_hang_replies)
	_fit_line()
	_hang_replies()


func _show_state(state: StoryFlowDialogueState, _how: String) -> void:
	_line_text.text = _collapse(_subtitle(state))
	# An empty line shows no text, so the Line shrinks to its padding.
	_line_text.visible = not _line_text.text.is_empty()
	_show_rows(state.options.map(func(option) -> String: return _collapse(option.text)))
	# R37: "Skip line" on a line without options that can go on, "Show replies" on a line with options until
	# they show, hidden once they show. The options show at line entry (there is no typewriter), so a line with
	# options hides it at once, as does a line that can't go on.
	_show_replies.text = skip_line_text
	_show_replies.visible = can_advance_now()


func _option_controls() -> Array:
	return _rows


## The highlighted row wears its hover look, as the pointer would give it. The others wear their own.
func _on_highlight_changed(index: int) -> void:
	for i in _rows.size():
		_dress(_rows[i], i == index)


## The line as StoryFlow Editor's subtitle shows it: "Speaker: text", the text alone for narration and nothing
## while the line has no text.
static func _subtitle(state: StoryFlowDialogueState) -> String:
	if state.text.is_empty():
		return ""
	var speaker := state.character.name if state.character else ""
	return state.text if speaker.is_empty() else "%s: %s" % [speaker, state.text]


## Makes the Line as wide as the scene draws it or as the Column, whichever is less, centred in the Column.
func _fit_line() -> void:
	var width := minf(_line_width, _column.size.x)
	_line.offset_left = -width / 2.0
	_line.offset_right = width / 2.0


## Hangs the replies from the Line's top, wherever its height and its offsets put it. The Column is 0 tall, so
## its bottom, where the replies are anchored, is its origin.
func _hang_replies() -> void:
	_replies.offset_top = _line.position.y
	_replies.offset_bottom = _line.position.y
