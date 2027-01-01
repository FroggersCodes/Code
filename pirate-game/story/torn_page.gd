class_name TornPage
extends Node3D
## A page of Captain Bell's journal, pinned to something with a knife. Its middle is at the origin, and it faces +Z.

const PAPER := Color("e8d6a8")
const INK := Color("4a3420")

var spot: Spot

var _paper: MeshInstance3D
var _time := randf() * 3.0

static var _mesh: ArrayMesh


static func make(on_taken: Callable, reach := 2.6) -> TornPage:
	var page := TornPage.new()
	page.spot = Spot.make("Take the page", Vector3.ZERO, on_taken, reach)
	page.spot.pull = 2.0
	return page


func _ready() -> void:
	if not _mesh:
		var model := MeshMaker.new(5)
		_draw_page(model)
		_mesh = model.build()
	_paper = MeshInstance3D.new()
	_paper.mesh = _mesh
	add_child(_paper)
	add_child(Glint.make(Vector3(0.13, 0.2, 0.08)))
	var light := OmniLight3D.new()
	light.light_color = Color("ffe2a8")
	light.omni_range = 2.6
	light.light_energy = 0.9
	light.position = Vector3(0.0, 0.1, 0.6)
	add_child(light)
	add_child(spot)


func _process(delta: float) -> void:
	_time += delta
	_paper.rotation = Vector3(0.05 * sin(_time * 1.9), 0.04 * sin(_time * 1.3), 0.03 * sin(_time * 1.1))


## One edge of it is torn, and it curls a little at the bottom.
static func _draw_page(model: MeshMaker) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var down := i / 8.0
		var row := PackedVector3Array()
		for j in 7:
			var along := j / 6.0
			var tear := (0.018 * sin(i * 2.7) + 0.012 * sin(i * 5.1)) * (1.0 - along) * (1.0 if j == 0 else 0.0)
			row.append(Vector3(lerpf(-0.17, 0.17, along) + tear, 0.23 - 0.47 * down, 0.02 + 0.07 * pow(down, 3.0) + 0.012 * sin(along * PI)))
		rows.append(row)
	model.use(Surface.CLOTH, PAPER).slab(rows, 0.004)
	model.use(Surface.PLAIN, INK)
	for i in 9: # too small to read from here
		var y := 0.14 - i * 0.032
		var bulge := 0.02 + 0.07 * pow((0.23 - y) / 0.47, 3.0) + 0.0155
		model.box(Vector3(-0.005 - 0.02 * (i % 3), y, bulge), Vector3(0.24 - 0.05 * (i % 3), 0.006, 0.001), 0.0)
	# The knife.
	model.use(Surface.IRON, Color("b9bec2")).box(Vector3(0.0, 0.2, 0.045), Vector3(0.022, 0.005, 0.09), 0.001)
	model.use(Surface.POLISHED, Color("a9852f")).box(Vector3(0.0, 0.2, 0.09), Vector3(0.075, 0.014, 0.012), 0.004)
	model.use(Surface.LEATHER, Color("4b2f22")).spar(Vector3(0.0, 0.2, 0.095), Vector3(0.0, 0.203, 0.2), 0.013, 0.016, 8)


## A post to pin it to, as tall as your chest.
static func draw_post(model: MeshMaker, wood: Color) -> void:
	model.use(Surface.WOOD, wood).box(Vector3(0.0, 0.72, -0.07), Vector3(0.16, 1.5, 0.12), 0.02)
	model.box(Vector3(0.0, 1.3, -0.02), Vector3(0.44, 0.56, 0.05), 0.015)
