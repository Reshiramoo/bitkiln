@tool
@icon("res://addons/bitkiln/icons/op.svg")
class_name BitKilnGradientOverlay
extends BitKilnOp
## Washes a gradient over the image, in a few hard bands: light from above, a vignette, fog
## at the feet, a hurt redness rising from the bottom. No texture needed.
##
## The gradient runs across the sprite's bounds (the same box on every frame, so it doesn't
## shimmer as the sprite moves) or across the whole frame. Its colors' alpha sets how
## strongly it shows. Each band adds at most one shade of each color; follow it with a
## [BitKilnQuantize] to snap them to your palette, or turn on [member dither_alpha] to show
## partial alpha as a pattern of whole pixels instead. The blend modes are those of
## [BitKilnOverlay].

enum Shape {
	LINEAR, ## Along a line, in the direction of [member angle].
	RADIAL, ## Outward from [member center].
}
enum Span {
	SPRITE, ## Across the sprite's bounds.
	FRAME, ## Across the whole frame.
}

## From start (left) to end (right). Empty = warm light at the start, nothing in the
## middle, cool shade at the end.
@export var colors: Gradient
## The gradient's shape.
@export var shape := Shape.LINEAR:
	set(value):
		shape = value
		notify_property_list_changed()
## Which way a linear gradient runs, in degrees clockwise from right: 90 = top to bottom,
## 0 = left to right.
@export_range(-360.0, 360.0, 1.0, "suffix:°") var angle := 90.0
## Where a radial gradient starts, 0–1 across the area: (0.5, 0.5) is the middle.
@export var center := Vector2(0.5, 0.5)
## How far a radial gradient reaches, relative to the area's larger side.
@export_range(0.05, 2.0, 0.01, "or_greater") var radius := 0.6
## What the gradient stretches across.
@export var span := Span.SPRITE
## Bands of color; 0 = smooth.
@export_range(0, 16, 1) var steps := 4
## Band edges blend into each other through an ordered pattern of pixels.
@export var dither := false
## Partial alpha becomes an ordered pattern of whole pixels instead of mixed colors, so no
## new colors appear.
@export var dither_alpha := false
## How the gradient combines with the image.
@export var blend := BitKilnOverlay.Blend.NORMAL:
	set(value):
		blend = value
		notify_property_list_changed()
## For Normal: only over the image's own pixels, keeping its shape.
@export var clip_to_sprite := true
## Draw on this frame only (counted row by row from 0); -1 = every frame.
@export_range(-1, 1024, 1) var frame := -1


func _validate_property(property: Dictionary) -> void:
	if property.name == "angle" and shape != Shape.LINEAR:
		property.usage = PROPERTY_USAGE_STORAGE
	if property.name in ["center", "radius"] and shape != Shape.RADIAL:
		property.usage = PROPERTY_USAGE_STORAGE
	if property.name == "clip_to_sprite" and blend != BitKilnOverlay.Blend.NORMAL:
		property.usage = PROPERTY_USAGE_STORAGE


func _apply(context: BitKilnContext) -> void:
	var gradient := colors if colors != null else default_colors()
	var size := context.frame_size
	var area := Rect2(Vector2.ZERO, Vector2(size))
	if span == Span.SPRITE:
		area = _sprite_bounds(context)
	# The value at a frame pixel: projections for linear, distances for radial.
	var direction := Vector2.from_angle(deg_to_rad(angle))
	var low := INF
	var high := -INF
	for corner in [area.position, Vector2(area.end.x, area.position.y), Vector2(area.position.x, area.end.y), area.end]:
		low = minf(low, direction.dot(corner))
		high = maxf(high, direction.dot(corner))
	var origin := area.position + area.size * center
	var reach := maxf(radius * maxf(area.size.x, area.size.y), 0.001)
	var values := PackedFloat32Array()
	values.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			var p := Vector2(x + 0.5, y + 0.5)
			var v := 0.0
			if shape == Shape.RADIAL:
				v = p.distance_to(origin) / reach
			elif high > low:
				v = (direction.dot(p) - low) / (high - low)
			values[y * size.x + x] = clampf(v, 0.0, 1.0)
	var tp := context.color.pixels
	var w := context.width
	for index in context.frames.x * context.frames.y:
		if frame >= 0 and index != frame:
			continue
		var cell := Vector2i(index % context.frames.x, index / context.frames.x) * size
		for y in size.y:
			for x in size.x:
				var top := BitKilnFilter.gradient_color(gradient, values[y * size.x + x], steps, dither, x, y)
				var alpha := (top >> 24) & 0xFF
				if alpha == 0:
					continue
				if dither_alpha and alpha < 255:
					if alpha / 255.0 <= BitKilnFilter.BAYER_4[(y % 4) * 4 + x % 4]:
						continue
					top = BitKilnBuffer.with_alpha(top, 255)
				var i := (cell.y + y) * w + cell.x + x
				tp[i] = BitKilnOverlay.mix(top, tp[i], blend, clip_to_sprite)
	context.color.pixels = tp


## The box holding every frame's visible pixels, in frame coordinates (the whole frame when
## the image is empty).
static func _sprite_bounds(context: BitKilnContext) -> Rect2:
	var size := context.frame_size
	var p := context.color.pixels
	var w := context.width
	var lo := size
	var hi := Vector2i(-1, -1)
	for y in context.height:
		for x in w:
			if p[y * w + x] != 0:
				lo = Vector2i(mini(lo.x, x % size.x), mini(lo.y, y % size.y))
				hi = Vector2i(maxi(hi.x, x % size.x), maxi(hi.y, y % size.y))
	if hi.x < 0:
		return Rect2(Vector2.ZERO, Vector2(size))
	return Rect2(Vector2(lo), Vector2(hi - lo + Vector2i.ONE))


## The gradient used without [member colors]: warm light, nothing, cool shade.
static func default_colors() -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color(1.0, 0.95, 0.75, 0.3), Color(1.0, 1.0, 1.0, 0.0), Color(0.15, 0.1, 0.3, 0.3)])
	return gradient
