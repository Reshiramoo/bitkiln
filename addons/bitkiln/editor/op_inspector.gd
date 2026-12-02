@tool
extends EditorInspectorPlugin
## Swaps the plain number fields of op properties that are easier to set by eye for the
## visual editors in visual_properties.gd: anchors and centers, angles, directions, pixel
## offsets, light directions and the four edges of Pad and Canvas.

const Visual := preload("visual_properties.gd")

## Op properties holding a point in the frame, from (0, 0) to (1, 1).
const POINTS: PackedStringArray = ["anchor", "align", "center"]
## Vector2 op properties holding a direction.
const DIRECTIONS: PackedStringArray = ["direction", "rim_direction"]
const EDGES: PackedStringArray = ["left", "top", "right", "bottom"]


func _can_handle(object: Object) -> bool:
	return object is BitKilnOp


func _parse_property(object: Object, type: Variant.Type, name: String, _hint_type: PropertyHint,
		hint_string: String, _usage: int, _wide: bool) -> bool:
	if (object is BitKilnPad or object is BitKilnCanvas) and name in EDGES:
		if name == EDGES[0]:
			add_property_editor_for_multiple_properties("Edges", EDGES, Visual.EdgesProperty.new())
		return true
	var editor: EditorProperty = null
	match type:
		TYPE_VECTOR2 when name in POINTS:
			editor = Visual.PointProperty.new()
		TYPE_VECTOR2 when name in DIRECTIONS:
			editor = Visual.DirectionProperty.new()
		TYPE_FLOAT when hint_string.contains("suffix:°") and (name == "angle" or name == "direction"):
			var step := float(hint_string.get_slice(",", 2)) if hint_string.get_slice_count(",") > 2 else 1.0
			editor = Visual.AngleProperty.new(step)
		TYPE_VECTOR2I when name == "offset":
			editor = Visual.OffsetProperty.new()
		TYPE_VECTOR3 when name == "light_direction":
			editor = Visual.LightProperty.new()
	if editor == null:
		return false
	add_property_editor(name, editor)
	return true
