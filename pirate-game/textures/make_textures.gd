extends SceneTree
## Draws every texture in the game with shaders and saves them as pictures.
##
## Change a pattern in one of the shaders next to this file, then run:
##   godot --path . --script textures/make_textures.gd            (all of them)
##   godot --path . --script textures/make_textures.gd -- clouds  (just one)

@warning_ignore_start("integer_division")

const FOLDER := "res://textures/"
const SIDE := 1024
const COLUMNS := 6
const ROWS := 4

var _view := SubViewport.new()
var _canvas := ColorRect.new()
var _material := ShaderMaterial.new()


func _initialize() -> void:
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_canvas.material = _material
	_view.add_child(_canvas)
	root.add_child(_view)
	var wanted := OS.get_cmdline_user_args()
	for picture: String in ["surfaces", "surface_bumps"]:
		if wanted.is_empty() or picture in wanted:
			await _draw_surfaces(picture)
	const EXTRAS: Array[String] = ["clouds", "ripples", "emblems"]
	for picture in EXTRAS:
		if wanted.is_empty() or picture in wanted:
			_set_up("extras", Vector2i(SIDE, SIDE) if picture != "emblems" else Vector2i(SIDE, SIDE) / 2)
			_material.set_shader_parameter("picture", EXTRAS.find(picture))
			_material.set_shader_parameter("pixels", float(SIDE))
			var image := await _photograph()
			image.convert(Image.FORMAT_RGB8)
			_save(image, picture, 0.94 if picture == "ripples" else 1.0) # the shaders magnify any flaws in the other two
	quit()


## Surfaces are drawn side by side in one picture. Godot cuts them up again when it imports it.
func _draw_surfaces(picture: String) -> void:
	_set_up("surfaces", Vector2i(SIDE, SIDE))
	_material.set_shader_parameter("bump", picture == "surface_bumps")
	_material.set_shader_parameter("pixels", float(SIDE))
	var sheet := Image.create_empty(SIDE * COLUMNS, SIDE * ROWS, false, Image.FORMAT_RGBA8)
	for i in COLUMNS * ROWS:
		_material.set_shader_parameter("surface", i)
		sheet.blit_rect(await _photograph(), Rect2i(0, 0, SIDE, SIDE), Vector2i(i % COLUMNS, i / COLUMNS) * SIDE)
	sheet.convert(Image.FORMAT_RGB8)
	_save(sheet, picture, 0.86 if picture == "surfaces" else 0.72)


func _set_up(shader: String, size: Vector2i) -> void:
	_material.shader = load(FOLDER + shader + ".gdshader")
	_view.size = size
	_canvas.size = size


func _photograph() -> Image:
	await process_frame
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := _view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _save(image: Image, picture: String, quality: float) -> void:
	var file := FOLDER + picture + ".webp"
	image.save_webp(file, quality < 1.0, quality) # 1 keeps every pixel exactly
	print("Saved %s (%d KB)" % [file, FileAccess.get_file_as_bytes(file).size() / 1024])
