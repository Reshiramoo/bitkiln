extends SceneTree

var failures := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)

func recipe(ops: Array, frames := Vector2i.ONE, size := Vector2i(32, 32)) -> BitKilnRecipe:
	var r := BitKilnRecipe.new()
	r.canvas_size = size
	r.frames = frames
	var typed: Array[BitKilnOp] = []
	typed.assign(ops)
	r.ops = typed
	return r

func hero() -> ImageTexture:
	var img := Image.create(12, 16, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(3, 2, 6, 12), Color(0.8, 0.3, 0.2))
	return ImageTexture.create_from_image(img)

func gif_delay(bytes: PackedByteArray) -> int:
	for i in bytes.size() - 5:
		if bytes[i] == 0x21 and bytes[i + 1] == 0xF9 and bytes[i + 2] == 0x04:
			return bytes[i + 4] | (bytes[i + 5] << 8)
	return -1

func _init() -> void:
	# Animate: Auto frame counts
	var a := BitKilnAnimate.new()
	a.effects = [BitKilnMotion.create(BitKilnMotion.Effect.SQUASH, 0.2)]
	check(a.frame_count == 0 and a.get_frame_count() == 8, "default auto 8, got %d" % a.get_frame_count())
	a.duration = 1.2
	check(a.get_frame_count() == 12, "1.2 s at 10 fps = 12, got %d" % a.get_frame_count())
	a.fps = 12.0
	a.duration = 0.5
	check(a.get_frame_count() == 6 and is_equal_approx(a.get_duration(), 0.5), "0.5 s at 12 fps = 6")
	a.frame_count = 5
	check(a.get_frame_count() == 5 and is_equal_approx(a.get_duration(), 5.0 / 12.0), "explicit count, duration follows")
	a.frame_count = 1
	check(a.frame_count == 2, "explicit count at least 2")
	a.frame_count = 0
	# cycles nudging
	var blink := BitKilnMotion.create(BitKilnMotion.Effect.BLINK, 1.0)
	blink.cycles = 3.0
	a.effects = [blink]
	a.fps = 10.0
	a.duration = 0.8
	check(a.get_frame_count() == 6, "3 blinks loop: 8 nudged to 6, got %d" % a.get_frame_count())
	blink.cycles = 4.0
	a.loop = false
	check(a.get_frame_count() == 9, "4 blinks one-shot: 8 nudged to 9, got %d" % a.get_frame_count())
	a.duration = 3.0
	check(a.get_frame_count() == 33, "one-shot 30 frames -> 33 (32 steps), got %d" % a.get_frame_count())
	blink.start = 0.2
	check(a.get_frame_count() == 30, "partial windows don't nudge, got %d" % a.get_frame_count())
	var r := BitKilnRecipe.new()
	r.source = hero()
	var anim := BitKilnAnimate.new()
	anim.effects = [BitKilnMotion.create(BitKilnMotion.Effect.JUMP, 3.0)]
	anim.fps = 12.0
	anim.duration = 1.0
	r.ops = [anim]
	check(r.run()[0].frames == Vector2i(12, 1), "animate makes 12 frames")

	# Particles: from one frame, the op makes the frames
	var p := BitKilnParticles.new()
	var ctx := recipe([p]).run()[0]
	check(ctx.frames == Vector2i(10, 1) and ctx.frame_size == Vector2i(32, 32), "particles auto 10x1, got %s" % ctx.frames)
	check(BitKilnBaker.empty_frames(ctx).is_empty(), "particles fill every frame")
	p.fps = 12.0
	check(recipe([p]).run()[0].frames == Vector2i(12, 1), "particles 1 s at 12 fps")
	p.frame_count = 6
	check(recipe([p]).run()[0].frames == Vector2i(6, 1) and is_equal_approx(p.get_duration(), 0.5), "explicit 6 frames, 0.5 s")
	# real speed: 6 frames at 12 fps simulate the same moments as the first 6 of 12 frames over 1 s
	var s6 := p.simulate(6, 0, p.get_duration())
	var s12 := p.simulate(12, 0, 1.0)
	p.loop = false
	s6 = p.simulate(6, 0, 0.5)
	s12 = p.simulate(12, 0, 1.0)
	var same := true
	for i in 6:
		if s6[i].size() != s12[i].size():
			same = false
	check(same, "explicit count plays at real speed")
	p.loop = true
	p.frame_count = 0
	p.fps = 10.0
	# Over a sheet that already has frames, it keeps them
	check(recipe([p], Vector2i(8, 1)).run()[0].frames == Vector2i(8, 1), "particles keep an 8x1 sheet")
	# Over a sprite: the sprite is in every frame
	var torch := BitKilnRecipe.new()
	torch.source = hero()
	var tp := BitKilnParticles.new()
	tp.rate = 0.0
	torch.ops = [tp]
	var tc := torch.run()[0]
	var img := tc.color.to_image()
	check(tc.frames == Vector2i(10, 1) and img.get_pixel(12 * 9 + 5, 8).a > 0.9, "sprite repeated in every frame")
	# Normal layers repeat too
	var lit := BitKilnRecipe.new()
	lit.source = hero()
	lit.ops = [BitKilnNormalMap.new(), BitKilnParticles.new()]
	var lc := lit.run()[0]
	check(lc.get_layer(BitKilnContext.NORMAL).width == lc.width, "normal layer repeated")

	# FX sheet
	var fx := BitKilnFxSheet.new()
	check(recipe([fx]).run()[0].frames == Vector2i(8, 1), "fx sheet auto 8")
	check(recipe([fx], Vector2i(6, 1)).run()[0].frames == Vector2i(6, 1), "fx sheet keeps 6x1")

	# Output speed follows the ops
	var anim_recipe := recipe([fx])
	fx.fps = 12.0
	var frames_out := BitKilnOutput.create(BitKilnOutput.Kind.SPRITE_FRAMES)
	var gif_out := BitKilnOutput.create(BitKilnOutput.Kind.GIF)
	check(frames_out.fps == 0.0, "outputs default to the ops' speed")
	check(is_equal_approx(anim_recipe.get_fps(frames_out), 12.0), "output follows op fps")
	check(is_equal_approx(anim_recipe.get_fps(), 12.0), "recipe fps")
	frames_out.fps = 15.0
	check(is_equal_approx(anim_recipe.get_fps(frames_out), 15.0), "output's own fps wins")
	frames_out.fps = 0.0
	gif_out.skip_ops = [fx]
	check(is_equal_approx(anim_recipe.get_fps(gif_out), 10.0), "skipped op's fps ignored")
	gif_out.skip_ops = []
	fx.enabled = false
	check(is_equal_approx(anim_recipe.get_fps(gif_out), 10.0), "disabled op's fps ignored")
	fx.enabled = true
	check(is_equal_approx(recipe([BitKilnShape.new()]).get_fps(), 10.0), "no animating op: 10")
	var fc := anim_recipe.run()[0]
	check(gif_delay(BitKilnBaker.gif_bytes(fc, gif_out, anim_recipe.get_fps(gif_out))) == 8, "gif at 12 fps: 8 cs delay")
	check(gif_delay(BitKilnBaker.gif_bytes(fc, gif_out)) == 10, "gif without fps: 10 fps")

	# Presets go Auto
	var pp := BitKilnParticles.make_preset("Snow")
	check(pp.frame_count == 0 and pp.duration == 2.0, "snow preset auto, 2 s")
	var ap := BitKilnAnimate.make_preset("Hit Flash")
	check(ap.frame_count == 0 and is_equal_approx(ap.duration, 0.6), "hit flash 0.6 s")

	# Inspector note
	var note_op := BitKilnParticles.new()
	var note: String = load("res://addons/bitkiln/editor/recipe_inspector.gd").timing_note(note_op)
	check(note == "Auto: 10 frames = 1.00 s at 10 fps", "note: " + note)
	note_op.frame_count = 6
	note = load("res://addons/bitkiln/editor/recipe_inspector.gd").timing_note(note_op)
	check(note == "6 frames = 0.60 s at 10 fps", "note: " + note)
	print("FAILURES: ", failures)
	quit()
