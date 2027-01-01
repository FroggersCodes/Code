@tool
class_name Gestures
## What people do with their hands and faces while they talk. In story/words.txt you put the name of one in brackets,
## like (shrugs), in front of what they say while they do it.

const Joint := Figure.Joint
const SIT := Vector3(0.0, -0.47, 0.02) # where everything is when they're sitting down

## How many seconds each one takes. They keep the ones at 0 up until their next line.
const ALL: Dictionary[String, float] = {
	"nods": 1.2, "shakes head": 1.4, "shrugs": 1.5, "points": 2.2, "points down": 2.2, "laughs": 2.1, "sighs": 2.0, "leans in": 0.0,
	"looks away": 0.0, "looks down": 0.0, "looks up": 0.0, "scratches head": 2.2, "crosses arms": 0.0, "hands on hips": 0.0, "waves": 1.9,
	"salutes": 1.7, "thinks": 0.0, "whispers": 0.0, "spreads arms": 1.9, "holds out hand": 2.4, "holds up hand": 2.2, "bows": 2.4,
	"hand on heart": 2.6, "shivers": 1.8, "knocks": 1.4, "surprised": 1.6, "frowns": 0.0, "closes hand": 2.4,
}


## What a face is up to, on top of everything else.
class Face:
	var head := Vector3.ZERO # up, to the left, and tipped over
	var brows := 0.0 # 1 is as high as they go, and -1 is a frown
	var lids := 0.0 # 1 is shut
	var mouth := 0.0


static func has(title: String) -> bool:
	return title in ALL


## Bends a figure that's already standing or sitting. `t` is how many seconds ago they started.
static func pose(figure: Figure, which: String, t: float, is_sitting: bool) -> Face:
	var face := Face.new()
	var low := SIT if is_sitting else Vector3.ZERO
	var right := func(spot: Vector3, elbow := Vector3(0.7, -1.0, 0.2)) -> void: figure.reach(true, spot + low, elbow)
	var left := func(spot: Vector3, elbow := Vector3(0.7, -1.0, 0.2)) -> void: figure.reach(false, spot + low, elbow)
	match which:
		"nods":
			face.head.x = -0.16 - 0.13 * sin(t * 11.0)
		"shakes head":
			face.head.y = 0.34 * sin(t * 9.0)
			face.head.x = -0.08
			face.brows = -0.6
		"shrugs":
			face.head = Vector3(0.05, 0.0, 0.2)
			face.brows = 1.0
			right.call(Vector3(0.4, 1.17, -0.27), Vector3(0.5, -1.0, 0.4))
			left.call(Vector3(-0.4, 1.17, -0.27), Vector3(0.5, -1.0, 0.4))
		"points":
			right.call(Vector3(0.42, 1.46, -0.5), Vector3(0.9, -0.7, 0.2))
			face.head.y = -0.3
			face.brows = 0.5
		"points down":
			right.call(Vector3(0.22, 0.92, -0.45), Vector3(1.0, -0.4, 0.3))
			face.head.x = -0.32
		"laughs":
			figure.bend(Joint.CHEST, 0.12 + 0.045 * sin(t * 21.0))
			right.call(Vector3(0.1, 1.15, -0.2))
			face.head.x = 0.24 + 0.05 * sin(t * 21.0)
			face.brows = 0.9
			face.lids = 0.62
			face.mouth = 0.75 + 0.25 * sin(t * 21.0)
		"sighs":
			var out := smoothstep(0.5, 1.2, t)
			figure.bend(Joint.CHEST, lerpf(0.1, -0.16, out))
			face.head.x = lerpf(0.12, -0.28, out)
			face.lids = 0.75 * out
			face.brows = 0.4
		"leans in":
			figure.bend(Joint.HIPS, -0.14)
			figure.bend(Joint.CHEST, -0.26 if not is_sitting else -0.46)
			face.head.x = 0.06
			face.brows = 0.5
		"looks away":
			face.head = Vector3(-0.04, 0.85, 0.0)
		"looks down":
			face.head = Vector3(-0.42, 0.12, 0.0)
			face.lids = 0.35
		"looks up":
			face.head = Vector3(0.42, -0.25, 0.0)
			face.brows = 0.7
		"scratches head":
			right.call(Vector3(0.16, 1.77 + 0.02 * sin(t * 24.0), 0.0), Vector3(1.0, -0.1, -0.2))
			face.head = Vector3(-0.12, 0.1, -0.14)
			face.brows = -0.5
		"crosses arms":
			right.call(Vector3(-0.13, 1.2, -0.25), Vector3(1.0, -0.7, 0.1))
			left.call(Vector3(0.13, 1.14, -0.21), Vector3(1.0, -0.7, 0.1))
		"hands on hips":
			right.call(Vector3(0.21, 1.0, -0.03), Vector3(1.0, 0.1, 0.5))
			left.call(Vector3(-0.21, 1.0, -0.03), Vector3(1.0, 0.1, 0.5))
			figure.bend(Joint.CHEST, 0.05)
		"waves":
			right.call(Vector3(0.44 + 0.13 * sin(t * 9.0), 1.86, -0.14), Vector3(1.0, -0.3, 0.1))
			face.brows = 0.8
		"salutes":
			right.call(Vector3(0.13, 1.76, -0.14), Vector3(1.0, 0.0, 0.1))
			figure.bend(Joint.CHEST, 0.06)
		"thinks":
			right.call(Vector3(0.03, 1.47, -0.19), Vector3(0.6, -1.0, 0.0))
			left.call(Vector3(0.12, 1.13, -0.24), Vector3(0.8, -1.0, 0.1))
			face.head = Vector3(0.14, -0.3, 0.1)
			face.brows = -0.4
		"whispers":
			figure.bend(Joint.HIPS, -0.16)
			figure.bend(Joint.CHEST, -0.28 if not is_sitting else -0.5)
			figure.reach(true, Vector3(0.14, 1.5, -0.36) + low, Vector3(1.0, -0.8, 0.1))
			face.head = Vector3(0.06, 0.1, 0.0)
			face.brows = 0.8
		"spreads arms":
			right.call(Vector3(0.62, 1.42, -0.24), Vector3(0.3, -1.0, 0.3))
			left.call(Vector3(-0.62, 1.42, -0.24), Vector3(0.3, -1.0, 0.3))
			face.brows = 0.9
			face.head.x = 0.1
		"holds out hand":
			right.call(Vector3(0.16, 1.16, -0.56), Vector3(0.6, -1.0, 0.3))
		"holds up hand":
			right.call(Vector3(0.28, 1.56, -0.28), Vector3(0.5, -1.0, 0.1))
			face.brows = 0.6
		"closes hand":
			right.call(Vector3(0.16, 1.4, -0.36), Vector3(0.5, -1.0, 0.1))
			face.head.x = -0.14
			face.brows = -0.3
		"bows":
			var down := smoothstep(0.1, 0.7, t) - smoothstep(1.5, 2.2, t)
			figure.bend(Joint.HIPS, -0.5 * down)
			figure.bend(Joint.CHEST, -0.5 * down)
			right.call(Vector3(-0.06, 1.18, -0.22).lerp(Vector3(-0.04, 0.95, -0.55), down))
			face.head.x = -0.4 * down
		"hand on heart":
			right.call(Vector3(-0.07, 1.32, -0.18), Vector3(0.8, -1.0, 0.1))
			face.head.x = -0.1
			face.lids = 0.3
		"shivers":
			right.call(Vector3(-0.15, 1.28, -0.2), Vector3(0.9, -0.8, 0.1))
			left.call(Vector3(0.15, 1.24, -0.18), Vector3(0.9, -0.8, 0.1))
			figure.bend(Joint.CHEST, -0.2 + 0.02 * sin(t * 42.0), 0.03 * sin(t * 38.0))
			face.brows = 0.7
		"knocks":
			right.call(Vector3(0.14, 1.34, -0.34 - 0.1 * maxf(sin(t * 14.0), 0.0)), Vector3(0.7, -1.0, 0.1))
		"surprised":
			right.call(Vector3(0.3, 1.24, -0.28), Vector3(0.6, -1.0, 0.3))
			figure.bend(Joint.CHEST, 0.1)
			face.brows = 1.0
			face.head.x = 0.08
			face.mouth = 0.35 if t < 0.6 else 0.0
		"frowns":
			face.brows = -1.0
			face.head.x = -0.1
			face.lids = 0.2
	return face
