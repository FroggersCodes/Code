class_name Quests
extends Node
## The story: who's asked you to do what, and where to go next. It works that out from what your captain has done, so
## it doesn't matter which order you do things in. What everybody says is in story/words.txt.

signal moved_on # there's something new to do
signal found_page(number: int, is_from_friend: bool) # a page of Captain Bell's log
signal gave_map # the castaway's got a treasure map for you
signal scene(who: Storyteller, lines: Array[Tale.Line], then: Callable) # somebody's going to tell you something
signal takes_on(mate: Shipmate) # somebody's joining your crew
signal finished(job: Job) # you've done one of the jobs in the villages

## Everything there is to do in the story. Each one has a name in NAMES, which is what it's called in words.txt.
enum Job { SALTWICK, GANNET, HERON, EMBER, COOK, KING, MOUNTAIN, COURT, START, CREW }

const NAMES: Array[String] = ["saltwick", "gannet", "heron", "ember", "cook", "king", "mountain", "court", "start", "crew"]
## Who you have to talk to for each one. Nobody can help you with the totems.
const TELLERS: Array[String] = ["pell", "ines", "anselm", "granny", "wick", "granny", "", "", "mags", ""]
## The pages that were torn out. You get one from everybody, and there's one in each dungeon.
const TORN: Array[int] = [3, 4, 5, 6, 7, 8, 9]
const FIVE := 10 # her drawing of where the totems go
const YOURS := 11 # the first page that you write yourself
const IN_THE_MOUNTAIN := 7
const WITH_THE_KING := 9
const CINDER: Delve = preload("res://dungeon/delves/mount_cinder.tres")
const DROWNED: Delve = preload("res://dungeon/delves/drowned_court.tres")
const HINTS := 2 # how many times Granny Brine helps you with her riddle
const INES_PAYS := 150
const CLOSE := 200.0 # metres from somebody before they're on your compass
const BELLS := 3
const WIDOW := &"widow"

var tellers: Dictionary[String, Storyteller] = {}
## The stones on the Whispering Stones, which have to be woken in the right order.
var stones: Stones
## Gives you Captain Bell's map.
var give_map := Callable()
## Says whether you've still got Captain Bell's strongbox, and takes it out of your arms.
var has_box := func() -> bool: return false
var hand_over_box := func() -> bool: return false
## Says whether you've got a totem that isn't in its place yet.
var has_totem := func(_totem: Good) -> bool: return false
## Where your ship is, or what Mags wants you to shoot at.
var ship_at := func() -> Vector3: return Vector3.INF
## How the game starts.
var opening: Opening
## Where the Grinning Widow is.
var widow_at := func() -> Vector3: return Vector3.INF

var _captain: Captain
var _weather: Weather
var _sounds: Sounds
var _hud: Hud
var _shown := -1
var _hour := -1.0
var _times_asked := 0
var _latest := -1 # the job you last got further with
var _steps: Array[String] = []


func set_up(captain: Captain, folk: Folk, weather: Weather, sounds: Sounds, hud: Hud) -> void:
	_captain = captain
	_weather = weather
	_sounds = sounds
	_hud = hud
	tellers = folk.tellers
	for who in tellers:
		listen_to(who)
	if captain.riddles > 0 and not has_page(6): # an older save
		captain.pages.append(6)
	for job in NAMES.size():
		_steps.append(step(job as Job))


func listen_to(who: String) -> void:
	tellers[who].asked.connect(_on_asked.bind(who))
	tellers[who].person.voice = who


# --- How far you are ------------------------------------------------------------------

func has_page(number: int) -> bool:
	return number < TORN[0] or number in _captain.pages


## The dungeon that a job's about, for the two about totems.
static func delve_of(job: Job) -> Delve:
	return {Job.MOUNTAIN: CINDER, Job.COURT: DROWNED}.get(job)


## What you're doing for a job, by its name in words.txt. It's empty if there's nothing to do.
func step(job: Job) -> String:
	if _captain.lesson != "" and job < Job.START: # first things first
		return ""
	match job:
		Job.START:
			return opening.step() if opening and _captain.lesson not in ["find", "aboard"] else ""
		Job.CREW:
			if _captain.lesson != "":
				return _captain.lesson if _captain.lesson in ["find", "aboard"] else ""
			if not _captain.has_free_berth():
				return "" if _captain.ship.berths > Captain.FIRST_BERTHS else "brig"
			return "more" if _still_ashore() else ""
		Job.SALTWICK:
			if has_page(3):
				return ""
			return "dig" if _captain.bells_map() else "ask"
		Job.GANNET:
			if has_page(4):
				return ""
			if job not in _captain.asked:
				return "ask"
			return "carry" if has_box.call() else "hunt"
		Job.HERON:
			if has_page(5):
				return ""
			if job not in _captain.asked:
				return "ask"
			return "page" if stones and stones.is_open() else "stones"
		Job.EMBER:
			if Smithing.HAMMER in _captain.gear:
				if not has_page(IN_THE_MOUNTAIN):
					return "page"
				return "" if _captain.has_forged else "forge"
			if _captain.scroll_to(CINDER):
				return "door"
			return "answer" if _captain.riddles > HINTS else "riddle" if _captain.riddles > 0 else "ask"
		Job.COOK:
			return "ask" if has_page(IN_THE_MOUNTAIN) and not has_page(8) else ""
		Job.KING:
			if has_page(WITH_THE_KING) or not (_captain.has_forged and Smithing.HAMMER in _captain.gear):
				return ""
			if _captain.scroll_to(DROWNED):
				return "reef"
			if DROWNED in _captain.been_to:
				return "page"
			if pieces() >= Smithing.KEY_PIECES:
				return "key"
			return "pieces" if Shipmate.DOORMAN in _captain.crew else "knock"
		Job.MOUNTAIN, Job.COURT:
			var delve := delve_of(job)
			if delve.totem in _captain.totems:
				return ""
			if has_totem.call(delve.totem):
				return "place"
			if _captain.count_beaten(delve) == 0:
				return "" # you don't know that it's there
			if not _captain.scroll_to(delve):
				return "again"
			return "take" if _captain.count_beaten(delve) == Totems.FACES else "beat"
	return ""


## How much of the Key of the Drowned you've got.
func pieces() -> int:
	return _captain.stuff.get(Smithing.KEY_PIECE, 0)


func open_jobs() -> Array[Job]:
	var jobs: Array[Job] = []
	for job in NAMES.size():
		if step(job as Job) != "":
			jobs.append(job as Job)
	return jobs


## Somebody you haven't taken on yet.
func _still_ashore() -> bool:
	return Shipmate.EVERYONE.keys().any(func(id: String) -> bool: return id not in _captain.crew and Shipmate.of(id).home != "")


## The job in the corner of your screen: the one you picked, or the one you last got somewhere with, or -1.
func tracked() -> int:
	for job: int in [_captain.tracking, _latest]:
		if job >= 0 and job < NAMES.size() and step(job as Job) != "":
			return job
	var jobs := open_jobs()
	_latest = jobs[-1] if jobs else -1
	return _latest


func track(job: int) -> void:
	_captain.tracking = job


## Takes things the way they are now, without making news of any of it.
func catch_up() -> void:
	for job in NAMES.size():
		_steps[job] = step(job as Job)
	_latest = -1


## Shows a job in the corner until something else happens.
func follow(job: Job) -> void:
	catch_up()
	_latest = job
	_captain.tracking = -1


## Starts you off with whoever's closest.
func start_near(where: Vector3) -> void:
	if _latest >= 0 and step(_latest as Job) != "":
		return
	var closest := INF
	for job in open_jobs():
		var at := place_of(job)
		if at != Vector3.INF and World.flat_distance(at, where) < closest:
			closest = World.flat_distance(at, where)
			_latest = job


func title(job: int = tracked()) -> String:
	return Tale.line("quest.%s.title" % NAMES[job]) if job >= 0 else ""


## What to do next, in a few words.
func words(job: int = tracked()) -> String:
	if job < 0:
		return ""
	var numbers := {"count": pieces(), "all": Smithing.KEY_PIECES}
	if delve_of(job as Job):
		numbers = {"count": _captain.count_beaten(delve_of(job as Job)), "all": Totems.FACES}
	if opening:
		numbers.merge(opening.names())
	return Tale.line("quest.%s.%s" % [NAMES[job], step(job as Job)], numbers)


func update() -> void:
	for job in NAMES.size():
		var now := step(job as Job)
		if now != _steps[job]:
			_steps[job] = now
			if now != "":
				_latest = job
				if _captain.tracking != job: # the one you picked can wait, because this one's news
					_captain.tracking = -1
	var showing := hash([tracked(), words()])
	if showing != _shown:
		_hud.show_quest(title(), words(), _shown != -1)
		if _shown != -1 and tracked() >= 0:
			_sounds.play("chime", 0.8)
		_shown = showing
		moved_on.emit()
	if _hour > 23.0 and _weather.hour < 1.0 and (step(Job.EMBER) in ["riddle", "answer"] or step(Job.MOUNTAIN) == "again"):
		_strike_twelve()
	_hour = _weather.hour


# --- Where to go ----------------------------------------------------------------------

## Where you have to be for a job, or Vector3.INF if that's for you to work out. Scrolls have marks of their own.
func place_of(job: Job) -> Vector3:
	match step(job):
		"ask", "carry", "hello", "map", "join": return tellers[TELLERS[job]].global_position if TELLERS[job] in tellers else Vector3.INF
		"patch", "aboard": return ship_at.call()
		"gun": return opening.target()
		"find": return tellers[opening.second().id].global_position
		"page": return stones.global_position if job == Job.HERON else tellers["granny"].global_position
		"stones": return stones.global_position
		"hunt": return widow_at.call()
		"answer": return _mountain()
		"again": return _mountain() if job == Job.MOUNTAIN else Vector3.INF
	return Vector3.INF


func _mountain() -> Vector3:
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		if gate.delve == CINDER:
			return gate.global_position
	return Vector3.INF


func _label_for(job: Job) -> String:
	match step(job):
		"hunt": return "The Grinning Widow"
		"stones": return "The Whispering Stones"
		"page": return "The altar" if job == Job.HERON else "Granny Brine"
		"answer", "again": return "Where the mountain smokes"
		"patch", "aboard": return "Your ship"
		"gun": return "The barrel"
		"find": return opening.second().called
	return {"pell": "Tam Pell", "ines": "Ines Marrow", "anselm": "Brother Anselm", "granny": "Granny Brine", "wick": "Crab Cay", "mags": "Mags Tarrow"}[TELLERS[job]]


func compass_marks(from: Vector3) -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	var yours := tracked()
	for job in open_jobs():
		var at := place_of(job)
		if at == Vector3.INF:
			continue
		var away := World.flat_distance(at, from)
		if away > 4.0 and (job == yours or away < CLOSE and step(job) == "ask"):
			marks.append({"at": at, "kind": Compass.Kind.QUEST, "label": _label_for(job)})
	return marks


func _strike_twelve() -> void:
	_hud.say("Midnight.", Hud.PLAIN, 4.0)
	for i in BELLS:
		_sounds.play("toll", 0.7, 0.8)
		await get_tree().create_timer(1.5, false).timeout


# --- Pages ----------------------------------------------------------------------------

## A page of the log is yours.
func find_page(number: int, is_from_friend := false) -> void:
	if has_page(number):
		return
	_captain.pages.append(number)
	if number == 3 and _captain.bells_map():
		_captain.scrolls.erase(_captain.bells_map())
	found_page.emit(number, is_from_friend)
	if number in [3, 4, 5] and not is_from_friend:
		finished.emit((number - 3) as Job)


## A friend you're playing with has done one of these, so if you were doing it too, it's done for you as well.
func friend_finished(job: Job) -> void:
	if job <= Job.HERON and job in _captain.asked and step(job) != "":
		if job == Job.GANNET:
			_captain.gold += INES_PAYS
		find_page(3 + job, true)


# --- Talking --------------------------------------------------------------------------

func _on_asked(who: String) -> void:
	if who == Opening.GUIDE:
		opening.ask()
		return
	if Shipmate.of(who):
		_ask_hand(Shipmate.of(who))
		return
	if _captain.lesson != "" and who != "wick":
		tell(who, "early")
		return
	match who:
		"pell": _ask_pell()
		"ines": _ask_ines()
		"anselm": _ask_anselm()
		"granny": _ask_granny()
		"wick": _ask_wick()


func _tell(who: String, what: String, then := Callable()) -> void:
	tell(who, what, then)


func tell(who: String, what: String, then := Callable(), names := {}) -> void:
	scene.emit(tellers[who], Tale.scene("%s.%s" % [who, what], names), then)


## Somebody who'd like to join a ship, if there's anywhere for them to sleep.
func _ask_hand(mate: Shipmate) -> void:
	if _captain.lesson != "" and (_captain.lesson != "find" or mate != opening.second()):
		tell(mate.id, "early")
	elif _captain.has_free_berth():
		tell(mate.id, "hello", func() -> void: takes_on.emit(mate))
	else:
		tell(mate.id, "full")


## What they say when there's nothing left to do. They've all seen what's on your railing.
func _after(who: String) -> void:
	if _captain.totems.size() >= Totems.ALL.size():
		_tell(who, "totems")
	elif who != "granny":
		_tell(who, "after")
	else:
		_times_asked += 1
		_tell(who, "after.2" if _times_asked % 2 == 0 else "after.1")


func _take_job(job: Job) -> void:
	if job not in _captain.asked:
		_captain.asked.append(job)


func _ask_pell() -> void:
	match step(Job.SALTWICK):
		"ask":
			_tell("pell", "hello", func() -> void:
				_take_job(Job.SALTWICK)
				give_map.call())
		"dig": _tell("pell", "dig")
		_: _after("pell")


func _ask_ines() -> void:
	match step(Job.GANNET):
		"ask": _tell("ines", "hello", _take_job.bind(Job.GANNET))
		"hunt": _tell("ines", "hunt")
		"carry":
			if hand_over_box.call():
				_tell("ines", "open", func() -> void:
					_captain.gold += INES_PAYS
					find_page(4))
			else:
				_tell("ines", "carry")
		_: _after("ines")


func _ask_anselm() -> void:
	match step(Job.HERON):
		"ask": _tell("anselm", "hello", _take_job.bind(Job.HERON))
		"stones", "page": _tell("anselm", "stones")
		_: _after("anselm")


## She has something to say whatever you've been up to.
func _ask_granny() -> void:
	if step(Job.EMBER) == "page":
		_tell("granny", "page.7", find_page.bind(IN_THE_MOUNTAIN))
		return
	if step(Job.KING) == "page":
		_tell("granny", "page.9", find_page.bind(WITH_THE_KING))
		return
	match step(Job.EMBER):
		"ask":
			_tell("granny", "riddle", func() -> void:
				_heard_it()
				find_page(6))
			return
		"riddle":
			_tell("granny", "hint.%d" % _captain.riddles, _heard_it)
			return
		"answer":
			scene.emit(tellers["granny"], Tale.scene("granny.hint.%d" % HINTS).slice(0, 1), Callable())
			return
		"door":
			_tell("granny", "door")
			return
		"forge":
			_tell("granny", "hammer")
			return
	match step(Job.KING):
		"knock": _tell("granny", "king")
		"pieces":
			_times_asked += 1
			_tell("granny", "pieces.%d" % (1 + _times_asked % 2))
		"key": _tell("granny", "key")
		"reef": _tell("granny", "reef")
		_: _after("granny")


func _ask_wick() -> void:
	var wick := tellers["wick"] as Castaway
	if not _captain.met_castaway and _captain.has_room_for_scrolls():
		_captain.met_castaway = true
		_tell("wick", "map", func() -> void:
			gave_map.emit())
		return
	if step(Job.COOK) == "ask":
		_tell("wick", "ask", func() -> void:
			wick.prompt = Castaway.FRIEND
			find_page(8))
		return
	_times_asked += 1
	if has_page(8) and _times_asked % 2 == 1:
		_after("wick")
	elif not has_page(8) and _times_asked % 3 == 1:
		_tell("wick", "before")
	else:
		var tips := Tale.scene("wick.tips")
		@warning_ignore("integer_division")
		var tip := tips[(_times_asked / 2) % tips.size()]
		scene.emit(wick, [tip] as Array[Tale.Line], Callable())
		if "on fire" in tip.text:
			_captain.hear_of(CINDER)


func _heard_it() -> void:
	_captain.riddles += 1
	_captain.hear_of(CINDER)
