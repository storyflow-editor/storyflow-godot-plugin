extends SceneTree
## The dialogue wheel's geometry against the golden StoryFlow Editor's runtime wrote
## (tests/fixtures/wheel-golden.json, the editor's tests/ui-parity/wheel-golden.json copied as it
## is): every value of StoryFlowWheelLayout compared with what runtime-layout.js gives, numbers
## within TOLERANCE, strings and nulls exactly. The layout's Rect2, Vector2, PackedVector2Array and
## Color values are compared in the golden's shapes. A shade's stop offsets are compared as the
## percents the runtime writes. The golden gives the pointer's slide as a percent of the arrow's box,
## which is compared in px through that box.
##
## Run from the repository root:
##   godot --headless --script res://tests/test_wheel_layout.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const Layout = preload("res://addons/storyflow/ui/templates/shared/storyflow_wheel_layout.gd")
const GOLDEN := "res://tests/fixtures/wheel-golden.json"
## How far a number may be from the golden's: the runtime rounds to a thousandth and a Rect2 or a
## Vector2 holds 32-bit floats.
const TOLERANCE := 0.0011
var checks := 0
var failures := 0

func _initialize() -> void:
	var golden = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))
	_check("wheel-golden.json holds the golden", golden is Dictionary and golden.get("cases") is Array and not golden.cases.is_empty())
	if golden is Dictionary:
		_test_golden(golden)
	_test_rounding()
	print("Wheel layout: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: %s" % label)

## Equal by type as well as by value.
func _check_same(label: String, actual, expected) -> void:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	_check(label, same)
	if not same:
		printerr("  got:      %s\n  expected: %s" % [actual, expected])

func _test_golden(golden: Dictionary) -> void:
	# A key the golden gains fails here until this test compares it.
	_check_same("the golden's keys", _sorted(golden.keys()), _sorted(["source", "WHEEL", "WHEEL_POINTER", "slots", "angles", "turns", "leaderColors", "hubFills", "dark", "cases"]))
	_check_same("the golden comes from runtime-layout.js", golden.get("source"), "src/renderer/runtime/runtime-layout.js")
	_compare("WHEEL", Layout.WHEEL, golden.WHEEL)
	_compare("WHEEL_POINTER", Layout.WHEEL_POINTER, golden.WHEEL_POINTER)
	for count in golden.slots:
		var slots = Layout.slots(int(count))
		_compare("slots(%s)" % count, slots, golden.slots[count])
		if slots != null:
			_check("slots(%s) is an Array[String]" % count, slots is Array and slots.get_typed_builtin() == TYPE_STRING)
	for slot in golden.angles:
		_compare("slot_angle(%s)" % slot, Layout.slot_angle(slot), golden.angles[slot])
	for turn in golden.turns:
		_compare("pointer_turn(%s, %s)" % [turn[0], turn[1]], Layout.pointer_turn(turn[0], turn[1]), turn[2])
	# The runtime treats a fill that isn't a hex colour (the golden's red and transparent) apart:
	# a leader keeps it as given and the hub falls back to HUB.COLOR at both ends. A fill here is
	# always a Color, so those cases have no input and are skipped.
	var hex_fills := 0
	for pair in golden.leaderColors:
		if _is_hex(pair[0]):
			hex_fills += 1
			_check_same("leader_color(%s)" % pair[0], Layout.leader_color(Color.html(pair[0])), Color.html(pair[1]))
	for pair in golden.hubFills:
		if _is_hex(pair[0]):
			hex_fills += 1
			var fill = Layout.hub_fill(Color.html(pair[0]))
			_compare("hub_fill(%s)" % pair[0], fill.map(_rgba) if fill is Array else fill, [pair[1].far, pair[1].near])
	_check("the golden has hex fills to compare", hex_fills > 0)
	var dark := {"back": _rgba(Layout.BACK_COLOR), "backEdge": _rgba(Layout.EDGE_COLOR), "leaderEdge": _rgba(Layout.EDGE_COLOR)}
	_compare("dark", dark, golden.dark)
	for wheel_case in golden.cases:
		_test_case(wheel_case)

## One of the golden's cases: the wheel in a widget of its size, its labels its gap after their leaders.
func _test_case(wheel_case: Dictionary) -> void:
	var label := "%dx%d gap %d" % [int(wheel_case.size[0]), int(wheel_case.size[1]), int(wheel_case.gap)]
	var g: Dictionary = Layout.geometry(wheel_case.size[0], wheel_case.size[1], wheel_case.gap)
	var shade := {}
	for slot in g.get("slots", {}):
		shade[slot] = _shade(Layout.shade(g, g.slots[slot].box))
	for stretch in g.get("stretches", {}):
		shade["stretch-" + stretch] = _shade(Layout.shade(g, g.stretches[stretch].box))
	var actual := {
		"geometry": _geometry(g),
		"back": {"box": _rect(Layout.back_rect(g)), "edge": Layout.WHEEL.EDGE.WIDTH},
		"hub": _rect(Layout.hub_rect(g)),
		"rims": {"outer": _rect(Layout.rim_rect(g, "outer")), "inner": _rect(Layout.rim_rect(g, "inner"))},
		"pointer": {
			"box": _rect(Layout.pointer_box(g)),
			"points": _points(Layout.pointer_points(g)),
			"out": Layout.pointer_out(g),
			"circle": _rect(Layout.pointer_circle_rect(g)),
		},
		"shade": shade,
	}
	var expected: Dictionary = wheel_case.duplicate(true)
	expected.erase("size")
	expected.erase("gap")
	# The runtime writes the arrow's slide as a percent of its box (translateX); pointer_out gives px. Written by
	# key, so the key is a String on Godot 4.6 too.
	var pointer: Dictionary = expected.pointer
	pointer["out"] = pointer.outPercent / 100.0 * pointer.box[2]
	pointer.erase("outPercent")
	_compare(label, actual, expected)

## The golden can't tell Math.round from GDScript's round: they disagree only on a negative half,
## and there by a thousandth, within TOLERANCE. A hub whose left edge falls at -0.0625 starts at
## -0.062, as the runtime writes it, not -0.063.
func _test_rounding() -> void:
	_check_same("hub_rect rounds a negative half up, as Math.round does", Layout.hub_rect({"cx": 0.0, "hy": 0.0, "inner": 0.0625}), Rect2(-0.062, -0.031, 0.125, 0.063))

## Compares a value of the layout, in the golden's shape, with the golden's: dictionaries by their
## keys, arrays item by item, numbers within TOLERANCE and the rest (strings and nulls) exactly.
func _compare(label: String, actual, expected) -> void:
	match typeof(expected):
		TYPE_DICTIONARY:
			var same_keys: bool = actual is Dictionary and _sorted(actual.keys()) == _sorted(expected.keys())
			_check(label + ": keys", same_keys)
			if not same_keys:
				printerr("  got:      %s\n  expected: %s" % [actual.keys() if actual is Dictionary else actual, expected.keys()])
				return
			for key in expected:
				_compare("%s.%s" % [label, key], actual[key], expected[key])
		TYPE_ARRAY:
			var same_size: bool = actual is Array and actual.size() == expected.size()
			_check(label + ": items", same_size)
			if not same_size:
				printerr("  got:      %s\n  expected: %s" % [actual, expected])
				return
			for i in expected.size():
				_compare("%s[%d]" % [label, i], actual[i], expected[i])
		TYPE_FLOAT, TYPE_INT:
			var near: bool = (actual is float or actual is int) and absf(actual - expected) <= TOLERANCE
			_check(label, near)
			if not near:
				printerr("  got:      %s\n  expected: %s" % [actual, expected])
		_:
			_check_same(label, actual, expected)

## The geometry in the golden's shape: the box and points of each slot, stretch, slot's leader,
## leader's edge and the two shapes that take the mouse for a slot's option converted; every other
## value as it is.
func _geometry(g: Dictionary) -> Dictionary:
	var out := g.duplicate()
	for group in ["slots", "stretches"]:
		if g.get(group) is Dictionary:
			var sections := {}
			for section_name in g[group]:
				sections[section_name] = _shape(g[group][section_name])
			out[group] = sections
	return out

func _shape(shape: Dictionary) -> Dictionary:
	var out := shape.duplicate()
	if shape.has("box"):
		out.box = _rect(shape.box)
	if shape.has("points"):
		out.points = _points(shape.points)
	if shape.has("leader"):
		out.leader = _shape(shape.leader)
	for key in ["edge", "hubHit", "leaderHit"]:
		if shape.has(key):
			out[key] = _shape(shape[key])
	return out

## A shade in the golden's shape: each layer's radii and centre as [x, y] and its stops' offsets as
## the percents the runtime writes.
func _shade(shade: Dictionary) -> Dictionary:
	var out := {}
	for layer in shade:
		var gradient: Dictionary = shade[layer]
		var converted := {}
		for key in gradient:
			if key == "stops":
				converted[key] = gradient.stops.map(func(stop): return [stop[0] * 100.0, stop[1]])
			else:
				converted[key] = _vector(gradient[key])
		out[layer] = converted
	return out

## Each converter gives the golden's shape for its own type and, for any other, a sentence naming
## the type, which no golden value equals.
func _rect(value) -> Variant:
	if value is Rect2:
		return [value.position.x, value.position.y, value.size.x, value.size.y]
	return "%s instead of a Rect2" % type_string(typeof(value))

func _vector(value) -> Variant:
	if value is Vector2:
		return [value.x, value.y]
	return "%s instead of a Vector2" % type_string(typeof(value))

func _points(value) -> Variant:
	if value is PackedVector2Array:
		return Array(value).map(_vector)
	return "%s instead of a PackedVector2Array" % type_string(typeof(value))

func _rgba(value) -> Variant:
	if value is Color:
		return [value.r * 255.0, value.g * 255.0, value.b * 255.0, value.a]
	return "%s instead of a Color" % type_string(typeof(value))

## A fill the runtime reads as a colour: # and 6 or 8 hex digits.
func _is_hex(fill: String) -> bool:
	return (fill.length() == 7 or fill.length() == 9) and fill.begins_with("#") and Color.html_is_valid(fill)

func _sorted(values: Array) -> Array:
	var out := values.duplicate()
	out.sort()
	return out
