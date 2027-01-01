class_name ShellRoom
extends BellRoom
## Four shells that sing you a tune. It works just like the bells in the mountain, but you blow into them.

const MOUTH := Vector3(0.0, 1.3, 0.42) # of a shell on its stand


func _draft_bells() -> void:
	Kit.draft(&"conch", _draw_conch)
	Kit.draft(&"shell_glow", RiddleProps.shell_glow)
	Kit.draft(&"shell_stand", RiddleProps.shell_stand)


static func _draw_conch(part: MeshMaker) -> void:
	part.place = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	DrownedProps.conch(part, 1.0)


func _draw_stand(spot: Vector2) -> void:
	add_post(on_floor(spot), 0.55, 1.5)


func _hang_bell(which: int) -> Node3D:
	var stand := Kit.part(&"shell_stand", RiddleProps.shell_stand)
	stand.transform = _frame_at(_spots[which])
	add_child(stand)
	var shell := Node3D.new()
	shell.transform = _frame_at(_spots[which]).translated_local(Vector3(0.0, 1.5, 0.0))
	var part := Kit.part(&"conch", _draw_conch)
	part.scale = Vector3.ONE * lerpf(1.15, 0.8, which / 3.0) # deeper ones are bigger
	shell.add_child(part)
	return shell


func _make_band(which: int, bell: Node3D) -> MeshInstance3D:
	var band := Props.glowing(Kit.mesh(&"shell_glow", RiddleProps.shell_glow), Color(COLORS[which], 0.35))
	band.position = Vector3(0.0, -0.42, 0.0) # round its foot
	band.scale = Vector3.ONE * 1.25
	bell.add_child(band)
	return band


func _words() -> Array[String]:
	return ["Blow into the shell", "Listen to the shells", "The shells will sing you a tune. Blow into them in the same order."]


func _sound(which: int) -> void:
	made_noise.emit("conch", _bells[which].global_position, NOTES[which])
	Burst.bubbles(self, _bells[which].position, _frame_at(_spots[which]).basis.z + Vector3.UP * 0.6, 0.7, 12)
