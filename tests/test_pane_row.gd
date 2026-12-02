extends "res://tests/kiln_test.gd"
## How the dock shares its room between the sheet preview and the animation player.

const PaneRow := preload("res://addons/bitkiln/editor/pane_row.gd")


func pane(content: Vector2, minimum := Vector2.ZERO, extra := Vector2.ZERO) -> Control:
	var control := Control.new()
	control.custom_minimum_size = minimum
	control.set_meta(&"content", content)
	control.set_meta(&"extra", extra)
	return control


## Lays out a sheet of 8 frames of 28×25 and the player beside it in [param area].
func lay_out(area: Vector2) -> Array:
	var row := PaneRow.new()
	var sheet := pane(Vector2(224, 25), Vector2(96, 64))
	var player := pane(Vector2(28, 25), Vector2(260, 80), Vector2(0, 30))
	var rects := row.plan(area, [sheet, player] as Array[Control])
	var result := [row.stacked, rects[0], rects[1]]
	row.free()
	sheet.free()
	player.free()
	return result


func _init() -> void:
	# A wide bottom dock: side by side, the sheet getting the room the player doesn't need.
	var wide := lay_out(Vector2(830, 170))
	var sheet: Rect2 = wide[1]
	var player: Rect2 = wide[2]
	check(not wide[0], "wide and short: side by side")
	check(player.size.x >= 260.0 and sheet.size.x > player.size.x, "the player keeps its minimum, the sheet gets the rest (%s, %s)" % [sheet, player])
	check(is_equal_approx(sheet.end.x + PaneRow.GAP, player.position.x) and player.end.x <= 830.5, "panes side by side, fitting (%s, %s)" % [sheet, player])

	# A tall side dock: stacked, the square frame getting the height.
	var tall := lay_out(Vector2(320, 560))
	sheet = tall[1]
	player = tall[2]
	check(tall[0], "tall and narrow: stacked")
	check(sheet.size.x == 320.0 and player.size.x == 320.0, "stacked panes are full width")
	check(player.size.y > sheet.size.y and sheet.size.y >= 64.0, "the frame gets the height, the sheet at least its minimum (%s, %s)" % [sheet, player])
	check(player.end.y <= 560.5, "stacked panes fit")

	# One pane takes everything.
	var row := PaneRow.new()
	var only := pane(Vector2(16, 16))
	var rects := row.plan(Vector2(300, 200), [only] as Array[Control])
	check(rects[0] == Rect2(0, 0, 300, 200) and not row.stacked, "a lone pane fills the row")
	row.free()
	only.free()

	# Sharing never goes below a minimum, and splits the rest by what each wants.
	var shares := PaneRow._share(100.0, PackedFloat32Array([90.0, 10.0]), PackedFloat32Array([0.0, 40.0]))
	check(is_equal_approx(shares[1], 40.0) and is_equal_approx(shares[0], 60.0), "minimum kept (%s)" % shares)
	shares = PaneRow._share(100.0, PackedFloat32Array([30.0, 10.0]), PackedFloat32Array([0.0, 0.0]))
	check(is_equal_approx(shares[0], 75.0) and is_equal_approx(shares[1], 25.0), "in proportion (%s)" % shares)
	finish()
