class_name StoryFlowWheelLayout
extends RefCounted

## The Dialogue Wheel's geometry: a port of the wheel helpers of StoryFlow Editor's runtime-layout.js,
## the one home of the wheel's proportions, so the templates draw the ring the editor draws.
## tests/test_wheel_layout.gd holds it to the golden the editor writes from that file
## (tests/fixtures/wheel-golden.json).
##
## The wheel is a thin ring of six segments around a hub, lying tilted back, each option's label
## outside its segment at the end of a leader line. Lengths are in the units of the size
## [method geometry] is given. Angles are in degrees, 0 pointing right and y down. Numbers are rounded
## to a thousandth where the runtime rounds them, the way JavaScript's [code]Math.round[/code] rounds.

## The wheel's proportions, as runtime-layout.js gives them.
##
## The ring's size follows the widget's height, or its width where that is narrower: the outer radius
## is the smaller of [code]OUTER[/code] of the height and [code]OUTER_W[/code] of the width.
## [code]INNER[/code] is the inner radius over the outer one. Everything on the ring lies in its plane,
## squashed to [code]TILT[/code] of its height; the labels stay upright. The hub is raised: its centre
## sits [code]RISE[/code] outer radii above the ring's, so the ring's far side is thinner than its near
## side. The inner edge, its rim, the hub, the pointer and the shadow centre on the hub's centre; the
## outer edge, its rim, the leaders' starts, the labels' heights and the light on the ring's.
##
## [code]GAP_DEG[/code] is the gap between neighbouring sections, [code]ARC_POINTS[/code] the points
## along each of a section's two arcs and [code]RIM[/code] the width of the lines along the ring's two
## edges. [code]WIDTH[/code] by [code]HEIGHT[/code] is the templates' wheel in the 1080 design frame.
##
## A leader line is [code]LEADER.WIDTH[/code] wide. It starts [code]LEADER.GAP[/code] outer radii
## outside its segment's middle, slants to its label's height [code]LEADER.REACH[/code] outer radii
## beyond the ring's side, then runs level for [code]LEADER.TAIL[/code] outer radii. A band
## [code]LEADER.HIT[/code] wide along it, on across the gap to its label, takes the mouse for its option:
## the line is too thin to aim at.
##
## [code]HUB[/code] fills the hub top to bottom, from [code]HUB.COLOR[/code] at alpha
## [code]HUB.FAR[/code] to the rows' normal fill at alpha [code]HUB.NEAR[/code] ([method hub_fill]).
## [code]SHADE[/code] lies over every section in every state ([method shade]). Its light is white, from
## nothing at [code]SHADE.LIGHT_FROM[/code] of the outer edge's ellipse to [code]SHADE.LIGHT[/code] at
## the edge. Over the light, its shadow is black, from [code]SHADE.DARK[/code] at the hub's edge to
## nothing at [code]SHADE.DARK_TO[/code] times the hub's ellipse.
##
## [code]BACK[/code] and [code]EDGE[/code] keep the wheel readable over a light scene and leave it as it
## is over a dark one. The back lies under the whole ring and its hub: black at [code]BACK.ALPHA[/code]
## inside the outer edge's ellipse ([method back_rect]). The edge is a line, black at
## [code]EDGE.ALPHA[/code] and [code]EDGE.WIDTH[/code] wide: round the back, just outside the ring's
## outer edge, and along both sides of each leader line and past its end.
const WHEEL := {
	"OUTER": 0.48, "OUTER_W": 0.14, "INNER": 0.82, "TILT": 0.5, "RISE": 0.04, "GAP_DEG": 1.5, "ARC_POINTS": 8, "RIM": 1, "WIDTH": 1100, "HEIGHT": 320,
	"LEADER": {"WIDTH": 2, "GAP": 0, "REACH": 0.4, "TAIL": 0.12, "HIT": 16},
	"HUB": {"COLOR": "#07090c", "FAR": 0.78, "NEAR": 0.26},
	"SHADE": {"LIGHT": 0.22, "LIGHT_FROM": 0.86, "DARK": 0.45, "DARK_TO": 1.16},
	"BACK": {"ALPHA": 0.55},
	"EDGE": {"WIDTH": 1.5, "ALPHA": 0.8},
}

## The back's fill and the edge's colour, the line round the back and along each leader: black at
## [code]BACK.ALPHA[/code] and at [code]EDGE.ALPHA[/code].
const BACK_COLOR := Color(0.0, 0.0, 0.0, WHEEL.BACK.ALPHA)
const EDGE_COLOR := Color(0.0, 0.0, 0.0, WHEEL.EDGE.ALPHA)

## The wheel's pointer, as runtime-layout.js gives it: at rest a circle in the hub, dimmed to
## [code]REST_OPACITY[/code]; with an option highlighted an arrowhead out of the hub, pointing to the
## middle of that option's segment at full strength. Both lie in the ring's plane, squashed to
## [code]TILT[/code] about the hub's centre.
##
## [code]POINTS[/code] is the arrow's outline pointing right, in outer radii about its own middle with
## y down: the tip, a back corner, the notch and the other back corner. Its box is a square on the hub,
## [code]BOX[/code] outer radii from the middle to each side ([method pointer_box]). Out, the arrow sits
## [code]OUT[/code] outer radii from the hub ([method pointer_out]). It slides there growing from
## [code]IN_SCALE[/code] while the circle, its radius [code]CIRCLE[/code] outer radii, shrinks to
## [code]IN_SCALE[/code] and fades. A turn or a slide takes [code]TURN_MS[/code]. The pointer goes back
## to rest [code]REST_DELAY_MS[/code] after the highlight goes.
const WHEEL_POINTER := {
	"POINTS": [[0.084, 0], [-0.084, -0.096], [-0.036, 0], [-0.084, 0.096]],
	"BOX": 0.1, "OUT": 0.621, "IN_SCALE": 0.35, "CIRCLE": 0.07, "REST_OPACITY": 0.4, "TURN_MS": 150, "REST_DELAY_MS": 450,
}

## Each slot's angles, before the gap is taken off both ends.
const _ANGLES := {
	"right-top": [-75, -25], "right-middle": [-25, 25], "right-bottom": [25, 75],
	"left-top": [205, 255], "left-middle": [155, 205], "left-bottom": [105, 155],
}
## The two stretches that close the ring between the sides, in the same terms. They are never options.
const _STRETCHES := {"top": [255, 285], "bottom": [75, 105]}
## A side's slots for the options it holds: one uses its middle, two the top and bottom, three all.
const _SIDE := {1: ["middle"], 2: ["top", "bottom"], 3: ["top", "middle", "bottom"]}


## The slots [param count] options take, in option order: options 1 to 3 on the right and 4 to 6 on
## the left, each side top to bottom, as an [code]Array[String][/code]. More than six fit no wheel: it
## gives null and the template lists them instead.
static func slots(count: int) -> Variant:
	if count > 6:
		return null
	var names: Array[String] = []
	for side in _SIDE.get(mini(count, 3), []):
		names.append("right-" + side)
	for side in _SIDE.get(count - 3, []):
		names.append("left-" + side)
	return names


## The wheel in a widget of [param width] by [param height], its labels [param gap] after their leader
## lines. The ring's centre is ([code]cx[/code], [code]cy[/code]) and the raised hub's centre
## ([code]cx[/code], [code]hy[/code]); [code]outer[/code] and [code]inner[/code] are the two radii.
##
## [code]slots[/code] holds each of the six slots by name. A slot's [code]box[/code] is its segment's
## bounding box on the widget. Its [code]points[/code] are the segment's outline in that box, along the
## outer arc about the ring's centre and back along the inner one about the hub's. Its
## [code]leader[/code], the line from the segment to the label, has a [code]box[/code] and
## [code]points[/code] the same way, and so has its [code]edge[/code], the leader's dark edge: the same
## line EDGE.WIDTH wider on each side and longer at its end. Its [code]label[/code] runs from
## [code]x[/code], its left edge, across [code]width[/code], its text aligned as [code]align[/code] says
## ("left" or "right"). The label's [code]y[/code] is its vertical centre, since the runtime's
## wheelLabelCss centres a label on it, so a label of more lines grows up and down.
##
## Two more shapes, each with a [code]box[/code] and [code]points[/code] the same way, draw nothing and
## take the mouse for the slot's option. Its [code]hubHit[/code] is its share of the hub: a slice from
## the hub's centre out along the inner arc its segment ends on, so the two make one wedge. Its
## [code]leaderHit[/code] is a band LEADER.HIT wide along the leader line and on across the gap to the
## label. The keys are the golden's, as the runtime names them.
##
## [code]stretches[/code] holds the [code]top[/code] and [code]bottom[/code] stretches' boxes and points
## the same way.
static func geometry(width: float, height: float, gap: float) -> Dictionary:
	var cx := width / 2.0
	var cy := height / 2.0
	var outer := minf(WHEEL.OUTER * height, WHEEL.OUTER_W * width)
	var inner: float = WHEEL.INNER * outer
	var hy: float = cy - WHEEL.RISE * outer
	var lead: Dictionary = WHEEL.LEADER
	var parts := {}
	for slot in slots(6):
		var angles: Array = _ANGLES[slot]
		var part := _section(cx, cy, hy, outer, inner, angles)
		var mid: float = (angles[0] + angles[1]) / 2.0 * PI / 180.0
		# The label stands upright at its segment's mid-ring height before the tilt.
		var label_y := _px3(cy + (outer + inner) / 2.0 * sin(mid))
		var side := 1.0 if slot.begins_with("right-") else -1.0
		# The leader starts on the tilted ring's outer edge at the segment's middle (LEADER.GAP
		# outside it), bends at the label's height beyond the ring's side and ends level.
		var start := [cx + (1.0 + lead.GAP) * outer * cos(mid), cy + WHEEL.TILT * (1.0 + lead.GAP) * outer * sin(mid)]
		var bend := [cx + side * (1.0 + lead.REACH) * outer, label_y]
		var end := [bend[0] + side * lead.TAIL * outer, label_y]
		var edge: float = end[0] + side * gap
		# Written by key: a property-style write adds a StringName key on Godot 4.6 (a String on 4.3), and the
		# layout's keys are Strings, as the golden's are.
		if side > 0.0:
			part["label"] = {"x": _px3(edge), "y": label_y, "width": _px3(maxf(0.0, width - edge)), "align": "left"}
		else:
			part["label"] = {"x": 0.0, "y": label_y, "width": _px3(maxf(0.0, edge)), "align": "right"}
		part["leader"] = _leader(start, bend, end, side, lead.WIDTH / 2.0)
		part["edge"] = _leader(start, bend, [end[0] + side * WHEEL.EDGE.WIDTH, end[1]], side, lead.WIDTH / 2.0 + WHEEL.EDGE.WIDTH)
		var hub := [[_px3(cx), _px3(hy)]]
		_arc(hub, cx, hy, inner, angles[0] + WHEEL.GAP_DEG / 2.0, angles[1] - WHEEL.GAP_DEG / 2.0)
		part["hubHit"] = _shape(hub)
		part["leaderHit"] = _leader(start, bend, [edge, end[1]], side, lead.HIT / 2.0)
		parts[slot] = part
	return {
		"cx": _px3(cx), "cy": _px3(cy), "hy": _px3(hy), "outer": _px3(outer), "inner": _px3(inner),
		"slots": parts,
		"stretches": {
			"top": _section(cx, cy, hy, outer, inner, _STRETCHES.top),
			"bottom": _section(cx, cy, hy, outer, inner, _STRETCHES.bottom),
		},
	}


## The angle the pointer takes for a [param slot]'s option: the middle of its segment.
static func slot_angle(slot: String) -> float:
	var angles: Array = _ANGLES[slot]
	return (angles[0] + angles[1]) / 2.0


## The angle that reaches [param to] from [param from] the short way round, at most half a turn away,
## a half turn going the negative way. It is left unwrapped (350 to 0 gives 360), so a turn from
## [param from] to it takes that way.
static func pointer_turn(from: float, to: float) -> float:
	return from + fmod(fmod(to - from, 360.0) + 540.0, 360.0) - 180.0


## A leader line's colour from its segment's [param fill] for the state: the fill at full strength.
## The runtime drops an 8-digit hex fill's alpha; every Color here has one.
static func leader_color(fill: Color) -> Color:
	return Color(fill, 1.0)


## The hub's fill, top to bottom, as [code][far, near][/code]: [code]HUB.COLOR[/code] at alpha
## [code]HUB.FAR[/code] at its far (top) edge to the rows' normal [param fill], its own alpha dropped,
## at alpha [code]HUB.NEAR[/code] at its near (bottom) edge. The runtime falls back to
## [code]HUB.COLOR[/code] at both ends for a fill that isn't a hex colour; every Color here counts.
static func hub_fill(fill: Color) -> Array:
	return [Color(Color.html(WHEEL.HUB.COLOR), WHEEL.HUB.FAR), Color(fill, WHEEL.HUB.NEAR)]


## The back on [param g] ([method geometry]'s), under everything else of the wheel: the box of the
## outer edge's ellipse about the ring's centre (cx, cy), squashed to TILT, grown by EDGE.WIDTH on
## every side. The back's fill takes the ellipse inside that line and the line takes the band between
## the two ellipses, as the runtime's wheelBackCss draws its border inward and stops its fill at it,
## so the two never add up.
static func back_rect(g: Dictionary) -> Rect2:
	var w: float = WHEEL.EDGE.WIDTH
	var r: float = g.outer
	return Rect2(_px3(g.cx - r - w), _px3(g.cy - WHEEL.TILT * r - w), _px3(2.0 * (r + w)), _px3(2.0 * (WHEEL.TILT * r + w)))


## The hub on [param g] ([method geometry]'s): the box of the inner edge's ellipse about the hub's
## centre (cx, hy), squashed to TILT, which [method hub_fill] fills.
static func hub_rect(g: Dictionary) -> Rect2:
	var r: float = g.inner
	return Rect2(_px3(g.cx - r), _px3(g.hy - WHEEL.TILT * r), _px3(2.0 * r), _px3(2.0 * WHEEL.TILT * r))


## One of the ring's two rims on [param g] ([method geometry]'s), its [param edge] "outer" or
## "inner": the box of that edge's ellipse, the outer about the ring's centre (cx, cy) and the inner
## about the hub's (cx, hy), squashed to TILT. It is the border box of a [code]RIM[/code] wide line
## drawn inward, as the runtime's wheelRimCss draws its border, so the line's outer edge lies on the
## ellipse and the line just inside it, never centred on it.
static func rim_rect(g: Dictionary, edge: String) -> Rect2:
	var r: float = g[edge]
	var y: float = g.hy if edge == "inner" else g.cy
	return Rect2(_px3(g.cx - r), _px3(y - WHEEL.TILT * r), _px3(2.0 * r), _px3(2.0 * WHEEL.TILT * r))


## The pointer's arrow on [param g] ([method geometry]'s): its square box, centred on the hub's centre
## (cx, hy). The runtime's wheelPointerTurnCss transforms the box about its centre, outermost first:
## scaleY(TILT), rotate(the [method pointer_turn] angle), translateX([method pointer_out] out, 0 at
## rest) and scale(1 out, [code]IN_SCALE[/code] at rest). It shows the arrow at opacity 1 out and 0
## at rest.
static func pointer_box(g: Dictionary) -> Rect2:
	var h: float = WHEEL_POINTER.BOX * g.outer
	return Rect2(_px3(g.cx - h), _px3(g.hy - h), _px3(2.0 * h), _px3(2.0 * h))


## The pointer's arrowhead on [param g] ([method geometry]'s), pointing right: its outline in
## [method pointer_box], the tip, a back corner, the notch and the other back corner.
static func pointer_points(g: Dictionary) -> PackedVector2Array:
	var r: float = g.outer
	var h: float = WHEEL_POINTER.BOX * r
	var points := PackedVector2Array()
	for p in WHEEL_POINTER.POINTS:
		points.append(Vector2(_px3(h + p[0] * r), _px3(h + p[1] * r)))
	return points


## How far the arrow slides out of the hub on [param g] ([method geometry]'s) along its angle: in px in
## the ring's plane, before the tilt squashes it, [code]OUT[/code] outer radii. The runtime writes it
## as a percent of the arrow's box.
static func pointer_out(g: Dictionary) -> float:
	return WHEEL_POINTER.OUT * g.outer


## The pointer's rest circle on [param g] ([method geometry]'s): the box of its ellipse round the hub's
## centre (cx, hy), squashed to TILT as the ring is. At rest the runtime shows it whole at
## [code]REST_OPACITY[/code]; while the arrow is out it shrinks it to [code]IN_SCALE[/code] about its
## centre and fades it out.
static func pointer_circle_rect(g: Dictionary) -> Rect2:
	var c: float = WHEEL_POINTER.CIRCLE * g.outer
	return Rect2(_px3(g.cx - c), _px3(g.hy - WHEEL.TILT * c), _px3(2.0 * c), _px3(2.0 * WHEEL.TILT * c))


## A section's shade on [param g] ([method geometry]'s), over the whole of [param shape_box], a slot's
## segment's or a stretch's box: the [code]dark[/code] shadow, black and centred on the hub's centre,
## painted over the [code]light[/code], white and centred on the ring's. It is the same in every state.
##
## Each layer is a radial gradient. Its [code]at[/code] is its centre from the box's corner, so every
## section shades as one ring. Its [code]radii[/code] are its ellipse's. Its [code]stops[/code] are each
## [code][offset, alpha][/code], the offset from 0 at the centre to 1 on the ellipse. Inside its first
## stop a layer keeps that stop's alpha; past its last stop it keeps the last one's.
static func shade(g: Dictionary, shape_box: Rect2) -> Dictionary:
	var s: Dictionary = WHEEL.SHADE
	var d: float = s.DARK_TO * g.inner
	var x := _px3(g.cx - shape_box.position.x)
	var by := shape_box.position.y
	return {
		"dark": {
			"at": Vector2(x, _px3(g.hy - by)),
			"radii": Vector2(_px3(d), _px3(WHEEL.TILT * d)),
			"stops": [[_px3(100.0 / s.DARK_TO) / 100.0, _px3(s.DARK)], [1.0, 0.0]],
		},
		"light": {
			"at": Vector2(x, _px3(g.cy - by)),
			"radii": Vector2(_px3(g.outer), _px3(WHEEL.TILT * g.outer)),
			"stops": [[_px3(s.LIGHT_FROM * 100.0) / 100.0, 0.0], [1.0, _px3(s.LIGHT)]],
		},
	}


## To a thousandth, half up as [code]Math.round[/code] does, where [code]round[/code] would take a
## negative half away from zero.
static func _px3(v: float) -> float:
	return floorf(v * 1000.0 + 0.5) / 1000.0


## A section of the ring, a slot's segment or a stretch, over its [param angles] less half the gap at
## both ends: along the outer arc about the ring's centre (cx, cy) and back along the inner one about
## the hub's (cx, hy), each squashed to TILT.
static func _section(cx: float, cy: float, hy: float, outer: float, inner: float, angles: Array) -> Dictionary:
	var a0: float = angles[0] + WHEEL.GAP_DEG / 2.0
	var a1: float = angles[1] - WHEEL.GAP_DEG / 2.0
	var points := []
	_arc(points, cx, cy, outer, a0, a1)
	_arc(points, cx, hy, inner, a1, a0)
	return _shape(points)


## ARC_POINTS points from [param from] to [param to] degrees along the ellipse of radius [param r]
## about (cx, y), squashed to TILT, added to [param points].
static func _arc(points: Array, cx: float, y: float, r: float, from: float, to: float) -> void:
	var n: int = WHEEL.ARC_POINTS
	for i in n:
		var rad: float = (from + (to - from) * i / (n - 1)) * PI / 180.0
		points.append([_px3(cx + r * cos(rad)), _px3(y + WHEEL.TILT * r * sin(rad))])


## A shape on the wheel from its outline's [param points] on the widget, each [code][x, y][/code]: its
## [code]box[/code] is their bounding box and its [code]points[/code] the outline in that box.
static func _shape(points: Array) -> Dictionary:
	var left: float = points[0][0]
	var top: float = points[0][1]
	var right := left
	var bottom := top
	for p in points:
		left = minf(left, p[0])
		top = minf(top, p[1])
		right = maxf(right, p[0])
		bottom = maxf(bottom, p[1])
	var outline := PackedVector2Array()
	for p in points:
		outline.append(Vector2(_px3(p[0] - left), _px3(p[1] - top)))
	return {"box": Rect2(left, top, _px3(right - left), _px3(bottom - top)), "points": outline}


## The unit direction from point [param a] to point [param b], or along [param side] (1 right, -1
## left) where they meet.
static func _direction(a: Array, b: Array, side: float) -> Array:
	var dx: float = b[0] - a[0]
	var dy: float = b[1] - a[1]
	var length := sqrt(dx * dx + dy * dy)
	return [side, 0.0] if length == 0.0 else [dx / length, dy / length]


## A leader line on the [param side] (1 right, -1 left) from [param s] to its bend [param b] and on to
## its end [param e]. It is the outline of a line 2 [param h] wide: h along each step's normal n at
## its ends, mitred at the bend by h (n1 + n2) / (1 + n1 . n2). A leader never turns back on itself,
## so that never divides by 0.
static func _leader(s: Array, b: Array, e: Array, side: float, h: float) -> Dictionary:
	var d1 := _direction(s, b, side)
	var d2 := _direction(b, e, side)
	var n1 := [-d1[1], d1[0]]
	var n2 := [-d2[1], d2[0]]
	var k: float = h / (1.0 + n1[0] * n2[0] + n1[1] * n2[1])
	var m := [k * (n1[0] + n2[0]), k * (n1[1] + n2[1])]
	var outline := [
		[s[0] + h * n1[0], s[1] + h * n1[1]],
		[b[0] + m[0], b[1] + m[1]],
		[e[0] + h * n2[0], e[1] + h * n2[1]],
		[e[0] - h * n2[0], e[1] - h * n2[1]],
		[b[0] - m[0], b[1] - m[1]],
		[s[0] - h * n1[0], s[1] - h * n1[1]],
	]
	for p in outline:
		p[0] = _px3(p[0])
		p[1] = _px3(p[1])
	return _shape(outline)
