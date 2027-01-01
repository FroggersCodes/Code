class_name MirrorRoom
extends RiddleRoom
## A light, four pearls in mirrors, and a shell that's shut. Turn the mirrors so the light goes through every pearl
## before it gets to the shell. Each mirror only points three ways.

const MIRRORS := 4
const WAYS := 3
const RING := 5.9 # metres from the middle
const AT_SHELL := 9 # what a mirror points at, if it isn't another mirror
const AT_WELL := 8
const HIGH := RiddleProps.HIGH

var order: Array[int] = [0, 1, 2, 3] # the way that works
var ways: Array[Array] = [[], [], [], []] # what each mirror can point at
var turned: Array[int] = [0, 0, 0, 0]

var _spots: Array[Vector2] = []
var _well := Vector2.ZERO
var _shell := Vector2.ZERO
var _heads: Array[Node3D] = []
var _rays: Array[LightRay] = []
var _glows: Array[OmniLight3D] = []
var _lids: Array[Node3D] = []
var _open := 0.0
var _was_told := false # that the shell wants more


func _design() -> void:
	super()
	Kit.draft(&"mirror_stand", RiddleProps.mirror_stand)
	Kit.draft(&"mirror", RiddleProps.mirror)
	Kit.draft(&"light_well", RiddleProps.light_well)
	Kit.draft(&"lock_shell", _draw_lid)
	var door := plan.doors[0].at.normalized()
	var ring: Array[Vector2] = []
	for i in 6:
		ring.append(door.rotated(TAU * (i + 0.5) / 6.0) * RING)
	_well = ring.pop_at(0 if random.randf() < 0.5 else 5)
	_shell = ring.pop_at(random.randi_range(1, 3))
	_spots = ring
	for spot: Vector2 in _spots + ([_well, _shell] as Array[Vector2]):
		take(spot, 0.9)
		add_post(on_floor(spot), 0.42, 1.3)
	for i in range(MIRRORS - 1, 0, -1):
		var other := random.randi_range(0, i)
		var swap := order[i]
		order[i] = order[other]
		order[other] = swap
	for i in MIRRORS:
		var mirror := order[i]
		var right := order[i + 1] if i + 1 < MIRRORS else AT_SHELL
		var others: Array[int] = []
		if i > 1:
			others.append(AT_WELL)
		for each in order:
			if each not in [mirror, right]:
				others.append(each)
		if right != AT_SHELL:
			others.append(AT_SHELL)
		ways[mirror] = [right]
		while ways[mirror].size() < WAYS:
			ways[mirror].insert(random.randi_range(0, ways[mirror].size()), others.pop_at(random.randi() % others.size()))
		turned[mirror] = (ways[mirror].find(right) + random.randi_range(1, WAYS - 1)) % WAYS
	_keep_room_for_the_prize()


static func _draw_lid(part: MeshMaker) -> void:
	PalaceProps.shell(part, 1.15, Color("c9a99a"), 0.3)


func _fill() -> void:
	super()
	var well := Kit.part(&"light_well", RiddleProps.light_well)
	well.transform = Transform3D(Basis(Vector3.UP, _facing(_well, _spots[order[0]])), on_floor(_well))
	add_child(well)
	for i in MIRRORS:
		var stand := Kit.part(&"mirror_stand", RiddleProps.mirror_stand)
		stand.position = on_floor(_spots[i])
		add_child(stand)
		var head := Node3D.new()
		head.position = on_floor(_spots[i], HIGH)
		head.rotation.y = _facing(_spots[i], _place(ways[i][turned[i]]))
		head.add_child(Kit.part(&"mirror", RiddleProps.mirror))
		_heads.append(head)
		add_child(head)
		add_child(Spot.make("Turn the mirror", on_floor(_spots[i], 1.2), _try_to_turn.bind(i), 2.4))
		_glows.append(_make_glow(_spots[i]))
	_glows.append(_make_glow(_shell))
	for half in 2:
		var lid := Node3D.new()
		lid.transform = Transform3D(Basis(Vector3.UP, _facing(_shell, Vector2.ZERO) + half * PI), on_floor(_shell, 0.45))
		lid.add_child(Kit.part(&"lock_shell", _draw_lid))
		_lids.append(lid)
		add_child(lid)
	for i in MIRRORS + 1:
		var ray := LightRay.new()
		_rays.append(ray)
		add_child(ray)
	_follow_the_light(true)


func _make_glow(spot: Vector2) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = Color("a8fff0")
	light.omni_range = 4.5
	light.light_energy = 1.4
	light.position = on_floor(spot, HIGH + 0.5)
	light.hide()
	add_child(light)
	return light


func _place(what: int) -> Vector2:
	return _shell if what == AT_SHELL else _well if what == AT_WELL else _spots[what]


func _facing(from: Vector2, to: Vector2) -> float:
	return atan2(to.x - from.x, to.y - from.y)


func meet() -> void:
	dungeon.explain("Turn the mirrors. The light has to go through all four pearls before it gets to the shell.", 9.0)


func _try_to_turn(which: int) -> void:
	if not is_solved:
		tell(&"light", which * WAYS + (turned[which] + 1) % WAYS)


func knows(what: StringName, which: int) -> bool:
	return what == &"light" and which < MIRRORS * WAYS or super(what, which)


func allows(what: StringName, which: int) -> bool:
	return not is_solved if what == &"light" else super(what, which)


@warning_ignore("integer_division")
func on_told(what: StringName, value: int) -> void:
	super(what, value)
	if what == &"light" and not is_solved:
		turned[value / WAYS] = value % WAYS
		made_noise.emit("grind", _heads[value / WAYS].global_position, 1.9)
		_follow_the_light(false)


func sum_up() -> int:
	var sum := 0
	for i in MIRRORS:
		sum |= turned[i] << i * 2
	return sum


func catch_up(sum: int) -> void:
	for i in MIRRORS:
		turned[i] = mini(sum >> i * 2 & 3, WAYS - 1)
	_follow_the_light(true)


## Which mirrors it goes through, in order. The last number says where it ends up.
func route() -> Array[int]:
	var list: Array[int] = [order[0]]
	while true:
		var next: int = ways[list[-1]][turned[list[-1]]]
		list.append(next)
		if next >= AT_WELL or list.count(next) > 1:
			break
	return list


func _follow_the_light(is_quiet: bool) -> void:
	var list := route()
	var last := on_floor(_well, HIGH)
	for i in _rays.size():
		_rays[i].visible = i < list.size()
		if i < list.size():
			var to := on_floor(_place(list[i]), HIGH)
			_rays[i].reach(last, to)
			last = to
	for i in MIRRORS:
		_glows[i].visible = i in list
	_glows[MIRRORS].visible = list[-1] == AT_SHELL
	if is_quiet:
		return
	made_noise.emit("chime", _heads[list[-2]].global_position, 0.7 + list.size() * 0.1)
	if list[-1] != AT_SHELL:
		return
	if list.size() == MIRRORS + 1:
		tell(&"solved")
	else:
		var left := MIRRORS + 1 - list.size()
		say("It opens a crack, and shuts again. The light missed %s." % ("a pearl" if left == 1 else "%d pearls" % left), Hud.BAD, 4.0)
		made_noise.emit("snap", to_global(on_floor(_shell, 0.6)), 0.8)
		_open = 0.35
		if not _was_told: # the first one's free
			_was_told = true
		else:
			_mistake()


func update(delta: float) -> void:
	super(delta)
	_open = move_toward(_open, 1.0 if is_solved else 0.0, delta * 0.8)
	for lid in _lids:
		lid.get_child(0).rotation.x = lerpf(-0.12, 1.0, smoothstep(0.0, 1.0, _open))
	for i in MIRRORS:
		var goal := _facing(_spots[i], _place(ways[i][turned[i]]))
		_heads[i].rotation.y = lerp_angle(_heads[i].rotation.y, goal, 1.0 - exp(-7.0 * delta))
