class_name ClamTrap
extends Trap
## A row of three giant clams, lying open in the floor. They shiver, and then they shut. You can jump over one.

const EVERY := 3.1
const SHIVERS := 0.6 # seconds
const SHUTS := 0.1
const STAYS := 0.8
const DAMAGE := 26.0
const WIDE := 1.0
const FLAT := 1.45 # how far its halves turn to lie in the floor, in radians

var _jaws: Array[Node3D] = []


static func draft() -> void:
	Kit.draft(&"clam_jaw", Lurkers.jaw)
	Kit.draft(&"clam_bed", Lurkers.clam_bed)


func _ready() -> void:
	for i in 3:
		var bed := Kit.part(&"clam_bed", Lurkers.clam_bed)
		bed.position = Vector3(_middle(i), 0.0, 0.0)
		add_child(bed)
		for half in 2:
			var hinge := Node3D.new()
			hinge.transform = Transform3D(Basis(Vector3.UP, half * PI), Vector3(_middle(i), -0.06, 0.0))
			var jaw := Kit.part(&"clam_jaw", Lurkers.jaw)
			hinge.add_child(jaw)
			add_child(hinge)
			_jaws.append(jaw)


func _middle(which: int) -> float:
	return (which - 1.0) * 2.4


## 0 is lying open, and 1 is shut.
func _shut(which: int, clock: float) -> float:
	var turn := _turn(clock, EVERY, which * EVERY / 3.0)
	if turn < SHIVERS:
		return 0.06 * smoothstep(0.0, 0.2, turn) * (1.0 + 0.6 * sin(turn * 55.0))
	turn -= SHIVERS
	if turn < SHUTS + STAYS:
		return lerpf(0.06, 1.0, smoothstep(0.0, SHUTS, turn))
	return 1.0 - smoothstep(0.0, 0.7, turn - SHUTS - STAYS)


func hurts(spot: Vector3, clock: float) -> bool:
	for i in 3:
		if absf(spot.x - _middle(i)) < WIDE and absf(spot.z) < WIDE and spot.y < 1.0 and _shut(i, clock) > 0.5:
			return true
	return false


func show_at(clock: float) -> void:
	for i in 3:
		for half in 2:
			_jaws[i * 2 + half].rotation.x = lerpf(FLAT, 0.1, _shut(i, clock))


func _make_noise(before: float, now: float) -> void:
	for i in 3:
		if _passed(SHIVERS, before, now, EVERY, i * EVERY / 3.0):
			made_noise.emit("snap", to_global(Vector3(_middle(i), 0.5, 0.0)), 0.8)


func hit(dungeon: Dungeon, spot: Vector3) -> void:
	if dungeon.hurt_you(DAMAGE, to_global(Vector3(spot.x, -1.0, spot.z))):
		dungeon.player.velocity.y = 4.5 # it spits you out
