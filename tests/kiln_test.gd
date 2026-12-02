extends SceneTree
## Base for BitKiln's tests: [method check] what should hold, then [method finish].

var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)


## Prints the result the runner looks for and quits.
func finish() -> void:
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)


## An image of [param w]×[param h] filled with [param color].
static func solid(w: int, h: int, color: Color) -> Image:
	var image := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return image


static func texture(image: Image) -> ImageTexture:
	return ImageTexture.create_from_image(image)


## A recipe with [param image] as its source, cut into [param frames], running [param ops].
static func recipe(image: Image, ops: Array, frames := Vector2i.ONE) -> BitKilnRecipe:
	var r := BitKilnRecipe.new()
	if image != null:
		r.source = texture(image)
	r.frames = frames
	var typed: Array[BitKilnOp] = []
	typed.assign(ops)
	r.ops = typed
	return r


## The color of [param context]'s pixel at ([param x], [param y]).
static func px(context: BitKilnContext, x: int, y: int) -> Color:
	return BitKilnBuffer.to_color(context.color.get_px(x, y))


static func near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01 and absf(a.a - b.a) < 0.01
