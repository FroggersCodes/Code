@tool
class_name SkeletonMaker
## Draws a walking skeleton around the joints in Figure, and what's left of its clothes. The
## higher its rank, from 1 to 5, the better it's dressed and the hotter its eyes burn.

const Joint := Figure.Joint
const SKULL := 0.206
const SKULL_MIDDLE := Vector3(0.0, 1.642, -0.004)
const EYES: Array[Color] = [Color("5dffb0"), Color("a8ff5a"), Color("ffd34d"), Color("ff9038"), Color("ff3a24"), Color("ffc04a"),
		Color("54e6d8"), Color("8fd0ff"), Color("f3a6ff"), Color("b8fff2"), Color("bfe9ff")]
const BURNT := 6 # the rank of the ones that have been in a fire. From 7 up they've been in the sea, and CoralBones dresses them.
const RAGS: Array[Color] = [Color("5a3034"), Color("35424f"), Color("4b4a35"), Color("57483a")]


static func draw(model: MeshMaker, look_seed: int, rank := 1, holding := Outfit.Item.NONE) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = look_seed * 104729
	var bone := Bones.BONE.lerp(Bones.OLD_BONE, random.randf_range(0.0, 0.9)).darkened(random.randf_range(0.0, 0.08))
	if rank == BURNT:
		bone = Color("6b5a50").darkened(random.randf_range(0.0, 0.2))
	elif rank > BURNT:
		bone = CoralBones.bone(random, rank)
	_draw_head(model, bone, rank, random)
	_draw_ribs(model, bone, random)
	_draw_pelvis(model, bone)
	if rank == BURNT:
		_draw_embers(model)
	for side: float in [-1.0, 1.0]:
		_draw_arm(model, bone, side, holding != Outfit.Item.NONE and side > 0.0)
		_draw_leg(model, bone, side)
	if rank > BURNT:
		CoralBones.dress(model, rank, random)
	else:
		model.grain = BodyMaker.CLOTH_GRAIN
		_draw_clothes(model, rank, random)
		model.grain = 1.0
	BodyMaker.hold(model, holding)


static func _draw_head(model: MeshMaker, color: Color, rank: int, random: RandomNumberGenerator) -> void:
	model.bone = Joint.HEAD
	model.place = Transform3D(Basis.IDENTITY, SKULL_MIDDLE)
	Bones.skull(model, SKULL, color)
	Bones.eyes(model, SKULL, EYES[rank - 1])
	var missing: Array[int] = []
	for i in random.randi_range(0, 3):
		missing.append(random.randi() % 12)
	model.bone = Joint.JAW
	model.place = Transform3D(Basis.IDENTITY, SKULL_MIDDLE + Bones.hinge() * SKULL)
	Bones.jaw(model, SKULL, color, missing)

	model.bone = Joint.HEAD
	model.grain = BodyMaker.CLOTH_GRAIN / BodyMaker.HEAD_SIZE
	model.place = Transform3D(Basis.from_scale(Vector3.ONE * BodyMaker.HEAD_SIZE), SKULL_MIDDLE + Vector3(0.0, -0.016, 0.004))
	var cloth: Color = [Color("7a2626"), Color("2f4a58"), Color("4d4a2f"), Color("3a2c40")][random.randi() % 4]
	if rank == CoralBones.DOORMAN:
		HeadMaker.draw_hat(model, Outfit.Hat.TOPPER, Color("20242b"))
		model.use(Surface.HORN, Color("cfc8b4")) # somebody's been living on it
		for spot: Vector3 in [Vector3(0.36, 0.82, -0.14), Vector3(0.39, 0.72, -0.02), Vector3(0.34, 0.68, -0.2)]:
			var out := (spot * Vector3(1, 0, 1)).normalized()
			model.tube(PackedVector3Array([spot, spot + out * 0.06, spot + out * 0.085, spot + out * 0.05]), PackedFloat32Array([0.062, 0.045, 0.028, 0.012]), 7)
	elif rank > BURNT:
		pass # it wears whatever's grown on it
	elif rank >= 3 and rank != BURNT or random.randf() < 0.25:
		HeadMaker.draw_hat(model, Outfit.Hat.TRICORN, Color("26221f") if rank < 5 else Color("1a1417"), mini(rank, 5))
	elif random.randf() < 0.6:
		HeadMaker.draw_hat(model, Outfit.Hat.BANDANA, cloth)
	model.place = Transform3D.IDENTITY
	model.grain = 1.0
	for i in 3: # the neck
		_vertebra(model, Vector3(0.0, 1.485 + i * 0.03, 0.028 - i * 0.005), 0.8, color)


static func _vertebra(model: MeshMaker, middle: Vector3, size: float, color: Color) -> void:
	model.use(Surface.BONE, color)
	model.ball(middle, Vector3(0.042, 0.03, 0.038) * size, 8)
	model.spar(middle + Vector3(0.0, 0.0, 0.012), middle + Vector3(0.0, -0.012, 0.042) * size, 0.008 * size, 0.004, 5)
	model.spar(middle - Vector3(0.03 * size, 0.0, -0.01), middle + Vector3(0.03 * size, 0.0, 0.01), 0.006, 0.006, 5)


static func _draw_ribs(model: MeshMaker, color: Color, random: RandomNumberGenerator) -> void:
	for i in 14:
		var y := lerpf(0.975, 1.46, i / 13.0)
		model.bone = Joint.HIPS if y < 1.1 else Joint.CHEST
		_vertebra(model, Vector3(0.0, y, 0.03 + 0.022 * sin((y - 0.97) * 7.0) - 0.028 * smoothstep(1.12, 0.98, y)), lerpf(1.25, 0.9, i / 13.0), color)
	model.bone = Joint.CHEST
	var broken := random.randi_range(2, 9) if random.randf() < 0.55 else -1
	for i in 10:
		var top := 1.448 - i * 0.034
		var wide: float = [0.078, 0.105, 0.124, 0.136, 0.143, 0.146, 0.144, 0.138, 0.126, 0.108][i]
		var meets := i < 7 # the lowest ribs stop short
		for side: float in [-1.0, 1.0]:
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			var steps := 11 if meets else 7
			if i == broken and side > 0.0:
				steps = 5
			for j in steps:
				var along := j / 10.0
				var turn := lerpf(0.12, PI - 0.16, along)
				var deep := lerpf(0.078, 0.112, minf(i / 5.0, 1.0))
				path.append(Vector3(side * sin(turn) * wide, top - 0.075 * along - 0.03 * sin(along * PI), -0.012 + cos(turn) * deep + 0.018 * (1.0 - along)))
				radii.append(lerpf(0.0085, 0.0068, along) if j < steps - 1 else 0.0045)
			model.use(Surface.BONE, color.darkened(0.03 * (i % 3))).tube(path, radii, 6)
	var chest: Array[PackedVector3Array] = [] # the breastbone
	for at: Vector3 in [Vector3(1.432, 0.03, -0.082), Vector3(1.4, 0.024, -0.095), Vector3(1.33, 0.017, -0.113), Vector3(1.24, 0.02, -0.122), Vector3(1.18, 0.008, -0.12)]:
		chest.append(BodyMaker.ring(Vector3(0.0, at.x, at.z), Vector2(at.y, 0.009), 8))
	model.use(Surface.BONE, color).shell(chest)
	for side: float in [-1.0, 1.0]:
		model.tube(PackedVector3Array([Vector3(0.022 * side, 1.436, -0.082), Vector3(0.075 * side, 1.456, -0.07), Vector3(0.13 * side, 1.458, -0.035), Vector3(0.176 * side, 1.448, 0.0)]), PackedFloat32Array([0.011, 0.009, 0.009, 0.013]), 7)
		var blade: Array[PackedVector3Array] = [PackedVector3Array([Vector3(0.05 * side, 1.43, 0.083), Vector3(0.11 * side, 1.442, 0.075), Vector3(0.17 * side, 1.438, 0.045)]),
				PackedVector3Array([Vector3(0.05 * side, 1.37, 0.1), Vector3(0.095 * side, 1.37, 0.095), Vector3(0.135 * side, 1.385, 0.075)]), PackedVector3Array([Vector3(0.068 * side, 1.29, 0.1), Vector3(0.076 * side, 1.29, 0.099), Vector3(0.084 * side, 1.295, 0.096)])]
		if side > 0.0:
			for row in blade:
				row.reverse()
		model.slab(blade, 0.009)


static func _draw_pelvis(model: MeshMaker, color: Color) -> void:
	model.bone = Joint.HIPS
	model.use(Surface.BONE, color)
	model.tube(PackedVector3Array([Vector3(0.0, 0.985, 0.03), Vector3(0.0, 0.95, 0.045), Vector3(0.0, 0.905, 0.055), Vector3(0.0, 0.87, 0.045)]), PackedFloat32Array([0.034, 0.032, 0.02, 0.007]), 9)
	for side: float in [-1.0, 1.0]:
		var crest := PackedVector3Array([Vector3(0.025 * side, 0.985, 0.052), Vector3(0.075 * side, 1.018, 0.045), Vector3(0.12 * side, 1.016, 0.005), Vector3(0.137 * side, 0.985, -0.04), Vector3(0.125 * side, 0.95, -0.062)])
		model.tube(crest, PackedFloat32Array([0.014, 0.0155, 0.014, 0.0135, 0.009]), 8)
		var socket := Vector3(0.09 * side, 0.92, -0.005)
		model.ball(socket, Vector3(0.062, 0.062, 0.062), 10)
		for way: float in [1.0, -1.0]: # the flat part in between, seen from both sides
			var inner := PackedVector3Array()
			var outer := PackedVector3Array()
			for i in crest.size():
				var j := i if side * way < 0.0 else crest.size() - 1 - i
				outer.append(crest[j] + Vector3(0.004 * side * way, 0.0, 0.0))
				inner.append(crest[j].lerp(socket, 0.75) + Vector3(0.006 * side * way, 0.0, 0.0))
			var rows: Array[PackedVector3Array] = [outer, inner]
			model.sheet(rows)
		model.tube(PackedVector3Array([socket + Vector3(-0.012 * side, -0.008, -0.02), Vector3(0.05 * side, 0.912, -0.062), Vector3(0.0, 0.895, -0.068)]), PackedFloat32Array([0.016, 0.0115, 0.014]), 7)
		model.tube(PackedVector3Array([socket + Vector3(-0.008 * side, -0.02, 0.01), Vector3(0.066 * side, 0.858, 0.018), Vector3(0.045 * side, 0.85, -0.012), Vector3(0.012 * side, 0.888, -0.062)]), PackedFloat32Array([0.017, 0.018, 0.0125, 0.01]), 7)


static func _draw_arm(model: MeshMaker, color: Color, side: float, is_gripping: bool) -> void:
	var arm := Joint.ARM_R if side > 0.0 else Joint.ARM_L
	var shoulder := Figure.SPOTS[arm]
	var elbow := Figure.SPOTS[arm + 1]
	var wrist := Figure.SPOTS[arm + 2]
	model.bone = arm
	Bones.long_bone(model, shoulder + Vector3(0.0, 0.012, 0.0), elbow + Vector3(0.0, 0.006, 0.0), 0.0145, color)
	model.bone = arm + 1
	Bones.long_bone(model, elbow + Vector3(-0.009, -0.004, 0.012), wrist + Vector3(0.0, 0.008, 0.012), 0.0088, color)
	Bones.long_bone(model, elbow + Vector3(0.007, -0.008, -0.01), wrist + Vector3(0.0, 0.008, -0.013), 0.0092, color)
	model.bone = arm + 2
	model.place = Transform3D(Basis.IDENTITY, wrist)
	draw_hand(model, color, side, is_gripping)
	model.place = Transform3D.IDENTITY


## Finger bones, hanging down from the brush at the wrist. The palm faces inwards.
static func draw_hand(model: MeshMaker, color: Color, side: float, is_gripping: bool) -> void:
	model.use(Surface.BONE, color)
	model.ball(Vector3(0.0, -0.012, 0.0), Vector3(0.026, 0.03, 0.05), 8)
	var inwards := Vector3(-side, 0.0, 0.0)
	for i in 4:
		var root := Vector3(0.0, -0.022, -0.016 + i * 0.0115)
		var knuckle := Vector3(0.0, -0.088, -0.031 + i * 0.021)
		var long: float = [0.92, 1.0, 0.95, 0.76][i]
		var joints := PackedVector3Array([root, knuckle, knuckle + inwards * 0.01 + Vector3(0.0, -0.036, 0.0) * long, knuckle + inwards * 0.024 + Vector3(0.0, -0.062, 0.0) * long, knuckle + inwards * 0.04 + Vector3(0.0, -0.078, 0.0) * long])
		if is_gripping:
			joints = PackedVector3Array([root, knuckle, knuckle + inwards * 0.03 + Vector3(0.0, -0.022, 0.0), knuckle + inwards * 0.054 + Vector3(0.0, -0.002, 0.0), knuckle + inwards * 0.042 + Vector3(0.0, 0.022, 0.0)])
		for j in 4:
			var thick := 0.0062 - j * 0.0006
			model.tube(PackedVector3Array([joints[j], joints[j].lerp(joints[j + 1], 0.18), joints[j].lerp(joints[j + 1], 0.5), joints[j].lerp(joints[j + 1], 0.86), joints[j + 1]]), PackedFloat32Array([thick, thick * 1.15, thick * 0.72, thick * 1.1, thick * 0.6]), 5)
	var thumb := PackedVector3Array([Vector3(0.0, -0.018, -0.022), inwards * 0.008 + Vector3(0.0, -0.05, -0.05), inwards * 0.016 + Vector3(0.0, -0.078, -0.06), inwards * 0.024 + Vector3(0.0, -0.1, -0.058)])
	if is_gripping:
		thumb = PackedVector3Array([Vector3(0.0, -0.018, -0.022), inwards * 0.02 + Vector3(0.0, -0.045, -0.046), inwards * 0.046 + Vector3(0.0, -0.066, -0.042), inwards * 0.056 + Vector3(0.0, -0.09, -0.03)])
	for j in 3:
		model.spar(thumb[j], thumb[j + 1], 0.0068, 0.0055, 5)


static func _draw_leg(model: MeshMaker, color: Color, side: float) -> void:
	var leg := Joint.LEG_R if side > 0.0 else Joint.LEG_L
	var knee := Figure.SPOTS[leg + 1]
	var ankle := Figure.SPOTS[leg + 2]
	model.bone = leg
	Bones.long_bone(model, Vector3(0.112 * side, 0.905, 0.0), knee + Vector3(0.0, 0.022, 0.0), 0.0185, color)
	model.spar(Vector3(0.086 * side, 0.925, 0.0), Vector3(0.115 * side, 0.895, 0.0), 0.0165, 0.013, 7)
	model.bone = leg + 1
	model.ball(knee + Vector3(0.0, 0.008, -0.03), Vector3(0.036, 0.042, 0.022), 8)
	Bones.long_bone(model, knee + Vector3(-0.004 * side, -0.012, -0.002), ankle + Vector3(-0.004 * side, 0.012, 0.0), 0.0158, color)
	model.use(Surface.BONE, color).tube(PackedVector3Array([knee + Vector3(0.022 * side, -0.035, 0.012), knee.lerp(ankle, 0.5) + Vector3(0.02 * side, 0.0, 0.01), ankle + Vector3(0.016 * side, 0.01, 0.006)]), PackedFloat32Array([0.008, 0.0062, 0.009]), 6)
	model.bone = leg + 2
	model.ball(ankle + Vector3(0.0, -0.05, 0.035), Vector3(0.042, 0.055, 0.062), 8)
	model.ball(ankle + Vector3(0.0, -0.02, -0.012), Vector3(0.05, 0.045, 0.07), 8)
	for i in 5:
		var root := ankle + Vector3(side * (-0.014 + i * 0.008), -0.03, -0.035)
		var ball := Vector3(side * (0.072 + i * 0.0165), 0.017, -0.108 + 0.005 * i)
		var tip := Vector3(side * (0.07 + i * 0.019), 0.011, -0.165 + 0.0035 * i * i)
		var thick := 0.0085 if i == 0 else 0.0062
		model.tube(PackedVector3Array([root, root.lerp(ball, 0.5), ball]), PackedFloat32Array([thick, thick * 0.8, thick * 1.25]), 6)
		model.tube(PackedVector3Array([ball, ball.lerp(tip, 0.55), tip]), PackedFloat32Array([thick, thick * 0.75, thick * 0.85]), 5)


## A fire where its heart was, and sparks along its bones.
static func _draw_embers(model: MeshMaker) -> void:
	model.glow = 1.0
	model.bone = Joint.CHEST
	model.use(Surface.PLAIN, Color("ffb03c")).ball(Vector3(-0.015, 1.31, -0.01), Vector3(0.12, 0.14, 0.1), 9, 0.2)
	model.use(Surface.PLAIN, Color("ff6a1c")).ball(Vector3(0.02, 1.25, -0.005), Vector3(0.13, 0.11, 0.1), 8, 0.25)
	for i in 7:
		model.use(Surface.PLAIN, Color("ff8a2c")).ball(Vector3(0.13 * sin(i * 2.4), 1.2 + 0.035 * i, 0.075 * cos(i * 2.4) - 0.01), Vector3.ONE * 0.022, 5)
	model.glow = 0.0


## Low ranks wear rags. Officers have coats and belts, and captains have gold on everything.
static func _draw_clothes(model: MeshMaker, rank: int, random: RandomNumberGenerator) -> void:
	var look := Outfit.new(Outfit.Kind.SAILOR, 1) # only for the size of a body
	look.stout = 0.98
	look.face = Outfit.Face.BROAD
	var rag: Color = RAGS[random.randi() % RAGS.size()]
	model.bone = -1
	if rank == BURNT:
		rag = Color("2e2725")
		rank = 3
	if rank >= 4:
		BodyMaker.draw_coat(model, Color("2c2a35") if rank == 4 else Color("4a1418"), look, 0.8)
	elif rank == 3 or random.randf() < 0.55: # a waistcoat hanging open
		model.bones_by = BodyMaker.pull_torso
		var rows: Array[PackedVector3Array] = []
		for at: Vector2 in [Vector2(1.497, 1.0), Vector2(1.482, 0.92), Vector2(1.46, 0.82), Vector2(1.41, 0.78), Vector2(1.32, 0.72), Vector2(1.22, 0.66), Vector2(1.12, 0.62), Vector2(1.03, 0.66)]:
			var row := BodyMaker.around(look, at.x, 0.012, 20, 0.03, -PI + at.y, PI - at.y)
			if at.x < 1.05:
				for j in row.size():
					row[j].y += 0.06 * sin(j * 1.9 + rank) + 0.04 * sin(j * 4.3)
			rows.append(row)
		model.use(Surface.CLOTH, rag).slab(rows, 0.01)
	# Breeches, torn off at the knee.
	model.bones_by = BodyMaker.pull_torso
	var cloth := rag.darkened(0.35) if rank < 5 else Color("1f1b1c")
	model.use(Surface.CLOTH, cloth)
	var hips: Array[PackedVector3Array] = []
	for y: float in [1.03, 0.98, 0.92, 0.87, 0.83, 0.8]:
		hips.append(BodyMaker.around(look, y, -0.004, 18, 0.02))
	model.shell(hips)
	hips.reverse() # you can see down into them
	model.light = 0.3
	model.shell(hips.slice(3))
	model.light = 1.0
	model.bones_by = BodyMaker.pull_leg
	for side: float in [-1.0, 1.0]:
		var rows := BodyMaker._limb(side, 0.09, 0.095, [Vector4(0.94, 0.07, 0.09, 0.004), Vector4(0.87, 0.082, 0.096, 0.004), Vector4(0.79, 0.078, 0.09, 0.002), Vector4(0.7, 0.07, 0.08, 0.0), Vector4(0.61, 0.066, 0.075, 0.0), Vector4(0.52, 0.066, 0.076, 0.0), Vector4(0.45, 0.07, 0.08, 0.002)], 14, 0.035)
		var hem := rows.size() - 1
		for j in rows[hem].size() - 1:
			rows[hem][j].y += 0.055 * sin(j * 2.3 + side * 2.0 + rank) + 0.035 * sin(j * 5.0)
		rows[hem][-1] = rows[hem][0]
		model.slab(rows, 0.008)
	# A belt, and a strap for a sword.
	model.bones_by = BodyMaker.pull_torso
	var belt: Array[PackedVector3Array] = []
	for at: Vector2 in [Vector2(1.03, 0.0), Vector2(1.028, 0.012), Vector2(0.982, 0.012), Vector2(0.98, 0.0)]:
		belt.append(BodyMaker.around(look, at.x, at.y, 18))
	model.use(Surface.LEATHER, BodyMaker.LEATHER).shell(belt)
	var front := BodyMaker.around(look, 1.005, 0.014, 2, 0.0, PI - 0.1, PI + 0.1)[1]
	model.use(Surface.POLISHED if rank >= 3 else Surface.IRON, Color("b9903a") if rank >= 3 else Color("5a5f66")).box(front, Vector3(0.062, 0.058, 0.012), 0.004)
	if rank >= 2:
		model.bones_by = Callable()
		model.bone = Joint.CHEST
		var strap := PackedVector3Array([Vector3(-0.12, 1.462, 0.03), Vector3(-0.105, 1.452, -0.075), Vector3(-0.03, 1.32, -0.137), Vector3(0.07, 1.18, -0.14), Vector3(0.15, 1.08, -0.07), Vector3(0.165, 1.07, 0.02), Vector3(0.09, 1.17, 0.12), Vector3(-0.03, 1.34, 0.118), Vector3(-0.12, 1.462, 0.03)])
		var rows: Array[PackedVector3Array] = []
		for i in strap.size():
			var way := (strap[mini(i + 1, strap.size() - 1)] - strap[maxi(i - 1, 0)]).normalized()
			var out := (strap[i] * Vector3(1.0, 0.0, 1.0)).slide(way).normalized()
			var wide := way.cross(out) * 0.024
			rows.append(PackedVector3Array([strap[i] - wide, strap[i] + wide]))
		model.use(Surface.LEATHER, BodyMaker.LEATHER.lightened(0.05)).slab(rows, 0.008)
