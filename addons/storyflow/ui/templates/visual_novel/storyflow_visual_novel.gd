extends "res://addons/storyflow/ui/templates/shared/storyflow_template_ui.gd"
## The Visual Novel dialogue template of StoryFlow Editor's Library: the scene's background over the whole stage, the
## speaker's portrait standing large at the bottom centre, a dark text box along the bottom with a gold name plate on
## its top edge and the options in a centred list above the box. Back and Leave sit at the top of the box's right
## column and the Continue chevron at its bottom.
##
## The look lives in storyflow_visual_novel.tscn and this script holds behaviour only. The option rows are copies of
## the scene's hidden OptionTemplate, named Option1, Option2 and so on, so restyling a row means editing that row. The
## Background draws the line's picture or the last one the story set; it hides without one. The Portrait draws the
## speaker's picture contained in its square and standing on the square's bottom edge; it hides for narration and for
## a speaker without one. The plate hides for narration. The Line keeps the line's breaks and shows each of its text
## blocks on a line of its own after it. It cuts what passes the lines the scene lets it show. The base,
## storyflow_template_ui.gd, does the keys, the highlight, the clicks, Back, Leave and the fades.

## The white space StoryFlow Editor collapses in an option's text and the speaker's name (CSS white-space: normal).
var _white_space := RegEx.create_from_string("[ \\t\\n\\r\\f]+")
## The option rows on screen, Option1 first.
var _rows: Array = []

@onready var _background: TextureRect = %Background
@onready var _portrait: AspectRatioContainer = %Portrait
@onready var _picture: TextureRect = %Picture
@onready var _speaker: Control = %Speaker
@onready var _speaker_name: Label = %SpeakerName
@onready var _line: Label = %Line
@onready var _options: Container = %Options
@onready var _option_template: Button = %Options.get_node(^"OptionTemplate")
@onready var _continue: Control = %Continue


func _show_state(state: StoryFlowDialogueState, _how: String) -> void:
	_background.texture = state.image
	_background.visible = state.image != null
	_show_portrait(state.character.image if state.character else null)
	_speaker_name.text = _collapse(state.character.name) if state.character else ""
	_speaker.visible = not _speaker_name.text.is_empty()
	_line.text = _line_text(state)
	_show_options(state.options)
	# The Options show while the line has options and the Continue while a click goes on from it.
	_options.visible = not state.options.is_empty()
	_continue.visible = can_advance_now()


func _option_controls() -> Array:
	return _rows


## The highlighted row wears its hover look, as the pointer would give it. The others wear their own.
func _on_highlight_changed(index: int) -> void:
	for i in _rows.size():
		_dress(_rows[i], i == index)


## Shows [param picture] in the Portrait, contained in its square and standing on its bottom edge. Without one the
## Portrait hides.
func _show_portrait(picture: Texture2D) -> void:
	var picture_size := picture.get_size() if picture else Vector2.ZERO
	_portrait.visible = picture_size.x > 0.0 and picture_size.y > 0.0
	if _portrait.visible:
		_portrait.ratio = picture_size.x / picture_size.y
	_picture.texture = picture


## The line's text, then its text blocks, each on a line of its own; an empty part takes none.
static func _line_text(state: StoryFlowDialogueState) -> String:
	var parts := PackedStringArray()
	if not state.text.is_empty():
		parts.append(state.text)
	for block in state.text_blocks:
		if not block.text.is_empty():
			parts.append(block.text)
	return "\n".join(parts)


## [param text] with each run of white space made one space and none at either end.
func _collapse(text: String) -> String:
	return _white_space.sub(text, " ", true).strip_edges()


## Keeps one row per option, each showing its option's text. A row the last line had is kept.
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
		(_rows[i].get_node(^"Text") as Label).text = _collapse(options[i].text)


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
