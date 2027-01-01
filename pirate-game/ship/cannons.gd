@tool
class_name Cannons
extends Node3D
## The cannons on one ship's deck. They're drawn apart from the hull, so each one can turn, tilt and jump
## back when it goes off. All the carriages together are one draw call, and so are all the barrels.

const WIDEST := 30.0 # degrees you can turn one to each side
const LOWEST := -8.0
const HIGHEST := 15.0
const AXLE := Vector3(0.0, 0.68, 0.06) # what the barrel tilts on
const MUZZLE := Vector3(0.0, 0.68, 1.12)
const BREECH := 0.79 # metres from the middle to the back of it
const OUT := 0.49 # how far the muzzle sticks out of the side
const JUMP := 5.2 # metres a second it jumps back
const BRAKE := 23.0
const ROLL_OUT := 1.1 # metres a second back to the gunport
const RESTS := 5.0 # seconds until one that's been aimed points straight out again


class Gun:
	var side := 1.0 # 1 is the right-hand side, and -1 the left
	var number := 0 # counted from the stern
	var port := Vector3.ZERO # it turns around this point, in the ship's own space
	var aim := Vector2.ZERO # radians it's turned to the left, and tilted up
	var wanted := Vector2.ZERO
	var back := 0.0 # metres it's rolled back
	var speed := 0.0
	var wait := 0.0 # seconds until the crew rolls it out again
	var rest := 0.0 # seconds until it points straight out again
	## Seconds of loading left, if it's you who fired it. It stays rolled back until that's done.
	var loading := 0.0

	func is_still() -> bool:
		return back == 0.0 and speed == 0.0 and aim == Vector2.ZERO and wanted == Vector2.ZERO


var guns: Array[Gun] = []

var _size := 1.0
var _carriages := MultiMeshInstance3D.new()
var _barrels := MultiMeshInstance3D.new()

static var _barrel: ArrayMesh
static var _carriage: Dictionary[Color, ArrayMesh] = {}


func _ready() -> void:
	for each: MultiMeshInstance3D in [_carriages, _barrels]:
		add_child(each)


## Puts `count` of them on each side.
func fit(shape: ShipShape, wood: Color, count: int) -> void:
	_size = shape.gun_size()
	guns.clear()
	var number := 0
	for t in shape.guns(count):
		for side: float in [-1.0, 1.0]:
			var gun := Gun.new()
			gun.side = side
			gun.number = number
			gun.port = Vector3(shape.half_width(t) * side, shape.deck_y(t), shape.z(t, shape.deck_y(t) + AXLE.y * _size))
			guns.append(gun)
		number += 1
	if not _barrel:
		var iron := MeshMaker.new()
		Buildings.barrel_of_a_cannon(iron)
		_barrel = iron.build()
	if not _carriage.has(wood):
		var timber := MeshMaker.new(3)
		Buildings.carriage(timber, wood)
		timber.use(Surface.ROPE, Buildings.ROPE) # it stops it rolling back too far
		for side: float in [-1.0, 1.0]:
			timber.tube(PackedVector3Array([Vector3(0.0, 0.62, -0.74), Vector3(side * 0.3, 0.42, -0.5), Vector3(side * 0.42, 0.34, 0.1), Vector3(side * 0.44, 0.45, 0.62)]),
					PackedFloat32Array([0.02, 0.02, 0.02, 0.02]), 5)
		_carriage[wood] = timber.build()
	_fill(_carriages, _carriage[wood])
	_fill(_barrels, _barrel)
	for i in guns.size():
		_place(i)
	set_process(false)


func _fill(part: MultiMeshInstance3D, mesh: ArrayMesh) -> void:
	part.multimesh = MultiMesh.new()
	part.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	part.multimesh.mesh = mesh
	part.multimesh.instance_count = guns.size()
	part.extra_cull_margin = 1.5


func on_each_side() -> int:
	@warning_ignore("integer_division")
	return guns.size() / 2


func find(side: float, number: int) -> Gun:
	var i := number * 2 + (1 if side > 0.0 else 0)
	return guns[i] if i >= 0 and i < guns.size() else null


## The closest one to a point in the ship's own space.
func nearest(point: Vector3) -> Gun:
	var best: Gun = null
	for gun in guns:
		if not best or gun.port.distance_squared_to(point) < best.port.distance_squared_to(point):
			best = gun
	return best


## Where the end of a barrel is, in the ship's own space.
func muzzle(gun: Gun) -> Vector3:
	return _tilted(gun) * MUZZLE


## Which way a barrel points, in the ship's own space.
func way(gun: Gun) -> Vector3:
	return _tilted(gun).basis.z.normalized()


## Where you stand to work one, in the ship's own space: right behind it, whichever way it's turned.
func stand(gun: Gun) -> Vector3:
	return _turned(gun) * Vector3(0.0, 0.0, OUT - (MUZZLE.z + BREECH) * _size - 0.42)


## Turns one to where somebody wants it, in radians. It stays there for a while.
func point(gun: Gun, to_the_left: float, up: float, at_once := false) -> void:
	gun.wanted = Vector2(clampf(to_the_left, -deg_to_rad(WIDEST), deg_to_rad(WIDEST)), clampf(up, deg_to_rad(LOWEST), deg_to_rad(HIGHEST)))
	gun.rest = RESTS
	if at_once:
		gun.aim = gun.wanted
		_place(guns.find(gun))
	set_process(true)


## Makes the closest one to a muzzle jump back, pointing the way its ball has gone. Both are in the ship's own space.
func go_off(from: Vector3, velocity: Vector3) -> void:
	var gun := nearest(from)
	if not gun or Vector2(gun.port.x - from.x, gun.port.z - from.z).length() > 1.6:
		return
	point(gun, wrapf(atan2(velocity.x, velocity.z) - gun.side * PI * 0.5, -PI, PI), asin(velocity.normalized().y), true)
	gun.speed = JUMP
	gun.wait = 3.4


func _process(delta: float) -> void:
	var is_busy := false
	for i in guns.size():
		var gun := guns[i]
		gun.rest -= delta
		gun.wait -= delta
		if gun.rest <= 0.0:
			gun.wanted = Vector2.ZERO
		if gun.is_still():
			continue
		is_busy = true
		gun.aim = gun.aim.lerp(gun.wanted, 1.0 - exp(-7.0 * delta))
		if gun.aim.distance_to(gun.wanted) < 0.002:
			gun.aim = gun.wanted
		gun.back += gun.speed * delta
		gun.speed = move_toward(gun.speed, 0.0, BRAKE * delta)
		if gun.speed == 0.0 and gun.wait <= 0.0 and gun.loading <= 0.0:
			gun.back = move_toward(gun.back, 0.0, ROLL_OUT * delta)
		_place(i)
	if not is_busy:
		set_process(false)


func _place(i: int) -> void:
	_carriages.multimesh.set_instance_transform(i, _rolled(guns[i]))
	_barrels.multimesh.set_instance_transform(i, _tilted(guns[i]))


func _turned(gun: Gun) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, gun.side * PI * 0.5 + gun.aim.x), gun.port)


## The carriage. It comes in a little when it's turned, or its corners would be in the sides of the gunport.
func _rolled(gun: Gun) -> Transform3D:
	var along := OUT - MUZZLE.z * _size - gun.back - absf(gun.aim.x) * 0.5
	return _turned(gun) * Transform3D(Basis.from_scale(Vector3.ONE * _size), Vector3(0.0, 0.0, along))


func _tilted(gun: Gun) -> Transform3D:
	return _rolled(gun) * Transform3D(Basis(Vector3.RIGHT, -gun.aim.y), AXLE) * Transform3D(Basis.IDENTITY, -AXLE)
