@tool
class_name Find
extends Node3D
## Something you can pick up on land. It comes back after a while.

signal wanted(find: Find) # you pressed E

enum Look { CHEST, CRATE, BOTTLE, CLAM, IDOL, GEM }

const WOOD := Color("8a6238")
const DARK := Color("4a3018")
const BRASS := Color("d9a441")

@export var look := Look.CRATE
@export_group("What's inside")
@export var good: Good
@export var gold_min := 0
@export var gold_max := 0
@export var has_scroll := false
@export_group("")
@export var minutes_until_back := 10.0

var spot: Spot

var _prompts: Dictionary[Look, String] = {
	Look.CHEST: "Open the chest", Look.CRATE: "Search the crate", Look.BOTTLE: "Read the message in the bottle",
	Look.CLAM: "Open the clam", Look.IDOL: "Take the idol", Look.GEM: "Dig out the ruby",
}


func _ready() -> void:
	add_to_group("finds")
	var model := LowPoly.new(int(position.x * 7.0 + position.z))
	match look:
		Look.CHEST: draw_chest(model, 0.0)
		Look.CRATE:
			Buildings.crate(model, Vector3(0.0, 0.4, 0.0), 0.85)
			Buildings.crate(model, Vector3(0.75, 0.28, 0.35), 0.6)
		Look.BOTTLE:
			model.place = Transform3D(Basis(Vector3.BACK, 1.2), Vector3(0.0, 0.12, 0.0))
			model.glow = 0.35
			model.spar(Vector3.ZERO, Vector3(0.0, 0.34, 0.0), 0.12, 0.12, Color("7fcfa6"), 7)
			model.spar(Vector3(0.0, 0.34, 0.0), Vector3(0.0, 0.56, 0.0), 0.11, 0.05, Color("7fcfa6"), 7)
			model.spar(Vector3(0.0, 0.56, 0.0), Vector3(0.0, 0.62, 0.0), 0.05, 0.05, WOOD, 6)
			model.spar(Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.36, 0.0), 0.07, 0.07, Color("f3e6c2"), 6)
		Look.CLAM:
			var shell := Basis.from_scale(Vector3.ONE * 1.5)
			model.place = Transform3D(shell, Vector3.ZERO)
			model.ball(Vector3(0.0, 0.08, 0.0), Vector3(0.95, 0.3, 0.75), Color("c9b6c4"), 8, 0.05)
			model.place = Transform3D(Basis(Vector3.RIGHT, -0.7) * shell, Vector3(0.0, 0.36, -0.45))
			model.ball(Vector3(0.0, 0.05, 0.3), Vector3(0.95, 0.22, 0.75), Color("ddccd8"), 8, 0.05)
			model.place = Transform3D(shell, Vector3.ZERO)
			model.glow = 0.4
			model.ball(Vector3(0.0, 0.28, 0.05), Vector3.ONE * 0.2, Color("f4f6fb"), 7)
		Look.IDOL:
			model.glow = 0.7
			const GOLD := Color("ffc52e")
			model.box(Vector3(0.0, 0.08, 0.0), Vector3(0.36, 0.16, 0.36), GOLD.darkened(0.2))
			model.ball(Vector3(0.0, 0.34, 0.0), Vector3(0.32, 0.42, 0.26), GOLD, 7)
			model.ball(Vector3(0.0, 0.66, 0.0), Vector3(0.36, 0.34, 0.3), GOLD, 7)
			for side: float in [-1.0, 1.0]:
				model.box(Vector3(0.18 * side, 0.36, 0.06), Vector3(0.08, 0.26, 0.1), GOLD)
				model.box(Vector3(0.08 * side, 0.68, 0.14), Vector3(0.07, 0.07, 0.05), DARK)
		Look.GEM:
			model.ball(Vector3(0.0, 0.1, 0.0), Vector3(0.9, 0.5, 0.8), Color("4b4544"), 7, 0.2)
			model.glow = 0.6
			for i in 4:
				var out := Vector3(cos(i * 1.7) * 0.24, 0.34, sin(i * 1.7) * 0.24)
				model.spar(out * 0.6, out * 2.3, 0.17, 0.0, Color("e0304a"), 5)
	model.add_to(self, "Model")
	spot = Spot.make(_prompts[look], Vector3.UP * 0.4, wanted.emit.bind(self), 3.0)
	add_child(spot)


## Takes it away for a while.
func vanish() -> void:
	hide()
	if minutes_until_back > 0.0:
		get_tree().create_timer(minutes_until_back * 60.0, false).timeout.connect(show)


## `open` tips the lid back, in radians.
static func draw_chest(model: LowPoly, open: float) -> void:
	model.box(Vector3(0.0, 0.3, 0.0), Vector3(1.1, 0.6, 0.7), WOOD, LowPoly.PLANKS_Y)
	for x: float in [-0.42, 0.42]:
		model.box(Vector3(x, 0.3, 0.0), Vector3(0.1, 0.63, 0.74), BRASS)
	if open > 0.0:
		model.glow = 0.3
		for i in 14:
			model.ball(Vector3(-0.4 + 0.8 * fmod(i * 0.37, 1.0), 0.6 + 0.08 * sin(i * 2.0), -0.22 + 0.44 * fmod(i * 0.61, 1.0)), Vector3(0.24, 0.12, 0.24), Color("ffcf45"), 6)
		model.glow = 0.0
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.RIGHT, -open), Vector3(0.0, 0.6, -0.35))
	for i in 4: # a rounded lid
		var a := PI * i / 4.0
		var b := PI * (i + 1) / 4.0
		var from := Vector3(0.0, sin(a) * 0.3, 0.35 - cos(a) * 0.35)
		var to := Vector3(0.0, sin(b) * 0.3, 0.35 - cos(b) * 0.35)
		var half := Vector3(0.55, 0.0, 0.0)
		model.quad(from - half, from + half, to + half, to - half, WOOD.lightened(0.05), from + to - Vector3(0.0, 0.0, 0.7), LowPoly.PLANKS_X * 0.6)
		for side: float in [-1.0, 1.0]:
			model.triangle(from + half * side, to + half * side, Vector3(0.55 * side, 0.0, 0.35), WOOD, Vector3(side, 0.0, 0.0))
			var strap := Vector3(0.42 * side, 0.0, 0.0)
			var wide := Vector3(0.05, 0.0, 0.0)
			model.quad(from * 1.04 + strap - wide, from * 1.04 + strap + wide, to * 1.04 + strap + wide, to * 1.04 + strap - wide, BRASS, from + to - Vector3(0.0, 0.0, 0.7))
	model.box(Vector3(0.0, -0.04, 0.71), Vector3(0.18, 0.2, 0.08), BRASS)
	model.place = before
