extends Node
## Networking: ENet host/join, player registry and all RPCs (relayed to the World node).

signal welcome_received(state: Dictionary)
signal connect_failed(reason: String)
signal kicked(reason: String)

var players := {}   # peer id -> profile dictionary
var world = null    # World node (set while in game)
var online := false
var _local_sender := 0

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)

func my_id() -> int:
	return multiplayer.get_unique_id()

func is_host() -> bool:
	return multiplayer.is_server()

func solo() -> void:
	leave()
	online = false
	players = {1: Game.profile.duplicate()}

func host(port: int) -> int:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 16)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	online = true
	players = {1: Game.profile.duplicate()}
	return OK

func join(ip: String, port: int) -> int:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	online = true
	players = {}
	return OK

func leave() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	players.clear()
	world = null

func sender() -> int:
	if _local_sender != 0:
		return _local_sender
	var s := multiplayer.get_remote_sender_id()
	if s == 0:
		return my_id()
	return s

func to_server(method: String, args: Array) -> void:
	if is_host():
		_local_sender = my_id()
		callv(method, args)
		_local_sender = 0
	else:
		callv("rpc_id", [1, method] + args)

func broadcast(method: String, args: Array) -> void:
	if online:
		callv("rpc", [method] + args)
	else:
		callv(method, args)

func pname(id: int) -> String:
	if players.has(id):
		return str(players[id].get("name", "Player"))
	return "Player"

# ---------------------------------------------------------------- connection events
func _on_connected() -> void:
	players[my_id()] = Game.profile.duplicate()
	rpc("hello", Game.profile)

func _on_failed() -> void:
	leave()
	connect_failed.emit("Couldn't connect to that address.")

func _on_server_gone() -> void:
	leave()
	kicked.emit("The host closed the game.")

func _on_peer_connected(_id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	var nm := pname(id)
	players.erase(id)
	if world:
		world.remove_avatar(id)
		world.system_msg("%s headed home." % nm)

@rpc("any_peer", "call_remote", "reliable")
func hello(profile: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	players[id] = profile
	rpc_id(id, "profile_reply", Game.profile)
	if is_host():
		if world:
			rpc_id(id, "welcome", world.get_state())
			world.system_msg("%s wandered into the woods!" % str(profile.get("name", "Someone")))
			if Game.selftest == "host":
				print("HOST SAW PLAYER ", profile.get("name", "?"))
	if world:
		world.ensure_avatar(id)

@rpc("any_peer", "call_remote", "reliable")
func profile_reply(profile: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	players[id] = profile
	if world:
		world.ensure_avatar(id)

@rpc("authority", "call_remote", "reliable")
func welcome(state: Dictionary) -> void:
	welcome_received.emit(state)

# ---------------------------------------------------------------- player state + chat
func send_state(s: Array) -> void:
	if online and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		rpc("pstate", s)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func pstate(s: Array) -> void:
	if world:
		world.on_pstate(multiplayer.get_remote_sender_id(), s)

func send_chat(text: String) -> void:
	broadcast("chat", [text])

@rpc("any_peer", "call_local", "reliable")
func chat(text: String) -> void:
	if world:
		world.chat_msg(sender(), text.substr(0, 160))

@rpc("any_peer", "call_remote", "reliable")
func announce(text: String) -> void:
	if world:
		world.system_msg(text)

func send_announce(text: String) -> void:
	if world:
		world.system_msg(text)
	if online:
		rpc("announce", text)

# ---------------------------------------------------------------- world requests (client -> host)
@rpc("any_peer", "call_remote", "reliable")
func req_harvest(rid: int) -> void:
	if is_host() and world:
		world.sv_harvest(sender(), rid)

@rpc("any_peer", "call_remote", "reliable")
func req_place(type: String, pos: Vector3, rot: float) -> void:
	if is_host() and world:
		world.sv_place(sender(), type, pos, rot)

@rpc("any_peer", "call_remote", "reliable")
func req_remove(bid: int) -> void:
	if is_host() and world:
		world.sv_remove(sender(), bid)

@rpc("any_peer", "call_remote", "reliable")
func req_plant(bid: int, crop: String) -> void:
	if is_host() and world:
		world.sv_plant(sender(), bid, crop)

@rpc("any_peer", "call_remote", "reliable")
func req_pick_plot(bid: int) -> void:
	if is_host() and world:
		world.sv_pick_plot(sender(), bid)

# ---------------------------------------------------------------- world events (host -> everyone)
@rpc("authority", "call_local", "reliable")
func do_harvest(rid: int, by: int) -> void:
	if world:
		world.cl_harvest(rid, by)

@rpc("authority", "call_local", "reliable")
func do_regrow(rid: int) -> void:
	if world:
		world.cl_regrow(rid)

@rpc("authority", "call_local", "reliable")
func do_place(bid: int, type: String, pos: Vector3, rot: float, by: int) -> void:
	if world:
		world.cl_place(bid, type, pos, rot, by)

@rpc("authority", "call_local", "reliable")
func do_remove(bid: int, by: int) -> void:
	if world:
		world.cl_remove(bid, by)

@rpc("authority", "call_local", "reliable")
func do_plot(bid: int, crop: String, t: float, by: int, picked: String) -> void:
	if world:
		world.cl_plot(bid, crop, t, by, picked)

@rpc("authority", "call_local", "unreliable_ordered")
func sync_time(clock: float, weather: int) -> void:
	if world:
		world.cl_sync_time(clock, weather)

@rpc("authority", "call_local", "reliable")
func do_wake(clock: float) -> void:
	if world:
		world.cl_wake(clock)
