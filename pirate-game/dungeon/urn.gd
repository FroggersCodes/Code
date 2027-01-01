class_name Urn
extends Breakable
## Old pots that skeletons keep their savings in. Smash them.


static func make(where: Transform3D, is_jar: bool, is_drowned := false) -> Urn:
	var urn := Urn.new()
	urn.transform = where
	if is_drowned:
		urn.add_child(Kit.part(&"sea_jar", DrownedProps.jar) if is_jar else Kit.part(&"sea_urn", DrownedProps.urn))
	else:
		urn.add_child(Kit.part(&"jar", Props.jar) if is_jar else Kit.part(&"urn", Props.urn))
	return urn


func _ready() -> void:
	super()
	add_box(Vector3(0.45, 0.7, 0.45))
	broken.connect(func() -> void:
		Burst.shards(get_parent(), position + Vector3.UP * 0.35 * scale.y, Props.CLAY, 14, 0.9)
		hide())
