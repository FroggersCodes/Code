class_name LurkerRoom
extends GauntletRoom
## A long corridor under the sea, where the traps are alive. Three of the four kinds, one after another.

enum Lurker { EELS, CLAMS, JETS, STINGERS }

const WARNINGS := {Lurker.EELS: "an eel looks out before it bites", Lurker.CLAMS: "a clam shivers before it shuts",
		Lurker.JETS: "stay close to the mouth that's blowing", Lurker.STINGERS: "walk under a jellyfish when it's high"}
const GAPS := {Lurker.EELS: 2.5, Lurker.CLAMS: 2.35, Lurker.JETS: 3.5, Lurker.STINGERS: 2.9}


func _draft_traps() -> void:
	EelTrap.draft()
	ClamTrap.draft()
	JetTrap.draft()


func _lay(kind: int, from: float, long: float) -> void:
	var count := maxi(floori(long / GAPS[kind]), 2)
	var space := long / count
	var ahead: float = {Lurker.EELS: EelTrap.EVERY * 0.27, Lurker.CLAMS: ClamTrap.EVERY / 3.0, Lurker.JETS: JetTrap.EVERY * 0.45, Lurker.STINGERS: StingTrap.EVERY / 3.0}[kind]
	var side := 1.0 if random.randf() < 0.5 else -1.0
	for i in count:
		var z := from - space * (i + 0.5)
		_places.append({"kind": kind, "z": z, "beat": ahead * i + random.randf_range(0.0, 0.12), "side": side})
		side = -side
		take(Vector2(0.0, z), 3.6, false)


func _make_trap(place: Dictionary) -> Trap:
	match place.kind:
		Lurker.EELS: return EelTrap.new()
		Lurker.CLAMS: return ClamTrap.new()
		Lurker.STINGERS: return StingTrap.new()
	var jet := JetTrap.new()
	jet.side = place.side
	return jet


func _tip(kind: int) -> String:
	return WARNINGS[kind]
