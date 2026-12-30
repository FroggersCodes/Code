@tool
class_name Temple
extends Sight
## A stepped stone temple with a golden idol on top. The stairs face +Z.

const STONE := Color("8f9080")
const MOSS := Color("6f8257")
const TIERS := 4
const TIER_HEIGHT := 1.6

@export var idol: Good


func _build() -> void:
	for i in TIERS:
		var wide := 15.0 - i * 3.0
		var y := i * TIER_HEIGHT
		_model.box(Vector3(0.0, y + TIER_HEIGHT * 0.5 - (1.5 if i == 0 else 0.0), 0.0), Vector3(wide, TIER_HEIGHT + (3.0 if i == 0 else 0.0), wide), STONE.darkened(0.05 * (i % 2)))
		_model.box(Vector3(0.0, y + TIER_HEIGHT - 0.12, 0.0), Vector3(wide + 0.3, 0.26, wide + 0.3), MOSS)
		_solid_box(Vector3(0.0, y + TIER_HEIGHT * 0.5 - 1.5, 0.0), Vector3(wide, TIER_HEIGHT + 3.0, wide))
	var top := TIERS * TIER_HEIGHT
	var edge := (15.0 - (TIERS - 1) * 3.0) * 0.5

	# The staircase, with a smooth ramp underneath so you can run up it.
	var foot := Vector3(0.0, _ground(0.0, edge + 9.0) - 0.05, edge + 9.0)
	var steps := int((top - foot.y) / 0.3)
	for i in steps:
		var t := (i + 0.5) / steps
		_model.box(Vector3(0.0, lerpf(foot.y, top, t) - 0.35, lerpf(foot.z, edge - 0.2, t)), Vector3(3.0, 0.9, 9.4 / steps + 0.1), STONE.lightened(0.06 * (i % 2)))
	for side: float in [-1.0, 1.0]:
		_model.quad(Vector3(1.85 * side, foot.y - 0.6, foot.z), Vector3(1.85 * side, foot.y + 0.5, foot.z), Vector3(1.85 * side, top + 0.5, edge),
				Vector3(1.85 * side, top - 2.0, edge), MOSS, Vector3(side, 0.0, 0.0))
		_model.spar(Vector3(1.7 * side, foot.y + 0.35, foot.z), Vector3(1.7 * side, top + 0.35, edge), 0.26, 0.26, STONE.darkened(0.1), 4)
		_solid_ramp(foot + Vector3(1.7 * side, 0.6, 0.0), Vector3(1.7 * side, top + 0.6, edge), 0.45, 0.8)
	_solid_ramp(foot, Vector3(0.0, top + 0.06, edge + 0.2), 3.0) # a touch high, so there's no lip at the top

	# The shrine on top.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var pillar := Vector3(corner.x * 2.2, top, corner.y * 2.2)
		_model.box(pillar + Vector3.UP * 1.5, Vector3(0.6, 3.0, 0.6), STONE)
		_model.box(pillar + Vector3.UP * 0.15, Vector3(0.9, 0.3, 0.9), MOSS)
		_solid_box(pillar + Vector3.UP * 1.5, Vector3(0.7, 3.0, 0.7))
	_model.box(Vector3(0.0, top + 3.2, 0.0), Vector3(6.0, 0.5, 6.0), STONE.darkened(0.08))
	_model.box(Vector3(0.0, top + 3.7, 0.0), Vector3(4.2, 0.6, 4.2), MOSS)
	_model.box(Vector3(0.0, top + 0.5, -0.4), Vector3(1.3, 1.0, 1.0), STONE.lightened(0.08))
	_solid_box(Vector3(0.0, top + 0.5, -0.4), Vector3(1.3, 1.0, 1.0))
	_hide_find(Find.Look.IDOL, Vector3(0.0, top + 1.0, -0.4)).good = idol
	for side: float in [-1.0, 1.0]:
		_model.spar(Vector3(2.6 * side, foot.y - 0.3, foot.z), Vector3(2.6 * side, foot.y + 1.6, foot.z), 0.2, 0.26, STONE, 6)
		_add_fire(Vector3(2.6 * side, foot.y + 1.6, foot.z), 0.8)
	island.keep_clear(position.x, position.z, 10.0)
	var before := transform * Vector3(0.0, 0.0, foot.z)
	island.keep_clear(before.x, before.z, 5.0)


func _ready() -> void:
	add_to_group("temples")
