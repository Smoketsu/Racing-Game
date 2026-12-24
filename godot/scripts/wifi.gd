extends Node
## Same-Wi-Fi rooms: the phones talk straight to each other (WebRTC) and the host's phone runs the race,
## so no game server is needed. A web page cannot look for other phones by itself, so the two introduce
## themselves through a small public service (C.INTRO_SERVER, which speaks the PeerJS protocol). It only passes
## on how to connect; the race itself never goes through it. It hangs up on messages that are not laid out exactly
## as PeerJS's own, so keep the fields in _described and _found_route.
##
## Web version only: desktop Godot has no WebRTC built in.

const C = preload("res://scripts/config.gd")
const ID_PREFIX := "nardy-racing-"  ## put before a room code to make the host's name at the introduction service
const CONNECTION := "dc_"  ## put before a phone's number in the room to name its connection, as PeerJS does
const LETTER := "W"  ## first letter of every Wi-Fi room code, so Join knows which kind of room it is
const JOIN_TIME := 25.0  ## seconds a phone tries to get into a room before giving up
const HEARTBEAT_EVERY := 5.0  ## seconds between signs of life to the service, which drops silent phones after 90
const REOPEN_AFTER := 3.0  ## seconds before a host whose link to the service dropped (phone locked, say) links up again

var net  ## the net.gd this belongs to; it is told when a room opens, closes or cannot be reached
var _socket: WebSocketPeer  ## the link to the introduction service, or null when there is none
var _name := ""  ## this phone's name at the service
var _token := ""  ## secret that lets this phone take its name back after the link drops
var _code := ""  ## the room being hosted or joined
var _hosting := false  ## whether this phone is the host
var _cat := ""  ## the cat and
var _kart := ""  ## the kart picked by the player on this phone
var _peer: WebRTCMultiplayerPeer  ## the links between the phones; null until the service has answered
var _links := {}  ## other phone's name at the service -> its WebRTCPeerConnection
var _join_left := 0.0  ## seconds left to get in, while connecting; 0 once in
var _heartbeat := 0.0  ## seconds since the last sign of life
var _reopen := 0.0  ## seconds until the dropped link is opened again


## Creates a room (code "") or joins one.
func enter(code: String, cat: String, kart: String) -> void:
	stop()
	_hosting = code == ""
	_code = _new_code() if _hosting else code
	_cat = cat
	_kart = kart
	_token = _random_name()
	_name = ID_PREFIX + (_code if _hosting else _random_name())
	_join_left = JOIN_TIME
	_open_socket()


## Forgets the room and drops the link to the service. net.gd closes the links between the phones.
func stop() -> void:
	if _socket:
		_socket.close()
	_socket = null
	_peer = null
	_links = {}
	_join_left = 0.0
	_reopen = 0.0


func _new_code() -> String:
	var code := LETTER  # the code so far
	for i in 3:
		code += net.CODE_LETTERS[randi() % net.CODE_LETTERS.length()]
	return code


static func _random_name() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()


func _open_socket() -> void:
	_heartbeat = 0.0
	_socket = WebSocketPeer.new()
	if _socket.connect_to_url("%s&id=%s&token=%s" % [C.INTRO_SERVER, _name, _token]) != OK:
		_fail("Could not set up the Wi-Fi room.")


func _fail(message: String) -> void:
	stop()
	net.dropped(message)


func _process(delta: float) -> void:
	if _reopen > 0.0:
		_reopen -= delta
		if _reopen <= 0.0:
			_open_socket()
	if _join_left > 0.0:
		_join_left -= delta
		if _join_left <= 0.0:
			_fail("Could not set up the room. Check that this phone is online." if _peer == null else
				"Could not reach the host. Check that both phones are on the same Wi-Fi. Guest and public Wi-Fi often block this.")
			return
	if _socket == null:
		return
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			_heartbeat += delta
			if _heartbeat >= HEARTBEAT_EVERY:
				_heartbeat = 0.0
				_socket.send_text('{"type":"HEARTBEAT"}')
			while _socket and _socket.get_available_packet_count() > 0:
				var message = JSON.parse_string(_socket.get_packet().get_string_from_utf8())  # { type, src, payload }, or null if it is not JSON
				if message is Dictionary:
					_heard(message)
		WebSocketPeer.STATE_CLOSED:
			_socket = null
			if _hosting and _peer:
				_reopen = REOPEN_AFTER  # the room carries on; this only lets more friends in
			elif _join_left > 0.0:
				_fail("Could not set up the room. Check that this phone is online.")


## Something arrived from the introduction service.
func _heard(message: Dictionary) -> void:
	var from := str(message.get("src", ""))  # name of the phone it is from
	var payload = message.get("payload")  # what that phone says
	match message.get("type"):
		"OPEN":
			if _peer == null:
				_begin()
		"ID-TAKEN":
			if _hosting and _peer == null:  # another room has this code: pick a different one
				_code = _new_code()
				_name = ID_PREFIX + _code
				_open_socket()
		"EXPIRE":
			if not _hosting and _join_left > 0.0:
				_fail("No room with that code. Is the host's game still open?")
		"OFFER":  # to the host: a phone wants in
			for name in _links.keys():
				if _links[name].get_connection_state() >= WebRTCPeerConnection.STATE_DISCONNECTED:
					_links.erase(name)  # a friend who left
			if _hosting and _peer and not _links.has(from) and _peer.get_peers().size() < C.MAX_PLAYERS \
					and _sdp_in(payload) != "":
				var id := str(payload.get("connectionId")).trim_prefix(CONNECTION).to_int()  # the number the joining phone picked for itself
				if id > 1 and id < 1 << 31 and not _peer.has_peer(id):
					_link(from, id).set_remote_description("offer", _sdp_in(payload))  # the answer is then made by itself
		"ANSWER":
			if not _hosting and _links.has(from) and _sdp_in(payload) != "":
				_links[from].set_remote_description("answer", _sdp_in(payload))
		"CANDIDATE":
			var route = payload.get("candidate") if payload is Dictionary else null  # an address the other phone can be reached at
			if _links.has(from) and route is Dictionary and route.get("candidate") is String and route.get("sdpMid") is String \
					and route.get("sdpMLineIndex") is float:
				_links[from].add_ice_candidate(route.sdpMid, int(route.sdpMLineIndex), route.candidate)


## The connection description in an offer or answer, or "" if there is none.
static func _sdp_in(payload) -> String:
	var described = payload.get("sdp") if payload is Dictionary else null  # { type, sdp }
	return described.sdp if described is Dictionary and described.get("sdp") is String else ""


## The service knows this phone: open the room, or ask the host to let this phone in.
func _begin() -> void:
	_peer = WebRTCMultiplayerPeer.new()
	if _hosting:
		_peer.create_server()
		_join_left = 0.0
		net.host_room(_peer, _code, _cat, _kart)
		return
	var id := _peer.generate_unique_id()  # this phone's number in the room; the host is always 1
	_peer.create_client(id)
	_link(ID_PREFIX + _code, 1).create_offer()
	net.connect_to(_peer, _code, _cat, _kart)


## Makes the link to one other phone. Whatever it needs the other phone to know goes through the service.
##   other - that phone's name at the service
##   id    - its number in the room
func _link(other: String, id: int) -> WebRTCPeerConnection:
	var link := WebRTCPeerConnection.new()
	link.initialize({ "iceServers": [{ "urls": [C.STUN_SERVER] }] })
	link.session_description_created.connect(_described.bind(other))
	link.ice_candidate_created.connect(_found_route.bind(other))
	_peer.add_peer(link, id)
	_links[other] = link
	return link


## This phone's half of the link to `other` is ready: an "offer" from a guest or an "answer" from the host.
##   sdp - the browser's description of the connection, passed on as it is
func _described(type: String, sdp: String, other: String) -> void:
	if _links.has(other):
		_links[other].set_local_description(type, sdp)
		var payload := { "sdp": { "type": type, "sdp": sdp } }  # what the other phone needs, plus the settings PeerJS puts in an offer
		if type == "offer":
			payload.merge({ "label": "race", "reliable": false, "serialization": "binary" })
		_say(other, type.to_upper(), payload)


## The browser found an address this phone can be reached at. The three values go to `other` as they are.
func _found_route(media: String, index: int, candidate: String, other: String) -> void:
	_say(other, "CANDIDATE", { "candidate": { "candidate": candidate, "sdpMid": media, "sdpMLineIndex": index } })


## Sends a message to another phone through the service. The connection is named after this phone's number in the room.
func _say(to: String, type: String, payload: Dictionary) -> void:
	payload.merge({ "type": "data", "connectionId": CONNECTION + str(_peer.get_unique_id() if _peer else 0) })
	if _socket and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send_text(JSON.stringify({ "type": type, "dst": to, "payload": payload }))


## This phone is in the room: a guest has no more use for the service.
func joined() -> void:
	_join_left = 0.0
	if not _hosting and _socket:
		_socket.close()
		_socket = null
