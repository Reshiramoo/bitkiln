extends SceneTree

var failures := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)

func tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)

func solid(w: int, h: int, c: Color) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return img

func run(source: Image, overlay: BitKilnOverlay, frames := Vector2i.ONE) -> BitKilnContext:
	var r := BitKilnRecipe.new()
	r.source = tex(source)
	r.frames = frames
	r.ops = [overlay]
	return r.run()[0]

func px(ctx: BitKilnContext, x: int, y: int) -> Color:
	return BitKilnBuffer.to_color(ctx.color.get_px(x, y))

func near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01 and absf(a.a - b.a) < 0.01

func _init() -> void:
	# 8x8 sprite: a red 4x4 square in the middle, transparent around it
	var sprite := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	sprite.fill_rect(Rect2i(2, 2, 4, 4), Color.RED)
	var dot := solid(2, 2, Color.BLUE)

	# Place: centered by default
	var o := BitKilnOverlay.new()
	o.texture = tex(dot)
	var c := run(sprite, o)
	check(near(px(c, 3, 3), Color.BLUE) and near(px(c, 4, 4), Color.BLUE), "centered 2x2 at 3,3")
	check(near(px(c, 2, 2), Color.RED) and near(px(c, 5, 5), Color.RED), "rest untouched")
	# align and offset
	o.align = Vector2(0, 0)
	o.offset = Vector2i(1, 0)
	c = run(sprite, o)
	check(near(px(c, 1, 0), Color.BLUE) and near(px(c, 2, 1), Color.BLUE) and px(c, 0, 0).a == 0.0, "top left, 1 px right")
	o.align = Vector2(1, 1)
	o.offset = Vector2i.ZERO
	c = run(sprite, o)
	check(near(px(c, 7, 7), Color.BLUE) and near(px(c, 6, 6), Color.BLUE), "bottom right")
	# clipped at the frame's edge, never into the next frame
	var sheet := Image.create(16, 8, false, Image.FORMAT_RGBA8)
	o.align = Vector2(1, 0)
	o.offset = Vector2i(1, 0)
	c = run(sheet, o, Vector2i(2, 1))
	check(near(px(c, 7, 0), Color.BLUE) and px(c, 8, 0).a == 0.0 and near(px(c, 15, 0), Color.BLUE), "clipped per frame")

	# Tile
	var checker := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	checker.set_pixel(0, 0, Color.WHITE)
	o = BitKilnOverlay.new()
	o.texture = tex(checker)
	o.placement = BitKilnOverlay.Placement.TILE
	c = run(sprite, o)
	check(near(px(c, 0, 0), Color.WHITE) and near(px(c, 6, 6), Color.WHITE) and px(c, 1, 0).a == 0.0 and near(px(c, 3, 2), Color.RED), "tiled")
	o.offset = Vector2i(1, 1)
	c = run(sprite, o)
	check(near(px(c, 1, 1), Color.WHITE) and px(c, 0, 0).a == 0.0, "tile offset")

	# Stretch, nearest neighbour
	var halves := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	halves.set_pixel(0, 0, Color.GREEN)
	halves.set_pixel(1, 0, Color.BLUE)
	o = BitKilnOverlay.new()
	o.texture = tex(halves)
	o.placement = BitKilnOverlay.Placement.STRETCH
	c = run(sprite, o)
	check(near(px(c, 3, 7), Color.GREEN) and near(px(c, 4, 0), Color.BLUE), "stretched")

	# Blend modes
	var grey := solid(8, 8, Color(0.5, 0.5, 0.5))
	o = BitKilnOverlay.new()
	o.texture = tex(grey)
	o.blend = BitKilnOverlay.Blend.MULTIPLY
	c = run(sprite, o)
	check(near(px(c, 3, 3), Color(0.5, 0, 0)) and px(c, 0, 0).a == 0.0, "multiply keeps the sprite's shape %s" % px(c, 3, 3))
	o.blend = BitKilnOverlay.Blend.SCREEN
	c = run(sprite, o)
	check(near(px(c, 3, 3), Color(1, 0.5, 0.5)), "screen %s" % px(c, 3, 3))
	o.blend = BitKilnOverlay.Blend.ADD
	c = run(sprite, o)
	check(near(px(c, 3, 3), Color(1, 0.5, 0.5)), "add")
	o.blend = BitKilnOverlay.Blend.OVERLAY
	c = run(sprite, o)
	check(near(px(c, 3, 3), Color(1, 0, 0)), "overlay on pure red %s" % px(c, 3, 3))
	o.blend = BitKilnOverlay.Blend.BEHIND
	c = run(sprite, o)
	check(near(px(c, 3, 3), Color.RED) and near(px(c, 0, 0), Color(0.5, 0.5, 0.5)), "behind")
	o.blend = BitKilnOverlay.Blend.NORMAL
	o.clip_to_sprite = true
	c = run(sprite, o)
	check(near(px(c, 3, 3), Color(0.5, 0.5, 0.5)) and px(c, 0, 0).a == 0.0, "clipped normal")

	# Opacity: dithered keeps colors, mixed blends them
	o = BitKilnOverlay.new()
	o.texture = tex(solid(8, 8, Color.BLUE))
	o.opacity = 0.5
	c = run(sprite, o)
	var blues := 0
	var reds := 0
	for y in range(2, 6):
		for x in range(2, 6):
			if near(px(c, x, y), Color.BLUE):
				blues += 1
			elif near(px(c, x, y), Color.RED):
				reds += 1
	check(blues == 8 and reds == 8, "dithered half opacity: %d blue, %d red" % [blues, reds])
	o.dither = false
	c = run(sprite, o)
	check(absf(px(c, 3, 3).b - 0.5) < 0.02 and absf(px(c, 3, 3).r - 0.5) < 0.02, "mixed half opacity %s" % px(c, 3, 3))

	# Animated overlay: its frames go on the image's frames in turn
	var strip := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	strip.fill_rect(Rect2i(0, 0, 2, 2), Color.GREEN)
	strip.fill_rect(Rect2i(2, 0, 2, 2), Color.BLUE)
	o = BitKilnOverlay.new()
	o.texture = tex(strip)
	o.texture_frames = Vector2i(2, 1)
	o.align = Vector2.ZERO
	var three := Image.create(24, 8, false, Image.FORMAT_RGBA8)
	c = run(three, o, Vector2i(3, 1))
	check(near(px(c, 0, 0), Color.GREEN) and near(px(c, 8, 0), Color.BLUE) and near(px(c, 16, 0), Color.GREEN), "overlay frames cycle")
	o.frame = 1
	c = run(three, o, Vector2i(3, 1))
	check(px(c, 0, 0).a == 0.0 and near(px(c, 8, 0), Color.BLUE) and px(c, 16, 0).a == 0.0, "one frame only")

	# Normal layer, and a missing one
	o = BitKilnOverlay.new()
	o.texture = tex(dot)
	o.layer = BitKilnOverlay.Layer.NORMAL
	c = run(sprite, o)
	check(not c.warnings.is_empty(), "warns without a normal map")
	var r := BitKilnRecipe.new()
	r.source = tex(sprite)
	r.ops = [BitKilnNormalMap.new(), o]
	c = r.run()[0]
	check(c.warnings.is_empty() and near(BitKilnBuffer.to_color(c.get_layer(BitKilnContext.NORMAL).get_px(3, 3)), Color.BLUE)
		and near(px(c, 3, 3), Color.RED), "drawn on the normal layer only")

	# Mask from the base op
	o = BitKilnOverlay.new()
	o.texture = tex(solid(8, 8, Color.BLUE))
	var left := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	left.fill_rect(Rect2i(0, 0, 4, 8), Color.WHITE)
	o.mask = tex(left)
	c = run(sprite, o)
	check(near(px(c, 3, 3), Color.BLUE) and near(px(c, 4, 3), Color.RED), "mask limits it")

	# Nothing to draw
	o = BitKilnOverlay.new()
	c = run(sprite, o)
	check(near(px(c, 3, 3), Color.RED) and c.warnings.is_empty(), "no texture, no change")
	print("FAILURES: ", failures)
	quit()
