class_name Beast
extends Breakable
## Something big and alive that isn't a skeleton. Everybody's blows count, but only whoever's leading decides when it's
## had enough. Otherwise it could be dead on one computer and not on another.

signal shrugged # somebody hit it where it doesn't hurt

var most_health := 100.0
var crowd := 1 # how many of you it's ready for
## How much of a blow gets through. It's below 1 when its hide's in the way.
var softness := 1.0
var flinch := 0.0 # goes from 1 to 0 after it's been hit


func toughen(how_much: float) -> void:
	most_health = how_much
	health = how_much


## It's got more in it if there are more of you, like the skeletons.
func fit_for(how_many: int) -> void:
	var times := (1.0 + Guardian.TOUGHER_BOSS * (how_many - 1)) / (1.0 + Guardian.TOUGHER_BOSS * (crowd - 1))
	crowd = how_many
	health *= times
	most_health *= times


func hurt(amount: float, where: Vector3) -> void:
	if is_broken:
		return
	if softness <= 0.0:
		shrugged.emit()
		return
	if softness < 0.5:
		shrugged.emit()
	super(amount * softness, where)


func chip(amount: float, where: Vector3) -> void:
	if is_broken:
		return
	health -= amount
	flinch = 1.0
	struck.emit(where)


## A strip of light on the floor, for where it's about to hit. It's brightest along its edges.
static func strip_paint() -> StandardMaterial3D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.05, 0.14, 0.5, 0.86, 0.95, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.45), Color.WHITE, Color(1, 1, 1, 0)])
	var picture := GradientTexture2D.new()
	picture.gradient = fade
	picture.height = 4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.disable_fog = true
	glow.albedo_texture = picture
	return glow


## Spheres for shots to hit, and for you to bump into.
func add_bump(radius_of_it: float) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius_of_it
	shape.shape = ball
	add_child(shape)
	return shape
