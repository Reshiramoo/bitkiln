extends "res://tests/kiln_test.gd"


func palette(colors: Array) -> ImageTexture:
	var image := Image.create_empty(colors.size(), 1, false, Image.FORMAT_RGBA8)
	for i in colors.size():
		image.set_pixel(i, 0, colors[i])
	return texture(image)


## [param frames] frames of 8×8, each a left-to-right grey ramp.
func ramp(frames := 1) -> Image:
	var image := Image.create_empty(8 * frames, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8 * frames:
			var v := (x % 8) / 7.0
			image.set_pixel(x, y, Color(v, v, v))
	return image


func count(context: BitKilnContext, color: Color) -> int:
	var n := 0
	for y in context.height:
		for x in context.width:
			if near(px(context, x, y), color):
				n += 1
	return n


func distinct(context: BitKilnContext) -> int:
	var seen := {}
	for c in context.color.pixels:
		seen[c] = true
	return seen.size()


func same_frames(context: BitKilnContext) -> bool:
	var size := context.frame_size
	for y in size.y:
		for x in size.x:
			if context.color.get_px(x, y) != context.color.get_px(x + size.x, y):
				return false
	return true


func dither(colors_from: BitKilnDither.Colors, pattern: BitKilnDither.Pattern) -> BitKilnDither:
	var d := BitKilnDither.new()
	d.colors_from = colors_from
	d.palette = palette([Color.BLACK, Color.WHITE])
	d.pattern = pattern
	return d


func _init() -> void:
	var grey := solid(8, 8, Color(0.5, 0.5, 0.5))
	var P := BitKilnDither.Pattern
	var C := BitKilnDither.Colors

	# Ordered patterns
	for pattern in [P.BAYER_2, P.BAYER_4, P.BAYER_8]:
		var c := recipe(grey, [dither(C.PALETTE, pattern)]).run()[0]
		check(count(c, Color.WHITE) == 32 and count(c, Color.BLACK) == 32, "50%% grey is half white with pattern %d (%d white)" % [pattern, count(c, Color.WHITE)])
	var bayer := recipe(grey, [dither(C.PALETTE, P.BAYER_2)]).run()[0]
	check(px(bayer, 0, 0) != px(bayer, 1, 0) and px(bayer, 0, 0) == px(bayer, 1, 1), "Bayer 2x2 on 50% grey is a checkerboard")
	var quarter := recipe(solid(8, 8, Color(0.25, 0.25, 0.25)), [dither(C.PALETTE, P.BAYER_4)]).run()[0]
	check(count(quarter, Color.WHITE) == 16, "25%% grey is a quarter white (%d)" % count(quarter, Color.WHITE))
	var weak := dither(C.PALETTE, P.BAYER_4)
	weak.strength = 0.0
	var c := recipe(grey, [weak]).run()[0]
	check(distinct(c) == 1, "strength 0: one flat color")
	c = recipe(grey, [dither(C.PALETTE, P.NONE)]).run()[0]
	check(distinct(c) == 1, "no pattern: one flat color")
	c = recipe(ramp(2), [dither(C.PALETTE, P.BAYER_4)], Vector2i(2, 1)).run()[0]
	check(same_frames(c), "ordered pattern is the same on every frame")
	check(count(c, Color.WHITE) + count(c, Color.BLACK) == 128, "ramp uses only palette colors")
	check(near(px(c, 0, 3), Color.BLACK) and near(px(c, 7, 3), Color.WHITE), "ramp ends keep their colors")

	# Error diffusion
	for pattern in [P.FLOYD_STEINBERG, P.ATKINSON]:
		c = recipe(grey, [dither(C.PALETTE, pattern)]).run()[0]
		var white := count(c, Color.WHITE)
		check(white + count(c, Color.BLACK) == 64, "error diffusion %d uses only palette colors" % pattern)
		check(white >= 24 and white <= 40, "error diffusion %d: about half white (%d)" % [pattern, white])
		c = recipe(ramp(2), [dither(C.PALETTE, pattern)], Vector2i(2, 1)).run()[0]
		check(same_frames(c), "error diffusion %d stays inside each frame" % pattern)
	var fs := dither(C.PALETTE, P.FLOYD_STEINBERG)
	fs.serpentine = false
	c = recipe(grey, [fs]).run()[0]
	check(count(c, Color.WHITE) + count(c, Color.BLACK) == 64, "without serpentine too")

	# Keeping colors
	var half := solid(8, 8, Color(0.5, 0.5, 0.5))
	half.fill_rect(Rect2i(0, 0, 8, 4), Color.WHITE)
	var keep := dither(C.PALETTE, P.FLOYD_STEINBERG)
	c = recipe(half, [keep]).run()[0]
	var top_white := 0
	for y in 4:
		for x in 8:
			if near(px(c, x, y), Color.WHITE):
				top_white += 1
	check(top_white == 32, "palette colors stay as they are (%d of 32)" % top_white)
	var not_flat := dither(C.PALETTE, P.BAYER_4)
	not_flat.dither_flat_areas = false
	c = recipe(grey, [not_flat]).run()[0]
	check(distinct(c) == 1, "flat area not dithered")
	c = recipe(ramp(), [not_flat]).run()[0]
	var column := {}
	for y in 8:
		column[c.color.get_px(3, y)] = true
	check(column.size() == 2, "a ramp still is dithered")

	# Picked colors
	var three := solid(6, 2, Color.RED)
	three.fill_rect(Rect2i(2, 0, 2, 2), Color.GREEN)
	three.fill_rect(Rect2i(4, 0, 2, 2), Color.BLUE)
	var pick := dither(C.PICK, P.BAYER_4)
	c = recipe(three, [pick]).run()[0]
	check(near(px(c, 0, 0), Color.RED) and near(px(c, 2, 1), Color.GREEN) and near(px(c, 5, 1), Color.BLUE), "few colors: unchanged")
	pick.count = 2
	c = recipe(ramp(), [pick]).run()[0]
	check(distinct(c) <= 2, "pick 2 colors (%d)" % distinct(c))

	# Levels
	var lv := dither(C.LEVELS, P.BAYER_4)
	lv.levels = 2
	c = recipe(solid(8, 8, Color(0.5, 0.2, 0.8)), [lv]).run()[0]
	var ok := true
	for y in 8:
		for x in 8:
			var col := px(c, x, y)
			for v in [col.r, col.g, col.b]:
				if v != 0.0 and v != 1.0:
					ok = false
	check(ok, "levels 2: every channel on or off")
	check(distinct(c) > 1, "levels 2: dithered")
	lv.levels = 3
	c = recipe(solid(4, 4, Color(0.5, 0.5, 0.5)), [lv]).run()[0]
	check(distinct(c) == 1 and near(px(c, 0, 0), Color(128 / 255.0, 128 / 255.0, 128 / 255.0)), "levels 3: middle grey is a level")

	# Alpha
	var soft := solid(8, 8, Color(1, 1, 1, 0.5))
	soft.set_pixel(0, 0, Color(1, 1, 1, 0.6))
	soft.set_pixel(1, 0, Color(1, 1, 1, 0.4))
	var a := dither(C.PALETTE, P.BAYER_4)
	c = recipe(soft, [a]).run()[0]
	check(px(c, 0, 0).a == 1.0 and px(c, 1, 0).a == 0.0, "cut alpha at the threshold")
	a.alpha = BitKilnDither.Alpha.DITHER
	c = recipe(solid(8, 8, Color(1, 1, 1, 0.5)), [a]).run()[0]
	check(count(c, Color.WHITE) == 32 and count(c, Color(0, 0, 0, 0)) == 32, "dithered alpha: half opaque (%d)" % count(c, Color.WHITE))
	a.alpha = BitKilnDither.Alpha.KEEP
	c = recipe(solid(4, 4, Color(1, 1, 1, 0.5)), [a]).run()[0]
	check(absf(px(c, 0, 0).a - 0.5) < 0.01 and near(Color(px(c, 0, 0), 1.0), Color.WHITE), "keep alpha")

	# No palette
	var none := dither(C.PALETTE, P.BAYER_4)
	none.palette = null
	c = recipe(grey, [none]).run()[0]
	check(near(px(c, 0, 0), Color(0.5, 0.5, 0.5)) and "Dither: no palette colors." in c.warnings, "no palette: warns, unchanged")
	finish()
