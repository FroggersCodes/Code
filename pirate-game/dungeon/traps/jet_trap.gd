class_name JetTrap
extends Trap
## A mouth in one wall blows water right across, and there are urchins all over the other wall. You can wait until it
## stops, or stay close to the mouth.

const EVERY := 4.6
const WARNS := 0.6 # seconds of bubbles first
const BLOWS := 2.3
const LONG := 1.5 # how far along the corridor it goes, each way
const PUSH := 7.4 # metres a second. You walk at 4.6 and run at 6.6.
const DAMAGE := 16.0
const SPINES := 0.95 # how far the urchins stick out of the wall

var side := 1.0 # where the urchins are
var _stream := CPUParticles3D.new()


static func draft() -> void:
	Kit.draft(&"spout", Lurkers.spout)
	Kit.draft(&"urchin_bed", Lurkers.urchin_bed)


func _ready() -> void:
	var mouth := Kit.part(&"spout", Lurkers.spout)
	mouth.transform = Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(-side * HALF, 0.0, 0.0))
	add_child(mouth)
	var bed := Kit.part(&"urchin_bed", Lurkers.urchin_bed)
	bed.transform = Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * (HALF - 0.05), 0.0, 0.0))
	add_child(bed)
	_stream = SeaLife.bubbles(90, 6.0)
	_stream.lifetime = HALF * 2.0 / 11.0
	_stream.preprocess = 0.0
	_stream.direction = Vector3(side, 0.05, 0.0)
	_stream.spread = 9.0
	_stream.initial_velocity_min = 9.0
	_stream.initial_velocity_max = 12.5
	_stream.emission_sphere_radius = 0.5
	_stream.scale_amount_max = 2.2
	_stream.position = Vector3(-side * (HALF - 0.3), 1.0, 0.0)
	_stream.emitting = false
	add_child(_stream)


## From 0 to 1.
func _strength(clock: float) -> float:
	var turn := _turn(clock, EVERY) - WARNS
	return smoothstep(0.0, 0.25, turn) * (1.0 - smoothstep(BLOWS, BLOWS + 0.3, turn))


func hurts(spot: Vector3, _clock_then: float) -> bool:
	return absf(spot.z) < LONG and spot.x * side > HALF - SPINES and spot.y < 1.3


func is_risky(spot: Vector3, clock: float) -> bool:
	return hurts(spot, clock) or absf(spot.z) < LONG + 0.1 and _strength(clock) > 0.05 and spot.x * side > -2.2


func show_at(clock: float) -> void:
	_stream.emitting = _turn(clock, EVERY) < WARNS + BLOWS
	_stream.speed_scale = lerpf(0.35, 1.0, _strength(clock))


func update(dungeon: Dungeon) -> void:
	super(dungeon)
	var spot := to_local(dungeon.player.global_position)
	if absf(spot.z) < LONG and spot.y < 2.6:
		dungeon.player.drift += global_basis.x * side * PUSH * _strength(_clock)


func _make_noise(before: float, now: float) -> void:
	if _passed(0.02, before, now, EVERY):
		made_noise.emit("bubbles", to_global(_stream.position), 0.8)
	if _passed(WARNS, before, now, EVERY):
		made_noise.emit("bubbles", to_global(_stream.position), 0.5)
		made_noise.emit("swing", to_global(_stream.position), 0.35)


func hit(dungeon: Dungeon, spot: Vector3) -> void:
	if dungeon.hurt_you(DAMAGE, to_global(Vector3(side * HALF, 1.0, spot.z))):
		dungeon.player.velocity = global_basis * Vector3(-side * 6.0, 2.5, 0.0)
