@tool
class_name CaptainMoves
## What your friends do that villagers and skeletons don't: blocking, digging, swimming, jumping
## and lying on the ground. They work like the ones in FightMoves.

const Joint := Figure.Joint
const DIGS := 1.15 # a second
const LOAD_AT := 0.86 # how high the bottom is of whatever they're carrying


## Weapon across the body. `way`, `stride` and `speed` are the same as for FightMoves.guard().
static func block(figure: Figure, stride: float, way: Vector2, speed: float, time: float) -> void:
	FightMoves.guard(figure, stride, way, speed, time)
	figure.bend(Joint.CHEST, -0.16, 0.12)
	figure.reach(true, Vector3(0.3, 1.24, -0.42), Vector3(0.9, -0.6, 0.3))
	figure.point(true, Vector3(-0.88, 0.45, -0.18), Vector3(-0.1, 0.15, -1.0))
	figure.reach(false, Vector3(-0.3, 1.3, -0.36), Vector3(1.0, -0.5, 0.3))


## Down into the ground, back up, and over the shoulder.
static func dig(figure: Figure, time: float) -> void:
	var turn := fposmod(time * DIGS, 1.0)
	var down := smoothstep(0.0, 0.16, turn) * (1.0 - smoothstep(0.3, 0.55, turn))
	var toss := smoothstep(0.5, 0.74, turn) * (1.0 - smoothstep(0.8, 1.0, turn))
	figure.bend(Joint.LEG_L, 0.62, 0.0, -0.12)
	figure.bend(Joint.KNEE_L, -0.7 - 0.15 * down)
	figure.bend(Joint.LEG_R, -0.12, 0.0, 0.14)
	figure.bend(Joint.KNEE_R, -0.45 - 0.15 * down)
	figure.bend(Joint.HIPS, -0.34 - 0.16 * down, 0.2 * toss - 0.12)
	figure.bend(Joint.CHEST, -0.32 - 0.2 * down + 0.1 * toss, 0.7 * toss - 0.18)
	figure.flatten_feet()
	figure.stand_on_feet()
	var way := Vector3(-0.12, -0.72, -0.68).lerp(Vector3(-0.1, -0.86, -0.5), down).lerp(Vector3(-0.85, 0.05, -0.5), toss).normalized()
	var fist := Vector3(0.2, 1.14, -0.24).lerp(Vector3(0.16, 0.93, -0.36), down).lerp(Vector3(0.22, 1.2, -0.3), toss)
	figure.reach(true, fist, Vector3(0.9, 0.1, 0.6))
	figure.point(true, way, Vector3(0.0, 0.7, -0.7))
	figure.reach(false, fist + way * 0.32, Vector3(0.9, -0.6, 0.3))


## Their feet are where they'd be if they were standing, so the water comes up to their neck.
static func swim(figure: Figure, speed: float, time: float) -> void:
	var on := smoothstep(0.4, 1.8, absf(speed)) # going somewhere, rather than treading water
	var beat := time * lerpf(2.6, 4.6, on)
	var stroke := 0.5 + 0.5 * sin(beat)
	figure.move_hips(Vector3(0.0, 0.34 * on + 0.03 * sin(beat), 0.12 * on))
	figure.bend(Joint.HIPS, -0.1 - 0.95 * on)
	figure.bend(Joint.CHEST, -0.06 + 0.3 * on)
	for side: float in [-1.0, 1.0]:
		var leg := Joint.LEG_R if side > 0.0 else Joint.LEG_L
		var kick := sin(beat * lerpf(1.0, 2.0, on) + side * PI * 0.5)
		figure.bend(leg, lerpf(0.4 + 0.35 * kick, -0.05 + 0.3 * kick, on), 0.0, 0.16 * side * (1.0 - on))
		figure.bend(leg + 1, lerpf(-0.75 + 0.35 * kick, -0.2 + 0.16 * kick, on))
		figure.bend(leg + 2, -0.7 * on)
		var tread := Vector3((0.42 + 0.16 * sin(beat + 0.6)) * side, 1.16, -0.26 - 0.1 * cos(beat))
		var pull := Vector3(0.1 * side, 1.4, -0.78).lerp(Vector3(0.58 * side, 1.26, -0.3), stroke)
		figure.reach(side > 0.0, tread.lerp(pull, on), Vector3(1.0, -0.3, 0.5))


## Hands and feet on a ladder in front of them. `height` is how far their feet are above the top rung.
static func climb(figure: Figure, height: float) -> void:
	figure.bend(Joint.HIPS, 0.06)
	figure.bend(Joint.CHEST, 0.04)
	for side: float in [-1.0, 1.0]:
		var odd := 0 if side > 0.0 else 1
		var leg := Joint.LEG_R if side > 0.0 else Joint.LEG_L
		# Each foot goes up just after the hand on the other side.
		var lift := clampf((Ladder.hold(height, 1 - odd, 0.5) - height + 0.1) / 0.6, 0.0, 1.0)
		figure.bend(leg, lerpf(0.3, 1.35, lift), 0.0, 0.08 * side)
		figure.bend(leg + 1, -lerpf(0.5, 1.75, lift))
		var high := Ladder.hold(height, odd, 2.0) - height
		if height + high > 0.1: # past the top rung, so they're holding the posts
			figure.reach(side > 0.0, Vector3(0.4 * side, clampf(high, 0.9, 1.75), -0.42), Vector3(1.0, -0.6, 0.3))
		else:
			figure.reach(side > 0.0, Vector3(0.15 * side, high, -0.33), Vector3(1.0, -0.6, 0.3))
	figure.flatten_feet()


static func leap(figure: Figure) -> void:
	figure.bend(Joint.HIPS, -0.12)
	figure.bend(Joint.CHEST, -0.1)
	figure.bend(Joint.LEG_L, 0.85, 0.0, -0.08)
	figure.bend(Joint.KNEE_L, -1.15)
	figure.bend(Joint.LEG_R, 0.1, 0.0, 0.1)
	figure.bend(Joint.KNEE_R, -0.7)
	figure.reach(true, Vector3(0.46, 1.32, -0.28), Vector3(0.9, -0.6, 0.4))
	figure.reach(false, Vector3(-0.52, 1.36, -0.16), Vector3(0.9, -0.6, 0.4))


## Both arms under something heavy. Their legs do whatever they were doing.
static func carry(figure: Figure) -> void:
	figure.bend(Joint.CHEST, 0.12)
	for side: float in [-1.0, 1.0]:
		figure.reach(side > 0.0, Vector3(0.27 * side, LOAD_AT + 0.02, -0.46), Vector3(0.9, -0.6, 0.5))


## Flat on their back.
static func lie(figure: Figure, time: float) -> void:
	var breath := sin(time * 1.6)
	figure.move_hips(Vector3(0.0, -0.8, 0.0))
	figure.bend(Joint.HIPS, 1.5)
	figure.bend(Joint.CHEST, 0.04 + 0.02 * breath)
	figure.bend(Joint.LEG_L, 0.1, 0.0, -0.16)
	figure.bend(Joint.KNEE_L, -0.12)
	figure.bend(Joint.LEG_R, 0.42, 0.0, 0.2)
	figure.bend(Joint.KNEE_R, -0.72)
	figure.bend(Joint.ARM_L, 0.2, 0.0, -0.9)
	figure.bend(Joint.ELBOW_L, 0.5)
	figure.bend(Joint.ARM_R, 0.1, 0.0, 0.55)
	figure.bend(Joint.ELBOW_R, 0.3)
