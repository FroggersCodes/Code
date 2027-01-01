extends SceneTree
## Sculpts every hand in the game and saves them in people/hands/. It takes about 20 seconds.
## Run it again if you change HandMaker or one of these grips:
##   godot --headless --path . --script people/make_hands.gd

const FOLDER := "res://people/hands/"
const STOCK: Array[Vector3] = [Vector3(0, 0.047, -0.005), Vector3(0, 0.015, 0.028), Vector3(0, -0.03, 0.042), Vector3(0, -0.075, 0.056), Vector3(0, -0.094, 0.062)]
const LONG_STOCK: Array[Vector3] = [Vector3(0, 0.05, -0.1), Vector3(0, 0.042, -0.05), Vector3(0, 0.016, 0.0), Vector3(0, -0.008, 0.05), Vector3(0, -0.024, 0.12)]

var _made: Dictionary[String, Array] = {} # each hand's tool, how it's held and where its trigger finger bends


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var grips: Dictionary[String, Callable] = {
		"sword": _sword, "torch": _pole.bind(0.0178, 12.0), "shovel": _pole.bind(0.0165, 14.0), "axe": _pole.bind(0.019, 14.0),
		"pistol": _pistol, "blunderbuss": _blunderbuss,
		"left_pole": _pole.bind(0.017, 8.0), "left_barrel": _barrel, "left_rod": _rod,
		"carry": _carry, "left_carry": _carry,
		"people_open": _rest, "people_grip": _pole.bind(0.0165, 0.0), "open": _wave,
	}
	var jobs: Array[int] = []
	for title in grips:
		_made[title] = []
		jobs.append(WorkerThreadPool.add_task(_make.bind(title, grips[title]), true))
	for job in jobs:
		WorkerThreadPool.wait_for_task_completion(job)
	for title in grips:
		var tool: SurfaceTool = _made[title][0]
		var mesh := tool.commit()
		mesh.set_meta("hold", _made[title][1])
		mesh.set_meta("hinge", _made[title][2])
		ResourceSaver.save(mesh, FOLDER + title + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangles, %d KB" % [title, mesh.surface_get_array_index_len(0) / 3.0, FileAccess.get_file_as_bytes(FOLDER + title + ".res").size() / 1024.0])
	quit()


func _make(title: String, grip: Callable) -> void:
	var hand := HandMaker.new()
	grip.call(hand)
	hand.set_up()
	var model := MeshMaker.new()
	model.grain = 0.2
	var flip := Transform3D.IDENTITY
	if title.begins_with("left"): # a left hand is a right hand in a mirror
		flip.basis.x = Vector3.LEFT
		model.place = flip
	if title.begins_with("people"): # seen from further away, and painted to match their faces
		model.grain = 0.45
		hand.draw(model, Color(0.85, 0.85, 0.85), 0.0026, 1100)
	else:
		model.bones_by = func(point: Vector3) -> Vector3: return hand.pull(flip * point)
		hand.draw(model, Hands.SKIN)
	_made[title] = [model.prepare(), flip * hand.hold * flip, flip * hand.hinge() * flip]


# --- Grips ----------------------------------------------------------------------------

func _rest(_hand: HandMaker) -> void:
	pass


## Only for the picture of an empty hand.
func _wave(hand: HandMaker) -> void:
	hand.arm = 0.032
	hand.fans = PackedFloat32Array([-8, -1, 6, 15])
	hand.bends = [Vector3(4, 8, 4), Vector3(4, 8, 4), Vector3(5, 9, 4), Vector3(7, 10, 5)]
	hand.thumb = PackedVector3Array([Vector3(-0.009, -0.047, -0.052), Vector3(-0.0125, -0.07, -0.0755), Vector3(-0.014, -0.0855, -0.093)])


## Fingers and thumb all the way round something.
func _pole(hand: HandMaker, thick: float, slant: float) -> void:
	hand.give(PackedVector3Array([Vector3(0, -0.16, 0), Vector3(0, 0.16, 0)]), thick, slant)
	hand.fans = PackedFloat32Array([0, 0, 0, 0])
	hand.close()
	hand.lay_thumb(Vector3(-0.026, -0.052, -0.041), Vector2(50, 84), false, Vector2(0.0, 0.003))


## The thumb points along the handle, which leaves the wrist free to move.
func _sword(hand: HandMaker) -> void:
	hand.give(PackedVector3Array([Vector3(0, -0.09, 0), Vector3(0, 0.08, 0)]), 0.0148, 28.0)
	hand.fans = PackedFloat32Array([-3, 0, 2, 4])
	hand.close()
	hand.lay_thumb(Vector3(-0.0215, -0.0535, -0.0425), Vector2(38, 58), true)


## Flat against the side of something heavy, with the fingertips pressed in and the thumb along the top.
func _carry(hand: HandMaker) -> void:
	hand.fans = PackedFloat32Array([-7, -1, 5, 12])
	hand.bends = [Vector3(5, 13, 9), Vector3(6, 14, 9), Vector3(7, 16, 10), Vector3(9, 18, 11)]
	hand.thumb = PackedVector3Array([Vector3(-0.011, -0.047, -0.05), Vector3(-0.0165, -0.073, -0.071), Vector3(-0.0195, -0.091, -0.086)])


func _pistol(hand: HandMaker) -> void:
	hand.give(PackedVector3Array(STOCK), 0.0178)
	hand.fans = PackedFloat32Array([0, 0, 2, 4])
	hand.close([1, 2, 3])
	hand.bends[0] = Vector3(18, 75, 35)
	hand.thumb = PackedVector3Array([Vector3(-0.022, -0.047, -0.045), Vector3(-0.0505, -0.064, -0.051), Vector3(-0.0565, -0.0868, -0.05)])
	hand.thumb_back = Vector3(-1, 0, -0.35)


func _blunderbuss(hand: HandMaker) -> void:
	hand.give(PackedVector3Array(LONG_STOCK), 0.0185, -22.0)
	hand.fans = PackedFloat32Array([0, 0, 2, 4])
	hand.close([1, 2, 3])
	hand.bends[0] = Vector3(22, 62, 30)
	hand.lay_thumb(Vector3(-0.0235, -0.052, -0.042), Vector2(48, 80), true)


## Under the barrel, with the thumb up one side and the fingers up the other.
func _barrel(hand: HandMaker) -> void:
	hand.give(PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0, 0.12, 0)]), 0.0225)
	hand.fans = PackedFloat32Array([-4, 0, 3, 8])
	hand.close()
	hand.thumb = PackedVector3Array([Vector3(-0.0205, -0.045, -0.0455), Vector3(-0.0505, -0.0495, -0.058), Vector3(-0.0735, -0.0545, -0.0625)])
	hand.thumb_back = Vector3(-0.2, 1, -0.3)


func _rod(hand: HandMaker) -> void:
	hand.give(PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0, 0.12, 0)]), 0.0058, 10.0)
	hand.fans = PackedFloat32Array([0, 0, 0, 0])
	hand.close()
	hand.lay_thumb(Vector3(-0.0215, -0.0525, -0.041), Vector2(70, 90), true, Vector2(0.0, 0.006))
