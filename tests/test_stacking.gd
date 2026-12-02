extends SceneTree

var failures := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)

func canvas(ops: Array) -> BitKilnRecipe:
	var r := BitKilnRecipe.new()
	r.canvas_size = Vector2i(32, 32)
	var typed: Array[BitKilnOp] = []
	typed.assign(ops)
	r.ops = typed
	return r

func opaque_counts(ctx: BitKilnContext) -> PackedInt32Array:
	var counts := PackedInt32Array()
	var size := ctx.frame_size
	for index in ctx.frames.x * ctx.frames.y:
		var origin := Vector2i(index % ctx.frames.x, index / ctx.frames.x) * size
		var n := 0
		for y in size.y:
			for x in size.x:
				if (ctx.color.get_px(origin.x + x, origin.y + y) >> 24) & 0xFF > 0:
					n += 1
		counts.append(n)
	return counts

func _init() -> void:
	# Particles, then Animate: one animation across the particle frames, not 10 × 8
	var p := BitKilnParticles.new()
	var a := BitKilnAnimate.new()
	var flash := BitKilnMotion.create(BitKilnMotion.Effect.FLASH, 1.0)
	a.effects = [flash]
	var r := canvas([p, a])
	var c := r.run()[0]
	check(c.frames == Vector2i(10, 1), "particles + animate keep 10 frames, got %s" % c.frames)
	check(is_equal_approx(r.get_fps(), 10.0) and is_equal_approx(float(c.meta.fps), 10.0), "speed 10")
	# the same pixels as the particles alone, frame by frame, all flashed white
	var alone := canvas([p]).run()[0]
	check(opaque_counts(c) == opaque_counts(alone), "frame k shows particle frame k")
	var white := true
	for i in c.color.pixels.size():
		var px := c.color.pixels[i]
		if px != 0 and (px & 0xFFFFFF) != 0xFFFFFF:
			white = false
	check(white, "flash applied to every frame")
	# the particles' speed wins over Animate's own fps
	p.fps = 12.0
	a.fps = 8.0
	c = r.run()[0]
	check(c.frames == Vector2i(12, 1) and is_equal_approx(r.get_fps(), 12.0), "follows particles' 12 fps: %s %s" % [c.frames, r.get_fps()])
	# an explicit count resamples the animation
	a.frame_count = 6
	c = r.run()[0]
	check(c.frames == Vector2i(6, 1), "resampled to 6")
	a.frame_count = 0
	# Poses brings back the old behavior, at Animate's speed
	a.source_frames = BitKilnAnimate.SourceFrames.POSES
	c = r.run()[0]
	check(c.frames == Vector2i(a.get_frame_count(), 12) and is_equal_approx(r.get_fps(), 8.0), "poses: %s %s" % [c.frames, r.get_fps()])
	a.source_frames = BitKilnAnimate.SourceFrames.AUTO
	p.fps = 10.0
	a.fps = 10.0

	# Animate, then Particles: the particles draw on Animate's frames, at its speed
	var a2 := BitKilnAnimate.new()
	a2.effects = [BitKilnMotion.create(BitKilnMotion.Effect.JUMP, 2.0)]
	a2.fps = 12.0
	a2.duration = 0.5
	var p2 := BitKilnParticles.new()
	p2.fps = 20.0
	var src := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	src.fill_rect(Rect2i(2, 2, 4, 4), Color.RED)
	var r2 := BitKilnRecipe.new()
	r2.source = ImageTexture.create_from_image(src)
	r2.ops = [a2, p2]
	c = r2.run()[0]
	check(c.frames == Vector2i(6, 1) and is_equal_approx(r2.get_fps(), 12.0), "animate + particles: %s %s" % [c.frames, r2.get_fps()])

	# A source sheet is still poses by default; Animation treats it as one
	var sheet := Image.create(32, 8, false, Image.FORMAT_RGBA8)
	for f in 4:
		sheet.fill_rect(Rect2i(f * 8 + 2, 2, 4, 4), Color.RED)
	var r3 := BitKilnRecipe.new()
	r3.source = ImageTexture.create_from_image(sheet)
	r3.frames = Vector2i(4, 1)
	var a3 := BitKilnAnimate.new()
	r3.ops = [a3]
	check(r3.run()[0].frames == Vector2i(8, 4), "source sheet: poses")
	a3.source_frames = BitKilnAnimate.SourceFrames.ANIMATION
	a3.fps = 6.0
	check(r3.run()[0].frames == Vector2i(4, 1) and is_equal_approx(r3.get_fps(), 6.0), "source sheet as animation")

	# FX sheet, then Animate
	check(canvas([BitKilnFxSheet.new(), BitKilnAnimate.new()]).run()[0].frames == Vector2i(8, 1), "fx sheet + animate")

	# An output leaving the particles out plays at Animate's own speed
	p.fps = 12.0
	a.fps = 8.0
	var out := BitKilnOutput.create(BitKilnOutput.Kind.GIF)
	out.skip_ops = [p]
	check(is_equal_approx(r.get_fps(out), 8.0) and is_equal_approx(r.get_fps(), 12.0), "per-output speed")
	check(is_equal_approx(r.fps_before(1), 12.0) and r.fps_before(0) == 0.0, "fps before")

	# Inspector notes
	var inspector: GDScript = load("res://addons/bitkiln/editor/recipe_inspector.gd")
	var note: String = inspector.timing_note(a, r)
	check(note == "Runs across the animation before it: its frames, at 12 fps.", note)
	note = inspector.timing_note(p2, r2)
	check(note == "Draws on the animation before it, at its 12 fps.", note)
	note = inspector.timing_note(p, r)
	check(note.begins_with("Auto: 12 frames"), note)
	a.source_frames = BitKilnAnimate.SourceFrames.POSES
	note = inspector.timing_note(a, r)
	check(note.begins_with("Auto: "), note)
	print("FAILURES: ", failures)
	quit()
