@tool
@icon("res://addons/bitkiln/icons/op.svg")
class_name BitKilnScatter
extends BitKilnOp
## Stamps a small texture at random spots: cracks, moss, rust, bullet holes, sparkles on
## armour, stars around a sprite. The same [member seed] always gives the same spots.
##
## Stamps go anywhere on the frame, on the sprite (kept [member inset] pixels inside its
## edge), or in the empty space around it, at least [member spacing] apart. A texture cut
## into [member texture_frames] gives each stamp a random frame of it, for variety. With
## [member variants] above 1, the op makes that many versions with different spots, each
## baked to its own files: tiles that don't repeat, a set of damaged crates.

enum Place {
	ANYWHERE, ## Anywhere in the frame.
	ON_SPRITE, ## On the sprite's pixels, [member inset] pixels in from its edge.
	AROUND_SPRITE, ## In the empty space, at least [member inset] pixels away from the sprite.
}
enum Spots {
	SAME, ## The same spots on every frame, picked on the first: marks that stay put on an animation.
	NEW, ## New spots on every frame: sparkles that twinkle.
}

## The stamp.
@export var texture: Texture2D
## Columns and rows of [member texture]; each stamp uses one of its frames, at random.
@export var texture_frames := Vector2i.ONE:
	set(value):
		texture_frames = value.maxi(1)
## Stamps per frame (fewer when there isn't room for them all). Stamps always fit inside
## the frame.
@export_range(1, 256, 1, "or_greater") var count := 5
## Where stamps may go. Stamps are centered on their spot.
@export var place := Place.ON_SPRITE:
	set(value):
		place = value
		notify_property_list_changed()
## On Sprite: how far inside the sprite's edge a spot must be. Around Sprite: how far from it.
@export_range(0, 32, 1, "or_greater", "suffix:px") var inset := 1
## The least distance between two stamps' spots.
@export_range(0, 64, 1, "or_greater", "suffix:px") var spacing := 3
## Flip each stamp left to right at random.
@export var flip_h := true
## Flip each stamp upside down at random.
@export var flip_v := false
## Whether stamps stay in the same spots on every frame.
@export var spots := Spots.SAME
## Changes every random choice.
@export var seed := 1
## Versions with different spots, each its own variant ("v1", "v2"…) with its own files.
@export_range(1, 64, 1) var variants := 1
## How stamps combine with the image (see [BitKilnOverlay]).
@export var blend := BitKilnOverlay.Blend.NORMAL:
	set(value):
		blend = value
		notify_property_list_changed()
## For Normal stamps On Sprite: stamps only cover the image's own pixels, so a mark at the
## edge is cut to the sprite's shape.
@export var clip_to_sprite := true
## Stamp this frame only (counted row by row from 0); -1 = every frame.
@export_range(-1, 1024, 1) var frame := -1


func _validate_property(property: Dictionary) -> void:
	if property.name == "clip_to_sprite" and (blend != BitKilnOverlay.Blend.NORMAL or place != Place.ON_SPRITE):
		property.usage = PROPERTY_USAGE_STORAGE


func _process(context: BitKilnContext) -> Array[BitKilnContext]:
	var result: Array[BitKilnContext] = []
	if variants <= 1:
		_stamp(context, 0)
		result.append(context)
		return result
	for v in variants:
		var version := context.copy()
		version.variant = BitKilnContext.join_variant(context.variant, "v%d" % (v + 1))
		_stamp(version, v)
		result.append(version)
	return result


func _stamp(context: BitKilnContext, version: int) -> void:
	if texture == null:
		return
	var image := BitKilnBaker.load_texture_image(texture)
	if image == null or image.is_empty():
		context.warn("Scatter: couldn't read %s." % texture.resource_path)
		return
	var sheet := BitKilnBuffer.from_image(image)
	var piece := Vector2i(sheet.width / texture_frames.x, sheet.height / texture_frames.y)
	if piece.x == 0 or piece.y == 0:
		context.warn("Scatter: %s is smaller than its %dx%d frame grid." % [texture.resource_path.get_file(), texture_frames.x, texture_frames.y])
		return
	var size := context.frame_size
	var total := context.frames.x * context.frames.y
	var tp := context.color.pixels
	var w := context.width
	var clip := clip_to_sprite and place == Place.ON_SPRITE
	var stamps: Array[Array] = [] # [spot, piece index, flip x, flip y]
	var first := true
	for index in total:
		if frame >= 0 and index != frame:
			continue
		var cell := Vector2i(index % context.frames.x, index / context.frames.x) * size
		if first or spots == Spots.NEW:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([seed, version, index if spots == Spots.NEW else 0])
			stamps = _pick(_candidates(tp, w, cell, size, piece), rng)
			first = false
		for stamp in stamps:
			var spot: Vector2i = stamp[0]
			var k: int = stamp[1]
			var from := Vector2i(k % texture_frames.x, k / texture_frames.x) * piece
			var corner := spot - piece / 2
			for y in piece.y:
				for x in piece.x:
					var tx := corner.x + x
					var ty := corner.y + y
					if tx < 0 or ty < 0 or tx >= size.x or ty >= size.y:
						continue
					var sx := piece.x - 1 - x if stamp[2] else x
					var sy := piece.y - 1 - y if stamp[3] else y
					var top := sheet.pixels[(from.y + sy) * sheet.width + from.x + sx]
					if top == 0:
						continue
					var i := (cell.y + ty) * w + cell.x + tx
					tp[i] = BitKilnOverlay.mix(top, tp[i], blend, clip)
	context.color.pixels = tp


## The spots stamps of [param piece] pixels may go in the frame at [param cell], as frame
## pixels: where the whole stamp fits in the frame.
func _candidates(pixels: PackedInt32Array, w: int, cell: Vector2i, size: Vector2i, piece: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var half := piece / 2
	for y in range(half.y, size.y - piece.y + half.y + 1):
		for x in range(half.x, size.x - piece.x + half.x + 1):
			if place == Place.ANYWHERE:
				result.append(Vector2i(x, y))
				continue
			var inside := place == Place.ON_SPRITE
			var ok := true
			# Every pixel within [member inset] must be solid (on the sprite) or empty (around it).
			for dy in range(-inset, inset + 1):
				for dx in range(-inset, inset + 1):
					var nx := x + dx
					var ny := y + dy
					var solid := false
					if nx >= 0 and ny >= 0 and nx < size.x and ny < size.y:
						solid = pixels[(cell.y + ny) * w + cell.x + nx] != 0
					if solid != inside:
						ok = false
						break
				if not ok:
					break
			if ok:
				result.append(Vector2i(x, y))
	return result


## Up to [member count] stamps on [param candidates], [member spacing] apart.
func _pick(candidates: Array[Vector2i], rng: RandomNumberGenerator) -> Array[Array]:
	var stamps: Array[Array] = []
	if candidates.is_empty():
		return stamps
	var pieces := texture_frames.x * texture_frames.y
	for attempt in count * 30:
		if stamps.size() >= count:
			break
		var spot := candidates[rng.randi() % candidates.size()]
		var free := true
		for stamp: Array in stamps:
			if Vector2(spot).distance_to(Vector2(stamp[0])) < spacing:
				free = false
				break
		if not free:
			continue
		stamps.append([spot, rng.randi() % pieces, flip_h and rng.randf() < 0.5, flip_v and rng.randf() < 0.5])
	return stamps
