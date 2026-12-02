extends "res://tests/kiln_test.gd"


## 16×16, a red 8×8 square at (4, 4).
func square() -> Image:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(4, 4, 8, 8), Color.RED)
	return image


func count_color(context: BitKilnContext, color: Color, rect := Rect2i()) -> int:
	if rect.size == Vector2i.ZERO:
		rect = Rect2i(0, 0, context.width, context.height)
	var n := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if near(px(context, x, y), color):
				n += 1
	return n


func _init() -> void:
	# Overlay: Erase
	var hole := BitKilnOverlay.new()
	hole.texture = texture(solid(2, 2, Color.WHITE))
	hole.blend = BitKilnOverlay.Blend.ERASE
	var c := recipe(square(), [hole]).run()[0]
	check(px(c, 7, 7).a == 0.0 and px(c, 8, 8).a == 0.0 and near(px(c, 6, 7), Color.RED), "erase cuts a 2x2 hole")
	hole.texture = texture(solid(2, 2, Color(0, 0, 0, 0.5)))
	hole.dither = false
	c = recipe(square(), [hole]).run()[0]
	check(absf(px(c, 7, 7).a - 0.5) < 0.01 and near(Color(px(c, 7, 7), 1.0), Color.RED), "half-alpha texture erases half")
	check(BitKilnOverlay.mix(0, 0, BitKilnOverlay.Blend.ERASE) == 0, "erasing nothing leaves nothing")

	# Gradient overlay
	var g := BitKilnGradientOverlay.new()
	var black_white := Gradient.new()
	black_white.colors = PackedColorArray([Color.WHITE, Color.BLACK])
	g.colors = black_white
	g.steps = 2
	g.dither = false
	c = recipe(square(), [g]).run()[0]
	check(near(px(c, 6, 4), Color(0.75, 0.75, 0.75)) or near(px(c, 6, 4), Color.WHITE) or px(c, 6, 4).r > 0.7, "top band light: %s" % px(c, 6, 4))
	check(px(c, 6, 11).r < 0.3, "bottom band dark: %s" % px(c, 6, 11))
	check(px(c, 0, 0).a == 0.0, "clipped to the sprite")
	check(c.color.get_colors().size() == 2, "two bands, two colors: %d" % c.color.get_colors().size())
	g.angle = 0.0
	c = recipe(square(), [g]).run()[0]
	check(px(c, 4, 8).r > 0.7 and px(c, 11, 8).r < 0.3, "left to right")
	g.clip_to_sprite = false
	g.span = BitKilnGradientOverlay.Span.FRAME
	c = recipe(square(), [g]).run()[0]
	check(px(c, 0, 0).a == 1.0 and px(c, 15, 0).r < 0.3, "whole frame, unclipped")
	g.span = BitKilnGradientOverlay.Span.SPRITE
	g.clip_to_sprite = true
	g.shape = BitKilnGradientOverlay.Shape.RADIAL
	g.radius = 0.5
	c = recipe(square(), [g]).run()[0]
	check(px(c, 7, 7).r > 0.7 and px(c, 4, 4).r < 0.3, "radial: light middle, dark corner")
	# alpha dithered into whole pixels: no new colors
	g = BitKilnGradientOverlay.new()
	var half := Gradient.new()
	half.colors = PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.5)])
	g.colors = half
	c = recipe(square(), [g]).run()[0]
	check(c.color.get_colors().size() == 1 and absf(px(c, 6, 6).g - 0.5) < 0.02, "half alpha mixed by default")
	g.dither_alpha = true
	c = recipe(square(), [g]).run()[0]
	var whites := count_color(c, Color.WHITE)
	check(whites == 32 and count_color(c, Color.RED) == 32, "half alpha, dithered: %d white" % whites)
	g.blend = BitKilnOverlay.Blend.MULTIPLY
	g.colors = null
	c = recipe(square(), [g]).run()[0]
	check(px(c, 0, 0).a == 0.0, "multiply keeps the shape")
	# one box for all frames: the same bands on every frame
	var sheet := Image.create_empty(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill_rect(Rect2i(4, 2, 8, 8), Color.RED)
	sheet.fill_rect(Rect2i(16 + 4, 6, 8, 8), Color.RED)
	g = BitKilnGradientOverlay.new()
	g.colors = black_white
	g.steps = 4
	g.dither = false
	c = recipe(sheet, [g], Vector2i(2, 1)).run()[0]
	check(px(c, 6, 9).is_equal_approx(px(c, 16 + 6, 9)), "same band at the same row on both frames")

	# Scatter
	var dot := BitKilnScatter.new()
	dot.texture = texture(solid(1, 1, Color.BLUE))
	dot.count = 6
	dot.spacing = 2
	dot.inset = 1
	c = recipe(square(), [dot]).run()[0]
	var blues := count_color(c, Color.BLUE, Rect2i(5, 5, 6, 6))
	check(blues == 6 and count_color(c, Color.BLUE) == 6, "6 dots, all 1px inside the square: %d" % blues)
	check(recipe(square(), [dot]).run()[0].color.pixels == c.color.pixels, "same seed, same spots")
	dot.seed = 2
	check(recipe(square(), [dot]).run()[0].color.pixels != c.color.pixels, "seed changes spots")
	dot.place = BitKilnScatter.Place.AROUND_SPRITE
	dot.clip_to_sprite = false
	c = recipe(square(), [dot]).run()[0]
	check(count_color(c, Color.BLUE) == 6 and count_color(c, Color.BLUE, Rect2i(3, 3, 10, 10)) == 0, "around: away from the square")
	dot.spacing = 100
	c = recipe(square(), [dot]).run()[0]
	check(count_color(c, Color.BLUE) == 1, "spacing limits the count")
	# same spots on every frame vs new ones
	var two := Image.create_empty(32, 16, false, Image.FORMAT_RGBA8)
	two.fill_rect(Rect2i(4, 4, 8, 8), Color.RED)
	two.fill_rect(Rect2i(20, 4, 8, 8), Color.RED)
	dot = BitKilnScatter.new()
	dot.texture = texture(solid(1, 1, Color.BLUE))
	c = recipe(two, [dot], Vector2i(2, 1)).run()[0]
	var same := true
	for y in 16:
		for x in 16:
			if near(px(c, x, y), Color.BLUE) != near(px(c, 16 + x, y), Color.BLUE):
				same = false
	check(same, "same spots on both frames")
	dot.spots = BitKilnScatter.Spots.NEW
	c = recipe(two, [dot], Vector2i(2, 1)).run()[0]
	same = true
	for y in 16:
		for x in 16:
			if near(px(c, x, y), Color.BLUE) != near(px(c, 16 + x, y), Color.BLUE):
				same = false
	check(not same, "new spots per frame")
	# clipping at the edge, random frames of the stamp, variants
	var big := BitKilnScatter.new()
	big.texture = texture(solid(5, 5, Color.GREEN))
	big.inset = 0
	big.count = 20
	big.spacing = 0
	c = recipe(square(), [big]).run()[0]
	check(count_color(c, Color.GREEN) > 0 and count_color(c, Color.GREEN, Rect2i(4, 4, 8, 8)) == count_color(c, Color.GREEN), "clipped to the sprite")
	var strip := Image.create_empty(2, 1, false, Image.FORMAT_RGBA8)
	strip.set_pixel(0, 0, Color.GREEN)
	strip.set_pixel(1, 0, Color.BLUE)
	# stamps stay inside the frame
	var around := BitKilnScatter.new()
	around.texture = texture(solid(3, 3, Color.GREEN))
	around.place = BitKilnScatter.Place.AROUND_SPRITE
	around.count = 40
	around.spacing = 0
	around.inset = 0
	c = recipe(square(), [around]).run()[0]
	check(count_color(c, Color.GREEN) > 0, "around stamps drawn")
	var whole := true
	var seen := {}
	for y in 16:
		for x in 16:
			seen[Vector2i(x, y)] = near(px(c, x, y), Color.GREEN)
	# every green pixel belongs to a 3x3 block that is fully green somewhere around it
	for p: Vector2i in seen:
		if not seen[p]:
			continue
		var in_block := false
		for oy in range(-2, 1):
			for ox in range(-2, 1):
				var full := true
				for dy in 3:
					for dx in 3:
						if not seen.get(p + Vector2i(ox + dx, oy + dy), false):
							full = false
				if full:
					in_block = true
		if not in_block:
			whole = false
	check(whole, "no stamp cut off at the frame's edge")
	big.texture = texture(strip)
	big.texture_frames = Vector2i(2, 1)
	c = recipe(square(), [big]).run()[0]
	check(count_color(c, Color.GREEN) > 0 and count_color(c, Color.BLUE) > 0, "random stamp frames")
	big.variants = 3
	var versions := recipe(square(), [big]).run()
	check(versions.size() == 3 and versions[2].variant == "v3" and versions[0].color.pixels != versions[1].color.pixels, "variants differ")
	big.texture = null
	big.variants = 1
	check(recipe(square(), [big]).run()[0].color.get_colors().size() == 1, "no texture, no change")

	# Reflection
	var r := BitKilnReflection.new()
	r.wave_amount = 0.0
	r.dither = false
	r.fade = 0.0
	r.opacity = 1.0
	r.squash = 1.0
	r.tint = Color(0, 0, 0, 0)
	var tall := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	tall.fill_rect(Rect2i(2, 2, 4, 3), Color.RED)
	tall.set_pixel(2, 2, Color.BLUE) # top-left marks the top
	c = recipe(tall, [r]).run()[0]
	check(c.frame_size == Vector2i(8, 8), "fits without growing: %s" % c.frame_size)
	check(near(px(c, 2, 7), Color.BLUE) and near(px(c, 3, 5), Color.RED) and px(c, 2, 5).is_equal_approx(Color.RED), "mirrored under the sprite")
	r.gap = 2
	c = recipe(tall, [r]).run()[0]
	check(c.frame_size == Vector2i(8, 10) and near(px(c, 2, 9), Color.BLUE) and px(c, 2, 6).a == 0.0, "grows to fit, with a gap: %s" % c.frame_size)
	r.grow = false
	c = recipe(tall, [r]).run()[0]
	check(c.frame_size == Vector2i(8, 8), "no growing when off")
	r.grow = true
	r.gap = 0
	r.squash = 0.5
	c = recipe(tall, [r]).run()[0]
	check(px(c, 3, 5).a > 0.0 and px(c, 3, 6).a > 0.0 and px(c, 3, 7).a == 0.0, "squashed to half height")
	r.squash = 1.0
	r.tint = Color(0, 0, 1, 1)
	c = recipe(tall, [r]).run()[0]
	check(near(px(c, 3, 5), Color.BLUE), "tinted")
	r.tint = Color(0, 0, 0, 0)
	r.opacity = 0.5
	r.dither = true
	var wide := Image.create_empty(8, 16, false, Image.FORMAT_RGBA8)
	wide.fill_rect(Rect2i(0, 4, 8, 4), Color.RED)
	c = recipe(wide, [r]).run()[0]
	var reds := count_color(c, Color.RED, Rect2i(0, 8, 8, 4))
	check(reds == 16, "half opacity dithered: %d of 32" % reds)
	# ground stays put on a jump: the reflection moves away
	var jump := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	jump.fill_rect(Rect2i(2, 8, 4, 4), Color.RED)
	jump.fill_rect(Rect2i(8 + 2, 4, 4, 4), Color.RED)
	r = BitKilnReflection.new()
	r.wave_amount = 0.0
	r.dither = false
	r.fade = 0.0
	r.squash = 1.0
	c = recipe(jump, [r], Vector2i(2, 1)).run()[0]
	check(px(c, 3, 12).a > 0.0 and px(c, 8 + 3, 15).a == 0.0 and px(c, 8 + 3, 16).a > 0.0, "reflection hangs from one ground line")
	# ripple loops
	r.wave_amount = 2.0
	r.wave_cycles = 1.0
	var frames := Image.create_empty(32, 16, false, Image.FORMAT_RGBA8)
	for f in 4:
		frames.fill_rect(Rect2i(f * 8 + 2, 2, 4, 6), Color.RED)
	c = recipe(frames, [r], Vector2i(4, 1)).run()[0]
	var shifted := false
	for y in range(8, c.height):
		for x in 8:
			if (px(c, x, y).a > 0.0) != (px(c, 8 + x, y).a > 0.0):
				shifted = true
	check(shifted, "ripple moves between frames")
	finish()
