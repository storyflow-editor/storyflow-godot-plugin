@tool
extends Control
## The Dialogue Wheel's ring, the Wheel part of storyflow_dialogue_wheel.tscn: up to six options on the segments of a
## ring lying tilted back around a raised hub, each with a leader line out to its label. In the hub the pointer turns
## to the highlighted option. The template, storyflow_dialogue_wheel.gd, gives it the options ([method show_options])
## and the highlight ([method highlight]).
##
## Every point, box, angle and pointer transform comes from storyflow_wheel_layout.gd, the port of StoryFlow Editor's
## runtime-layout.js, for this Control's size and [member label_gap]. Every colour comes from the exports below, which
## the template's list of seven or more options wears too, so one value restyles both. As in Play, the rims take the
## normal fill with its alpha and the hub's near edge takes its colour, while the pointer takes the hover text colour.
## Neither the rims nor the pointer has a colour of its own. The back and the leaders' edges, which keep the wheel
## readable over a light scene, take [member back_fill] and [member edge_color]. [method _draw] paints in the order
## Play appends the parts: the back, its fill and then the line round it; each option's segment, its shade, its
## leader's edge and its leader; the slots no option takes and the two stretches that close the ring, each with its
## shade; the hub; the outer rim, then the inner one; the pointer's rest circle, then its arrow. The
## labels are the Labels OptionLabel1 to OptionLabel6 under it, whose font and size the scene sets: the Wheel places,
## aligns and colours them, a label with a LabelSettings through a copy of its own ([method ink_label]).
##
## The Wheel makes a button for each option, Option1 to Option6, at its segment's box. A button takes a point on its
## segment's polygon, in its label's box, on its share of the hub or on the band along its leader line, the layout's
## hubHit and leaderHit, so hovering or clicking any of them acts on the option. The two draw nothing. The rest of the
## Wheel lets the mouse through: the slots no option takes, the stretches and the hub outside the options' slices. An option's segment, leader and label wear the hover colours while it is highlighted, so
## they agree with the pointer and the keys. The base highlights an option as the mouse enters it or first moves over
## it; a button's own hover state lights nothing.
##
## The pointer follows the highlight. From rest it slides out of the hub to the highlighted option; out already, it
## turns there the short way round; both take WHEEL_POINTER.TURN_MS, easing out. From rest onto another angle it
## first faces the option at once, with no sweep. It goes back to rest WHEEL_POINTER.REST_DELAY_MS after the
## highlight goes, unless another option is highlighted first. A new line's wheel starts at rest at angle 0.
##
## In the Godot editor the Wheel only draws: the ring at rest with [constant PREVIEW_OPTIONS] options and none lit, as
## Play shows a line's wheel before the player hovers it, from the exports for this Control's size. It makes no
## buttons, moves no label and starts nothing, so saving the scene writes what it read. A change to an export the
## ring draws with redraws it at once.

const WheelLayout = preload("res://addons/storyflow/ui/templates/shared/storyflow_wheel_layout.gd")
## Points along each spoke of a section's shade, from its inner arc to its outer one, so the shade's straight steps
## between them follow its ramps.
const SHADE_STEPS := 8
## Steps down the hub's gradient.
const HUB_STEPS := 32
## Points round each rim and the rest circle.
const ELLIPSE_POINTS := 96
## The options the ring shows in the Godot editor: six fill every slot.
const PREVIEW_OPTIONS := 6
## The meta of a label holding the copy of its LabelSettings that [method ink_label] made for it alone.
const OWN_SETTINGS := &"storyflow_own_label_settings"


## One option's hit area: a button at its segment's box that takes a point on the segment's polygon, in its label's
## box, on its share of the hub or on the band along its leader, so hovering or clicking any of them acts on the
## option. It draws nothing: the Wheel paints it.
class Segment extends Button:
	## The segment's outline in this button's box.
	var outline := PackedVector2Array()
	## The option's share of the hub and the band along its leader line on to its label, each an outline in this
	## button's box, past its edges: the layout's hubHit and leaderHit.
	var hub_outline := PackedVector2Array()
	var leader_outline := PackedVector2Array()
	## The option's label, beside this button under the Wheel.
	var label: Control = null

	func _has_point(point: Vector2) -> bool:
		for shape in [outline, hub_outline, leader_outline]:
			if Geometry2D.is_point_in_polygon(point, shape):
				return true
		return label != null and label.visible and label.get_rect().has_point(point + position)


## The fills an option's segment, its leader and its row in the list of seven or more options wear. The highlighted
## option wears the hover fill. The rims take the normal fill, alpha kept, and the hub's near edge its colour. Each
## export the ring draws with redraws it when it changes.
@export var normal_fill := Color("#8291a28c"):
	set(value):
		normal_fill = value
		queue_redraw()
@export var hover_fill := Color("#ff8a1fd9"):
	set(value):
		hover_fill = value
		queue_redraw()
## The fill of the slots no option takes and of the two stretches that close the ring.
@export var disabled_fill := Color("#8291a233"):
	set(value):
		disabled_fill = value
		queue_redraw()
## The colours an option's label and its row's text wear. The highlighted option wears the hover colour, which the
## pointer is drawn in too: its arrow and its rest circle, which it dims. At run time a change colours the labels again.
@export var normal_text := Color("#fcfdfe"):
	set(value):
		normal_text = value
		queue_redraw()
		if not _in_editor():
			_paint()
@export var hover_text := Color("#ff8a1f"):
	set(value):
		hover_text = value
		queue_redraw()
		if not _in_editor():
			_paint()
## The hub's far (top) colour, drawn at the layout's HUB.FAR alpha. The hub fades to the normal fill's colour at
## HUB.NEAR alpha at its near edge.
@export var hub_color := Color("#07090c"):
	set(value):
		hub_color = value
		queue_redraw()
## The back's fill, under the whole ring and its hub, inside the outer edge's ellipse. It defaults to the layout's
## BACK_COLOR, black at WHEEL.BACK.ALPHA.
@export var back_fill := Color(0, 0, 0, 0.55):
	set(value):
		back_fill = value
		queue_redraw()
## The dark edge: the line round the back, just outside the ring, and along both sides of each leader and past its
## end, the same in every state. It defaults to the layout's EDGE_COLOR, black at WHEEL.EDGE.ALPHA.
@export var edge_color := Color(0, 0, 0, 0.8):
	set(value):
		edge_color = value
		queue_redraw()
## The space between a leader's end and its label. At run time a change places the labels again.
@export var label_gap := 16.0:
	set(value):
		label_gap = value
		queue_redraw()
		if is_node_ready() and not _in_editor():
			_layout()

## Every slot, in the order Play paints those no option takes: slots(6) names all six.
var _all_slots: Array = WheelLayout.slots(6)
## The slots of the options on the wheel, in option order.
var _slots: Array = []
## The wheel for this size (WheelLayout.geometry).
var _geometry := {}
## Each option's button and its label, Option1 first.
var _segments: Array = []
var _labels: Array = []
## The highlighted option, -1 for none.
var _lit := -1
## The angle the pointer's next turn starts from (left unwrapped) and whether it is out: runtime-widgets.js's
## __sfAngle and __sfOut.
var _pointer_angle := 0.0
var _pointer_out := false
## The pointer as drawn: its angle, how far the arrow is out (0 at rest, 1 out) and how far the rest circle has gone
## (0 at rest, 1 gone).
var _angle := 0.0
var _arrow := 0.0
var _circle := 0.0
## Where the pointer's motion goes from and to, as [angle, arrow, circle].
var _motion_from := [0.0, 0.0, 0.0]
var _motion_to := [0.0, 0.0, 0.0]
var _turn_tween: Tween = null
var _rest_tween: Tween = null


func _ready() -> void:
	# In the Godot editor the Wheel only draws (_draw_preview).
	if _in_editor():
		return
	var none := StyleBoxEmpty.new()
	for i in _all_slots.size():
		var segment := Segment.new()
		segment.name = "Option%d" % (i + 1)
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			segment.add_theme_stylebox_override(state, none)
		segment.label = get_node("OptionLabel%d" % (i + 1))
		add_child(segment)
		_segments.append(segment)
		_labels.append(segment.label)
	resized.connect(_layout)
	show_options([], true)


## Puts [param texts], one option each, on the slots WheelLayout.slots gives for their count: none for none, and
## none for seven or more, which the template lists instead. With [param fresh], for a new line, the pointer starts at
## rest at angle 0, as Play builds each line's wheel anew. Otherwise a pointer no motion moves goes where its last
## motion was taking it: the template stops the motions where they are when it lets its component go, and shows the
## same line again when it takes one.
func show_options(texts: Array, fresh: bool) -> void:
	var slots = WheelLayout.slots(texts.size())
	_slots = slots if slots != null else []
	if _lit >= _slots.size():
		_lit = -1
	for i in _segments.size():
		var used := i < _slots.size()
		_segments[i].visible = used
		_labels[i].visible = used
		if used:
			_labels[i].text = texts[i]
	if fresh:
		_rest_now()
	elif not (_running(_turn_tween) or _running(_rest_tween)):
		_settle_pointer()
	_layout()
	_paint()


## The buttons of the options on the wheel, Option1 first.
func options() -> Array:
	return _segments.slice(0, _slots.size())


## Whether [param count] options fit the ring: six or fewer.
static func holds(count: int) -> bool:
	return WheelLayout.slots(count) != null


## Lights the option at [param index] (-1 for none) and sends the pointer to it, or back to rest a moment after the
## highlight goes. Gives the tween that moves the pointer for the template to register, or null when nothing moves.
func highlight(index: int) -> Tween:
	_lit = index if index >= 0 and index < _slots.size() else -1
	_paint()
	if _lit < 0:
		return _rest_later()
	return _point_at(WheelLayout.slot_angle(_slots[_lit]))


## Whether the Wheel runs in the Godot editor, where it only draws [method _draw_preview]. A test overrides it to
## stand in for the editor.
func _in_editor() -> bool:
	return Engine.is_editor_hint()


## Whether the option at [param index] wears the hover look: whether it is highlighted. A segment's own hover and press
## states don't count, since one a new line keeps under a still mouse stays hovered for Godot with no highlight.
func _is_lit(index: int) -> bool:
	return index == _lit


## Colours the labels of the options lit now and redraws the ring. Runs whenever the highlight moves and whenever the
## options change.
func _paint() -> void:
	for i in _slots.size():
		ink_label(_labels[i], hover_text if _is_lit(i) else normal_text)
	queue_redraw()


## Colours [param label]'s text [param ink], for an option's label here and for a row's text in the template's list.
## A label with a LabelSettings draws in that resource's font colour over any theme colour, and a label copied from
## another, as a row's is, shares its resource. So such a label first gets a copy of its own, which then takes the
## colour each time. Any other label takes the colour as a theme override.
static func ink_label(label: Label, ink: Color) -> void:
	var settings := label.label_settings
	if settings == null:
		if label.get_theme_color("font_color") != ink:
			label.add_theme_color_override("font_color", ink)
		return
	if settings.font_color == ink:
		return
	if not label.has_meta(OWN_SETTINGS) or label.get_meta(OWN_SETTINGS) != settings:
		settings = settings.duplicate() as LabelSettings
		label.label_settings = settings
		label.set_meta(OWN_SETTINGS, settings)
	settings.font_color = ink


## Places each option's button on its segment's box, with its share of the hub and the band along its leader in that
## box, and its label at its anchor for this size: a right label left aligned from its x, a left one right aligned up to
## its end, each centred on its y, since the scene grows it both ways.
func _layout() -> void:
	_geometry = WheelLayout.geometry(size.x, size.y, label_gap)
	for i in _slots.size():
		var part: Dictionary = _geometry.slots[_slots[i]]
		var segment: Segment = _segments[i]
		segment.position = part.box.position
		segment.size = part.box.size
		segment.outline = part.points
		segment.hub_outline = _placed(part.hubHit, part.box.position)
		segment.leader_outline = _placed(part.leaderHit, part.box.position)
		var label: Label = _labels[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if part.label.align == "left" else HORIZONTAL_ALIGNMENT_RIGHT
		label.offset_left = part.label.x
		label.offset_right = part.label.x + part.label.width
		label.offset_top = part.label.y
		label.offset_bottom = part.label.y
	queue_redraw()


# =============================================================================
# The pointer
# =============================================================================

## Out already, turns the pointer the short way round to [param angle]; at rest facing it, slides out; at rest facing
## another angle, faces it at once and slides out.
func _point_at(angle: float) -> Tween:
	_end(_rest_tween)
	var turn := WheelLayout.pointer_turn(_pointer_angle, angle)
	if _pointer_out and is_equal_approx(turn, _pointer_angle):
		return null
	if _pointer_out or is_equal_approx(turn, _pointer_angle):
		_pointer_angle = turn
	else:
		_pointer_angle = angle
		_angle = angle
		_arrow = 0.0
	_pointer_out = true
	_end(_turn_tween)
	_motion_from = [_angle, _arrow, _circle]
	_motion_to = [_pointer_angle, 1.0, 1.0]
	_turn_tween = create_tween()
	_ease(_turn_tween)
	return _turn_tween


## Sends the pointer back to rest at its angle REST_DELAY_MS from now, the circle coming back as the arrow slides home.
func _rest_later() -> Tween:
	_end(_rest_tween)
	if not _pointer_out:
		return null
	_rest_tween = create_tween()
	_rest_tween.tween_interval(WheelLayout.WHEEL_POINTER.REST_DELAY_MS / 1000.0)
	_rest_tween.tween_callback(_begin_rest)
	_ease(_rest_tween)
	return _rest_tween


func _begin_rest() -> void:
	_end(_turn_tween)
	_pointer_out = false
	_motion_from = [_angle, _arrow, _circle]
	_motion_to = [_pointer_angle, 0.0, 0.0]


## Puts the pointer at once where its motions take it: out at the lit option, or at rest at its angle with none lit.
func _settle_pointer() -> void:
	_pointer_out = _lit >= 0
	_angle = _pointer_angle
	_arrow = 1.0 if _pointer_out else 0.0
	_circle = _arrow
	queue_redraw()


## Puts the pointer at rest at angle 0 at once.
func _rest_now() -> void:
	_end(_turn_tween)
	_end(_rest_tween)
	_pointer_angle = 0.0
	_pointer_out = false
	_angle = 0.0
	_arrow = 0.0
	_circle = 0.0
	queue_redraw()


## Adds the pointer's motion to [param tween]: TURN_MS, easing out quadratically (E12).
func _ease(tween: Tween) -> void:
	tween.tween_method(_move_pointer, 0.0, 1.0, WheelLayout.WHEEL_POINTER.TURN_MS / 1000.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _move_pointer(progress: float) -> void:
	_angle = lerpf(_motion_from[0], _motion_to[0], progress)
	_arrow = lerpf(_motion_from[1], _motion_to[1], progress)
	_circle = lerpf(_motion_from[2], _motion_to[2], progress)
	queue_redraw()


static func _end(tween: Tween) -> void:
	if tween and tween.is_valid():
		tween.kill()


static func _running(tween: Tween) -> bool:
	return tween != null and tween.is_valid() and tween.is_running()


# =============================================================================
# Drawing
# =============================================================================

func _draw() -> void:
	if _in_editor():
		_draw_preview()
		return
	if _slots.is_empty():
		return
	_draw_ring(_slots, _is_lit)
	_draw_pointer(hover_text)


## What the Godot editor shows: the ring at rest, its back and its leaders' edges included, with
## [constant PREVIEW_OPTIONS] options and none lit, for this Control's size and the exports. It sets only the unsaved
## geometry the drawing reads. The pointer rests, since nothing in the editor moves it, and no label is touched, so the
## ring shows no text.
func _draw_preview() -> void:
	_geometry = WheelLayout.geometry(size.x, size.y, label_gap)
	_draw_ring(WheelLayout.slots(PREVIEW_OPTIONS), func(_index: int) -> bool: return false)
	_draw_pointer(hover_text)


## The ring with an option on each of [param slots], in order: under everything the back; each option's segment in
## the hover fill where [param lit] says so for its index and in the normal fill otherwise, with its shade, its
## leader's edge and its leader; the slots no option takes and the two stretches, each with its shade; the hub; the
## outer rim, then the inner one, both in the normal fill.
func _draw_ring(slots: Array, lit: Callable) -> void:
	_draw_back(back_fill, edge_color)
	for i in slots.size():
		var part: Dictionary = _geometry.slots[slots[i]]
		var fill: Color = hover_fill if lit.call(i) else normal_fill
		_draw_section(part, fill)
		_draw_edge(part, edge_color)
		draw_colored_polygon(_placed(part.leader), WheelLayout.leader_color(fill))
	for slot in _all_slots:
		if not slots.has(slot):
			_draw_section(_geometry.slots[slot], disabled_fill)
	_draw_section(_geometry.stretches.top, disabled_fill)
	_draw_section(_geometry.stretches.bottom, disabled_fill)
	_draw_hub()
	_draw_rim("outer", normal_fill)
	_draw_rim("inner", normal_fill)


## The back: [param fill] inside the outer edge's ellipse about the ring's centre, and [param line] in the band from
## there out to the ellipse WheelLayout.back_rect gives, EDGE.WIDTH larger every way, as the runtime's wheelBackCss
## draws its border inward and stops its fill at it. The band's inner edge runs through the fill's own points, so the
## two meet with no gap and never overlap.
func _draw_back(fill: Color, line: Color) -> void:
	var rings := _back_rings()
	var inside: PackedVector2Array = rings[0]
	var outside: PackedVector2Array = rings[1]
	draw_colored_polygon(inside, fill)
	var count := inside.size()
	var points := inside + outside
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(line)
	var indices := PackedInt32Array()
	for i in count:
		var j := (i + 1) % count
		indices.append_array([i, count + i, j, j, count + i, count + j])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)


## The back's two ellipses, as [code][inside, outside][/code]: the outer edge's, which the fill takes, and the one
## WheelLayout.back_rect gives, EDGE.WIDTH larger every way, point for point.
func _back_rings() -> Array:
	var box := WheelLayout.back_rect(_geometry)
	var width: float = WheelLayout.WHEEL.EDGE.WIDTH
	var radii := box.size / 2.0
	return [_ellipse(box.get_center(), radii - Vector2(width, width)), _ellipse(box.get_center(), radii)]


## A slot's leader's dark edge in [param ink]: its [code]edge[/code], the leader's outline EDGE.WIDTH wider on each
## side and longer at its end, under the leader and the same in every state.
func _draw_edge(part: Dictionary, ink: Color) -> void:
	draw_colored_polygon(_placed(part.edge), ink)


## A segment or a stretch in [param fill], its shade over it: the light, then the shadow.
func _draw_section(part: Dictionary, fill: Color) -> void:
	var outline := _placed(part)
	draw_colored_polygon(outline, fill)
	var shade := WheelLayout.shade(_geometry, part.box)
	_draw_shade(outline, part.box.position, shade.light, Color.WHITE)
	_draw_shade(outline, part.box.position, shade.dark, Color.BLACK)


## One layer of a section's shade: [param ink] at the alpha the layer's radial gradient has at each point of a mesh
## over the section's [param outline], its outer arc and then its inner arc back. [param corner] is the section's box's
## corner, which the layer's centre is measured from.
func _draw_shade(outline: PackedVector2Array, corner: Vector2, layer: Dictionary, ink: Color) -> void:
	var spokes := outline.size() >> 1
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for j in spokes:
		var outer := outline[j]
		var inner := outline[outline.size() - 1 - j]
		for k in SHADE_STEPS + 1:
			var point := inner.lerp(outer, float(k) / SHADE_STEPS)
			points.append(point)
			colors.append(Color(ink, _shade_alpha(layer, point - corner)))
	var indices := PackedInt32Array()
	var row := SHADE_STEPS + 1
	for j in spokes - 1:
		for k in SHADE_STEPS:
			var a := j * row + k
			indices.append_array([a, a + row, a + 1, a + 1, a + row, a + row + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)


## The hub's ellipse, filled top to bottom from [member hub_color] at the layout's HUB.FAR alpha to the normal fill's
## colour at HUB.NEAR, the two mixed premultiplied as a CSS gradient mixes them.
func _draw_hub() -> void:
	var box := WheelLayout.hub_rect(_geometry)
	var hub: Dictionary = WheelLayout.WHEEL.HUB
	var far := Color(hub_color, hub.FAR)
	var near := Color(normal_fill, hub.NEAR)
	var centre := box.get_center()
	var radii := box.size / 2.0
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in HUB_STEPS + 1:
		var turn := PI * i / HUB_STEPS
		var y := centre.y - radii.y * cos(turn)
		var colour := _mix(far, near, (y - box.position.y) / box.size.y)
		for side in [-1.0, 1.0]:
			points.append(Vector2(centre.x + side * radii.x * sin(turn), y))
			colors.append(colour)
	var indices := PackedInt32Array()
	for i in HUB_STEPS:
		var a := 2 * i
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)


## The [param edge] rim, "outer" or "inner", in [param ink]: a line WHEEL.RIM wide just inside the ellipse of
## WheelLayout.rim_rect, as a CSS border draws it.
func _draw_rim(edge: String, ink: Color) -> void:
	var box := WheelLayout.rim_rect(_geometry, edge)
	var width: float = WheelLayout.WHEEL.RIM
	var points := _ellipse(box.get_center(), (box.size - Vector2(width, width)) / 2.0)
	points.append(points[0])
	draw_polyline(points, ink, width, true)


## The pointer in [param ink]: the rest circle, shrinking and fading as the arrow comes out, then the arrow, turned to
## its angle and slid out along it in the ring's tilted plane as wheelPointerTurnCss transforms it.
func _draw_pointer(ink: Color) -> void:
	var pointer: Dictionary = WheelLayout.WHEEL_POINTER
	var circle_alpha := lerpf(pointer.REST_OPACITY, 0.0, _circle)
	if circle_alpha > 0.0:
		var circle := WheelLayout.pointer_circle_rect(_geometry)
		var radii := circle.size / 2.0 * lerpf(1.0, pointer.IN_SCALE, _circle)
		draw_colored_polygon(_ellipse(circle.get_center(), radii), Color(ink, ink.a * circle_alpha))
	if _arrow <= 0.0:
		return
	var box := WheelLayout.pointer_box(_geometry)
	var grow := lerpf(pointer.IN_SCALE, 1.0, _arrow)
	var turned := Transform2D(0.0, box.get_center()) * Transform2D(0.0, Vector2(1.0, WheelLayout.WHEEL.TILT), 0.0, Vector2.ZERO) \
		* Transform2D(deg_to_rad(_angle), Vector2.ZERO) \
		* Transform2D(0.0, Vector2(grow, grow), 0.0, Vector2(WheelLayout.pointer_out(_geometry) * _arrow, 0.0)) \
		* Transform2D(0.0, -box.size / 2.0)
	draw_colored_polygon(turned * WheelLayout.pointer_points(_geometry), Color(ink, ink.a * _arrow))


## [param shape]'s outline on the Wheel: its points, which are in its box, moved to the box's place. With
## [param origin], measured from there instead.
static func _placed(shape: Dictionary, origin := Vector2.ZERO) -> PackedVector2Array:
	return Transform2D(0.0, shape.box.position - origin) * shape.points


## The alpha a shade [param layer] has at [param point], measured from its box's corner: by how far the point lies
## from the layer's centre towards its ellipse, held at the first stop's alpha inside it and the last one's past it.
static func _shade_alpha(layer: Dictionary, point: Vector2) -> float:
	var reach: float = ((point - layer.at) / layer.radii).length()
	var stops: Array = layer.stops
	if reach <= stops[0][0]:
		return stops[0][1]
	for i in range(1, stops.size()):
		if reach <= stops[i][0]:
			return lerpf(stops[i - 1][1], stops[i][1], (reach - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]))
	return stops[stops.size() - 1][1]


## The colour [param t] of the way from [param from] to [param to] when they mix premultiplied.
static func _mix(from: Color, to: Color, t: float) -> Color:
	var alpha := lerpf(from.a, to.a, t)
	var rgb := (Vector3(from.r, from.g, from.b) * from.a).lerp(Vector3(to.r, to.g, to.b) * to.a, t) / alpha
	return Color(rgb.x, rgb.y, rgb.z, alpha)


## [constant ELLIPSE_POINTS] points round the ellipse of [param radii] about [param centre].
static func _ellipse(centre: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in ELLIPSE_POINTS:
		var turn := TAU * i / ELLIPSE_POINTS
		points.append(centre + Vector2(cos(turn), sin(turn)) * radii)
	return points
