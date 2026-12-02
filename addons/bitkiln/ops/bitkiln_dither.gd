@tool
@icon("res://addons/bitkiln/icons/op.svg")
class_name BitKilnDither
extends BitKilnOp
## Reduces the image to a few colors and dithers between them: retro shading, smooth
## gradients and glows in a small palette, soft edges turned into pixel patterns.
##
## The colors come from a palette texture, are picked from the image itself, or are a
## number of levels per channel. Ordered (Bayer) patterns stay put from frame to frame, so
## animations don't crawl; error diffusion (Floyd–Steinberg, Atkinson) looks more organic
## but changes wherever the image changes. With [member keep_palette_colors] and
## [member dither_flat_areas] off, only the soft parts get a pattern and the flat colors of
## hand-drawn art stay clean. Patterns line up with each frame, not the sheet.
## Add a Palette output to save the colors it used.

enum Colors {
	PALETTE, ## The colors of [member palette].
	PICK, ## [member count] colors picked from the image (median cut).
	LEVELS, ## [member levels] steps per red, green and blue channel: posterized, retro.
}
enum Pattern {
	NONE, ## No dithering: every pixel takes its nearest color.
	BAYER_2, ## Ordered 2×2: a coarse checkerboard.
	BAYER_4, ## Ordered 4×4: the classic.
	BAYER_8, ## Ordered 8×8: the finest ordered gradients.
	FLOYD_STEINBERG, ## Error diffusion: smooth and organic, noisier.
	ATKINSON, ## Error diffusion that keeps more contrast: crisp, a little blown out, as on early Macs.
}
enum Alpha {
	KEEP, ## Transparency stays as it is.
	CUT, ## Pixels below [member alpha_threshold] become transparent, the rest opaque.
	DITHER, ## Partial transparency becomes an ordered pattern of opaque and empty pixels.
}

## Where the colors come from.
@export var colors_from := Colors.PICK:
	set(value):
		colors_from = value
		notify_property_list_changed()
## Every distinct color in this image is a palette color (a Lospec palette imported by
## BitKiln works).
@export var palette: Texture2D
## How many colors to pick, across all frames.
@export_range(2, 256, 1) var count := 8
## Steps per channel (2 = 8 colors in all, 4 = 64).
@export_range(2, 16, 1) var levels := 4
## The dither pattern.
@export var pattern := Pattern.BAYER_4:
	set(value):
		pattern = value
		notify_property_list_changed()
## How strongly colors mix, 0–1: 0 = flat bands, 1 = the full pattern.
@export_range(0.0, 1.0, 0.01) var strength := 1.0
## Error diffusion: go back and forth along the rows, which avoids diagonal streaks.
@export var serpentine := true
## Pixels that already have one of the colors stay as they are.
@export var keep_palette_colors := true
## Dither areas of one flat color too, to show colors between the palette's. Off: only
## pixels next to a different color (gradients, glows, soft edges) get a pattern; flat
## areas just take their nearest color.
@export var dither_flat_areas := true
## What happens to partial transparency.
@export var alpha := Alpha.CUT:
	set(value):
		alpha = value
		notify_property_list_changed()
## For Cut: pixels with at least this alpha become opaque.
@export_range(0.01, 1.0, 0.01) var alpha_threshold := 0.5


func _validate_property(property: Dictionary) -> void:
	var hide := false
	match property.name:
		"palette": hide = colors_from != Colors.PALETTE
		"count": hide = colors_from != Colors.PICK
		"levels": hide = colors_from != Colors.LEVELS
		"strength": hide = pattern == Pattern.NONE
		"serpentine": hide = pattern < Pattern.FLOYD_STEINBERG
		"alpha_threshold": hide = alpha != Alpha.CUT
	if hide:
		property.usage = PROPERTY_USAGE_STORAGE


func _apply(context: BitKilnContext) -> void:
	var p := context.color.pixels
	_handle_alpha(context, p)
	var colors := _colors(p)
	if colors.is_empty() and colors_from != Colors.LEVELS:
		if colors_from == Colors.PALETTE:
			context.warn("Dither: no palette colors.")
		context.color.pixels = p
		return
	var exact := {}
	if keep_palette_colors:
		if colors_from == Colors.LEVELS:
			for c in _distinct(p):
				var opaque := BitKilnBuffer.with_alpha(c, 255)
				if _snap(opaque, colors) == opaque:
					exact[opaque] = true
		else:
			for c in colors:
				exact[c] = true
	var flat := _flat(context, p) if not dither_flat_areas else PackedByteArray()
	if pattern >= Pattern.FLOYD_STEINBERG:
		_diffuse(context, p, colors, exact, flat)
	else:
		_ordered(context, p, colors, exact, flat)
	context.color.pixels = p


func _handle_alpha(context: BitKilnContext, p: PackedInt32Array) -> void:
	if alpha == Alpha.KEEP:
		return
	var threshold := roundi(alpha_threshold * 255.0)
	var n := 1 << pattern if pattern >= Pattern.BAYER_2 and pattern <= Pattern.BAYER_8 else 4
	var matrix := BitKilnQuantize.bayer_matrix(n)
	var size := context.frame_size
	var w := context.width
	for i in p.size():
		var c := p[i]
		if c == 0:
			continue
		var a := (c >> 24) & 0xFF
		if a == 255:
			continue
		var solid := a >= threshold
		if alpha == Alpha.DITHER:
			var x := (i % w) % size.x
			var y := (i / w) % size.y
			solid = a / 255.0 > matrix[(y % n) * n + x % n]
		p[i] = BitKilnBuffer.with_alpha(c, 255) if solid else 0


## The colors to use, opaque; empty for Levels.
func _colors(p: PackedInt32Array) -> PackedInt32Array:
	var result := PackedInt32Array()
	match colors_from:
		Colors.PALETTE:
			for c in BitKilnPalette.load_colors(palette):
				var opaque := BitKilnBuffer.with_alpha(c, 255)
				if not result.has(opaque):
					result.append(opaque)
		Colors.PICK:
			var counts := {}
			for c in p:
				if c != 0:
					var opaque := BitKilnBuffer.with_alpha(c, 255)
					counts[opaque] = counts.get(opaque, 0) + 1
			if counts.size() <= count:
				result = PackedInt32Array(counts.keys())
			elif not counts.is_empty():
				result = BitKilnReduce.median_cut(counts, count)
	return result


static func _distinct(p: PackedInt32Array) -> Array:
	var seen := {}
	for c in p:
		if c != 0:
			seen[c] = true
	return seen.keys()


## The nearest available color to the opaque color [param c].
func _snap(c: int, colors: PackedInt32Array) -> int:
	if colors_from == Colors.LEVELS:
		var step := 255.0 / (levels - 1)
		return BitKilnBuffer.pack(roundi(roundf((c & 0xFF) / step) * step),
			roundi(roundf(((c >> 8) & 0xFF) / step) * step),
			roundi(roundf(((c >> 16) & 0xFF) / step) * step), 255)
	return colors[BitKilnPalette.nearest(c, colors)]


## How far apart neighbouring colors are, for the size of ordered dithering's nudges.
func _spacing(colors: PackedInt32Array) -> float:
	if colors_from == Colors.LEVELS:
		return 255.0 / (levels - 1)
	if colors.size() < 2:
		return 0.0
	var total := 0.0
	for a in colors:
		var best := INF
		for b in colors:
			if a != b:
				var d := Vector3(a & 0xFF, (a >> 8) & 0xFF, (a >> 16) & 0xFF).distance_to(Vector3(b & 0xFF, (b >> 8) & 0xFF, (b >> 16) & 0xFF))
				best = minf(best, d)
		total += best
	# The nudge moves all three channels together, along the grey axis.
	return total / colors.size() / sqrt(3.0)


## 1 for pixels whose four neighbours in the frame have their color (or are empty).
static func _flat(context: BitKilnContext, p: PackedInt32Array) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(p.size())
	var size := context.frame_size
	var w := context.width
	for i in p.size():
		var c := p[i]
		if c == 0:
			continue
		var x := i % w
		var y := i / w
		var lx := x % size.x
		var ly := y % size.y
		var same := true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if lx + d.x < 0 or lx + d.x >= size.x or ly + d.y < 0 or ly + d.y >= size.y:
				continue
			var other := p[(y + d.y) * w + x + d.x]
			if other != 0 and other != c:
				same = false
				break
		result[i] = 1 if same else 0
	return result


func _ordered(context: BitKilnContext, p: PackedInt32Array, colors: PackedInt32Array, exact: Dictionary, flat: PackedByteArray) -> void:
	var n := 1 << pattern if pattern != Pattern.NONE else 1
	var matrix := BitKilnQuantize.bayer_matrix(n)
	var spread := _spacing(colors) * strength
	var size := context.frame_size
	var w := context.width
	var cache := {}
	for i in p.size():
		var c := p[i]
		if c == 0:
			continue
		var opaque := BitKilnBuffer.with_alpha(c, 255)
		if exact.has(opaque):
			continue
		var shift := 0
		var cell := 0
		if n > 1 and (flat.is_empty() or flat[i] == 0):
			cell = ((i / w) % size.y % n) * n + (i % w) % size.x % n
			shift = roundi((matrix[cell] - 0.5) * spread)
		var key := opaque * 65 + (cell if shift != 0 else 64)
		if not cache.has(key):
			cache[key] = _snap(BitKilnBuffer.pack((c & 0xFF) + shift, ((c >> 8) & 0xFF) + shift, ((c >> 16) & 0xFF) + shift, 255), colors)
		p[i] = BitKilnBuffer.with_alpha(cache[key], (c >> 24) & 0xFF)


func _diffuse(context: BitKilnContext, p: PackedInt32Array, colors: PackedInt32Array, exact: Dictionary, flat: PackedByteArray) -> void:
	var kernel: Array = [[1, 0, 7.0 / 16], [-1, 1, 3.0 / 16], [0, 1, 5.0 / 16], [1, 1, 1.0 / 16]]
	if pattern == Pattern.ATKINSON:
		kernel = [[1, 0, 0.125], [2, 0, 0.125], [-1, 1, 0.125], [0, 1, 0.125], [1, 1, 0.125], [0, 2, 0.125]]
	var size := context.frame_size
	var w := context.width
	var cache := {}
	# Error diffusion runs inside each frame on its own, so frames don't bleed into each other.
	var error := PackedFloat32Array()
	error.resize(size.x * size.y * 3)
	for index in context.frames.x * context.frames.y:
		var cell := Vector2i(index % context.frames.x, index / context.frames.x) * size
		error.fill(0.0)
		for y in size.y:
			var back := serpentine and y % 2 == 1
			for k in size.x:
				var x := size.x - 1 - k if back else k
				var i := (cell.y + y) * w + cell.x + x
				var c := p[i]
				if c == 0:
					continue
				var opaque := BitKilnBuffer.with_alpha(c, 255)
				if exact.has(opaque):
					continue
				var e := (y * size.x + x) * 3
				var spread := flat.is_empty() or flat[i] == 0
				var want := Vector3(c & 0xFF, (c >> 8) & 0xFF, (c >> 16) & 0xFF)
				if spread:
					want += Vector3(error[e], error[e + 1], error[e + 2])
				want = want.clamp(Vector3.ZERO, Vector3(255, 255, 255))
				var key := BitKilnBuffer.pack(roundi(want.x), roundi(want.y), roundi(want.z), 255)
				if not cache.has(key):
					cache[key] = _snap(key, colors)
				var got: int = cache[key]
				p[i] = BitKilnBuffer.with_alpha(got, (c >> 24) & 0xFF)
				if not spread:
					continue
				var diff := (want - Vector3(got & 0xFF, (got >> 8) & 0xFF, (got >> 16) & 0xFF)) * strength
				for tap: Array in kernel:
					var tx: int = x + (-tap[0] if back else tap[0])
					var ty: int = y + tap[1]
					if tx < 0 or tx >= size.x or ty >= size.y:
						continue
					var t := (ty * size.x + tx) * 3
					error[t] += diff.x * tap[2]
					error[t + 1] += diff.y * tap[2]
					error[t + 2] += diff.z * tap[2]
