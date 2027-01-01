@tool
class_name CoralBones
## What has grown on the skeletons at the bottom of the sea, and what they wear down there. SkeletonMaker calls this
## for the ranks from DROWNED up.

const Joint := Figure.Joint
const DROWNED := 7 # one of the crew
const KNIGHT := 8 # one of the king's own guards
const STINGER := 9 # a jellyfish has moved in
const KING := 10
const DOORMAN := 11 # the one who was outside

const BRONZE := Color("5f8f7c")
const GILT := Color("b8a050")
const KELP: Array[Color] = [Color("46592f"), Color("5c5a2a"), Color("2f5344")]
const STING := Color("e58cff")


static func bone(random: RandomNumberGenerator, rank: int) -> Color:
	var color := Color("a9ab92").lerp(Color("7c9a8c"), random.randf_range(0.1, 0.9))
	return color.lightened(0.16) if rank == KING else color


## Everything that isn't bone.
static func dress(model: MeshMaker, rank: int, random: RandomNumberGenerator) -> void:
	var look := Outfit.new(Outfit.Kind.SAILOR, 1) # only for the size of a body
	look.stout = 0.98
	look.face = Outfit.Face.BROAD
	var first := random.randi() % Coral.COLORS.size()
	var color := Coral.COLORS[first]
	var other := Coral.COLORS[(first + random.randi_range(2, 5)) % Coral.COLORS.size()]
	match rank:
		KNIGHT:
			_kilt(model, look, Color("2c4a4e"), BRONZE)
			_shell_plate(model, BRONZE, false)
			_helmet(model, color)
		STINGER:
			_kilt(model, look, Color("33304a"), Color.TRANSPARENT)
			_jelly(model)
		KING:
			BodyMaker.draw_coat(model, Color("123f48"), look, 0.7)
			_kilt(model, look, Color("1a3038"), GILT)
			_shell_plate(model, GILT, true)
			_crown(model)
		DOORMAN:
			_livery(model, look)
			return
		_:
			_kilt(model, look, KELP[random.randi() % KELP.size()].darkened(0.35), Color.TRANSPARENT)
			_overgrown_skull(model, color, other, random)
	model.bones_by = Callable()
	_reef(model, rank, color, other, random)
	_weeds(model, rank, random)
	model.bone = -1


## A tailcoat, a bow tie and white gloves, looked after as well as you can look after anything down there.
static func _livery(model: MeshMaker, look: Outfit) -> void:
	_kilt(model, look, Color("23272e"), Color.TRANSPARENT)
	BodyMaker.draw_coat(model, Color("1f4049"), look, 0.25)
	model.bones_by = Callable()
	model.bone = Joint.CHEST
	var front: Array[PackedVector3Array] = [] # a shirt front, going yellow
	for row: Vector3 in [Vector3(0.036, 1.478, -0.098), Vector3(0.062, 1.45, -0.118), Vector3(0.074, 1.39, -0.134), Vector3(0.07, 1.32, -0.142), Vector3(0.05, 1.25, -0.142), Vector3(0.012, 1.19, -0.136)]:
		var across := PackedVector3Array()
		for j in 7:
			var side := j / 3.0 - 1.0
			across.append(Vector3(-row.x * side, row.y, row.z + 0.03 * side * side))
		front.append(across)
	model.use(Surface.CLOTH, Color("bdb393")).slab(front, 0.008)
	model.use(Surface.CLOTH, Color("8d2b32"))
	for side: float in [-1.0, 1.0]: # the bow tie
		model.ball(Vector3(0.03 * side, 1.468, -0.136), Vector3(0.03, 0.019, 0.013), 8)
		model.ball(Vector3(0.056 * side, 1.468, -0.134), Vector3(0.016, 0.03, 0.013), 8)
	model.ball(Vector3(0.0, 1.468, -0.145), Vector3(0.012, 0.015, 0.011), 7)
	model.use(Surface.POLISHED, Color("d8ad4c"))
	for i in 3:
		model.ball(Vector3(0.0, 1.4 - i * 0.06, -0.147 - 0.004 * mini(i, 1)), Vector3.ONE * 0.0085, 6)
	Coral.grow(model, Coral.Kind.STAR, Coral.on(Vector3(-0.105, 1.36, -0.13), Vector3(-0.25, 0.1, -1.0).normalized(), 0.4), 0.075, Coral.ORANGE) # in his buttonhole
	model.bone = -1


# --- What grows on them ---------------------------------------------------------------

static func _sprig(model: MeshMaker, joint: Joint, root: Vector3, tip: Vector3, thick: float, color: Color, count := 5) -> void:
	model.bone = joint
	Forged._coral(model, root, tip, thick, count, color)


static func _lump(model: MeshMaker, joint: Joint, kind: Coral.Kind, spot: Vector3, out: Vector3, size: float, color: Color) -> void:
	model.bone = joint
	Coral.grow(model, kind, Coral.on(spot, out, spot.x * 20.0), size, color)


static func _barnacles(model: MeshMaker, joint: Joint, middle: Vector3, size: Vector3, count: int, random: RandomNumberGenerator) -> void:
	model.bone = joint
	for i in count:
		var out := Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
		var spot := middle + out * size
		var big := random.randf_range(0.008, 0.017)
		model.use(Surface.HORN, Color("cfc8b4").darkened(random.randf() * 0.25))
		model.tube(PackedVector3Array([spot, spot + out * big * 0.9, spot + out * big * 1.3, spot + out * big * 0.7]), PackedFloat32Array([big, big * 0.72, big * 0.42, big * 0.2]), 7)


## The same for everybody: shoulders, ribs, arms and legs.
static func _reef(model: MeshMaker, rank: int, color: Color, other: Color, random: RandomNumberGenerator) -> void:
	var side := 1.0 if random.randf() < 0.5 else -1.0
	if rank == DROWNED or rank == STINGER:
		_sprig(model, Joint.CHEST, Vector3(0.15 * side, 1.44, 0.01), Vector3(0.27 * side, 1.64, 0.05), 0.017, color, 6)
		_sprig(model, Joint.CHEST, Vector3(0.11 * side, 1.45, 0.03), Vector3(0.14 * side, 1.62, 0.12), 0.013, color, 4)
	if rank == DROWNED:
		_lump(model, Joint.CHEST, Coral.Kind.BRAIN, Vector3(-0.055 * side, 1.25, -0.07), Vector3(-0.3 * side, 0.2, -1.0), 0.17, other)
		_lump(model, Joint.CHEST, Coral.Kind.TUBES, Vector3(0.03 * side, 1.36, 0.1), Vector3(0.1 * side, 0.6, 1.0), 0.2, other.lightened(0.1))
	_sprig(model, Joint.ARM_L + 1 if side > 0.0 else Joint.ARM_R + 1, Figure.SPOTS[Joint.ARM_L + 1 if side > 0.0 else Joint.ARM_R + 1] + Vector3(0.0, -0.06, 0.02), Figure.SPOTS[Joint.ARM_L + 1 if side > 0.0 else Joint.ARM_R + 1] + Vector3(0.0, -0.2, 0.06), 0.011, other, 5)
	_sprig(model, Joint.LEG_R, Figure.SPOTS[Joint.LEG_R] + Vector3(0.03, -0.24, 0.0), Figure.SPOTS[Joint.LEG_R] + Vector3(0.07, -0.06, 0.03), 0.012, color, 4)
	_barnacles(model, Joint.CHEST, Vector3(0.0, 1.33, 0.0), Vector3(0.13, 0.12, 0.1), 9, random)
	_barnacles(model, Joint.LEG_L + 1, Figure.SPOTS[Joint.LEG_L + 1] + Vector3(0.0, -0.12, 0.0), Vector3(0.022, 0.13, 0.022), 7, random)
	_barnacles(model, Joint.ARM_R, Figure.SPOTS[Joint.ARM_R] + Vector3(0.0, -0.12, 0.0), Vector3(0.018, 0.1, 0.018), 6, random)


static func _overgrown_skull(model: MeshMaker, color: Color, other: Color, random: RandomNumberGenerator) -> void:
	var top := SkeletonMaker.SKULL_MIDDLE + Vector3(0.0, 0.09, 0.0)
	match random.randi() % 3:
		0: # antlers
			for side: float in [-1.0, 1.0]:
				_sprig(model, Joint.HEAD, top + Vector3(0.05 * side, 0.0, 0.0), top + Vector3(0.17 * side, 0.2, 0.05), 0.0145, color, 6)
			_lump(model, Joint.HEAD, Coral.Kind.BRAIN, top + Vector3(0.0, 0.0, 0.05), Vector3(0.0, 1.0, 0.5), 0.13, other)
		1: # a fan, like a mohawk
			_lump(model, Joint.HEAD, Coral.Kind.BRAIN, top + Vector3(0.0, -0.012, 0.01), Vector3(0.0, 1.0, 0.1), 0.2, other)
			model.place = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
			_lump(model, Joint.HEAD, Coral.Kind.FAN, model.place.affine_inverse() * (top + Vector3(0.0, 0.02, 0.01)), Vector3.UP, 0.36, color)
			model.place = Transform3D.IDENTITY
		2: # half of its head has gone
			_lump(model, Joint.HEAD, Coral.Kind.BRAIN, top + Vector3(0.045, -0.02, 0.01), Vector3(0.6, 1.0, 0.1), 0.24, color)
			_lump(model, Joint.HEAD, Coral.Kind.TUBES, top + Vector3(-0.045, -0.005, 0.02), Vector3(-0.5, 1.0, 0.3), 0.24, other)
			_lump(model, Joint.HEAD, Coral.Kind.ANEMONE, top + Vector3(0.075, -0.05, -0.05), Vector3(0.9, 0.5, -0.6), 0.16, other.lightened(0.1))
	_barnacles(model, Joint.HEAD, SkeletonMaker.SKULL_MIDDLE + Vector3(0.0, 0.03, 0.0), Vector3(0.078, 0.09, 0.095), 8, random)


## Strands of kelp that hang off them.
static func _weeds(model: MeshMaker, rank: int, random: RandomNumberGenerator) -> void:
	var roots: Array = [[Joint.ARM_L, Vector3(-0.19, 1.44, 0.0)], [Joint.ARM_R, Vector3(0.19, 1.44, 0.0)], [Joint.CHEST, Vector3(0.05, 1.42, 0.1)], [Joint.CHEST, Vector3(-0.06, 1.42, 0.1)],
			[Joint.ARM_L + 1, Figure.SPOTS[Joint.ARM_L + 1]], [Joint.ARM_R + 1, Figure.SPOTS[Joint.ARM_R + 1]], [Joint.HIPS, Vector3(-0.12, 1.0, 0.07)], [Joint.HIPS, Vector3(0.12, 1.0, 0.07)]]
	for root: Array in roots:
		if rank == KNIGHT and random.randf() < 0.5:
			continue
		model.bone = root[0]
		var long := random.randf_range(0.2, 0.4)
		var turn := random.randf() * TAU
		var side := Vector3(cos(turn), 0.0, sin(turn))
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for i in 6:
			var down := i / 5.0
			var middle: Vector3 = root[1] + Vector3(0.015 * sin(down * 5.0 + turn), 0.02 - down * long, 0.012 * cos(down * 4.0))
			var wide := 0.017 * sin(PI * clampf(down * 0.85 + 0.15, 0.0, 1.0)) + 0.002
			left.append(middle - side * wide)
			right.append(middle + side * wide)
		var color := KELP[random.randi() % KELP.size()].lightened(random.randf() * 0.15)
		model.use(Surface.LEATHER, color).deck(left, right)
		model.deck(right, left)


# --- What they wear -------------------------------------------------------------------

## Cloth round their hips that's torn along its edge. `trim` goes on the belt, if it's a colour you can see.
static func _kilt(model: MeshMaker, look: Outfit, cloth: Color, trim: Color) -> void:
	model.grain = BodyMaker.CLOTH_GRAIN
	model.bones_by = BodyMaker.pull_skirt
	var rows: Array[PackedVector3Array] = []
	for i in 7:
		var down := i / 6.0
		var row := BodyMaker.around(look, lerpf(1.03, 0.9, minf(down * 2.0, 1.0)), 0.004, 24, 0.03 + down * 0.05)
		for j in row.size():
			row[j].y = lerpf(1.03, 0.56, down) + (0.07 * sin(j * 1.9) + 0.045 * sin(j * 4.7 + 1.0)) * smoothstep(0.55, 1.0, down)
			row[j].x *= 1.0 + 0.24 * down
			row[j].z *= 1.0 + 0.3 * down
		row[-1] = row[0]
		rows.append(row)
	model.use(Surface.CLOTH, cloth).slab(rows, 0.009)
	model.bones_by = BodyMaker.pull_torso
	var belt: Array[PackedVector3Array] = []
	for at: Vector2 in [Vector2(1.035, 0.004), Vector2(1.032, 0.018), Vector2(0.98, 0.018), Vector2(0.977, 0.004)]:
		belt.append(BodyMaker.around(look, at.x, at.y, 18))
	model.use(Surface.LEATHER, BodyMaker.LEATHER.darkened(0.2)).shell(belt)
	model.grain = 1.0
	model.bones_by = Callable()
	model.bone = Joint.HIPS
	if trim.a > 0.0:
		var before := model.place
		model.place = before * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.965, -0.145))
		PalaceProps.shell(model, 0.1, trim)
		model.place = before


## A giant scallop over the ribs, and one on each shoulder.
static func _shell_plate(model: MeshMaker, color: Color, is_king: bool) -> void:
	model.bones_by = Callable()
	model.bone = Joint.CHEST
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.05), Vector3(0.0, 1.13, -0.118))
	PalaceProps.shell(model, 0.35, color, -0.19)
	model.place = before * Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, 1.13, 0.098))
	PalaceProps.shell(model, 0.35, color.darkened(0.15), -0.17)
	for side: float in [-1.0, 1.0]:
		model.bone = Joint.ARM_R if side > 0.0 else Joint.ARM_L
		for i in (3 if is_king else 2): # one over the other
			model.place = before * Transform3D(Basis(Vector3.UP, side * PI * 0.5) * Basis(Vector3.RIGHT, 0.75 + i * 0.28), Vector3(side * (0.145 + i * 0.022), 1.5 - i * 0.048, 0.0)) * Transform3D(Basis(Vector3.BACK, PI), Vector3(0.0, 0.05, 0.0))
			PalaceProps.shell(model, 0.2 - i * 0.02, color.lightened(0.06 * i), 0.3)
		if is_king:
			model.place = before
			_sprig(model, model.bone, Vector3(side * 0.2, 1.5, 0.02), Vector3(side * 0.36, 1.7, 0.06), 0.019, Coral.RED, 7)
	model.place = before


## Bronze gone green, with a fan of coral for its plume.
static func _helmet(model: MeshMaker, plume: Color) -> void:
	model.bone = Joint.HEAD
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.RIGHT, 0.06), SkeletonMaker.SKULL_MIDDLE + Vector3(0.0, 0.012, 0.006))
	var rows: Array[PackedVector3Array] = []
	for i in 10:
		var down := i / 9.0
		var angle := down * PI * 0.5
		var row := PackedVector3Array()
		for j in 25:
			var turn := TAU * (j % 24) / 24.0
			var flare := 1.0 + 0.34 * smoothstep(0.84, 1.0, down) * (1.0 + 0.5 * absf(cos(turn))) # the brim's longest in front and behind
			var reach := sin(angle) * flare
			row.append(Vector3(sin(turn) * 0.094 * reach, cos(angle) * 0.128 - 0.012 * smoothstep(0.84, 1.0, down) + 0.022 * smoothstep(0.84, 1.0, down) * absf(cos(turn)), cos(turn) * 0.112 * reach))
		rows.append(row)
	model.use(Surface.POLISHED, BRONZE).slab(rows, 0.005)
	for side: float in [-1.0, 1.0]: # cheek guards
		var cheek: Array[PackedVector3Array] = []
		for i in 5:
			var down := i / 4.0
			cheek.append(PackedVector3Array([Vector3(side * 0.096, -0.005 - down * 0.105, 0.03 - down * 0.012), Vector3(side * 0.099, -0.005 - down * 0.108, -0.012 - down * 0.012), Vector3(side * 0.088, -0.005 - down * 0.095, -0.05 + down * 0.012)]))
		if side < 0.0:
			for row in cheek:
				row.reverse()
		model.slab(cheek, 0.005)
	model.use(Surface.POLISHED, GILT)
	model.tube(PackedVector3Array([Vector3(0.0, 0.05, -0.108), Vector3(0.0, 0.125, -0.05), Vector3(0.0, 0.142, 0.01), Vector3(0.0, 0.11, 0.075), Vector3(0.0, 0.03, 0.115)]), PackedFloat32Array([0.007, 0.0085, 0.009, 0.0085, 0.006]), 7)
	model.place = model.place * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 0.125, 0.012))
	Coral.grow(model, Coral.Kind.FAN, Transform3D.IDENTITY, 0.33, plume)
	model.place = before


## A jellyfish on its head, one more where its heart was, and arms that trail down its back.
static func _jelly(model: MeshMaker) -> void:
	model.bone = Joint.HEAD
	var middle := SkeletonMaker.SKULL_MIDDLE + Vector3(0.0, 0.05, 0.01)
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var down := i / 8.0
		var angle := down * 1.72
		var row := PackedVector3Array()
		for j in 25:
			var turn := TAU * (j % 24) / 24.0
			var wave := 1.0 + 0.07 * cos(turn * 8.0) * pow(down, 3.0)
			row.append(middle + Vector3(sin(turn) * sin(angle) * 0.17 * wave, cos(angle) * 0.135, cos(turn) * sin(angle) * 0.17 * wave))
		rows.append(row)
	model.glow = 0.34
	model.use(Surface.GEM, STING).slab(rows, 0.006)
	model.glow = 0.75
	model.use(Surface.PLAIN, Color("ffd2ff"))
	for i in 8: # lights round its rim
		var turn := TAU * (i + 0.5) / 8.0
		model.ball(middle + Vector3(sin(turn) * 0.168, 0.006, cos(turn) * 0.168), Vector3.ONE * 0.017, 5)
	model.glow = 0.3
	model.use(Surface.GEM, STING.darkened(0.15))
	for i in 11: # not in front of its face
		var turn := lerpf(-2.1, 2.1, i / 10.0)
		var out := Vector3(sin(turn), 0.0, cos(turn))
		var long := 0.3 + 0.16 * sin(i * 2.7)
		model.bone = Joint.HEAD if i % 2 else Joint.CHEST
		model.tube(PackedVector3Array([middle + out * 0.155, middle + out * 0.17 + Vector3.DOWN * long * 0.35, middle + out * 0.15 + Vector3(0.015 * sin(i), -long * 0.7, 0.0), middle + out * 0.17 + Vector3.DOWN * long]), PackedFloat32Array([0.0085, 0.007, 0.0055, 0.002]), 6)
	model.glow = 0.8
	model.bone = Joint.CHEST
	model.use(Surface.PLAIN, STING).ball(Vector3(0.0, 1.3, -0.01), Vector3(0.13, 0.15, 0.1), 10, 0.15)
	model.glow = 0.0


## Coral grew into it before anyone could take it off him.
static func _crown(model: MeshMaker) -> void:
	model.bone = Joint.HEAD
	var middle := SkeletonMaker.SKULL_MIDDLE + Vector3(0.0, 0.066, 0.004)
	model.use(Surface.POLISHED, Color("c9a24a"))
	model.lathe(middle, PackedVector2Array([Vector2(0.101, 0.0), Vector2(0.108, 0.0), Vector2(0.11, 0.034), Vector2(0.103, 0.034), Vector2(0.101, 0.0)]), 26)
	for i in 9:
		var turn := TAU * i / 9.0
		var out := Vector3(sin(turn), 0.0, -cos(turn))
		var high := 0.2 if i == 0 else 0.13 + 0.04 * (i % 2)
		_sprig(model, Joint.HEAD, middle + out * 0.105 + Vector3.UP * 0.02, middle + out * (0.125 + 0.03 * (i % 2)) + Vector3.UP * high, 0.0125, Coral.RED, 4)
		model.glow = 0.2
		model.use(Surface.GEM, PalaceProps.PEARL).ball(middle + Vector3(sin(turn + 0.35), 0.0, -cos(turn + 0.35)) * 0.11 + Vector3.UP * 0.017, Vector3.ONE * 0.021, 8)
		model.glow = 0.0
	# A beard of anemones and weed.
	model.bone = Joint.JAW
	var chin := SkeletonMaker.SKULL_MIDDLE + Vector3(0.0, -0.105, -0.07)
	for i in 9:
		var across := (i - 4) / 4.0
		var root := chin + Vector3(across * 0.055, 0.02 * absf(across), 0.035 * absf(across))
		var long := 0.24 - 0.1 * absf(across) + 0.03 * (i % 2)
		model.use(Surface.LEATHER, KELP[i % 3].lightened(0.1))
		model.tube(PackedVector3Array([root, root + Vector3(across * 0.02, -long * 0.4, -0.022), root + Vector3(across * 0.012, -long * 0.75, -0.008), root + Vector3(across * 0.028, -long, -0.02)]), PackedFloat32Array([0.0115, 0.0105, 0.0075, 0.002]), 6)
