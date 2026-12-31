class_name FrontDoor
extends Node
## Asks your router to let friends in from outside your home. Lots of routers do it by themselves when
## a game asks nicely, which is called UPnP. It can take a few seconds, so it happens on another thread.

signal answered

const WAIT := 2000 # milliseconds

enum State { SHUT, ASKING, OPEN, REFUSED }

var state := State.SHUT
## Your address on the internet, once the door's open.
var address := ""

var _port := 0
var _thread: Thread
var _router: UPNP


func open(port: int) -> void:
	shut()
	_port = port
	state = State.ASKING
	_thread = Thread.new()
	_thread.start(_ask.bind(port))


func shut() -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	if state == State.OPEN and _router:
		_router.delete_port_mapping(_port, "UDP")
	_router = null
	address = ""
	state = State.SHUT


func _process(_delta: float) -> void:
	if not _thread or _thread.is_alive():
		return
	address = _thread.wait_to_finish()
	_thread = null
	state = State.OPEN if address != "" else State.REFUSED
	answered.emit()


func _exit_tree() -> void:
	shut()


## Runs on the other thread. Returns your address on the internet, or "" if it didn't work.
func _ask(port: int) -> String:
	var router := UPNP.new()
	if router.discover(WAIT) != UPNP.UPNP_RESULT_SUCCESS or not router.get_gateway() or not router.get_gateway().is_valid_gateway():
		return ""
	if router.add_port_mapping(port, port, "Pirate Game", "UDP") != UPNP.UPNP_RESULT_SUCCESS:
		return ""
	var outside := router.query_external_address()
	if not is_public(outside):
		router.delete_port_mapping(port, "UDP")
		return ""
	_router = router
	return outside


## False for addresses that only work inside a home, or that an internet company shares between
## lots of homes. Nobody can reach those from outside.
static func is_public(where: String) -> bool:
	if where.count(".") != 3 or not where.is_valid_ip_address():
		return false
	var a := int(where.get_slice(".", 0))
	var b := int(where.get_slice(".", 1))
	return not (a in [0, 10, 127] or a >= 224 or a == 192 and b == 168 or a == 169 and b == 254 or a == 172 and b >= 16 and b < 32 or is_private_network(where))


## Free apps like Tailscale join computers up as if they were in the same house, and give them
## addresses that start like this.
static func is_private_network(where: String) -> bool:
	return where.begins_with("100.") and int(where.get_slice(".", 1)) >= 64 and int(where.get_slice(".", 1)) < 128
