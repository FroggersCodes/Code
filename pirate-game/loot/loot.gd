@tool
class_name Loot
extends Node3D
## Something floating in the sea that's worth grabbing. To invent new loot, duplicate one of
## the scenes in this folder and change these numbers in the Inspector.

enum Look { CHEST, CRATE, BOTTLE, PLANKS, CANVAS, SCROLL }

@export var look := Look.CHEST:
	set(value):
		look = value
		if is_node_ready():
			_draw()
@export var gold_min := 0
@export var gold_max := 0
## Something your ship can use, and how many.
@export var supply: Supply
@export var supply_count := 1
## One of these goes in your hold.
@export var goods: Array[Good] = []
## A message in a bottle, with a treasure map inside.
@export var has_scroll := false

## The dungeon this scroll opens.
@export var opens: Delve

var good: Good # the one that's in this crate
var was_spotted := false # your lookout has called it out
var id := "" # so that friends' games know which one it is

var _gulls: Flock
var _body: MeshInstance3D


func _ready() -> void:
	_draw()
	if Engine.is_editor_hint():
		return
	_gulls = Flock.make(3, 7.0, 8.0)
	if goods:
		good = goods.pick_random()
	rotation.y = randf() * TAU
	if opens: # you can't miss it, even in the dark
		var light := OmniLight3D.new()
		light.light_color = opens.color
		light.light_energy = 2.6
		light.omni_range = 13.0
		light.position.y = 1.6
		add_child(light)
		var embers := Lava.embers(Vector2(0.3, 0.3), 9, 0.35)
		embers.position.y = 0.8
		add_child(embers)
	add_child(_gulls)
	add_child(Glint.make(Vector3(0.0, 1.3, 0.0)))


func float_on(ocean: Ocean, delta: float) -> void:
	position.y = ocean.height_at(position)
	rotation.y += delta * 0.25


## Hops onto the ship, then disappears.
func fly_to(target: Vector3) -> void:
	_gulls.reparent(get_parent())
	_gulls.scatter()
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position", target, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "scale", Vector3.ONE * 0.05, 0.45).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	if _body:
		_body.queue_free()
	var model := MeshMaker.new()
	match look:
		Look.CHEST:
			model.place = Transform3D(Basis(Vector3.RIGHT, 0.2).scaled(Vector3.ONE * 1.5), Vector3(0.0, -0.32, 0.1))
			Riches.chest(model)
		Look.CRATE:
			model.place = Transform3D(Basis.from_euler(Vector3(0.16, 0.0, 0.12)), Vector3(0.0, 0.2, 0.0))
			Buildings.crate(model, Vector3.ZERO, 1.25)
		Look.BOTTLE:
			model.place = Transform3D(Basis.from_euler(Vector3(0.45, 0.0, 0.5)).scaled(Vector3.ONE * 1.8), Vector3(0.0, -0.35, 0.0))
			Riches.bottle(model)
		Look.PLANKS:
			_draw_planks(model)
		Look.SCROLL:
			_draw_scroll(model)
		Look.CANVAS:
			model.use(Surface.WOOD, Color("8f7652")).spar(Vector3(-1.3, 0.0, -0.1), Vector3(1.35, 0.04, 0.05), 0.09, 0.07)
			for i in 2:
				model.place = Transform3D(Basis.from_euler(Vector3(0.0, 0.12 - 0.3 * i, 0.03)), Vector3(0.12 * i, 0.0, -0.26 + 0.52 * i))
				Stores.bolt(model, 1.5)
	model.place = Transform3D.IDENTITY
	_body = model.add_to(self, "Body")


## A scroll that glows like a coal, in an iron cage on a raft of burnt timber.
func _draw_scroll(model: MeshMaker) -> void:
	for i in 5:
		model.place = Transform3D(Basis(Vector3.UP, 0.06 * sin(i * 3.0)), Vector3((i - 2) * 0.36, 0.04 + 0.02 * (i % 2), 0.05 * sin(i * 2.0)))
		model.use(Surface.WOOD, Color("37302b").lightened(0.03 * (i % 3))).box(Vector3.ZERO, Vector3(0.33, 0.2, 1.9 - 0.2 * absf(i - 2)), 0.03)
	model.place = Transform3D.IDENTITY
	model.use(Surface.IRON, Color("5d5a5c"))
	for z: float in [-0.55, 0.55]:
		model.box(Vector3(0.0, 0.17, z), Vector3(1.9, 0.05, 0.13), 0.01)
	const WIDE := 0.42
	const HIGH := 1.45
	for i in 6: # the cage
		var out := Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0))
		model.tube(PackedVector3Array([out * WIDE + Vector3.UP * 0.15, out * WIDE * 1.12 + Vector3.UP * 0.7, out * WIDE * 0.95 + Vector3.UP * 1.15, out * 0.1 + Vector3.UP * HIGH]), PackedFloat32Array([0.035, 0.03, 0.03, 0.03]), 7)
	for y: float in [0.2, 0.72, 1.16]:
		model.lathe(Vector3(0.0, y, 0.0), PackedVector2Array([Vector2(WIDE * 0.98, 0.0), Vector2(WIDE * 1.16, 0.0), Vector2(WIDE * 1.16, 0.06), Vector2(WIDE * 0.98, 0.06), Vector2(WIDE * 0.98, 0.0)]), 20)
	model.lathe(Vector3(0.0, HIGH - 0.03, 0.0), PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.13, 0.07), Vector2(0.05, 0.12), Vector2(0.0, 0.12)]), 14)
	model.place = Transform3D(Basis(Vector3.BACK, 0.42), Vector3(0.0, 0.72, 0.0))
	model.glow = 0.5
	model.use(Surface.PLAIN, Color("ff9a3c")).lathe(Vector3(0.0, -0.36, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.125, 0.02), Vector2(0.125, 0.7), Vector2(0.11, 0.72), Vector2(0.0, 0.72)]), 18)
	model.glow = 0.0
	model.use(Surface.IRON, Color("4a4240"))
	for y: float in [-0.39, 0.33]:
		model.lathe(Vector3(0.0, y, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.16, 0.03), Vector2(0.15, 0.06), Vector2(0.0, 0.06)]), 16)
	model.lathe(Vector3(0.0, -0.03, 0.0), PackedVector2Array([Vector2(0.126, 0.0), Vector2(0.142, 0.0), Vector2(0.142, 0.07), Vector2(0.126, 0.07)]), 16)
	model.place = Transform3D.IDENTITY


func _draw_planks(model: MeshMaker) -> void:
	for i in 5:
		var turned := Basis(Vector3.UP, 0.05 * sin(i * 4.0))
		model.place = Transform3D(turned, Vector3((i - 2) * 0.4, 0.05 + 0.02 * (i % 2), 0.12 * sin(i * 2.6)))
		model.use(Surface.WOOD, Color("9b7850").darkened(0.05 * (i % 3))).box(Vector3.ZERO, Vector3(0.34, 0.09, 2.4), 0.012)
	model.place = Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.15, 0.17, -0.1))
	model.use(Surface.WOOD, Color("a98a5f")).box(Vector3.ZERO, Vector3(0.3, 0.08, 2.0), 0.012)
	model.place = Transform3D.IDENTITY
	for z: float in [-0.7, 0.75]: # tied together
		var loop := PackedVector3Array()
		for step: Vector2 in [Vector2(-1.02, 0.0), Vector2(-1.0, 0.12), Vector2(-0.3, 0.16), Vector2(0.3, 0.2), Vector2(1.0, 0.13), Vector2(1.02, 0.0), Vector2(0.9, -0.05), Vector2(-0.9, -0.05), Vector2(-1.02, 0.0)]:
			loop.append(Vector3(step.x, step.y, z + 0.05 * step.x))
		var radii := PackedFloat32Array()
		radii.resize(loop.size())
		radii.fill(0.028)
		model.use(Surface.ROPE, Buildings.ROPE).tube(loop, radii, 7, false)
