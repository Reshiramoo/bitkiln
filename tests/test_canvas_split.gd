extends "res://tests/kiln_test.gd"

const COLORS := [Color.RED, Color.GREEN, Color.BLUE, Color.YELLOW, Color.CYAN, Color.MAGENTA, Color.ORANGE]


## 4×2 frames of 8×8: frame k has a 4×4 square of COLORS[k] at (2, 2); the last frame is empty.
func sheet() -> Image:
	var image := Image.create_empty(32, 16, false, Image.FORMAT_RGBA8)
	for k in 7:
		image.fill_rect(Rect2i((k % 4) * 8 + 2, (k / 4) * 8 + 2, 4, 4), COLORS[k])
	return image


func _init() -> void:
	# Canvas, every frame
	var canvas := BitKilnCanvas.new()
	canvas.size = Vector2i(12, 10)
	var c := recipe(sheet(), [canvas], Vector2i(4, 2)).run()[0]
	check(c.frames == Vector2i(4, 2) and c.frame_size == Vector2i(12, 10), "frames grow to 12x10: %s" % c.frame_size)
	check(near(px(c, 2 + 2, 1 + 2), Color.RED) and near(px(c, 12 + 4, 3), Color.GREEN), "centered in the bigger frame")
	canvas.anchor = Vector2(0.5, 1.0)
	c = recipe(sheet(), [canvas], Vector2i(4, 2)).run()[0]
	check(near(px(c, 4, 4), Color.RED) and px(c, 4, 3).a == 0.0, "anchored to the bottom")
	canvas.size = Vector2i(4, 4)
	canvas.anchor = Vector2(0.5, 0.5)
	c = recipe(sheet(), [canvas], Vector2i(4, 2)).run()[0]
	check(c.frame_size == Vector2i(4, 4) and c.color.get_colors().size() == 7 and px(c, 0, 0).a > 0.0, "cropped to the squares")
	canvas.resize = BitKilnCanvas.Resize.EDGES
	canvas.left = 2
	canvas.top = -2
	canvas.right = 0
	canvas.bottom = 1
	c = recipe(sheet(), [canvas], Vector2i(4, 2)).run()[0]
	check(c.frame_size == Vector2i(10, 7) and near(px(c, 4, 0), Color.RED), "edges: add left, cut top: %s" % c.frame_size)
	canvas.resize = BitKilnCanvas.Resize.REGION
	canvas.region = Rect2i(2, 2, 2, 2)
	c = recipe(sheet(), [canvas], Vector2i(4, 2)).run()[0]
	check(c.frame_size == Vector2i(2, 2) and near(px(c, 0, 0), Color.RED) and near(px(c, 2, 0), Color.GREEN), "region per frame")
	canvas.size = Vector2i(0, 5)
	check(canvas.size == Vector2i(1, 5), "size at least 1")

	# Canvas, whole sheet
	canvas = BitKilnCanvas.new()
	canvas.scope = BitKilnCanvas.Scope.SHEET
	canvas.resize = BitKilnCanvas.Resize.REGION
	canvas.region = Rect2i(8, 0, 16, 16)
	c = recipe(sheet(), [canvas], Vector2i(4, 2)).run()[0]
	check(c.frames == Vector2i(2, 2) and c.frame_size == Vector2i(8, 8) and near(px(c, 2, 2), Color.GREEN), "aligned crop keeps frames: %s" % c.frames)
	canvas.region = Rect2i(4, 0, 16, 16)
	c = recipe(sheet(), [canvas], Vector2i(4, 2)).run()[0]
	check(c.frames == Vector2i.ONE and c.width == 16, "unaligned crop: one frame")
	canvas.resize = BitKilnCanvas.Resize.EDGES
	canvas.right = 8
	c = recipe(sheet(), [canvas], Vector2i(4, 2)).run()[0]
	check(c.frames == Vector2i(5, 2) and c.width == 40, "extending by a frame adds a column: %s" % c.frames)
	canvas.right = 3
	canvas.bottom = 2
	var single := recipe(sheet(), [canvas]).run()[0]
	check(single.width == 35 and single.height == 18, "a single image works the same")

	# Split
	var split := BitKilnSplit.new()
	var parts := recipe(sheet(), [split], Vector2i(4, 2)).run()
	check(parts.size() == 2 and parts[0].variant == "row_0" and parts[1].variant == "row_1", "rows: %s" % [parts.map(func(p): return p.variant)])
	check(parts[0].frames == Vector2i(4, 1) and parts[0].width == 32 and near(px(parts[1], 2, 2), Color.CYAN), "row contents")
	split.names = PackedStringArray(["walk", " run "])
	parts = recipe(sheet(), [split], Vector2i(4, 2)).run()
	check(parts[0].variant == "walk" and parts[1].variant == "run", "names")
	split.by = BitKilnSplit.By.FRAMES
	split.names = PackedStringArray()
	parts = recipe(sheet(), [split], Vector2i(4, 2)).run()
	check(parts.size() == 7 and parts[6].variant == "frame_6" and parts[6].frames == Vector2i.ONE, "frames, empty one skipped")
	split.skip_empty = false
	check(recipe(sheet(), [split], Vector2i(4, 2)).run().size() == 8, "empty kept")
	split.by = BitKilnSplit.By.COLUMNS
	parts = recipe(sheet(), [split], Vector2i(4, 2)).run()
	check(parts.size() == 4 and parts[3].frames == Vector2i(1, 2), "columns")
	split.by = BitKilnSplit.By.BLOCKS
	split.block = Vector2i(3, 2)
	parts = recipe(sheet(), [split], Vector2i(4, 2)).run()
	check(parts.size() == 2 and parts[0].frames == Vector2i(3, 2) and parts[1].frames == Vector2i(1, 2), "blocks, partial at the edge")
	split.keep_whole = true
	parts = recipe(sheet(), [split], Vector2i(4, 2)).run()
	check(parts.size() == 3 and parts[0].variant == "" and parts[0].frames == Vector2i(4, 2), "keep whole")
	# ops after a split run on every piece; variants combine
	split = BitKilnSplit.new()
	var outline := BitKilnOutline.new()
	parts = recipe(sheet(), [split, BitKilnPad.new(), outline], Vector2i(4, 2)).run()
	check(parts.size() == 2 and parts[0].frame_size == Vector2i(10, 10), "later ops run per piece")
	# each piece gets its own files
	var blank := recipe(null, [BitKilnShape.new(), split], Vector2i(3, 1))
	blank.canvas_size = Vector2i(8, 8)
	split.by = BitKilnSplit.By.FRAMES
	blank.resource_path = "res://fx/hero_kiln.tres"
	var files := BitKilnBaker.planned_files(blank)
	check(files.size() == 3 and files[0].ends_with("/hero_frame_0.png") and files[2].ends_with("/hero_frame_2.png"), "files: %s" % files)
	finish()
