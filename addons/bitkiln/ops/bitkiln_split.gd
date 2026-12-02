@tool
@icon("res://addons/bitkiln/icons/op.svg")
class_name BitKilnSplit
extends BitKilnOp
## Splits a sprite sheet into separate images, each baked to its own files: one per frame,
## per row (a walk cycle per direction), per column, or per block of frames (a sheet with
## several characters on it).
##
## Each piece becomes a variant named from [member names], so with the default output path
## [code]hero.png[/code] gives [code]hero_down.png[/code], [code]hero_up.png[/code]… Ops after
## this one run on every piece, and outputs write each one (a Sprite Frames output makes a
## [SpriteFrames] per piece).

enum By {
	FRAMES, ## Every frame on its own.
	ROWS, ## Every row of frames as its own strip.
	COLUMNS, ## Every column of frames as its own strip.
	BLOCKS, ## Blocks of [member block] frames, left to right, then top to bottom.
}

## How the sheet is split.
@export var by := By.ROWS:
	set(value):
		by = value
		notify_property_list_changed()
## For Blocks: columns and rows of frames in each piece.
@export var block := Vector2i(2, 2):
	set(value):
		block = value.maxi(1)
## The pieces' names, in order: "down", "left", "right", "up". Missing names are "frame_0",
## "row_0", "column_0" or "block_0", counting from 0.
@export var names: PackedStringArray = []
## Leave out pieces with no visible pixels (empty cells at the end of a sheet). Names still
## count them, so they stay matched to their pieces.
@export var skip_empty := true
## Also keep the whole sheet as it is (written without a piece name), besides the pieces.
@export var keep_whole := false


func _validate_property(property: Dictionary) -> void:
	if property.name == "block" and by != By.BLOCKS:
		property.usage = PROPERTY_USAGE_STORAGE


func _process(context: BitKilnContext) -> Array[BitKilnContext]:
	var result: Array[BitKilnContext] = []
	if keep_whole:
		result.append(context)
	var frame := context.frame_size
	var index := 0
	for piece in pieces(context.frames):
		var cells: Rect2i = piece
		var part := context.cut(Rect2i(cells.position * frame, cells.size * frame), cells.size)
		var name := piece_name(index)
		index += 1
		if skip_empty and part.color.get_colors().is_empty():
			continue
		part.variant = BitKilnContext.join_variant(context.variant, name)
		result.append(part)
	if result.is_empty():
		context.warn("Split: every piece is empty.")
		result.append(context)
	return result


## The pieces of a sheet of [param frames], as rectangles of frames.
func pieces(frames: Vector2i) -> Array[Rect2i]:
	var result: Array[Rect2i] = []
	match by:
		By.FRAMES:
			for y in frames.y:
				for x in frames.x:
					result.append(Rect2i(x, y, 1, 1))
		By.ROWS:
			for y in frames.y:
				result.append(Rect2i(0, y, frames.x, 1))
		By.COLUMNS:
			for x in frames.x:
				result.append(Rect2i(x, 0, 1, frames.y))
		By.BLOCKS:
			for y in range(0, frames.y, block.y):
				for x in range(0, frames.x, block.x):
					result.append(Rect2i(x, y, mini(block.x, frames.x - x), mini(block.y, frames.y - y)))
	return result


## The name of piece number [param index].
func piece_name(index: int) -> String:
	if index < names.size():
		var given := names[index].strip_edges().validate_filename()
		if not given.is_empty():
			return given
	return ["frame", "row", "column", "block"][by] + "_" + str(index)
