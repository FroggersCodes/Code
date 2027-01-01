class_name SeaLamps
## What gives light under the sea: torch coral in the gardens, pearls in the palace, and lures in the deep.

const Look := Hollow.Look


## Draws one that stands on the floor at the model's place. Returns where its light goes, in the room.
static func standing(model: MeshMaker, look: Look, tint: Color) -> Vector3:
	tint = strong(tint)
	match look:
		Look.REEF:
			ReefProps.torch_coral(model, tint)
			return model.place * Vector3(0.0, 1.85, 0.15)
		Look.PALACE:
			PalaceProps.pearl_lamp(model, 1.35, tint)
			return model.place * Vector3(0.0, 1.8, 0.0)
	var bulb := AbyssProps.lure(model, Vector3.ZERO, 2.3, tint, 1.35)
	AbyssProps.lure(model, Vector3(0.3, 0.0, 0.1), 1.3, tint, 0.9)
	return model.place * (bulb + Vector3(0.0, -0.1, 0.25))


## The same for one that's on a wall behind the model's place.
static func on_wall(model: MeshMaker, look: Look, tint: Color) -> Vector3:
	tint = strong(tint)
	match look:
		Look.REEF:
			ReefProps.wall_torch(model, tint)
			return model.place * Vector3(0.0, 0.3, 0.7)
		Look.PALACE:
			PalaceProps.pearl_sconce(model, tint)
			return model.place * Vector3(0.0, 0.3, 0.55)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0.0, -0.3, 0.0))
	var bulb := AbyssProps.lure(model, Vector3.ZERO, 0.8, tint, 1.0)
	bulb = model.place * bulb
	model.place = before
	return bulb + before.basis * Vector3(0.0, 0.0, 0.2)


## What something has to be painted for its glow to look like `tint`. Bright things all look white otherwise.
static func strong(tint: Color) -> Color:
	return Color.from_hsv(tint.h, minf(tint.s * 1.9, 0.9), tint.v)
