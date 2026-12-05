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
## a speaker without one. The plate hides for narration. The Line keeps the line's breaks, a CRLF as one, and shows each
## of its text blocks on a line of its own after it. It cuts what passes the lines the scene lets it show. The base,
## storyflow_template_ui.gd, makes the rows and does the keys, the highlight, the clicks, Back, Leave and the fades.

@onready var _background: TextureRect = %Background
@onready var _portrait: AspectRatioContainer = %Portrait
@onready var _picture: TextureRect = %Picture
@onready var _speaker: Control = %Speaker
@onready var _speaker_name: Label = %SpeakerName
@onready var _line: Label = %Line
@onready var _options: Container = %Options
@onready var _continue: Control = %Continue


func _show_state(state: StoryFlowDialogueState, _how: String) -> void:
	_background.texture = state.image
	_background.visible = state.image != null
	_show_portrait(state.character.image if state.character else null)
	_speaker_name.text = _collapse(state.character.name) if state.character else ""
	_speaker.visible = not _speaker_name.text.is_empty()
	_line.text = _line_text(state)
	_show_rows(state.options.map(func(option) -> String: return _collapse(option.text)))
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


## The line's text, then its text blocks, each on a line of its own; an empty part takes none. A CRLF becomes a LF, so
## it is one break: Godot 4.6 breaks a Label at its CR too.
static func _line_text(state: StoryFlowDialogueState) -> String:
	var parts := PackedStringArray()
	if not state.text.is_empty():
		parts.append(state.text)
	for block in state.text_blocks:
		if not block.text.is_empty():
			parts.append(block.text)
	return "\n".join(parts).replace("\r\n", "\n")
