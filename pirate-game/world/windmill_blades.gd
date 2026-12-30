@tool
extends MeshInstance3D
## Turns the windmill.

func _process(delta: float) -> void:
	rotate_object_local(Vector3.BACK, -0.5 * delta)
