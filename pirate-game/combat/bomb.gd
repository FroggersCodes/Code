class_name Bomb
extends Breakable
## An iron ball full of powder. It flies in a curve, lies there fizzing, and blows up. Hit it with a
## weapon and it flies off the other way.

signal went_off(bomb: Bomb)
signal batted(bomb: Bomb) # by you

const FLIGHT := 0.85 # seconds in the air
const FUSE := 0.75 # and lying on the ground
const RADIUS := 3.0
const BATTED := 9.0 # metres it flies when you hit it

static var _mesh: ArrayMesh

var id := 0 # what every computer calls it
var damage := 24.0
var to_them := 45.0
## The seat of the friend who sent it back to them, or Skirmish.YOU.
var by := Skirmish.YOU
var ground: Footing
var start := Vector3.ZERO # it flies from here
var goal := Vector3.ZERO # to here

var _time := 0.0
var _fuse := FUSE
var _was_batted := false
var _circle: Blast
var _ball := MeshInstance3D.new()


static func throw(in_ground: Footing, from: Vector3, to: Vector3) -> Bomb:
	var bomb := Bomb.new()
	bomb.ground = in_ground
	bomb.start = from
	bomb.goal = Vector3(to.x, in_ground.height_at(to) + 0.1, to.z)
	bomb.position = from
	bomb.middle = Vector3.ZERO
	bomb.radius = 0.5
	return bomb


func _ready() -> void:
	super()
	collision_layer = 0
	if not _mesh:
		var model := MeshMaker.new()
		ItemMaker.bomb(model, Vector3.ZERO, 1.25)
		_mesh = model.build()
	_ball.mesh = _mesh
	add_child(_ball)
	var spark := Fire.new()
	spark.size = 0.16
	spark.has_light = false
	spark.position = Vector3(0.05, 0.22, 0.0)
	_ball.add_child(spark)
	_mark()


## Shows where it's going to land.
func _mark() -> void:
	if is_instance_valid(_circle):
		_circle.queue_free()
	_circle = Blast.make(ground, goal, RADIUS, FLIGHT + _fuse + 1.0, 0.0)
	_circle.top_level = true
	_circle.position = goal
	add_child(_circle)


func _process(delta: float) -> void:
	_time += delta
	var share := minf(_time / FLIGHT, 1.0)
	position = start.lerp(goal, share) + Vector3.UP * 4.0 * share * (1.0 - share) * clampf(start.distance_to(goal) * 0.22, 0.6, 2.8)
	_ball.rotation.x += delta * (9.0 if share < 1.0 else 0.0)
	if _time >= FLIGHT + _fuse:
		set_process(false)
		is_broken = true
		went_off.emit(self)
		queue_free()


## Sends it flying away from whoever hit it.
func hurt(_amount: float, _where: Vector3) -> void:
	if is_broken or _was_batted:
		return
	var camera := get_viewport().get_camera_3d()
	var way := (-camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	var to := position + way * BATTED
	for i in 8: # not into the lava
		if ground.can_stand(to):
			break
		to -= way
	bat(position, Vector3(to.x, ground.height_at(to) + 0.1, to.z), Skirmish.YOU)
	batted.emit(self)


## Off it goes. `who` is the seat of whoever hit it.
func bat(from: Vector3, to: Vector3, who: int) -> void:
	if is_broken:
		return
	_was_batted = true
	by = who
	start = from
	goal = to
	_time = 0.0
	_fuse = 0.05
	struck.emit(from)
	_mark()
