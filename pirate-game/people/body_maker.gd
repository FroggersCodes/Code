@tool
class_name BodyMaker
## Draws living people and their clothes around the joints in Figure. Everything is drawn where
## it is when they stand up straight, and each part says which joints move it.

const Joint := Figure.Joint
const LEATHER := Color("3f2d20")
const CLOTH_GRAIN := 0.55
const HEAD_SIZE := 0.24
const HEAD_MIDDLE := Vector3(0.0, 1.645, 0.0)

## The shape of a body: how high up, half its width, half its depth and how far back.
const TORSO: Array[Vector4] = [
	Vector4(1.505, 0.058, 0.06, 0.008), Vector4(1.487, 0.088, 0.072, 0.008), Vector4(1.462, 0.142, 0.085, 0.006), Vector4(1.425, 0.178, 0.1, 0.002),
	Vector4(1.365, 0.186, 0.114, -0.006), Vector4(1.29, 0.179, 0.12, -0.01), Vector4(1.2, 0.164, 0.113, -0.006), Vector4(1.11, 0.153, 0.105, 0.0),
	Vector4(1.04, 0.153, 0.103, 0.0), Vector4(0.97, 0.163, 0.112, 0.004), Vector4(0.9, 0.167, 0.118, 0.008), Vector4(0.84, 0.15, 0.104, 0.006), Vector4(0.8, 0.085, 0.07, 0.004),
]


static func draw(model: MeshMaker, look: Outfit, holding := Outfit.Item.NONE) -> void:
	model.grain = CLOTH_GRAIN
	_draw_shirt(model, look)
	_draw_legs(model, look)
	for side: float in [-1.0, 1.0]:
		_draw_arm(model, look, side, holding != Outfit.Item.NONE and side > 0.0)
	_draw_waist(model, look)
	match look.over:
		Outfit.Over.VEST: _draw_vest(model, look)
		Outfit.Over.COAT: draw_coat(model, look.over_color, look)
		Outfit.Over.APRON: _draw_apron(model, look)
		Outfit.Over.ROBE: _draw_robe(model, look)
	if look.neckerchief.a > 0.0:
		_draw_neckerchief(model, look.neckerchief)

	model.bones_by = Callable()
	model.bone = Joint.HEAD
	model.grain = CLOTH_GRAIN / HEAD_SIZE
	model.place = Transform3D(Basis.from_scale(Vector3.ONE * HEAD_SIZE), HEAD_MIDDLE)
	HeadMaker.draw(model, look)
	model.place = Transform3D.IDENTITY
	model.grain = 1.0
	hold(model, holding)


## Puts something in the right hand.
static func hold(model: MeshMaker, item: Outfit.Item) -> void:
	if item == Outfit.Item.NONE:
		return
	model.bones_by = Callable()
	model.bone = Joint.HAND_R
	model.place = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Figure.SPOTS[Joint.HAND_R] + Figure.GRIP)
	ItemMaker.draw(model, item)
	model.place = Transform3D.IDENTITY


# --- Which joints move what -----------------------------------------------------------

static func pull_torso(point: Vector3) -> Vector3:
	if point.y > 1.0:
		return Vector3(Joint.HIPS, Joint.CHEST, smoothstep(1.0, 1.18, point.y))
	var leg := Joint.LEG_R if point.x > 0.0 else Joint.LEG_L
	return Vector3(Joint.HIPS, leg, smoothstep(0.95, 0.78, point.y) * 0.6 * smoothstep(0.0, 0.05, absf(point.x)))


## Skirts and coat tails follow the legs.
static func pull_skirt(point: Vector3) -> Vector3:
	if point.y > 1.0:
		return Vector3(Joint.HIPS, Joint.CHEST, smoothstep(1.0, 1.18, point.y))
	var leg := Joint.LEG_R if point.x > 0.0 else Joint.LEG_L
	return Vector3(Joint.HIPS, leg, smoothstep(0.98, 0.6, point.y) * smoothstep(0.0, 0.13, absf(point.x)) * 0.85)


static func pull_leg(point: Vector3) -> Vector3:
	var leg := Joint.LEG_R if point.x > 0.0 else Joint.LEG_L
	if point.y > 0.7:
		return Vector3(Joint.HIPS, leg, smoothstep(0.96, 0.84, point.y))
	if point.y > 0.25:
		return Vector3(leg, leg + 1, smoothstep(0.565, 0.435, point.y))
	return Vector3(leg + 1, leg + 2, smoothstep(0.13, 0.07, point.y))


static func pull_arm(point: Vector3) -> Vector3:
	var arm := Joint.ARM_R if point.x > 0.0 else Joint.ARM_L
	if point.y > 1.3:
		return Vector3(Joint.CHEST, arm, smoothstep(1.46, 1.4, point.y))
	if point.y > 1.0:
		return Vector3(arm, arm + 1, smoothstep(1.2, 1.08, point.y))
	return Vector3(arm + 1, arm + 2, smoothstep(0.905, 0.87, point.y))


# --- Shapes ---------------------------------------------------------------------------

## Points round a body or a limb, starting at the back. `square` is 2 for an oval, and more for
## something boxier. `folds` makes cloth wavy.
static func ring(middle: Vector3, half: Vector2, sides := 16, square := 2.0, folds := 0.0, from := 0.0, to := TAU) -> PackedVector3Array:
	var points := PackedVector3Array()
	for j in sides + 1:
		var turn := lerpf(from, to, float(j) / sides)
		if j == sides and to - from > TAU - 0.001:
			points.append(points[0])
			break
		var out := Vector2(sin(turn), cos(turn))
		if square != 2.0:
			out = Vector2(signf(out.x) * pow(absf(out.x), 2.0 / square), signf(out.y) * pow(absf(out.y), 2.0 / square))
		var wave := 1.0 + folds * (sin(turn * 7.0 + middle.y * 3.0) * 0.6 + sin(turn * 11.0 - middle.y * 5.0) * 0.4)
		points.append(middle + Vector3(out.x * half.x * wave, 0.0, out.y * half.y * wave))
	return points


## The body at some height: a ring that's `extra` metres bigger all round.
static func around(look: Outfit, y: float, extra := 0.0, sides := 18, folds := 0.0, from := 0.0, to := TAU) -> PackedVector3Array:
	var i := 0
	while i < TORSO.size() - 2 and TORSO[i + 1].x > y:
		i += 1
	var at := TORSO[i].lerp(TORSO[i + 1], clampf((TORSO[i].x - y) / (TORSO[i].x - TORSO[i + 1].x), 0.0, 1.0))
	var belly := smoothstep(1.36, 1.12, y) * smoothstep(0.84, 1.0, y)
	var half := Vector2(at.y * lerpf(1.0, look.stout, 0.45 + 0.55 * belly), at.z * lerpf(1.0, look.stout, 0.4 + 1.1 * belly))
	if look.face == Outfit.Face.FINE:
		half.x *= lerpf(0.94, 1.0, smoothstep(1.3, 0.95, y)) - 0.11 * exp(-pow((y - 1.09) / 0.09, 2.0))
	var middle := Vector3(0.0, y, at.w - maxf(look.stout - 1.0, 0.0) * belly * 0.13)
	return ring(middle, half + Vector2.ONE * extra, sides, 2.3, folds, from, to)


## Rows of rings down a limb. Each is how high up, half its width, half its depth and how far
## back.
static func _limb(side: float, top_x: float, low_x: float, rings: Array[Vector4], sides: int, folds := 0.0) -> Array[PackedVector3Array]:
	var rows: Array[PackedVector3Array] = []
	for at in rings:
		var down := clampf((rings[0].x - at.x) / maxf(rings[0].x - rings[-1].x, 0.001) * 2.0, 0.0, 1.0)
		rows.append(ring(Vector3(side * lerpf(top_x, low_x, down), at.x, at.w), Vector2(at.y, at.z), sides, 2.0, folds))
	return rows


# --- Clothes --------------------------------------------------------------------------

static func _draw_shirt(model: MeshMaker, look: Outfit) -> void:
	model.bones_by = pull_torso
	model.use(Surface.CLOTH if look.has_shirt else Surface.SKIN, look.shirt if look.has_shirt else look.skin)
	var rows: Array[PackedVector3Array] = []
	for y: float in [1.505, 1.487, 1.462, 1.43, 1.38, 1.32, 1.25, 1.18, 1.11, 1.05, 0.99, 0.95]:
		rows.append(around(look, y, 0.0, 18, 0.018 * smoothstep(1.4, 1.1, y) if look.has_shirt else 0.0))
	model.shell(rows)
	if look.has_shirt:
		rows.clear() # the collar folds over, with a point on each side
		for at: Vector4 in [Vector4(1.5, 0.062, 0.066, 0.0), Vector4(1.538, 0.063, 0.068, 0.0), Vector4(1.543, 0.069, 0.073, 0.0), Vector4(1.523, 0.084, 0.085, 0.012), Vector4(1.5, 0.099, 0.093, 0.034)]:
			var row := ring(Vector3(0.0, at.x, 0.012), Vector2(at.y, at.z), 20, 2.0, 0.0, -PI + 0.24, PI - 0.24)
			for j in row.size():
				row[j].y -= 0.012 + at.w * pow(absf(j - 10.0) / 10.0, 3.0)
			rows.append(row)
		model.slab(rows, 0.005)
		if look.over not in [Outfit.Over.APRON, Outfit.Over.ROBE]:
			rows.clear() # the strip with the buttons
			for y: float in [1.45, 1.38, 1.29, 1.2, 1.1, 1.02]:
				rows.append(around(look, y, 0.004, 2, 0.0, PI - 0.1, PI + 0.1))
			model.use(Surface.CLOTH, look.shirt.darkened(0.06)).sheet(rows)
			model.use(Surface.WOOD, LEATHER)
			for y: float in [1.37, 1.28, 1.19, 1.1]:
				var front := around(look, y, 0.007, 2, 0.0, PI - 0.1, PI + 0.1)[1]
				model.ball(front, Vector3(0.014, 0.014, 0.008), 7)
	model.bones_by = func(point: Vector3) -> Vector3: return Vector3(Joint.CHEST, Joint.HEAD, smoothstep(1.49, 1.57, point.y))
	rows.clear()
	for at: Vector4 in [Vector4(1.595, 0.049, 0.055, 0.02), Vector4(1.55, 0.05, 0.056, 0.016), Vector4(1.51, 0.055, 0.06, 0.012), Vector4(1.475, 0.085, 0.074, 0.008)]:
		rows.append(ring(Vector3(0.0, at.x, at.w), Vector2(at.y, at.z), 14))
	model.use(Surface.SKIN, look.skin).shell(rows)


static func _draw_legs(model: MeshMaker, look: Outfit) -> void:
	if look.legs == Outfit.Legs.SKIRT:
		model.bones_by = pull_skirt
		model.use(Surface.CLOTH, look.legs_color)
		var rows: Array[PackedVector3Array] = []
		for i in 11:
			var down := i / 10.0
			var y := lerpf(1.045, 0.115, down)
			rows.append(ring(Vector3(0.0, y, 0.006), _skirt(look, y), 30, 2.1, 0.075 * smoothstep(0.0, 0.5, down)))
		model.shell(rows)
		rows.reverse() # the inside
		model.light = 0.35
		model.shell(rows.slice(0, 3))
		model.light = 1.0
	else:
		model.bones_by = pull_torso
		model.use(Surface.CLOTH, look.legs_color)
		var rows: Array[PackedVector3Array] = []
		for y: float in [1.035, 1.0, 0.95, 0.9, 0.86, 0.83, 0.8]:
			rows.append(around(look, y, 0.004 if y > 0.82 else 0.0, 18))
		model.shell(rows)
	for side: float in [-1.0, 1.0]:
		var wide := lerpf(1.0, look.stout, 0.6)
		model.bones_by = pull_leg
		var cloth: Array[Vector4] = [Vector4(0.95, 0.075 * wide, 0.1, 0.004), Vector4(0.88, 0.089 * wide, 0.106, 0.004), Vector4(0.8, 0.086 * wide, 0.1, 0.002), Vector4(0.7, 0.078, 0.088, 0.0),
				Vector4(0.6, 0.07, 0.077, -0.002), Vector4(0.545, 0.066, 0.073, -0.004), Vector4(0.5, 0.065, 0.072, -0.004), Vector4(0.455, 0.066, 0.073, 0.0)]
		var to_ankle := look.legs == Outfit.Legs.TROUSERS and look.feet != Outfit.Feet.BOOTS
		if to_ankle:
			cloth.append_array([Vector4(0.38, 0.066, 0.074, 0.004), Vector4(0.28, 0.063, 0.071, 0.008), Vector4(0.18, 0.06, 0.068, 0.008), Vector4(0.115, 0.06, 0.069, 0.008), Vector4(0.112, 0.045, 0.05, 0.008)])
		else:
			cloth.append_array([Vector4(0.415, 0.068, 0.075, 0.002), Vector4(0.385, 0.062, 0.068, 0.004), Vector4(0.375, 0.05, 0.055, 0.004)])
		if look.legs != Outfit.Legs.SKIRT:
			var rows := _limb(side, 0.09, 0.095, cloth, 14, 0.02)
			if look.legs == Outfit.Legs.TORN: # rags at the knee
				for i in [rows.size() - 2, rows.size() - 1]:
					for j in rows[i].size():
						rows[i][j].y += 0.035 * sin(j * 2.6 + side) - 0.02
			model.use(Surface.CLOTH, look.legs_color).shell(rows)
		if look.feet == Outfit.Feet.BOOTS:
			model.use(Surface.LEATHER, LEATHER).shell(_limb(side, 0.095, 0.095, [Vector4(0.44, 0.066, 0.072, 0.002), Vector4(0.455, 0.075, 0.083, 0.002), Vector4(0.445, 0.081, 0.089, 0.002), Vector4(0.385, 0.079, 0.087, 0.002),
					Vector4(0.38, 0.067, 0.075, 0.003), Vector4(0.3, 0.062, 0.071, 0.008), Vector4(0.2, 0.054, 0.062, 0.01), Vector4(0.13, 0.049, 0.057, 0.008), Vector4(0.07, 0.047, 0.057, 0.004)], 14, 0.012))
		elif not to_ankle:
			var calf := look.skin if look.feet == Outfit.Feet.BARE or look.legs == Outfit.Legs.TORN else Outfit.LINEN.darkened(0.06)
			model.use(Surface.SKIN if calf == look.skin else Surface.CLOTH, calf)
			model.shell(_limb(side, 0.095, 0.095, [Vector4(0.52, 0.05, 0.054, -0.004), Vector4(0.45, 0.05, 0.054, 0.0), Vector4(0.36, 0.05, 0.059, 0.01), Vector4(0.28, 0.046, 0.055, 0.012), Vector4(0.18, 0.036, 0.042, 0.01), Vector4(0.11, 0.032, 0.039, 0.01), Vector4(0.06, 0.034, 0.042, 0.008)], 12))
		_draw_foot(model, look, side)


## How wide and deep a skirt is at some height.
static func _skirt(look: Outfit, y: float) -> Vector2:
	var down := (1.045 - y) / 0.93
	return Vector2(lerpf(0.158, 0.29, pow(down, 0.75)), lerpf(0.11, 0.27, pow(down, 0.8))) * lerpf(look.stout, 1.0, down)


static func _draw_foot(model: MeshMaker, look: Outfit, side: float) -> void:
	model.bones_by = Callable()
	model.bone = Joint.FOOT_R if side > 0.0 else Joint.FOOT_L
	var is_bare := look.feet == Outfit.Feet.BARE
	var size := 0.88 if is_bare else 1.0
	model.use(Surface.SKIN if is_bare else Surface.LEATHER, look.skin if is_bare else LEATHER)
	var rows: Array[PackedVector3Array] = []
	var sole: Array[PackedVector3Array] = []
	for at: Vector3 in [Vector3(-0.176, 0.004, 0.02), Vector3(-0.17, 0.026, 0.034), Vector3(-0.145, 0.04, 0.047), Vector3(-0.1, 0.047, 0.06), Vector3(-0.05, 0.043, 0.08), Vector3(-0.005, 0.039, 0.1), Vector3(0.04, 0.038, 0.105), Vector3(0.068, 0.034, 0.085), Vector3(0.082, 0.02, 0.05), Vector3(0.086, 0.004, 0.03)]:
		var row := PackedVector3Array()
		var flat := PackedVector3Array()
		var middle := side * (0.095 + maxf(-at.x, 0.0) * 0.14)
		for j in 13:
			var turn := TAU * (j % 12) / 12.0
			row.append(Vector3(middle + sin(turn) * at.y * size, maxf(at.z * (0.5 + 0.5 * cos(turn)), 0.012 if not is_bare else 0.004), at.x * size))
			flat.append(Vector3(middle + sin(turn) * (at.y + 0.004), clampf(0.012 + 0.03 * cos(turn), 0.0, 0.018), at.x * 1.02))
		rows.append(row)
		sole.append(flat)
	model.shell(rows)
	if is_bare:
		for i in 5:
			var toe := Vector3(side * (0.077 + i * 0.0165), 0.013, -0.15 + 0.0045 * i * i * 0.55)
			model.ball(toe, Vector3(0.019, 0.02, 0.034) * (1.25 if i == 0 else 1.0), 7)
		return
	model.use(Surface.LEATHER, LEATHER.darkened(0.45)).shell(sole)
	if look.feet == Outfit.Feet.SHOES:
		model.use(Surface.POLISHED, Color("a9852f")).box(Vector3(side * 0.103, 0.083, -0.062), Vector3(0.04, 0.012, 0.034), 0.003)


static func _draw_arm(model: MeshMaker, look: Outfit, side: float, is_gripping: bool) -> void:
	model.bones_by = pull_arm
	var sleeve := look.over_color if look.over in [Outfit.Over.COAT, Outfit.Over.ROBE] else look.shirt
	var bulk := 0.008 if look.over == Outfit.Over.COAT else 0.0
	if look.has_shirt:
		var rings: Array[Vector4] = [Vector4(1.462, 0.014, 0.03, 0.006), Vector4(1.454, 0.034, 0.05, 0.007), Vector4(1.438, 0.05, 0.063, 0.008), Vector4(1.41, 0.06, 0.07, 0.009), Vector4(1.365, 0.064, 0.072, 0.01), Vector4(1.3, 0.061, 0.067, 0.011), Vector4(1.23, 0.058, 0.063, 0.013), Vector4(1.18, 0.057, 0.062, 0.014)]
		if look.over == Outfit.Over.ROBE: # wide sleeves
			rings.append_array([Vector4(1.14, 0.064, 0.07, 0.014), Vector4(1.06, 0.076, 0.088, 0.013), Vector4(0.97, 0.088, 0.108, 0.012), Vector4(0.9, 0.095, 0.122, 0.01), Vector4(0.895, 0.085, 0.11, 0.01), Vector4(1.0, 0.05, 0.06, 0.01)])
		elif look.rolled_sleeves and look.over != Outfit.Over.COAT:
			rings.append_array([Vector4(1.168, 0.066, 0.071, 0.014), Vector4(1.128, 0.066, 0.071, 0.014), Vector4(1.124, 0.05, 0.054, 0.014)])
		else:
			rings.append_array([Vector4(1.14, 0.059, 0.064, 0.014), Vector4(1.1, 0.058, 0.063, 0.014), Vector4(1.03, 0.057, 0.061, 0.01), Vector4(0.96, 0.055, 0.058, 0.006), Vector4(0.922, 0.05, 0.053, 0.003), Vector4(0.916, 0.036, 0.042, 0.002), Vector4(0.888, 0.036, 0.042, 0.0), Vector4(0.886, 0.026, 0.03, 0.0)])
		for i in rings.size():
			rings[i] += Vector4(0.0, bulk, bulk, 0.0)
		model.use(Surface.CLOTH, sleeve).shell(_limb(side, 0.148, 0.196, rings, 14, 0.022))
		if look.over == Outfit.Over.COAT:
			model.use(Surface.CLOTH, look.over_color.lightened(0.12)).shell(_limb(side, 0.197, 0.199, [Vector4(1.0, 0.06, 0.064, 0.008), Vector4(1.0, 0.076, 0.081, 0.008), Vector4(0.91, 0.08, 0.086, 0.004), Vector4(0.905, 0.05, 0.055, 0.004)], 12))
	var arm: Array[Vector4] = [Vector4(1.19, 0.046, 0.049, 0.014), Vector4(1.14, 0.043, 0.048, 0.015), Vector4(1.08, 0.044, 0.048, 0.012), Vector4(1.0, 0.038, 0.042, 0.007), Vector4(0.93, 0.028, 0.034, 0.002), Vector4(0.875, 0.024, 0.031, 0.0)]
	if not look.has_shirt:
		var bare: Array[Vector4] = [Vector4(1.458, 0.014, 0.03, 0.006), Vector4(1.45, 0.034, 0.048, 0.007), Vector4(1.432, 0.048, 0.06, 0.008), Vector4(1.4, 0.056, 0.064, 0.009), Vector4(1.35, 0.056, 0.061, 0.01), Vector4(1.29, 0.05, 0.056, 0.011), Vector4(1.23, 0.045, 0.05, 0.013)]
		bare.append_array(arm)
		arm = bare
	model.use(Surface.SKIN, look.skin).shell(_limb(side, 0.15 if not look.has_shirt else 0.195, 0.199, arm, 12))
	model.bones_by = Callable()
	model.bone = Joint.HAND_R if side > 0.0 else Joint.HAND_L
	model.place = Transform3D(Basis.IDENTITY, Figure.SPOTS[model.bone])
	draw_hand(model, look.skin, side, is_gripping)
	model.place = Transform3D.IDENTITY


## A hand that hangs down from the wrist. The palm faces inwards. Hands you see close up need
## fingers with more `sides`.
static func draw_hand(model: MeshMaker, color: Color, side: float, is_gripping: bool, sides := 7) -> void:
	model.use(Surface.SKIN, color)
	var palm: Array[PackedVector3Array] = []
	for at: Vector4 in [Vector4(0.012, 0.022, 0.029, 0.0), Vector4(-0.015, 0.019, 0.032, 0.0), Vector4(-0.04, 0.0185, 0.04, -0.002), Vector4(-0.07, 0.018, 0.043, 0.0), Vector4(-0.092, 0.0155, 0.042, 0.001), Vector4(-0.1, 0.009, 0.036, 0.002)]:
		palm.append(ring(Vector3(0.0, at.x, at.w), Vector2(at.y, at.z), sides + 3, 2.4))
	model.shell(palm)
	var inwards := Vector3(-side, 0.0, 0.0)
	model.ball(inwards * 0.009 + Vector3(0.0, -0.046, -0.024), Vector3(0.036, 0.074, 0.04), sides + 3) # the thick part under the thumb
	for i in 4:
		var knuckle := Vector3(0.0, -0.092, -0.031 + i * 0.0205)
		var long: float = [0.92, 1.0, 0.95, 0.76][i]
		var path := PackedVector3Array([knuckle + Vector3(0, 0.012, 0), knuckle + inwards * 0.004 + Vector3(0.0, -0.034, 0.0) * long, knuckle + inwards * 0.014 + Vector3(0.0, -0.062, 0.0) * long, knuckle + inwards * 0.026 + Vector3(0.0, -0.08, 0.0) * long])
		if is_gripping:
			path = PackedVector3Array([knuckle + Vector3(0, 0.012, 0), knuckle + inwards * 0.012 + Vector3(0.0, -0.02, 0.0), knuckle + inwards * 0.043 + Vector3(0.0, -0.016, 0.0), knuckle + inwards * 0.052 + Vector3(0.0, 0.012, 0.0), knuckle + inwards * 0.034 + Vector3(0.0, 0.024, 0.0)])
		var radii := PackedFloat32Array([0.0108, 0.0102, 0.0095, 0.0062]) if not is_gripping else PackedFloat32Array([0.011, 0.011, 0.0105, 0.0095, 0.007])
		model.tube(path, radii, sides)
		if sides > 7:
			model.ball(knuckle - inwards * 0.003 + Vector3(0.0, -0.002, 0.0), Vector3(0.025, 0.027, 0.0225), sides)
	var thumb := PackedVector3Array([Vector3(0.0, -0.022, -0.026), inwards * 0.006 + Vector3(0.0, -0.05, -0.053), inwards * 0.013 + Vector3(0.0, -0.079, -0.062), inwards * 0.018 + Vector3(0.0, -0.1, -0.06)])
	if is_gripping:
		thumb = PackedVector3Array([Vector3(0.0, -0.022, -0.026), inwards * 0.018 + Vector3(0.0, -0.045, -0.046), inwards * 0.044 + Vector3(0.0, -0.064, -0.045), inwards * 0.056 + Vector3(0.0, -0.088, -0.034)])
	model.tube(thumb, PackedFloat32Array([0.015, 0.0145, 0.0115, 0.0075]), sides)
	model.ball(thumb[0], Vector3(0.031, 0.034, 0.031), sides)
	if sides > 7: # you only see its nail up close
		var way := (thumb[3] - thumb[2]).normalized()
		var out := (inwards * 0.4 + Vector3(0.0, 0.0, -1.0)).slide(way).normalized()
		model.use(Surface.SKIN, color.lerp(Color("f0d5c4"), 0.6)).ball(thumb[3] - way * 0.004 + out * 0.0055, Vector3(0.011, 0.016, 0.009), 10)


static func _draw_waist(model: MeshMaker, look: Outfit) -> void:
	model.bones_by = pull_torso
	if look.over in [Outfit.Over.ROBE, Outfit.Over.APRON]:
		return # hidden
	if look.sash.a > 0.0:
		var folds: Array[PackedVector3Array] = []
		for at: Vector2 in [Vector2(1.075, 0.006), Vector2(1.065, 0.016), Vector2(1.03, 0.019), Vector2(0.995, 0.017), Vector2(0.98, 0.006)]:
			folds.append(around(look, at.x, at.y, 18, 0.02))
		model.use(Surface.CLOTH, look.sash).shell(folds)
		var knot := around(look, 1.02, 0.022, 16)[6]
		model.ball(knot, Vector3(0.055, 0.05, 0.04), 9)
		for end: float in [0.0, 0.03]:
			var tail: Array[PackedVector3Array] = []
			for i in 5:
				var down := i / 4.0
				var middle := knot + Vector3(0.012 + end * 0.6, -down * (0.3 + end), -0.012 + 0.03 * sin(down * 3.0) + end)
				tail.append(PackedVector3Array([middle + Vector3(-0.02 - 0.014 * down, 0.0, 0.0), middle + Vector3(0.022 + 0.014 * down, 0.0, 0.01)]))
			model.slab(tail, 0.008)
		return
	var rows: Array[PackedVector3Array] = []
	for at: Vector2 in [Vector2(1.028, 0.004), Vector2(1.026, 0.013), Vector2(0.984, 0.013), Vector2(0.982, 0.004)]:
		rows.append(around(look, at.x, at.y, 18))
	model.use(Surface.LEATHER, LEATHER).shell(rows)
	var front := around(look, 1.005, 0.014, 2, 0.0, PI - 0.1, PI + 0.1)[1]
	model.use(Surface.POLISHED, Color("b9903a"))
	for x: float in [-0.024, 0.024]:
		model.box(front + Vector3(x, 0.0, 0.0), Vector3(0.008, 0.05, 0.012), 0.002)
	for y: float in [-0.023, 0.023]:
		model.box(front + Vector3(0.0, y, 0.0), Vector3(0.055, 0.008, 0.012), 0.002)


static func _draw_vest(model: MeshMaker, look: Outfit) -> void:
	model.bones_by = pull_torso
	var rows: Array[PackedVector3Array] = []
	for at: Vector2 in [Vector2(1.499, 0.95), Vector2(1.484, 0.86), Vector2(1.462, 0.74), Vector2(1.43, 0.64), Vector2(1.37, 0.52), Vector2(1.29, 0.4), Vector2(1.2, 0.3), Vector2(1.11, 0.24), Vector2(1.04, 0.24), Vector2(0.97, 0.3), Vector2(0.945, 0.34)]:
		rows.append(around(look, at.x, 0.017 - 0.006 * smoothstep(1.46, 1.5, at.x), 20, 0.008, -PI + at.y, PI - at.y))
	model.use(Surface.CLOTH, look.over_color).slab(rows, 0.012)


## A long coat, open at the front. Skeletons wear what's left of these too.
static func draw_coat(model: MeshMaker, color: Color, look: Outfit, ragged := 0.0) -> void:
	model.bones_by = pull_skirt
	var rows: Array[PackedVector3Array] = []
	for i in 14:
		var y := lerpf(1.472, 0.42, i / 13.0)
		var gap := lerpf(0.72, 0.34, smoothstep(1.47, 1.2, y)) + 0.25 * smoothstep(1.0, 0.45, y)
		var row := PackedVector3Array()
		if y > 0.98:
			row = around(look, y, 0.026, 22, 0.01, -PI + gap, PI - gap)
		else:
			var flare := (0.98 - y) / 0.56
			row = ring(Vector3(0.0, y, 0.012 + 0.03 * flare), Vector2(lerpf(0.192, 0.27, flare), lerpf(0.14, 0.235, flare)), 22, 2.2, 0.045 * flare, -PI + gap, PI - gap)
		if i == 13:
			for j in row.size():
				row[j].y += ragged * (0.12 * sin(j * 2.3) + 0.07 * sin(j * 5.1 + 1.0))
		rows.append(row)
	model.use(Surface.CLOTH, color).slab(rows, 0.014)
	rows.clear()
	for at: Vector3 in [Vector3(1.565, 0.105, 0.1), Vector3(1.53, 0.093, 0.09), Vector3(1.475, 0.125, 0.095)]:
		rows.append(ring(Vector3(0.0, at.x, 0.012), Vector2(at.y, at.z), 16, 2.0, 0.0, -PI + 0.75, PI - 0.75))
	model.use(Surface.CLOTH, color.lightened(0.1)).slab(rows, 0.012)
	model.use(Surface.POLISHED, Color("b9903a"))
	for y: float in [1.36, 1.26, 1.16, 1.06]:
		var gap := lerpf(0.72, 0.34, smoothstep(1.47, 1.2, y)) + 0.16
		for spot in ring_ends(around(look, y, 0.03, 2, 0.0, -PI + gap, PI - gap)):
			model.ball(spot, Vector3(0.022, 0.022, 0.014), 8)


static func ring_ends(points: PackedVector3Array) -> PackedVector3Array:
	return PackedVector3Array([points[0], points[-1]])


static func _draw_apron(model: MeshMaker, look: Outfit) -> void:
	model.bones_by = pull_skirt
	var rows: Array[PackedVector3Array] = []
	var is_skirt := look.legs == Outfit.Legs.SKIRT
	if is_skirt:
		for i in 9:
			var y := lerpf(1.042, 0.42, i / 8.0)
			rows.append(ring(Vector3(0.0, y, 0.006), _skirt(look, y) * (1.0 + 0.075 * smoothstep(0.0, 0.5, i / 8.0)) + Vector2.ONE * 0.01, 14, 2.1, 0.012, PI - 1.0, PI + 1.0))
	else:
		for at: Vector2 in [Vector2(1.38, 0.55), Vector2(1.32, 0.62), Vector2(1.22, 0.75), Vector2(1.12, 1.0), Vector2(1.03, 1.15), Vector2(0.95, 1.12), Vector2(0.9, 1.1)]:
			rows.append(around(look, at.x, 0.02, 14, 0.012, PI - at.y, PI + at.y))
		for i in 5:
			var flare := i / 4.0
			rows.append(ring(Vector3(0.0, 0.82 - i * 0.09, 0.0), Vector2(0.2 + 0.05 * flare, 0.155 + 0.05 * flare) * lerpf(1.0, look.stout, 0.7), 14, 2.1, 0.03, PI - 1.05, PI + 1.05))
	model.use(Surface.LEATHER if look.over_color.get_luminance() < 0.4 else Surface.CLOTH, look.over_color).slab(rows, 0.008)
	rows.clear() # the strings round the waist
	for at: Vector2 in [Vector2(1.052, 0.016), Vector2(1.052, 0.024), Vector2(1.03, 0.024), Vector2(1.03, 0.016)]:
		rows.append(around(look, at.x, at.y, 18))
	model.use(Surface.CLOTH, look.over_color.darkened(0.12)).shell(rows)
	if not is_skirt:
		model.bones_by = pull_torso
		for side: float in [-1.0, 1.0]: # and up round the neck
			model.tube(PackedVector3Array([around(look, 1.375, 0.024, 2, 0.0, PI - 0.5, PI + 0.5)[0 if side > 0.0 else 2], Vector3(side * 0.09, 1.47, -0.07), Vector3(side * 0.075, 1.515, 0.0), Vector3(side * 0.03, 1.51, 0.075)]), PackedFloat32Array([0.009, 0.009, 0.009, 0.009]), 6)


static func _draw_robe(model: MeshMaker, look: Outfit) -> void:
	model.bones_by = pull_skirt
	var rows: Array[PackedVector3Array] = []
	for i in 15:
		var y := lerpf(1.5, 0.1, i / 14.0)
		if y > 1.0:
			rows.append(around(look, y, 0.028, 26, 0.014))
		else:
			var flare := (1.0 - y) / 0.9
			rows.append(ring(Vector3(0.0, y, 0.008), Vector2(lerpf(0.188, 0.29, flare), lerpf(0.138, 0.265, flare)), 26, 2.1, 0.06 * flare))
	model.use(Surface.CLOTH, look.over_color).shell(rows)
	const GOLD := Color("a8843c")
	var hem: Array[PackedVector3Array] = []
	for at: Vector2 in [Vector2(0.17, 0.004), Vector2(0.105, 0.006)]:
		hem.append(ring(Vector3(0.0, at.x, 0.008), Vector2(0.284, 0.258) + Vector2.ONE * at.y, 26, 2.1, 0.06))
	model.use(Surface.CLOTH, GOLD).shell(hem)
	for side: float in [-1.0, 1.0]: # two gold strips down the front
		var strip: Array[PackedVector3Array] = []
		for i in 14:
			var row := rows[i]
			var middle := row[13].lerp(row[13 - int(side)], 0.55) + Vector3(0.0, 0.0, -0.004)
			strip.append(PackedVector3Array([middle + Vector3(0.013, 0.0, 0.0), middle - Vector3(0.013, 0.0, 0.0)]))
		model.slab(strip, 0.005)
	var cord: Array[PackedVector3Array] = []
	for at: Vector2 in [Vector2(1.04, 0.032), Vector2(1.04, 0.046), Vector2(1.012, 0.046), Vector2(1.012, 0.032)]:
		cord.append(around(look, at.x, at.y, 20))
	model.use(Surface.ROPE, GOLD).shell(cord)


static func _draw_neckerchief(model: MeshMaker, color: Color) -> void:
	model.bones_by = Callable()
	model.bone = Joint.CHEST
	model.use(Surface.CLOTH, color)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 17:
		var turn := TAU * i / 16.0
		path.append(Vector3(sin(turn) * 0.082, 1.497 - 0.028 * (0.5 - 0.5 * cos(turn)), 0.01 + cos(turn) * 0.082))
		radii.append(0.0175 + 0.003 * sin(turn * 5.0))
	model.tube(path, radii, 8, false)
	model.ball(Vector3(0.0, 1.462, -0.088), Vector3(0.04, 0.036, 0.034), 9)
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for i in 4:
			var down := i / 3.0
			var middle := Vector3(side * 0.035 * down, 1.46 - 0.1 * down, -0.098 - 0.02 * down)
			rows.append(PackedVector3Array([middle + Vector3(0.008 + 0.018 * down, 0, 0.004), middle, middle - Vector3(0.008 + 0.018 * down, 0, -0.004)]))
		model.slab(rows, 0.008)
