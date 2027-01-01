@tool
class_name Shipmate
extends RefCounted
## Somebody who can join your crew. Everyone you can find is in EVERYONE, and what they say is in story/words.txt.

enum Knack { NONE, NETS, GUNS, TOOLS, SAILS, HERBS, NIGHTS }

## Who they are: what they're called, what they look like, where you find them, and what they're good at.
const EVERYONE: Dictionary[String, Dictionary] = {
	"mags": {"name": "Mags Tarrow", "kind": Outfit.Kind.FISHER, "look": 1, "home": "", "knack": Knack.NETS},
	"cobb": {"name": "Dunstan Cobb", "kind": Outfit.Kind.GUNNER, "look": 2, "home": "Saltwick", "knack": Knack.GUNS},
	"sal": {"name": "Sal Whitlock", "kind": Outfit.Kind.TOPHAND, "look": 3, "home": "Gannet Cove", "knack": Knack.SAILS},
	"tobias": {"name": "Tobias Rusk", "kind": Outfit.Kind.APPRENTICE, "look": 4, "home": "Port Ember", "knack": Knack.TOOLS},
	"edda": {"name": "Edda", "kind": Outfit.Kind.NOVICE, "look": 5, "home": "Heron's Rest", "knack": Knack.HERBS},
	"tull": {"name": "Ambrose Tull", "kind": Outfit.Kind.SKELETON, "look": 6, "home": "", "knack": Knack.NIGHTS},
}
const DOORMAN := "tull" # he's been dead for so long that he doesn't need a berth

var id := ""
var called := ""
var kind := Outfit.Kind.SAILOR
var look := 0
var home := ""
var knack := Knack.NONE

static var _known: Dictionary[String, Shipmate] = {}


## Null if there's nobody by that name.
static func of(which: String) -> Shipmate:
	if not EVERYONE.has(which):
		return null
	if not _known.has(which):
		var facts := EVERYONE[which]
		var mate := Shipmate.new()
		mate.id = which
		mate.called = facts.name
		mate.kind = facts.kind
		mate.look = facts.look
		mate.home = facts.home
		mate.knack = facts.knack
		_known[which] = mate
	return _known[which]


static func all_of(which: Array[String]) -> Array[Shipmate]:
	var list: Array[Shipmate] = []
	for each in which:
		if of(each):
			list.append(of(each))
	return list


## Who you can find in a village, or null.
static func living_in(village: String) -> Shipmate:
	for which in EVERYONE:
		if village != "" and EVERYONE[which].home == village:
			return of(which)
	return null


## The short version, for shouting.
func first_name() -> String:
	return called.get_slice(" ", 0)
