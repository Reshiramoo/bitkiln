@tool
extends EditorContextMenuPlugin
## FileSystem dock entries: "New BitKiln Recipe" on images (one each, or one shared by all
## of them), "New BitKiln Canvas" on folders, "Bake" on recipes, "Edit Palette" on palette
## files and "New Palette from Image" on images.

const Library := preload("kiln_library.gd")
const Document := preload("palette_document.gd")

var library: Library
var open: Callable # (recipe: BitKilnRecipe)
var open_palette: Callable # (path: String)
var create_palette: Callable # (path: String, rows: Array) -> bool


func _popup_menu(paths: PackedStringArray) -> void:
	var images := PackedStringArray()
	var recipes := PackedStringArray()
	var folders := PackedStringArray()
	for path in paths:
		if DirAccess.dir_exists_absolute(path):
			folders.append(path)
		elif path.get_extension().to_lower() in BitKilnBaker.IMAGE_EXTENSIONS:
			images.append(path)
		elif path in library.get_recipe_paths():
			recipes.append(path)
	var theme := EditorInterface.get_editor_theme()
	var icon := load(_icon_path("recipe.svg")) as Texture2D if ResourceLoader.exists(_icon_path("recipe.svg")) else null
	if not images.is_empty():
		add_context_menu_item("New BitKiln Recipe" if images.size() == 1 else "New BitKiln Recipes",
			func(_selected: Array) -> void: _create_recipes(images), icon)
	if images.size() > 1:
		add_context_menu_item("New Shared BitKiln Recipe", func(_selected: Array) -> void: _create_shared(images), icon)
	if folders.size() == 1:
		add_context_menu_item("New BitKiln Canvas", func(_selected: Array) -> void: _create_canvas(folders[0]), icon)
	if not recipes.is_empty():
		add_context_menu_item("Bake" if recipes.size() == 1 else "Bake Recipes",
			func(_selected: Array) -> void: _bake(recipes), theme.get_icon(&"ImageTexture", &"EditorIcons"))
	var palette_icon := load(_icon_path("palette.svg")) as Texture2D if ResourceLoader.exists(_icon_path("palette.svg")) else null
	if paths.size() == 1 and is_palette(paths[0]) and open_palette.is_valid():
		add_context_menu_item("Edit Palette", func(_selected: Array) -> void: open_palette.call(paths[0]), palette_icon)
	if images.size() == 1 and create_palette.is_valid():
		add_context_menu_item("New Palette from Image", func(_selected: Array) -> void: _palette_from(images[0]), palette_icon)


## Whether [param path] looks like a palette: a .hex, .gpl or .pal file, or a PNG at most 8
## pixels tall (a row per palette, or a Lospec grid).
static func is_palette(path: String) -> bool:
	var extension := path.get_extension().to_lower()
	if extension in Document.ONE_ROW:
		return true
	if extension != "png":
		return false
	var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
	if texture == null:
		return false
	var size := texture.get_size()
	return size.y <= 8 and size.x * size.y <= Document.MAX_PIXELS


func _palette_from(image_path: String) -> void:
	var image := BitKilnBaker.load_image_file(image_path)
	if image == null:
		image = BitKilnBaker.load_texture_image(load(image_path) as Texture2D)
	if image == null:
		push_error("BitKiln: couldn't read %s." % image_path)
		return
	create_palette.call(_free_path(image_path.get_basename() + "_palette", "png"), [Document.colors_of(image)])


func _create_recipes(images: PackedStringArray) -> void:
	var last: BitKilnRecipe
	for image in images:
		var recipe := BitKilnRecipe.new()
		recipe.source = load(image) as Texture2D
		if recipe.source != null:
			recipe.frames = BitKilnSheet.guess_frames(BitKilnBaker.load_source(recipe))
		var path := _free_path(image.get_basename() + "_kiln", "tres")
		if ResourceSaver.save(recipe, path) != OK:
			push_error("BitKiln: couldn't save %s." % path)
			continue
		EditorInterface.get_resource_filesystem().update_file(path)
		recipe.take_over_path(path)
		library.add_recipe_path(path)
		last = recipe
	if last != null:
		EditorInterface.edit_resource(last)
		open.call(last)


## One recipe for all [param images], named after their folder.
func _create_shared(images: PackedStringArray) -> void:
	var recipe := BitKilnRecipe.new()
	var sources: Array[Texture2D] = []
	var grids := {}
	for image in images:
		var texture := load(image) as Texture2D
		if texture == null:
			continue
		sources.append(texture)
		grids[BitKilnSheet.guess_frames(BitKilnBaker.load_texture_image(texture))] = true
	recipe.sources = sources
	# One grid for all when they agree; otherwise each source gets its own guess.
	if grids.size() == 1:
		recipe.frames = grids.keys()[0]
	else:
		recipe.auto_frames = true
	var folder := images[0].get_base_dir()
	var folder_name := folder.get_file() if folder != "res://" else "sprites"
	var path := _free_path(folder.path_join(folder_name + "_kiln"), "tres")
	if ResourceSaver.save(recipe, path) != OK:
		push_error("BitKiln: couldn't save %s." % path)
		return
	EditorInterface.get_resource_filesystem().update_file(path)
	recipe.take_over_path(path)
	library.add_recipe_path(path)
	EditorInterface.edit_resource(recipe)
	open.call(recipe)


## A recipe without a source in [param folder], for generators to draw on.
func _create_canvas(folder: String) -> void:
	var recipe := BitKilnRecipe.new()
	recipe.ops = [BitKilnShape.new()]
	var path := _free_path(folder.path_join("canvas_kiln"), "tres")
	if ResourceSaver.save(recipe, path) != OK:
		push_error("BitKiln: couldn't save %s." % path)
		return
	EditorInterface.get_resource_filesystem().update_file(path)
	recipe.take_over_path(path)
	library.add_recipe_path(path)
	EditorInterface.edit_resource(recipe)
	open.call(recipe)


func _bake(recipes: PackedStringArray) -> void:
	for path in recipes:
		var recipe := library.load_recipe(path)
		if recipe != null:
			await library.bake(recipe)


## [param base].[param extension], or base_2, base_3… when taken.
static func _free_path(base: String, extension: String) -> String:
	var path := "%s.%s" % [base, extension]
	var n := 2
	while FileAccess.file_exists(path):
		path = "%s_%d.%s" % [base, n, extension]
		n += 1
	return path


func _icon_path(file: String) -> String:
	return (get_script() as Script).resource_path.get_base_dir().path_join("../icons").path_join(file).simplify_path()
