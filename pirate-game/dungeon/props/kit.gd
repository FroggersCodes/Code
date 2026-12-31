class_name Kit
## Models that get used over and over, like urns and barrels. Each one only gets drawn once. A room
## asks for what it'll need while it's being dug, so the drawing happens on another thread.

static var _meshes: Dictionary[StringName, ArrayMesh] = {}
static var _drafts: Dictionary[StringName, SurfaceTool] = {}
static var _lock := Mutex.new()


## Draws something now, to be used later. Any thread can call this.
static func draft(title: StringName, draw: Callable) -> void:
	_lock.lock()
	var is_new := title not in _meshes and title not in _drafts
	if is_new:
		_drafts[title] = null # so nobody else starts on it
	_lock.unlock()
	if is_new:
		var done := _sketch(title, draw)
		_lock.lock()
		_drafts[title] = done
		_lock.unlock()


## The finished model. Only for the main thread.
static func mesh(title: StringName, draw: Callable) -> ArrayMesh:
	if title not in _meshes:
		_lock.lock()
		var done: SurfaceTool = _drafts.get(title)
		_drafts.erase(title)
		_lock.unlock()
		_meshes[title] = (done if done else _sketch(title, draw)).commit()
	return _meshes[title]


## The same, ready to put somewhere.
static func part(title: StringName, draw: Callable) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh(title, draw)
	return instance


static func _sketch(title: StringName, draw: Callable) -> SurfaceTool:
	var model := MeshMaker.new(hash(title) % 1000)
	draw.call(model)
	return model.prepare()
