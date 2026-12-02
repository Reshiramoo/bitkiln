@tool
extends RefCounted
## Inspector editors that show what a value does instead of only its numbers: a frame to
## click where something sits, dials for angles and directions, a pixel grid for offsets, a
## lit ball for a light, a box for the four edges. Each keeps number fields next to it.
## Drag to set a value; hold Shift to turn off snapping.


## What the editors share: number fields, colors, and sending changes.
class Visual extends EditorProperty:
	var _dragging := false

	static func color(name: StringName) -> Color:
		return EditorInterface.get_editor_theme().get_color(name, &"Editor")

	func _field(label_text: String, step: float, suffix := "") -> EditorSpinSlider:
		var spin := EditorSpinSlider.new()
		spin.label = label_text
		spin.step = step
		spin.min_value = -100000.0
		spin.max_value = 100000.0
		spin.allow_greater = true
		spin.allow_lesser = true
		spin.hide_slider = true
		spin.suffix = suffix
		spin.flat = true
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_focusable(spin)
		return spin

	## A square-ish area to draw in and drag on, calling [param draw] and [param pick] (with
	## the mouse position and whether Shift is held) while the left button is down.
	func _pad(minimum: Vector2, draw: Callable, pick: Callable) -> Control:
		var pad := Control.new()
		pad.custom_minimum_size = minimum
		pad.mouse_default_cursor_shape = Control.CURSOR_CROSS
		pad.draw.connect(draw.bind(pad))
		pad.gui_input.connect(func(event: InputEvent) -> void:
			var button := event as InputEventMouseButton
			if button != null and button.button_index == MOUSE_BUTTON_LEFT:
				_dragging = button.pressed
				if button.pressed:
					pick.call(button.position, button.shift_pressed)
				else:
					_finish()
				pad.accept_event()
			var motion := event as InputEventMouseMotion
			if motion != null and _dragging:
				pick.call(motion.position, motion.shift_pressed)
				pad.accept_event())
		return pad

	## The value as it is now.
	func _value() -> Variant:
		return get_edited_object().get(get_edited_property())

	func _send(value: Variant) -> void:
		emit_changed(get_edited_property(), value, "", _dragging)

	## Sends the value once more when a drag ends, so the change is committed.
	func _finish() -> void:
		_send(_value())

	## The editor laid out under the property's name: [param main] then [param fields] stacked.
	func _layout(main: Control, fields: Array[Control]) -> void:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		row.add_child(main)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		for field in fields:
			column.add_child(field)
		row.add_child(column)
		add_child(row)
		set_bottom_editor(row)


## A Vector2 from (0, 0) to (1, 1): where something sits in a frame. Snaps to the corners,
## edge middles and center.
class PointProperty extends Visual:
	const MARGIN := 7.0
	var _pad_control: Control
	var _x: EditorSpinSlider
	var _y: EditorSpinSlider

	func _init() -> void:
		_pad_control = _pad(Vector2(84.0, 60.0), _draw_pad, _pick)
		_x = _field("x", 0.01)
		_y = _field("y", 0.01)
		_x.value_changed.connect(func(v: float) -> void: _send(Vector2(v, _value().y)))
		_y.value_changed.connect(func(v: float) -> void: _send(Vector2(_value().x, v)))
		_layout(_pad_control, [_x, _y])

	func _update_property() -> void:
		var v: Vector2 = _value()
		_x.set_value_no_signal(v.x)
		_y.set_value_no_signal(v.y)
		_pad_control.queue_redraw()

	func _area(pad: Control) -> Rect2:
		return Rect2(Vector2.ONE * MARGIN, pad.size - Vector2.ONE * MARGIN * 2.0)

	func _pick(at: Vector2, free: bool) -> void:
		var area := _area(_pad_control)
		var v := ((at - area.position) / area.size).clamp(Vector2.ZERO, Vector2.ONE)
		if not free:
			for axis in 2:
				var nearest := roundf(v[axis] * 2.0) / 2.0
				if absf(v[axis] - nearest) < 0.1:
					v[axis] = nearest
		_send(v.snappedf(0.01))

	func _draw_pad(pad: Control) -> void:
		var area := _area(pad)
		pad.draw_rect(area, color(&"dark_color_2"))
		pad.draw_rect(area, color(&"contrast_color_2"), false, 1.0)
		for y in 3:
			for x in 3:
				var dot := area.position + area.size * Vector2(x, y) / 2.0
				pad.draw_rect(Rect2(dot - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), color(&"font_disabled_color"))
		var v: Vector2 = _value()
		var at := area.position + area.size * v
		var accent := color(&"accent_color")
		pad.draw_line(Vector2(area.position.x, at.y), Vector2(area.end.x, at.y), Color(accent, 0.35))
		pad.draw_line(Vector2(at.x, area.position.y), Vector2(at.x, area.end.y), Color(accent, 0.35))
		pad.draw_circle(at, 4.5, accent)


## An angle in degrees, clockwise from right. Snaps to 15°.
class AngleProperty extends Visual:
	var _dial: Control
	var _degrees: EditorSpinSlider

	func _init(step := 1.0) -> void:
		_dial = _pad(Vector2(56.0, 56.0), _draw_dial, _pick)
		_degrees = _field("", step, "°")
		_degrees.value_changed.connect(func(v: float) -> void: _send(v))
		_layout(_dial, [_degrees])

	func _update_property() -> void:
		_degrees.set_value_no_signal(_value())
		_dial.queue_redraw()

	func _pick(at: Vector2, free: bool) -> void:
		var offset := at - _dial.size * 0.5
		if offset.length() < 3.0:
			return
		var angle := rad_to_deg(offset.angle())
		angle = snappedf(angle, 1.0 if free else 15.0)
		# The same direction, as near as possible to the value now (350° stays 350°, not -10°).
		var now: float = _value()
		angle += 360.0 * roundf((now - angle) / 360.0)
		_send(clampf(angle, -360.0, 360.0))

	func _draw_dial(dial: Control) -> void:
		dial_face(dial, Vector2.from_angle(deg_to_rad(_value())))


	## A round face with ticks every 45° and a hand pointing along [param direction] (whose
	## length, 0–1, is how far the hand reaches).
	static func dial_face(dial: Control, direction: Vector2) -> void:
		var center := dial.size * 0.5
		var radius := minf(dial.size.x, dial.size.y) * 0.5 - 2.0
		dial.draw_circle(center, radius, color(&"dark_color_2"))
		dial.draw_arc(center, radius, 0.0, TAU, 48, color(&"contrast_color_2"), 1.0, true)
		for i in 8:
			var tick := Vector2.from_angle(i * PI / 4.0)
			dial.draw_line(center + tick * (radius - 4.0), center + tick * radius, color(&"font_disabled_color"), 1.0, true)
		var accent := color(&"accent_color")
		var tip := center + direction * (radius - 3.0)
		dial.draw_line(center, tip, accent, 2.0, true)
		dial.draw_circle(tip, 3.5, accent)
		dial.draw_circle(center, 2.0, accent)


## A Vector2 direction, like which way a smear trails. Snaps to the 8 directions, giving
## whole numbers like (1, 1); the middle is (0, 0).
class DirectionProperty extends Visual:
	var _dial: Control
	var _x: EditorSpinSlider
	var _y: EditorSpinSlider

	func _init() -> void:
		_dial = _pad(Vector2(56.0, 56.0), _draw_dial, _pick)
		_x = _field("x", 0.01)
		_y = _field("y", 0.01)
		_x.value_changed.connect(func(v: float) -> void: _send(Vector2(v, _value().y)))
		_y.value_changed.connect(func(v: float) -> void: _send(Vector2(_value().x, v)))
		_layout(_dial, [_x, _y])

	func _update_property() -> void:
		var v: Vector2 = _value()
		_x.set_value_no_signal(v.x)
		_y.set_value_no_signal(v.y)
		_dial.queue_redraw()

	func _pick(at: Vector2, free: bool) -> void:
		var offset := at - _dial.size * 0.5
		if offset.length() < minf(_dial.size.x, _dial.size.y) * 0.12:
			_send(Vector2.ZERO)
			return
		if free:
			_send(offset.normalized().snappedf(0.01))
		else:
			var snapped := Vector2.from_angle(snappedf(offset.angle(), PI / 4.0))
			_send(snapped.round())

	func _draw_dial(dial: Control) -> void:
		var v: Vector2 = _value()
		AngleProperty.dial_face(dial, v.normalized() if v != Vector2.ZERO else Vector2.ZERO)


## A Vector2i offset in pixels, picked on a grid around the sprite (the middle cell).
class OffsetProperty extends Visual:
	const CELL := 9.0
	var _grid: Control
	var _x: EditorSpinSlider
	var _y: EditorSpinSlider
	var _reach := 3 # cells each way from the middle

	func _init() -> void:
		_grid = _pad(Vector2.ONE * CELL * 7.0, _draw_grid, _pick)
		_x = _field("x", 1.0, "px")
		_y = _field("y", 1.0, "px")
		_x.value_changed.connect(func(v: float) -> void: _send(Vector2i(int(v), _value().y)))
		_y.value_changed.connect(func(v: float) -> void: _send(Vector2i(_value().x, int(v))))
		_layout(_grid, [_x, _y])

	func _update_property() -> void:
		var v: Vector2i = _value()
		_x.set_value_no_signal(v.x)
		_y.set_value_no_signal(v.y)
		if not _dragging:
			_reach = clampi(maxi(absi(v.x), absi(v.y)) + 1, 3, 7)
			_grid.custom_minimum_size = Vector2.ONE * CELL * (_reach * 2 + 1)
		_grid.queue_redraw()

	func _cell_size() -> float:
		return minf(_grid.size.x, _grid.size.y) / (_reach * 2 + 1)

	func _origin(grid: Control) -> Vector2:
		var side := _cell_size() * (_reach * 2 + 1)
		return (grid.size - Vector2(side, side)) * 0.5

	func _pick(at: Vector2, _free: bool) -> void:
		var cell := Vector2i(((at - _origin(_grid)) / _cell_size()).floor()) - Vector2i(_reach, _reach)
		_send(cell.clampi(-_reach, _reach))

	func _draw_grid(grid: Control) -> void:
		var cell := _cell_size()
		var origin := _origin(grid)
		var count := _reach * 2 + 1
		grid.draw_rect(Rect2(origin, Vector2.ONE * cell * count), color(&"dark_color_2"))
		var line := Color(color(&"contrast_color_2"), 0.6)
		for i in count + 1:
			grid.draw_line(origin + Vector2(i * cell, 0.0), origin + Vector2(i * cell, count * cell), line)
			grid.draw_line(origin + Vector2(0.0, i * cell), origin + Vector2(count * cell, i * cell), line)
		var middle := origin + Vector2(_reach, _reach) * cell
		var v: Vector2i = _value()
		var accent := color(&"accent_color")
		var to := origin + Vector2(v + Vector2i(_reach, _reach)) * cell
		if Rect2(origin, Vector2.ONE * cell * count).has_point(to + Vector2.ONE):
			grid.draw_rect(Rect2(to, Vector2(cell, cell)).grow(-1.0), accent)
		grid.draw_rect(Rect2(middle, Vector2(cell, cell)).grow(-1.0), color(&"font_color"))
		if v != Vector2i.ZERO:
			grid.draw_line(middle + Vector2(cell, cell) * 0.5, to + Vector2(cell, cell) * 0.5, Color(accent, 0.6), 1.0, true)


## A Vector3 light direction (x right, y down, z toward the viewer): click on the ball
## where the light should hit.
class LightProperty extends Visual:
	const BALL := 28 # pixels across, drawn at 2×
	var _ball: Control
	var _texture: ImageTexture
	var _shown := Vector3.INF
	var _x: EditorSpinSlider
	var _y: EditorSpinSlider
	var _z: EditorSpinSlider

	func _init() -> void:
		_ball = _pad(Vector2.ONE * (BALL * 2 + 4), _draw_ball, _pick)
		_x = _field("x", 0.01)
		_y = _field("y", 0.01)
		_z = _field("z", 0.01)
		_x.value_changed.connect(func(v: float) -> void: _send(Vector3(v, _value().y, _value().z)))
		_y.value_changed.connect(func(v: float) -> void: _send(Vector3(_value().x, v, _value().z)))
		_z.value_changed.connect(func(v: float) -> void: _send(Vector3(_value().x, _value().y, v)))
		_layout(_ball, [_x, _y, _z])

	func _update_property() -> void:
		var v: Vector3 = _value()
		_x.set_value_no_signal(v.x)
		_y.set_value_no_signal(v.y)
		_z.set_value_no_signal(v.z)
		_ball.queue_redraw()

	func _pick(at: Vector2, free: bool) -> void:
		var flat := (at - _ball.size * 0.5) / (BALL * 0.5 * 2.0)
		if flat.length() > 1.0:
			flat = flat.normalized()
		var v := Vector3(flat.x, flat.y, sqrt(maxf(0.0, 1.0 - flat.length_squared())))
		_send(v.snappedf(0.01 if free else 0.05))

	## A banded ball lit from [param light], pixel-art style.
	static func _render(light: Vector3) -> Image:
		var image := Image.create_empty(BALL, BALL, false, Image.FORMAT_RGBA8)
		var tones := [Color(0.16, 0.17, 0.28), Color(0.3, 0.33, 0.5), Color(0.52, 0.56, 0.74), Color(0.84, 0.86, 0.95)]
		var to_light := light.normalized() if light != Vector3.ZERO else Vector3.BACK
		for y in BALL:
			for x in BALL:
				var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / (BALL * 0.5) - Vector2.ONE
				if p.length_squared() > 1.0:
					continue
				var normal := Vector3(p.x, p.y, sqrt(1.0 - p.length_squared()))
				var lit := clampf(normal.dot(to_light), 0.0, 1.0)
				image.set_pixel(x, y, tones[mini(int(lit * 3.999 + 0.25), 3)])
		return image

	func _draw_ball(ball: Control) -> void:
		var v: Vector3 = _value()
		if v != _shown:
			_shown = v
			_texture = ImageTexture.create_from_image(_render(v))
		var origin := (ball.size - Vector2.ONE * BALL * 2.0) * 0.5
		ball.draw_texture_rect(_texture, Rect2(origin, Vector2.ONE * BALL * 2.0), false)
		var n := v.normalized() if v != Vector3.ZERO else Vector3.BACK
		var at := ball.size * 0.5 + Vector2(n.x, n.y) * BALL
		var accent := color(&"accent_color")
		ball.draw_arc(at, 4.0, 0.0, TAU, 16, accent, 2.0 if n.z >= 0.0 else 1.0, true)


## The four edges at once (left, top, right, bottom ints), set around a box, with a link to
## change them all together. Positive adds pixels, negative cuts them.
class EdgesProperty extends Visual:
	const NAMES: PackedStringArray = ["left", "top", "right", "bottom"]
	var _fields: Array[EditorSpinSlider] = []
	var _link: Button
	var _box: Control

	func _init() -> void:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override(&"h_separation", 4)
		grid.add_theme_constant_override(&"v_separation", 2)
		for name in NAMES:
			var spin := _field("", 1.0, "px")
			spin.flat = false
			spin.custom_minimum_size.x = 56.0
			spin.tooltip_text = name.capitalize()
			spin.value_changed.connect(_on_field_changed.bind(name))
			_fields.append(spin)
		_link = Button.new()
		_link.toggle_mode = true
		_link.flat = true
		_link.icon = EditorInterface.get_editor_theme().get_icon(&"Instance", &"EditorIcons")
		_link.tooltip_text = "Change all four edges together"
		_link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_box = Control.new()
		_box.custom_minimum_size = Vector2(56.0, 40.0)
		_box.draw.connect(_draw_box)
		var cells: Array[Control] = [_link, _fields[1], Control.new(), _fields[0], _box, _fields[2], Control.new(), _fields[3], Control.new()]
		for cell in cells:
			grid.add_child(cell)
		var center := CenterContainer.new()
		center.add_child(grid)
		add_child(center)
		set_bottom_editor(center)

	func _update_property() -> void:
		var values := _values()
		for i in 4:
			_fields[i].set_value_no_signal(values[i])
		if not _link.button_pressed and values[0] == values[1] and values[1] == values[2] and values[2] == values[3] and values[0] != 0:
			_link.set_pressed_no_signal(true)
		_box.queue_redraw()

	func _values() -> Array[int]:
		var values: Array[int] = []
		for name in NAMES:
			values.append(int(get_edited_object().get(name)))
		return values

	func _on_field_changed(value: float, name: String) -> void:
		if not _link.button_pressed:
			emit_changed(name, int(value))
			return
		# All four as one undoable edit.
		var object := get_edited_object()
		var undo := EditorInterface.get_editor_undo_redo()
		undo.create_action("Set Edges", UndoRedo.MERGE_ENDS, object)
		for edge in NAMES:
			undo.add_do_property(object, edge, int(value))
			undo.add_undo_property(object, edge, object.get(edge))
		undo.add_do_method(self, &"_update_property")
		undo.add_undo_method(self, &"_update_property")
		undo.commit_action()

	func _draw_box() -> void:
		var values := _values()
		var sprite := Rect2(_box.size * 0.5 - Vector2(10.0, 7.0), Vector2(20.0, 14.0))
		var reach := 8.0 # the most an edge moves in the drawing
		var biggest := 1.0
		for v in values:
			biggest = maxf(biggest, absf(v))
		var scale := minf(reach / biggest, 2.0)
		var grown := Rect2(sprite)
		grown = grown.grow_individual(values[0] * scale, values[1] * scale, values[2] * scale, values[3] * scale)
		_box.draw_rect(sprite, color(&"font_disabled_color"))
		var accent := color(&"accent_color")
		_box.draw_rect(grown.abs(), Color(accent, 0.2))
		_box.draw_rect(grown.abs(), accent, false, 1.0)
