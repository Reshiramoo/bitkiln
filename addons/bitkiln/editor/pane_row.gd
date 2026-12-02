@tool
extends Container
## Lays out its visible children side by side or stacked, whichever shows their content
## bigger, giving each room in proportion to what it shows: a wide sheet gets a wide pane, a
## square frame a square one. A child's "content" meta is the size of what it shows (at 1×),
## and its optional "extra" meta (Vector2) the room it needs around that, like a bar of
## buttons under it.

const GAP := 6.0

## Whether the panes are stacked, as last laid out.
var stacked := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_arrange()


func _arrange() -> void:
	var kids: Array[Control] = []
	for child in get_children():
		var control := child as Control
		if control != null and control.visible and not control.top_level:
			kids.append(control)
	if kids.is_empty():
		return
	var rects := plan(size, kids)
	for i in kids.size():
		fit_child_in_rect(kids[i], rects[i])


## Where [param kids] go in [param area]: side by side or stacked (setting [member stacked]),
## whichever shows them bigger.
func plan(area: Vector2, kids: Array[Control]) -> Array[Rect2]:
	var across := _plan(area, kids, false)
	var down := _plan(area, kids, true)
	stacked = kids.size() > 1 and _quality(kids, down) > _quality(kids, across) + log(1.15)
	return down if stacked else across


static func _content(kid: Control) -> Vector2:
	var content: Vector2 = kid.get_meta(&"content", Vector2.ONE)
	return content.max(Vector2.ONE)


static func _aspect(kid: Control) -> float:
	var content := _content(kid)
	return clampf(content.x / content.y, 0.05, 20.0)


static func _extra(kid: Control) -> Vector2:
	return kid.get_meta(&"extra", Vector2.ZERO)


## The panes' rects in a row, or a column when [param vertical].
static func _plan(size: Vector2, kids: Array[Control], vertical: bool) -> Array[Rect2]:
	var axis := 1 if vertical else 0
	var length := size[axis] - GAP * (kids.size() - 1)
	var wants := PackedFloat32Array()
	var least := PackedFloat32Array()
	for kid in kids:
		var extra := _extra(kid)
		var aspect := _aspect(kid)
		var want := (size.x - extra.x) / aspect + extra.y if vertical else (size.y - extra.y) * aspect + extra.x
		wants.append(maxf(want, 1.0))
		least.append(kid.get_combined_minimum_size()[axis])
	var shares := _share(length, wants, least)
	var rects: Array[Rect2] = []
	var at := 0.0
	for share in shares:
		rects.append(Rect2(0.0, at, size.x, share) if vertical else Rect2(at, 0.0, share, size.y))
		at += share + GAP
	return rects


## Splits [param length] in proportion to [param wants], giving each at least its [param least].
static func _share(length: float, wants: PackedFloat32Array, least: PackedFloat32Array) -> PackedFloat32Array:
	var shares := PackedFloat32Array()
	shares.resize(wants.size())
	var pinned := PackedByteArray()
	pinned.resize(wants.size())
	for _round in wants.size() + 1:
		var room := length
		var total := 0.0
		for i in wants.size():
			if pinned[i]:
				room -= least[i]
			else:
				total += wants[i]
		var changed := false
		for i in wants.size():
			if pinned[i]:
				shares[i] = least[i]
				continue
			shares[i] = maxf(room, 0.0) * wants[i] / maxf(total, 0.001)
			if shares[i] < least[i]:
				pinned[i] = 1
				changed = true
		if not changed:
			break
	return shares


## How big the panes' contents come out, all told: the sum of the logs of their scales, so
## halving one pane's scale costs as much as doubling another's gains.
static func _quality(kids: Array[Control], rects: Array[Rect2]) -> float:
	var total := 0.0
	for i in kids.size():
		var room := (rects[i].size - _extra(kids[i])).max(Vector2.ONE)
		var content := _content(kids[i])
		total += log(minf(room.x / content.x, room.y / content.y))
	return total


func _get_minimum_size() -> Vector2:
	var most := Vector2(80.0, 80.0)
	for child in get_children():
		var control := child as Control
		if control != null and control.visible:
			most = most.max(control.get_combined_minimum_size())
	return most
