@tool
@icon("res://addons/bitkiln/icons/op.svg")
class_name BitKilnReflection
extends BitKilnOp
## Mirrors the sprite below itself, as on water, ice or a polished floor: squashed, tinted,
## fading with distance and rippling.
##
## The reflection hangs from a fixed [member ground] line (by default just below the
## sprite's lowest pixel on any frame), so a jumping sprite's reflection moves away from it
## as it should. It fades out half transparent, for drawing over water or floor tiles;
## [member dither] fades with whole pixels instead. The ripple goes [member wave_cycles] times through the frames, so an animation still loops.
## With [member grow], frames get taller to fit the reflection.

## How strongly the reflection shows at the ground line, 0–1.
@export_range(0.0, 1.0, 0.01) var opacity := 0.7
## Over how much of its length the reflection fades out, 0–1 (0 = no fade).
@export_range(0.0, 1.0, 0.01) var fade := 0.8
## The reflection's height relative to the sprite's (0.5 = half as tall).
@export_range(0.1, 1.0, 0.01) var squash := 0.6
## Mixed into the reflection's colors by its alpha.
@export var tint := Color(0.3, 0.45, 0.9, 0.5)
## The row of the frame the sprite stands on (the reflection starts under it); -1 = just
## below the lowest visible pixel of any frame.
@export_range(-1, 1024, 1) var ground := -1
## Empty rows between the ground line and the reflection.
@export_range(0, 32, 1, "or_greater", "suffix:px") var gap := 0
## How far rows ripple sideways, in pixels; 0 = still water.
@export_range(0.0, 8.0, 0.1, "or_greater", "suffix:px") var wave_amount := 1.0
## Rows per ripple.
@export_range(1.0, 64.0, 0.5, "or_greater", "suffix:px") var wave_length := 6.0
## How many times the ripple moves through over the frames (whole numbers loop).
@export_range(0.0, 8.0, 0.25, "or_greater") var wave_cycles := 1.0
## Fade with whole pixels in an ordered pattern instead of half-transparent ones, for a
## reflection that keeps to the image's colors.
@export var dither := false
## Make frames taller when the reflection doesn't fit below the sprite.
@export var grow := true


func _apply(context: BitKilnContext) -> void:
	var size := context.frame_size
	var rows := _visible_rows(context)
	if rows.x < 0:
		return
	var line := ground if ground >= 0 else rows.y + 1
	var height := line - rows.x
	if height <= 0:
		context.warn("Reflection: the ground line is above the sprite.")
		return
	var length := ceili(height * squash)
	var needed := line + gap + length
	if grow and needed > size.y:
		context.remap_frames(Vector2i(size.x, needed), Vector2i.ZERO)
		size = context.frame_size
	var source := context.color.pixels.duplicate()
	var tp := context.color.pixels
	var w := context.width
	var total := context.frames.x * context.frames.y
	var tint_rgb := Color(tint, 1.0)
	for index in total:
		var cell := Vector2i(index % context.frames.x, index / context.frames.x) * size
		var phase := wave_cycles * index / total
		for k in length:
			var ty := line + gap + k
			var sy := line - 1 - floori(k / squash)
			if ty >= size.y or sy < 0:
				break
			var alpha := opacity
			if fade > 0.0:
				alpha *= clampf(1.0 - float(k) / (length * fade), 0.0, 1.0)
			if alpha <= 0.0:
				continue
			var shift := roundi(wave_amount * sin(TAU * (k / wave_length - phase)))
			for x in size.x:
				var sx := x - shift
				if sx < 0 or sx >= size.x:
					continue
				var c := source[(cell.y + sy) * w + cell.x + sx]
				if c == 0:
					continue
				var color := BitKilnBuffer.to_color(c)
				color = Color(color.lerp(tint_rgb, tint.a), color.a)
				if dither:
					if alpha <= BitKilnFilter.BAYER_4[(ty % 4) * 4 + x % 4]:
						continue
				else:
					color.a *= alpha
				var i := (cell.y + ty) * w + cell.x + x
				tp[i] = BitKilnBuffer.blend(tp[i], BitKilnBuffer.from_color(color))
	context.color.pixels = tp


## The first and last frame rows with a visible pixel on any frame, or (-1, -1).
static func _visible_rows(context: BitKilnContext) -> Vector2i:
	var size := context.frame_size
	var p := context.color.pixels
	var w := context.width
	var first := size.y
	var last := -1
	for y in context.height:
		var local := y % size.y
		if local >= first and local <= last:
			continue
		var row := y * w
		for x in w:
			if p[row + x] != 0:
				first = mini(first, local)
				last = maxi(last, local)
				break
	return Vector2i(first, last) if last >= 0 else Vector2i(-1, -1)
