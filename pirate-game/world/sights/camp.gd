@tool
class_name Camp
extends Sight
## A castaway's camp: a tent, a fire, a half-built raft, and someone who's glad to see you.

signal visited

const CANVAS := Color("e4d6b4")

## Where the castaway stands.
var castaway_spot := Transform3D.IDENTITY


func _build() -> void:
	# The tent.
	for side: float in [-1.0, 1.0]:
		_model.quad(Vector3(-4.5 + 1.6 * side, _ground(-4.5, 0.0), -1.6), Vector3(-4.5 + 1.6 * side, _ground(-4.5, 0.0), 1.6), Vector3(-4.5, 2.2, 1.6), Vector3(-4.5, 2.2, -1.6),
				CANVAS.darkened(0.06 if side > 0.0 else 0.0), Vector3(side, 0.7, 0.0))
	_model.triangle(Vector3(-6.1, _ground(-6.0, -1.5), -1.6), Vector3(-2.9, _ground(-3.0, -1.5), -1.6), Vector3(-4.5, 2.2, -1.6), CANVAS.darkened(0.15), Vector3.FORWARD)
	for z: float in [-1.6, 1.6]:
		_model.spar(Vector3(-4.5, -0.3, z), Vector3(-4.5, 2.45, z), 0.05, 0.05, Buildings.TIMBER, 5)
	_solid_box(Vector3(-4.5, 0.8, 0.0), Vector3(2.4, 1.8, 3.2))

	# The fire, with a ring of stones and logs to sit on.
	for i in 8:
		var out := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * 0.7
		_model.ball(out + Vector3.UP * 0.05, Vector3.ONE * 0.36, Color("7d7a72"), 5, 0.15)
	for i in 3:
		_model.spar(Vector3(cos(i * 2.1), 0.05, sin(i * 2.1)) * 0.5, Vector3(cos(i * 2.1 + PI) * 0.2, 0.35, sin(i * 2.1 + PI) * 0.2), 0.08, 0.06, Buildings.TIMBER, 5)
	_add_fire(Vector3(0.0, 0.15, 0.0), 1.1)
	for i in 2:
		var turn := Basis(Vector3.UP, 0.5 + i * 2.2)
		var middle := turn * Vector3(0.0, 0.18, 2.3)
		_model.spar(middle + turn * Vector3(-0.9, 0.0, 0.0), middle + turn * Vector3(0.9, 0.0, 0.0), 0.24, 0.22, Buildings.PLANK.darkened(0.2), 7)

	# The raft, down by the water.
	var raft := Vector3(8.5, _ground(9.5, 1.5) + 0.15, 1.5)
	for i in 6:
		_model.spar(raft + Vector3(i * 0.42, 0.0, -1.7), raft + Vector3(i * 0.42 + 0.04, 0.0, 1.7 - 0.2 * (i % 2)), 0.2, 0.18, Buildings.PLANK.darkened(0.05 * (i % 3)), 6)
	for z: float in [-1.1, 1.1]:
		_model.spar(raft + Vector3(-0.2, 0.2, z), raft + Vector3(2.4, 0.2, z), 0.07, 0.07, Color("b59a68"), 5)
	_solid_box(raft + Vector3(1.05, 0.0, 0.0), Vector3(2.7, 0.5, 3.4))

	castaway_spot = Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.9, _ground(1.9, -1.6), -1.6))
	var spot := Spot.make("Talk to the castaway", castaway_spot.origin + Vector3.UP, visited.emit, 3.0)
	_add(spot, "Castaway")


func _ready() -> void:
	add_to_group("camps")
