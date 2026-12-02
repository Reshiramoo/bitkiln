extends "res://tests/kiln_test.gd"

const Document := preload("res://addons/bitkiln/editor/palette_document.gd")

var dir := ""


func file(name: String) -> String:
	return dir.path_join(name)


func doc(rows: Array) -> Document:
	var d := Document.new()
	d.restore(rows)
	return d


func same_rows(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for r in a.size():
		var x: PackedColorArray = a[r]
		var y: PackedColorArray = b[r]
		if x.size() != y.size():
			return false
		for i in x.size():
			if x[i].to_rgba32() != y[i].to_rgba32():
				return false
	return true


func _init() -> void:
	dir = OS.get_user_data_dir().path_join("palette_test")
	DirAccess.make_dir_recursive_absolute(dir)
	var red := Color8(200, 40, 40)
	var blue := Color8(40, 60, 200)
	var dark := Color8(20, 20, 30)
	var light := Color8(240, 240, 220)
	var E := Document.EMPTY

	# PNG round trip, with an empty slot and rows of different lengths
	var d := doc([PackedColorArray([red, E, blue]), PackedColorArray([dark])])
	check(d.save_file(file("swap.png")) == "", "save png")
	var image := Image.load_from_file(file("swap.png"))
	check(image.get_size() == Vector2i(3, 2), "png is 3x2 (%s)" % image.get_size())
	check(image.get_pixel(1, 0).a == 0.0 and image.get_pixel(1, 1).a == 0.0, "empty slot and padding are transparent")
	var back := Document.new()
	check(back.load_file(file("swap.png")) == "", "load png")
	check(same_rows(back.rows, d.rows), "png round trip keeps rows, empty slots, and drops padding")
	check(back.row_label(0) == "Find" and back.row_label(1) == "Replace", "two-row png: find and replace")
	check(BitKilnPalette.load_colors(texture(image), 0).size() == 2, "BitKiln reads its first row")

	# One-row formats
	var row := doc([PackedColorArray([dark, red, Color(0.5, 0.5, 1.0, 0.5), light])])
	for extension in ["hex", "gpl", "pal"]:
		check(row.save_file(file("p." + extension)) == "", "save " + extension)
		var loaded := Document.new()
		check(loaded.load_file(file("p." + extension)) == "", "load " + extension)
		var expected: Array = row.snapshot()
		if extension == "gpl":
			expected = [PackedColorArray([dark, red, Color(0.5, 0.5, 1.0), light])]
		check(same_rows(loaded.rows, expected), extension + " round trip (%s)" % [loaded.rows])
	var gaps := doc([PackedColorArray([red, E, blue]), PackedColorArray([dark])])
	check(gaps.format_problem("x.hex").contains("one row"), "hex warns about extra rows")
	gaps.remove_row(1)
	check(gaps.format_problem("x.hex").contains("empty slots"), "hex warns about empty slots")
	check(gaps.format_problem("x.png") == "", "png holds anything")
	gaps.save_file(file("gaps.hex"))
	var hex := Document.new()
	hex.load_file(file("gaps.hex"))
	check(same_rows(hex.rows, [PackedColorArray([red, blue])]), "hex leaves empty slots out")
	check(Document.new().load_file(file("nope.txt")) != "", "other files refused")
	check(Document.new().load_file(file("missing.png")) != "", "missing file reported")
	solid(80, 80, red).save_png(file("sprite.png"))
	check(Document.new().load_file(file("sprite.png")).contains("too big"), "sprites aren't palettes")

	# Edits
	d = doc([PackedColorArray([red, blue])])
	d.insert(0, 1, dark)
	check(same_rows(d.rows, [PackedColorArray([red, dark, blue])]), "insert")
	d.insert(0, -1, light)
	check(d.rows[0][3] == light, "insert at the end")
	d.set_color(0, 0, Color(1, 1, 1, 0))
	check(d.rows[0][0] == E, "fully transparent becomes an empty slot")
	d.remove(0, 0)
	check(same_rows(d.rows, [PackedColorArray([dark, blue, light])]), "remove")
	var at := d.move(0, 0, 0, 3)
	check(same_rows(d.rows, [PackedColorArray([blue, light, dark])]) and at == Vector2i(2, 0), "move to the end")
	d.add_row(0)
	check(same_rows([d.rows[1]], [d.rows[0]]), "add row copies it")
	d.rows[1][0] = red
	check(d.rows[0][0] == blue, "copied row is its own")
	at = d.move(1, 0, 0, 0)
	check(d.rows[0][0] == red and d.rows[1].size() == 2 and at == Vector2i(0, 0), "move across rows")
	d.add_row(-1, false)
	check(d.rows.size() == 3 and d.rows[2].is_empty(), "add empty row")
	d.remove_row(2)
	d.remove_row(1)
	d.remove_row(0)
	check(d.rows.size() == 1 and d.rows[0].is_empty(), "removing the last row leaves an empty one")

	# Sorting
	d = doc([PackedColorArray([light, E, red, dark, blue])])
	d.sort_row(0, Document.Sort.BRIGHTNESS)
	check(same_rows(d.rows, [PackedColorArray([dark, blue, red, light, E])]), "sort by brightness, empties last")
	d.sort_row(0, Document.Sort.REVERSE)
	check(d.rows[0][0] == E and d.rows[0][4] == dark, "reverse")
	d = doc([PackedColorArray([blue, light, red, dark])])
	d.sort_row(0, Document.Sort.HUE)
	check(d.rows[0][0] == dark and d.rows[0][1] == light and d.rows[0][2] == red and d.rows[0][3] == blue, "sort by hue, greys first (%s)" % [d.rows[0]])

	# Snapshots
	d = doc([PackedColorArray([red])])
	var saved := d.snapshot()
	d.set_color(0, 0, blue)
	check(saved[0][0] == red, "snapshot is a copy")
	d.restore(saved)
	check(d.rows[0][0] == red, "restore")

	# Colors from an image
	var sprite := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	sprite.fill_rect(Rect2i(0, 0, 2, 4), light)
	sprite.fill_rect(Rect2i(2, 0, 1, 4), dark)
	sprite.set_pixel(3, 0, Color(red, 0.2))
	var colors := Document.colors_of(sprite)
	check(colors == PackedColorArray([dark, light]), "distinct opaque colors, darkest first (%s)" % [colors])
	var many := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			many.set_pixel(x, y, Color8(x * 16, y * 16, 128))
	check(Document.colors_of(many, 8).size() == 8, "reduced to the limit")
	check(doc([PackedColorArray([red, E]), PackedColorArray([blue])]).color_count() == 2, "color count skips empty slots")
	finish()
