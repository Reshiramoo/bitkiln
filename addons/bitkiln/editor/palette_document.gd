@tool
extends RefCounted
## A palette being edited: rows of colors, as BitKiln's palette textures store them. One row
## is one palette; a palette swap's two-row palette holds the colors to find, then their
## replacements. Transparent colors are empty slots, which keep two rows lined up.
##
## PNG files hold any number of rows. [code].hex[/code], [code].gpl[/code] and
## [code].pal[/code] files hold one row without empty slots.

const Importer := preload("palette_importer.gd")
const EXTENSIONS: Array[String] = ["png", "hex", "gpl", "pal"]
const ONE_ROW: Array[String] = ["hex", "gpl", "pal"]
## Images with more pixels than this are sprites, not palettes.
const MAX_PIXELS := 4096
const EMPTY := Color(0, 0, 0, 0)

enum Sort {
	BRIGHTNESS, ## Darkest to brightest.
	HUE, ## Greys first, then by hue, then by brightness.
	REVERSE, ## The other way around.
}

var rows: Array[PackedColorArray] = [PackedColorArray()]
var path := ""


## Opens [param file]; returns an error message, or "" on success.
func load_file(file: String) -> String:
	var extension := file.get_extension().to_lower()
	if not extension in EXTENSIONS:
		return "%s isn't a palette file (png, hex, gpl or pal)." % file.get_file()
	var loaded: Array[PackedColorArray] = []
	if extension in ONE_ROW:
		var text := FileAccess.get_file_as_string(file)
		if text.is_empty() and FileAccess.get_open_error() != OK:
			return "Couldn't read %s." % file.get_file()
		loaded.append(Importer.parse(text, extension))
	else:
		var image := BitKilnBaker.load_image_file(file)
		if image == null:
			return "Couldn't read %s." % file.get_file()
		if image.get_width() * image.get_height() > MAX_PIXELS:
			return "%s is %d×%d: too big for a palette. Use Colors from Image to take its colors." % [file.get_file(), image.get_width(), image.get_height()]
		loaded = rows_of(image)
	if loaded.is_empty():
		loaded.append(PackedColorArray())
	rows = loaded
	path = file
	return ""


## Writes the palette to [param file] (by default where it came from); returns an error
## message, or "" on success.
func save_file(file := "") -> String:
	if file.is_empty():
		file = path
	var extension := file.get_extension().to_lower()
	var text := ""
	match extension:
		"png":
			var error := to_image().save_png(file)
			if error != OK:
				return "Couldn't save %s (%s)." % [file.get_file(), error_string(error)]
			path = file
			return ""
		"hex":
			for c in _one_row():
				text += c.to_html(c.a < 1.0) + "\n"
		"gpl":
			var colors := _one_row()
			text = "GIMP Palette\nName: %s\nColumns: %d\n#\n" % [file.get_file().get_basename(), mini(colors.size(), 16)]
			for c in colors:
				text += "%3d %3d %3d\t#%s\n" % [c.r8, c.g8, c.b8, c.to_html(false)]
		"pal":
			var colors := _one_row()
			text = "JASC-PAL\n0100\n%d\n" % colors.size()
			for c in colors:
				text += ("%d %d %d %d\n" % [c.r8, c.g8, c.b8, c.a8]) if c.a < 1.0 else ("%d %d %d\n" % [c.r8, c.g8, c.b8])
		_:
			return "Palettes are saved as png, hex, gpl or pal."
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return "Couldn't save %s (%s)." % [file.get_file(), error_string(FileAccess.get_open_error())]
	f.store_string(text)
	f.close()
	path = file
	return ""


## Why [param file]'s format can't hold this palette as it is, or "".
func format_problem(file := "") -> String:
	var extension := (file if not file.is_empty() else path).get_extension().to_lower()
	if not extension in ONE_ROW:
		return ""
	if rows.size() > 1:
		return ".%s files hold one row: only the first is saved. Save As PNG to keep them all." % extension
	if EMPTY in rows[0]:
		return ".%s files can't hold empty slots: they're left out." % extension
	return ""


## The first row without empty slots.
func _one_row() -> PackedColorArray:
	var result := PackedColorArray()
	for c in rows[0]:
		if c.a > 0.0:
			result.append(c)
	return result


## One row per pixel row of [param image], trailing transparent pixels left out.
static func rows_of(image: Image) -> Array[PackedColorArray]:
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	var result: Array[PackedColorArray] = []
	for y in copy.get_height():
		var row := PackedColorArray()
		for x in copy.get_width():
			var c := copy.get_pixel(x, y)
			row.append(EMPTY if c.a8 == 0 else c)
		while not row.is_empty() and row[row.size() - 1].a8 == 0:
			row.resize(row.size() - 1)
		result.append(row)
	# Trailing empty rows are padding too.
	while result.size() > 1 and result[result.size() - 1].is_empty():
		result.pop_back()
	return result


## The palette as an image: a pixel row per row, padded with transparent pixels.
func to_image() -> Image:
	var width := 1
	for row in rows:
		width = maxi(width, row.size())
	var image := Image.create_empty(width, maxi(rows.size(), 1), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].size():
			image.set_pixel(x, y, rows[y][x])
	return image


func width() -> int:
	var w := 0
	for row in rows:
		w = maxi(w, row.size())
	return w


func color_count() -> int:
	var n := 0
	for row in rows:
		for c in row:
			if c.a > 0.0:
				n += 1
	return n


## A deep copy of the rows, for undo.
func snapshot() -> Array[PackedColorArray]:
	var copy: Array[PackedColorArray] = []
	for row in rows:
		copy.append(row.duplicate())
	return copy


func restore(saved: Array) -> void:
	var copy: Array[PackedColorArray] = []
	for row: PackedColorArray in saved:
		copy.append(row.duplicate())
	if copy.is_empty():
		copy.append(PackedColorArray())
	rows = copy


func set_color(row: int, index: int, color: Color) -> void:
	rows[row][index] = EMPTY if color.a8 == 0 else color


## Inserts [param color] into [param row] at [param index] (the end with -1).
func insert(row: int, index: int, color: Color) -> void:
	if index < 0 or index > rows[row].size():
		index = rows[row].size()
	rows[row].insert(index, EMPTY if color.a8 == 0 else color)


func remove(row: int, index: int) -> void:
	rows[row].remove_at(index)


## Moves the color at ([param row], [param index]) to ([param to_row], [param to_index]),
## counted before it's taken out. Returns where it ended up.
func move(row: int, index: int, to_row: int, to_index: int) -> Vector2i:
	var color := rows[row][index]
	rows[row].remove_at(index)
	if to_row == row and to_index > index:
		to_index -= 1
	to_index = clampi(to_index, 0, rows[to_row].size())
	rows[to_row].insert(to_index, color)
	return Vector2i(to_index, to_row)


## Adds a row after [param after] (the end with -1): a copy of it, or empty. Returns its index.
func add_row(after := -1, copy := true) -> int:
	var at := rows.size() if after < 0 else after + 1
	var row := rows[after].duplicate() if copy and after >= 0 and after < rows.size() else PackedColorArray()
	rows.insert(at, row)
	return at


func remove_row(row: int) -> void:
	rows.remove_at(row)
	if rows.is_empty():
		rows.append(PackedColorArray())


## Sorts [param row]; empty slots go last.
func sort_row(row: int, by: Sort) -> void:
	if by == Sort.REVERSE:
		var reversed := rows[row].duplicate()
		reversed.reverse()
		rows[row] = reversed
		return
	var colors: Array[Color] = []
	var empties := 0
	for c in rows[row]:
		if c.a > 0.0:
			colors.append(c)
		else:
			empties += 1
	if by == Sort.HUE:
		colors.sort_custom(func(a: Color, b: Color) -> bool:
			return Vector2(-1.0 if chroma(a) < 0.1 else a.h, luma(a)) < Vector2(-1.0 if chroma(b) < 0.1 else b.h, luma(b)))
	else:
		colors.sort_custom(func(a: Color, b: Color) -> bool: return luma(a) < luma(b))
	var sorted := PackedColorArray(colors)
	for i in empties:
		sorted.append(EMPTY)
	rows[row] = sorted


## How colorful [param c] is: 0 for greys, however dark or light.
static func chroma(c: Color) -> float:
	return maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))


static func luma(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## The distinct opaque colors of [param image], darkest first; reduced to [param limit]
## with median cut when there are more.
static func colors_of(image: Image, limit := 64) -> PackedColorArray:
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	var counts := {}
	var buffer := BitKilnBuffer.from_image(copy)
	for c in buffer.pixels:
		if (c >> 24) & 0xFF >= 128:
			var opaque := BitKilnBuffer.with_alpha(c, 255)
			counts[opaque] = counts.get(opaque, 0) + 1
	var packed: PackedInt32Array = PackedInt32Array(counts.keys()) if counts.size() <= limit \
		else BitKilnReduce.median_cut(counts, limit)
	var colors: Array[Color] = []
	for c in packed:
		colors.append(BitKilnBuffer.to_color(c))
	colors.sort_custom(func(a: Color, b: Color) -> bool: return luma(a) < luma(b))
	return PackedColorArray(colors)


## What the rows are for: "Find" and "Replace" for a two-row palette, else "Row 1"…
func row_label(row: int) -> String:
	if rows.size() == 2 and path.get_extension().to_lower() == "png":
		return "Find" if row == 0 else "Replace"
	return "Row %d" % (row + 1)
