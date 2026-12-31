class_name SpikeTrap
extends Trap
## A row of three plates in the floor. The tips show for a moment, and then the spikes come all the
## way up.

const EVERY := 3.0
const TIPS := 0.65 # seconds you can see the tips for
const UP := 0.85
const DAMAGE := 20.0
const HALF_WIDE := 1.0

var _spikes: Array[MeshInstance3D] = []


static func draft() -> void:
	Kit.draft(&"spike_plate", Props.spike_plate)
	Kit.draft(&"spikes", Props.spikes)


func _ready() -> void:
	for i in 3:
		var plate := Kit.part(&"spike_plate", Props.spike_plate)
		plate.position.x = _middle(i)
		add_child(plate)
		var points := Kit.part(&"spikes", Props.spikes)
		points.position.x = _middle(i)
		_spikes.append(points)
		add_child(points)


func _middle(which: int) -> float:
	return (which - 1.0) * 2.35


## 0 is hidden, and 1 is all the way up.
func _out(which: int, clock: float) -> float:
	var turn := _turn(clock, EVERY, which * EVERY / 3.0)
	if turn < TIPS:
		return 0.17 * smoothstep(0.0, 0.12, turn)
	turn -= TIPS
	if turn < UP:
		return lerpf(0.17, 1.0, smoothstep(0.0, 0.07, turn))
	return 1.0 - smoothstep(0.0, 0.3, turn - UP)


func hurts(spot: Vector3, clock: float) -> bool:
	for i in 3:
		if absf(spot.x - _middle(i)) < HALF_WIDE + 0.12 and absf(spot.z) < HALF_WIDE + 0.12 and spot.y < 0.7 and _out(i, clock) > 0.5:
			return true
	return false


func show_at(clock: float) -> void:
	for i in 3:
		_spikes[i].position.y = lerpf(-1.05, 0.0, _out(i, clock))
		_spikes[i].visible = _out(i, clock) > 0.01


func _make_noise(before: float, now: float) -> void:
	for i in 3:
		if _passed(TIPS, before, now, EVERY, i * EVERY / 3.0):
			made_noise.emit("spikes", to_global(Vector3(_middle(i), 0.3, 0.0)), randf_range(0.94, 1.06))


func hit(dungeon: Dungeon, spot: Vector3) -> void:
	dungeon.hurt_you(DAMAGE, to_global(Vector3(spot.x, -1.0, spot.z)))
