extends SceneTree
## Takes the pictures of tools, weapons and treasure that you see on the wheel and in the shops. Run it
## again if you change a model in ItemMaker or Wares:
##   godot --path . --script textures/make_icons.gd -- axe pistol
## Leave out the names to do them all.

@warning_ignore_start("integer_division")

const FOLDER := "res://textures/items/"
const SIDE := 256
const GLOW := Color("fbe3b0")
const PICTURES: Dictionary[String, Outfit.Item] = {
	"cutlass": Outfit.Item.CUTLASS,
	"torch": Outfit.Item.TORCH,
	"shovel": Outfit.Item.SHOVEL,
	"axe": Outfit.Item.AXE,
	"pistol": Outfit.Item.PISTOL,
	"blunderbuss": Outfit.Item.BLUNDERBUSS,
	"dead_mans_blade": Outfit.Item.DEAD_MANS_BLADE,
	"forge_hammer": Outfit.Item.FORGE_HAMMER,
	"cinder_cutlass": Outfit.Item.CINDER_CUTLASS,
	"twin_pistol": Outfit.Item.TWIN_PISTOL,
	"musket": Outfit.Item.MUSKET,
	"pike": Outfit.Item.PIKE,
	"hellmouth": Outfit.Item.HELLMOUTH,
	"tidecutter": Outfit.Item.TIDECUTTER,
	"trident": Outfit.Item.TRIDENT,
	"storm_gun": Outfit.Item.STORM_GUN,
	"harpoon_gun": Outfit.Item.HARPOON_GUN,
	"bells_cutlass": Outfit.Item.BELLS_CUTLASS,
}

var _view := SubViewport.new()
var _camera := Camera3D.new()


func _initialize() -> void:
	_view.size = Vector2i(SIDE, SIDE) * 2 # drawn twice as big and shrunk, so the edges are smooth
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	root.add_child(_view)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	_view.add_child(sun)
	# Bright light from everywhere, like in a photographer's studio.
	for light: String in ["sky_light", "ground_light", "sky_top", "sky_edge"]:
		RenderingServer.global_shader_parameter_set(light, Vector3(1.25, 1.3, 1.4))
	await process_frame
	var wanted := OS.get_cmdline_user_args() # just some of them, if you name them after --
	for title in PICTURES:
		if wanted and title not in wanted:
			continue
		var item := PICTURES[title]
		var model := MeshMaker.new()
		ItemMaker.draw(model, item)
		var part := model.part()
		if item == Outfit.Item.TORCH:
			var fire := Fire.new()
			fire.size = 0.34
			fire.has_light = false
			fire.has_sparks = false
			fire.position = ItemMaker.TORCH_TOP
			part.add_child(fire)
		# Blades and tools lean over to the right. Guns point up to the right.
		var lean := 28.0 if item in ItemMaker.MUZZLES else -45.0
		var turn := 28.0 if item == Outfit.Item.SHOVEL else -78.0
		await _photograph(title, part, Basis(Vector3.BACK, deg_to_rad(lean)) * Basis(Vector3.UP, deg_to_rad(turn)))
	var heaps: Dictionary[String, Callable] = {
		"cannonballs": Stores.shot.bind(3),
		"wood": Stores.planks,
		"sailcloth": func(model: MeshMaker) -> void:
			for i in 3:
				model.place = Transform3D(Basis.IDENTITY, Vector3(0.05 * i, 0.27 * float(i == 2), [-0.16, 0.16, 0.0][i]))
				Stores.bolt(model, 0.85),
	}
	for good in Wares.ALL: # everything you can sell
		var title := good.resource_path.get_file().get_basename()
		if wanted and title not in wanted:
			continue
		var part := MeshInstance3D.new()
		part.mesh = Wares.mesh(good, 3 if good.look in [Good.Look.GEM, Good.Look.PEARL] else 1, true)
		await _photograph(title, part, Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, -0.5 if good.is_chest() else 0.35))
	var stuffs := PackedStringArray()
	for look: String in Stuff.Look.keys(): # what you forge things out of
		stuffs.append(look.to_lower())
	for i in stuffs.size():
		if wanted and stuffs[i] not in wanted:
			continue
		var model := MeshMaker.new(3)
		OreMaker.draw(model, i as Stuff.Look)
		await _photograph(stuffs[i], model.part(), Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, 0.5))
	if not wanted or "drowned_key" in wanted:
		var key := MeshMaker.new(3)
		OreMaker.key(key)
		await _photograph("drowned_key", key.part(), Basis(Vector3.BACK, -0.7) * Basis(Vector3.UP, 0.35))
	for title in heaps:
		if wanted and title not in wanted:
			continue
		var model := MeshMaker.new()
		heaps[title].call(model)
		var lean := Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.UP, [0.62, 0.7, 0.85][heaps.keys().find(title)])
		await _photograph(title, model.part(), lean)
	if wanted and "hand" not in wanted:
		quit()
		return
	var hand := MeshMaker.new() # for when you're not holding anything
	hand.place.basis = Basis(Vector3.RIGHT, PI) # fingers up
	hand.graft(preload("res://people/hands/open.res"))
	await _photograph("hand", hand.part(), Basis(Vector3.BACK, deg_to_rad(-12.0)) * Basis(Vector3.UP, deg_to_rad(78.0)))
	quit()


func _photograph(title: String, part: MeshInstance3D, turn: Basis) -> void:
	_view.add_child(part)
	part.basis = turn
	# Measure the model corner by corner, because boxes grow when they're turned.
	var corners: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var box := AABB(turn * corners[0], Vector3.ZERO)
	for corner in corners:
		box = box.expand(turn * corner)
	if part.get_child_count() > 0:
		box = box.expand(turn * ItemMaker.TORCH_TOP + Vector3.UP * 0.46) # its flame
	_camera.position = box.get_center() + Vector3.BACK * 5.0
	_camera.size = maxf(box.size.x, box.size.y) * 1.16
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := _view.get_texture().get_image()
	image.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	_add_glow(image)
	image.save_webp(FOLDER + title + ".webp", true, 0.92)
	print("took ", title)
	part.queue_free()


## Puts a soft light behind it, so that thin dark things show up on a dark background.
func _add_glow(image: Image) -> void:
	var glow := PackedFloat32Array()
	for i in SIDE * SIDE:
		glow.append(image.get_pixel(i % SIDE, i / SIDE).a)
	for pass_over in 2: # blurring it twice makes it round
		glow = _smear(_smear(glow, 1), SIDE)
	for i in SIDE * SIDE:
		var color := image.get_pixel(i % SIDE, i / SIDE)
		var light := clampf(glow[i] * 1.5, 0.0, 0.55) * (1.0 - color.a)
		var total := color.a + light
		if total > 0.0:
			var mixed := color * color.a + GLOW * light
			image.set_pixel(i % SIDE, i / SIDE, Color(mixed.r / total, mixed.g / total, mixed.b / total, total))


## Blurs a picture one way: `step` is 1 for sideways and SIDE for up and down.
func _smear(from: PackedFloat32Array, step: int) -> PackedFloat32Array:
	const REACH := 6
	var to := PackedFloat32Array()
	to.resize(from.size())
	for i in from.size():
		var at := i % SIDE if step == 1 else i / SIDE
		var sum := 0.0
		for j in range(maxi(-REACH, -at), mini(REACH, SIDE - 1 - at) + 1):
			sum += from[i + j * step]
		to[i] = sum / (REACH * 2 + 1)
	return to
