class_name Harpoon
extends MeshInstance3D
## A harpoon going by, with the bubbles behind it. It's only for show: Skirmish works out who it hits before you see it.

const FAST := 58.0 # metres a second
const LONG := 60.0

static var _spear: ArrayMesh

var _way := Vector3.FORWARD
var _goes := LONG
var _gone := 0.0
var _next_bubbles := 0.0


static func shoot(parent: Node3D, from: Vector3, way: Vector3) -> void:
	if Burst.is_quiet:
		return
	var spear := Harpoon.new()
	spear._way = way.normalized()
	parent.add_child(spear)
	spear.top_level = true
	spear.global_position = from
	spear.global_basis = Basis.looking_at(spear._way, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT)
	Burst.bubbles(parent, from, way, 0.5, 10)


func _ready() -> void:
	if not _spear:
		var model := MeshMaker.new()
		Forged.harpoon(model, Vector3.ZERO, 0.9)
		_spear = model.build()
	mesh = _spear
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(_delta: float) -> void:
	if _gone == 0.0:
		var line := PhysicsRayQueryParameters3D.create(global_position, global_position + _way * LONG, 1)
		var wall := get_world_3d().direct_space_state.intersect_ray(line)
		if not wall.is_empty():
			_goes = maxf(global_position.distance_to(wall.position) + 0.1, 0.2)
		set_physics_process(false)


func _process(delta: float) -> void:
	var step := FAST * delta
	if _gone < _goes:
		step = minf(step, _goes - _gone)
		global_position += _way * step
		_next_bubbles -= step
		if _next_bubbles <= 0.0:
			_next_bubbles = 3.0
			Burst.bubbles(get_parent() as Node3D, global_position, Vector3.UP * 0.3, 0.25, 5)
	elif _gone > _goes + FAST * 2.5: # it sticks in the wall for a bit
		queue_free()
	_gone += maxf(step, FAST * delta * (1.0 if _gone >= _goes else 0.0))
