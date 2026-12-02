@tool
extends EditorInspectorPlugin
## Recipe helpers in the Inspector: a "Guess Frame Grid" button next to a recipe's Frames,
## on each output a checklist of the recipe's ops it uses, preset menus for ops that have
## presets, for ops that animate, how many frames they make and how long those play, and
## buttons to edit or start the palettes ops use.

const Document := preload("palette_document.gd")

var current_recipe: Callable # () -> BitKilnRecipe: the recipe shown in the BitKiln dock
var open_palette: Callable # (path: String)
var ask_new_palette: Callable # (suggested: String, rows: Array, done: Callable)


func _can_handle(object: Object) -> bool:
	return object is BitKilnRecipe or object is BitKilnOutput or object is BitKilnAnimate or object is BitKilnParticles \
		or object is BitKilnFxSheet or object is BitKilnOp and not palette_properties(object).is_empty()


## The properties of [param op] that hold palette textures.
static func palette_properties(op: Object) -> PackedStringArray:
	var names := PackedStringArray()
	for property in op.get_property_list():
		var name: String = property.name
		if not "palette" in name:
			continue
		if property.type == TYPE_OBJECT and property.hint_string == "Texture2D" \
				or property.type == TYPE_ARRAY and String(property.hint_string).ends_with("Texture2D"):
			names.append(name)
	return names


## "Edit Palette" and "New Palette" buttons above the palette property [param property].
func _add_palette_buttons(op: BitKilnOp, property: String) -> void:
	var value: Variant = op.get(property)
	var textures: Array[Texture2D] = []
	if value is Texture2D:
		textures.append(value)
	elif value is Array:
		for texture: Variant in value:
			if texture is Texture2D:
				textures.append(texture)
	textures = textures.filter(func(t: Texture2D) -> bool: return not t.resource_path.is_empty() and not "::" in t.resource_path)
	var box := HBoxContainer.new()
	var icon_path := (get_script() as Script).resource_path.get_base_dir().path_join("../icons/palette.svg").simplify_path()
	var icon := load(icon_path) as Texture2D if ResourceLoader.exists(icon_path) else null
	var label := property.capitalize()
	if textures.size() == 1:
		var edit := Button.new()
		edit.text = "Edit %s" % label.trim_suffix("s")
		edit.icon = icon
		edit.tooltip_text = "Open %s in the Palette dock" % textures[0].resource_path.get_file()
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.pressed.connect(func() -> void: open_palette.call(textures[0].resource_path))
		box.add_child(edit)
	elif textures.size() > 1:
		var menu := MenuButton.new()
		menu.text = "Edit Palette"
		menu.flat = false
		menu.icon = icon
		menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for texture in textures:
			menu.get_popup().add_item(texture.resource_path.get_file())
		menu.get_popup().index_pressed.connect(func(i: int) -> void: open_palette.call(textures[i].resource_path))
		box.add_child(menu)
	var recipe: BitKilnRecipe = current_recipe.call() if current_recipe.is_valid() else null
	var source := BitKilnBaker.load_source(recipe) if recipe != null and recipe.source != null else null
	var swap_list := op is BitKilnPaletteSwap and property == "palettes"
	var base: Texture2D = op.get("base_palette") if swap_list else null
	var new := MenuButton.new()
	new.text = "New %s" % ("Swap Palette" if swap_list else label.trim_suffix("s"))
	new.flat = false
	new.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var popup := new.get_popup()
	if swap_list:
		popup.add_item("Copy of the Base Palette, to Recolor", 1)
		popup.set_item_disabled(popup.get_item_index(1), base == null)
		popup.add_item("Two Rows from the Source's Colors (Find, Replace)", 0)
	else:
		popup.add_item("From the Source's Colors", 0)
		popup.add_item("Empty", 2)
	popup.set_item_disabled(popup.get_item_index(0), source == null)
	popup.id_pressed.connect(func(id: int) -> void:
		var rows: Array = []
		match id:
			0:
				var colors := Document.colors_of(source)
				rows = [colors, colors.duplicate()] if swap_list else [colors]
			1:
				rows = [_colors(base)]
			2:
				rows = [PackedColorArray([Color8(20, 16, 30), Color8(240, 236, 220)])]
		var folder := recipe.resource_path.get_base_dir() if recipe != null and not recipe.resource_path.is_empty() else "res://"
		var stem := recipe.source.resource_path.get_file().get_basename() if recipe != null and recipe.source != null else "palette"
		var suffix := {"palettes": "_swap", "base_palette": "_base"}.get(property, "_palette")
		ask_new_palette.call(folder.path_join(stem + suffix + ".png"), rows, func(path: String) -> void:
			_assign_palette(op, property, path)))
	box.add_child(new)
	add_custom_control(box)


## The colors of row 0 of [param texture].
static func _colors(texture: Texture2D) -> PackedColorArray:
	var colors := PackedColorArray()
	for c in BitKilnPalette.load_colors(texture, 0):
		colors.append(BitKilnBuffer.to_color(c))
	return colors


## Sets (or for lists, adds) the palette at [param path] on [param op], undoably.
static func _assign_palette(op: BitKilnOp, property: String, path: String) -> void:
	var texture := load(path) as Texture2D
	if texture == null:
		push_error("BitKiln: couldn't load %s; set it in the Inspector once it's imported." % path)
		return
	var old: Variant = op.get(property)
	var value: Variant = texture
	if old is Array:
		var list: Array[Texture2D] = []
		list.assign(old)
		list.append(texture)
		value = list
	var undo := EditorInterface.get_editor_undo_redo()
	undo.create_action("Set %s" % property.capitalize())
	undo.add_do_property(op, property, value)
	undo.add_undo_property(op, property, old)
	undo.commit_action()


## A note under the property being parsed that keeps itself up to date with [param describe]
## (() -> String) while it's shown.
func _add_live_note(describe: Callable, tooltip := "") -> void:
	var label := Label.new()
	label.modulate = Color(1, 1, 1, 0.7)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.tooltip_text = tooltip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.text = describe.call()
	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.timeout.connect(func() -> void: label.text = describe.call())
	label.add_child(timer)
	add_custom_control(label)


## [param fps] without a needless ".0": "12", "12.5".
static func fps_text(fps: float) -> String:
	return str(roundi(fps)) if is_equal_approx(fps, roundf(fps)) else "%.1f" % fps


## "Auto: 8 frames = 0.80 s at 10 fps" for an op that animates, or how it follows the
## animation an earlier op of [param recipe] made.
static func timing_note(op: Variant, recipe: BitKilnRecipe = null) -> String:
	var index := recipe.ops.find(op) if recipe != null else -1
	var earlier := recipe.fps_before(index) if index >= 0 else 0.0
	if earlier > 0.0:
		if not op is BitKilnAnimate:
			return "Draws on the animation before it, at its %s fps." % fps_text(earlier)
		if op.follows_animation(earlier):
			if op.frame_count > 0:
				return "%d frames, resampling the animation before it, at %s fps." % [op.frame_count, fps_text(earlier)]
			return "Runs across the animation before it: its frames, at %s fps." % fps_text(earlier)
	var count: int = op.get_frame_count()
	var text := "%d frames = %.2f s at %s fps" % [count, op.get_duration(), fps_text(op.get_fps())]
	return ("Auto: " + text) if op.frame_count == 0 else text


## A menu that replaces [param target]'s settings with one of [param names]' presets.
func _add_preset_menu(target: Object, names: PackedStringArray, make: Callable, label: String) -> void:
	var menu := MenuButton.new()
	menu.text = label
	menu.flat = false
	menu.icon = EditorInterface.get_editor_theme().get_icon(&"Load", &"EditorIcons")
	menu.tooltip_text = "Replace this op's settings with a ready-made setup (undoable)"
	for name in names:
		menu.get_popup().add_item(name)
	menu.get_popup().index_pressed.connect(func(index: int) -> void:
		var preset: Dictionary = make.call(names[index])
		var undo := EditorInterface.get_editor_undo_redo()
		undo.create_action("Load Preset: %s" % names[index])
		for key: String in preset:
			undo.add_do_property(target, key, preset[key])
			undo.add_undo_property(target, key, target.get(key))
		undo.commit_action())
	add_custom_control(menu)


func _parse_begin(object: Object) -> void:
	if object is BitKilnAnimate:
		_add_preset_menu(object, BitKilnAnimate.preset_names(), BitKilnAnimate.make_preset, "Animation Presets")
		return
	if object is BitKilnParticles:
		_add_preset_menu(object, BitKilnParticles.preset_names(), BitKilnParticles.make_preset, "Particle Presets")
		return
	var output := object as BitKilnOutput
	if output == null:
		return
	var recipe := _recipe_of(output)
	var box := VBoxContainer.new()
	var title := Label.new()
	title.text = "Ops Used by This Output"
	title.tooltip_text = "Unchecked ops are left out when this output is written, so one recipe can write several versions of each sprite."
	box.add_child(title)
	if recipe == null:
		var note := Label.new()
		note.text = "Open this output from its recipe to choose its ops."
		note.modulate = Color(1, 1, 1, 0.6)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(note)
	elif recipe.ops.is_empty():
		var note := Label.new()
		note.text = "The recipe has no ops yet."
		note.modulate = Color(1, 1, 1, 0.6)
		box.add_child(note)
	else:
		for i in recipe.ops.size():
			var op := recipe.ops[i]
			if op == null:
				continue
			var check := CheckBox.new()
			check.text = "%d. %s%s" % [i + 1, op_label(op), "" if op.enabled else " (off)"]
			check.button_pressed = output.uses_op(op)
			check.toggled.connect(func(on: bool) -> void: _set_uses(output, op, on))
			box.add_child(check)
	add_custom_control(box)


func _parse_property(object: Object, _type: Variant.Type, name: String, _hint_type: PropertyHint, _hint_string: String,
		_usage_flags: int, _wide: bool) -> bool:
	if object is BitKilnOp and name in palette_properties(object) and open_palette.is_valid():
		_add_palette_buttons(object, name)
		return false
	# Notes go before the property they're parsed with, so these land under Frame Count and Fps.
	if (object is BitKilnAnimate or object is BitKilnParticles) and name == "loop" \
			or object is BitKilnFxSheet and name == "timing":
		var op: Variant = object
		var tooltip := "Set Frame Count to 0 for Auto: Duration × Fps."
		if not object is BitKilnAnimate:
			tooltip += "\nOver a sheet that already has several frames, the op draws on those instead."
		tooltip += "\nAfter an op that already animated the image, it follows that animation's frames and speed."
		_add_live_note(func() -> String:
			return timing_note(op, current_recipe.call() if current_recipe.is_valid() else null), tooltip)
		return false
	var output := object as BitKilnOutput
	if output != null and name == "loop" and output.kind in [BitKilnOutput.Kind.SPRITE_FRAMES, BitKilnOutput.Kind.GIF]:
		_add_live_note(func() -> String:
			if output.fps > 0.0:
				return "Set Fps to 0 to follow the recipe's animation."
			var recipe := _recipe_of(output)
			return "Plays at %s fps, from the recipe's ops." % fps_text(recipe.get_fps(output) if recipe != null else BitKilnRecipe.DEFAULT_FPS))
		return false
	var recipe := object as BitKilnRecipe
	if recipe == null or name != "frames":
		return false
	var button := Button.new()
	button.text = "Guess Frame Grid"
	button.tooltip_text = "Set Frames from the first source image: the most frames whose edges cut no sprite"
	var theme := EditorInterface.get_editor_theme()
	if theme.has_icon(&"Grid", &"EditorIcons"):
		button.icon = theme.get_icon(&"Grid", &"EditorIcons")
	button.pressed.connect(func() -> void:
		if recipe.source == null:
			return
		var guess := BitKilnSheet.guess_frames(BitKilnBaker.load_source(recipe))
		var undo := EditorInterface.get_editor_undo_redo()
		undo.create_action("Guess Frame Grid")
		undo.add_do_property(recipe, &"frames", guess)
		undo.add_undo_property(recipe, &"frames", recipe.frames)
		undo.commit_action())
	add_custom_control(button)
	return false


## How an op is named in lists: its resource name, or its class without the prefix.
static func op_label(op: BitKilnOp) -> String:
	if not op.resource_name.is_empty():
		return op.resource_name
	var script := op.get_script() as Script
	var global := String(script.get_global_name()) if script != null else ""
	return global.trim_prefix("BitKiln").capitalize() if not global.is_empty() else op.get_class()


## The recipe [param output] belongs to: the one in the Inspector, or the dock's.
func _recipe_of(output: BitKilnOutput) -> BitKilnRecipe:
	var edited := EditorInterface.get_inspector().get_edited_object() as BitKilnRecipe
	if edited != null and output in edited.outputs:
		return edited
	var shown: BitKilnRecipe = current_recipe.call() if current_recipe.is_valid() else null
	if shown != null and output in shown.outputs:
		return shown
	return null


func _set_uses(output: BitKilnOutput, op: BitKilnOp, on: bool) -> void:
	var skip: Array[BitKilnOp] = output.skip_ops.duplicate()
	if on:
		skip.erase(op)
	elif not op in skip:
		skip.append(op)
	var undo := EditorInterface.get_editor_undo_redo()
	undo.create_action("Use Op in Output" if on else "Leave Op out of Output")
	undo.add_do_property(output, &"skip_ops", skip)
	undo.add_undo_property(output, &"skip_ops", output.skip_ops)
	undo.commit_action()
