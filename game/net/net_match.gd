class_name NetMatch
extends RefCounted
## One side of an online match (brief 015), host or client, over a
## NetTransport. It holds the GameState both games keep identical and is the
## only thing that changes it online; the UI (CommandSender) plays back what
## it reports through its signals. Nothing here touches the scene tree, so
## tests run two of these over a FakeTransport.
##
## Ruling 2: the host is the authority. A client's command goes to the host
## as a request; the host checks the sender (ruling 4), core validates and
## applies it, and the host broadcasts it with a sequence number; both apply
## broadcasts strictly in order. The host's own commands take the same path.
## Ruling 7: undo, redo and overrides are asks the opponent accepts. Ruling
## 8: the client acknowledges every step with its state hash; on a mismatch
## the host sends the record and the client rebuilds. Ruling 9: a dropped
## connection pauses the game; the client keeps trying to rejoin.

enum Role { HOST, CLIENT }

## The host is player 1 (index 0); the joiner player 2.
const HOST_PLAYER: int = 0
const CLIENT_PLAYER: int = 1
## How often a client that lost the host tries to connect again, seconds.
const RETRY_SECONDS: float = 3.0
## Commands the network never carries as requests: set-up comes from the
## lobby, overrides only through an accepted ask.
const NOT_REQUESTS: Array[String] = ["setup_match", "place_terrain", "place_model", "start_game"]

## A command was applied to `state` (events to play back).
signal applied(result: CommandResult)
## The last step was undone.
signal undone
## An undone step was done again.
signal redone(result: CommandResult)
## This player's request was refused (shown in the HUD).
signal refused(reason: String)
## The opponent asks: kind "undo", "redo" or "override", described by `text`.
signal asked(kind: String, text: String)
## The opponent answered this player's ask.
signal answered(accepted: bool)
## The match state is ready (first set-up, or rebuilt after a resync or a
## rejoin): the UI builds its table from `state`.
signal started(notice: String)
## A lobby or connection status line.
signal status(text: String)
## The game paused (a dropped connection) or went on.
signal paused_changed(is_paused: bool, text: String)

var role: Role
var transport: NetTransport
## Which player this game sends for.
var local_player: int
var state: GameState = null
var paused: bool = false
## Called before the state changes (the UI waits for its background jobs).
var before_change: Callable = Callable()
## The last message refused (for tests and the log).
var last_refusal: String = ""
## This game's build id (BuildInfo); a joiner with another one is refused.
var build_id: String = BuildInfo.id()

## Host: what it offers (the scenario id and its warband data, or a saved
## match to play on). Client: its warband data, and where it joined.
var _scenario_id: String = ""
var _map_id: String = ""
var _warband: Dictionary = {}
var _address: String = ""
var _port: int = NetTransport.DEFAULT_PORT
## Host: the client's peer id (-1: nobody), the hash after each step.
var _client: int = -1
var _hashes: Dictionary[int, String] = {}
## The last step: host, the last broadcast; client, the last applied.
var _seq: int = 0
## Client: broadcasts that came early, by sequence number.
var _early: Dictionary[int, Dictionary] = {}
## The ask waiting for an answer: {"kind", "cmd" (data), "from" (player)}.
var _ask: Dictionary = {}
var _retry: float = 0.0
var _rules: Dictionary = {}


func _init(p_role: Role, p_transport: NetTransport) -> void:
	role = p_role
	transport = p_transport
	local_player = HOST_PLAYER if role == Role.HOST else CLIENT_PLAYER
	transport.peer_joined.connect(_on_joined)
	transport.peer_left.connect(_on_left)
	transport.received.connect(_on_received)
	transport.connect_failed.connect(_on_connect_failed)
	_rules = RulesHash.files()


func is_host() -> bool:
	return role == Role.HOST


## Whether the game is under way and connected.
func connected() -> bool:
	return state != null and not paused and (role == Role.CLIENT or _client != -1)


# --- Lobby -----------------------------------------------------------------


## Host: opens a new match of `scenario_id` on map `map_id` with this warband (file data).
func host_new(port: int, scenario_id: String, map_id: String, warband: Dictionary) -> String:
	_scenario_id = scenario_id
	_map_id = map_id
	_warband = warband
	return _open(port)


## Host: opens a saved match (MatchRecord data) to play on.
func host_saved(port: int, record: Dictionary) -> String:
	var errors: PackedStringArray = PackedStringArray()
	state = MatchRecord.build(record, errors)
	if state == null:
		return "The save could not be loaded: %s" % "; ".join(errors)
	return _open(port)


func _open(port: int) -> String:
	var error: String = transport.host(port)
	if error == "":
		status.emit("Waiting for a player to join on port %d…" % port)
	return error


## Client: joins the game at `address`:`port` with this warband (file data).
func join(address: String, port: int, warband: Dictionary) -> String:
	_address = address
	_port = port
	_warband = warband
	status.emit("Connecting to %s:%d…" % [address, port])
	return transport.join(address, port)


func close() -> void:
	transport.close()


## Call every frame: delivers what arrived, and retries a lost host.
func poll(delta: float = 0.0) -> void:
	transport.poll()
	if role == Role.CLIENT and paused and _retry > 0.0:
		_retry -= delta
		if _retry <= 0.0:
			_retry = RETRY_SECONDS
			transport.join(_address, _port)


func _on_joined(peer: int) -> void:
	if role == Role.CLIENT:
		_send(NetTransport.HOST_PEER, "hello", {"protocol": NetMessages.PROTOCOL, "build": build_id, "rules": _rules, "warband": _warband if state == null else {}})
		status.emit("Connected; waiting for the host…")
	elif _client != -1 and _client != peer:
		transport.kick(peer)


func _on_left(peer: int) -> void:
	if role == Role.HOST:
		if peer != _client:
			return
		_client = -1
		_ask = {}
		if state != null:
			_pause(true, "Opponent disconnected. Waiting for them to rejoin (same address)…")
		else:
			status.emit("The player left. Waiting for a player to join…")
	else:
		_ask = {}
		if state != null:
			_retry = RETRY_SECONDS
			_pause(true, "Host disconnected. The game waits; trying to reconnect… (or leave)")
		else:
			status.emit("The host closed the connection.")


func _on_connect_failed() -> void:
	if role == Role.CLIENT and not paused:
		status.emit("Could not connect to %s:%d." % [_address, _port])


func _pause(value: bool, text: String) -> void:
	paused = value
	paused_changed.emit(value, text)


# --- Messages ----------------------------------------------------------------


func _send(peer: int, type: String, fields: Dictionary = {}) -> void:
	transport.send(peer, NetMessages.encode(type, fields))


func _refuse_message(reason: String) -> void:
	last_refusal = reason
	push_warning("Net: %s" % reason)
	status.emit(reason)


func _on_received(peer: int, bytes: PackedByteArray) -> void:
	var errors: PackedStringArray = PackedStringArray()
	var message: Dictionary = NetMessages.decode(bytes, errors)
	if message.is_empty():
		_refuse_message(errors[0])
		return
	var type: String = message["t"]
	if role == Role.HOST:
		if type == "hello":
			_on_hello(peer, message)
		elif peer != _client:
			_refuse_message("Message from a peer that is not in the game.")
		else:
			match type:
				"request": _on_request(message)
				"ack": _on_ack(message)
				"ask": _on_ask(message)
				# Only the host's own ask is the client's to answer.
				"answer":
					if asking():
						_on_answer(bool(message["accept"]))
					else:
						_refuse_message("An answer, but the host asked nothing.")
				_: _refuse_message("A client may not send \"%s\"." % type)
	else:
		if peer != NetTransport.HOST_PEER:
			_refuse_message("Message from a peer that is not the host.")
			return
		match type:
			"refused": _on_refused(message)
			"setup": _on_setup(message)
			"denied":
				refused.emit(String(message["reason"]))
			"apply", "undo", "redo": _on_step(message)
			"ask": _on_ask(message)
			"answer":
				_ask = {}
				answered.emit(bool(message["accept"]))
			_: _refuse_message("The host may not send \"%s\"." % type)


## Host: a game wants to join (or rejoin).
func _on_hello(peer: int, message: Dictionary) -> void:
	if _client != -1 and _client != peer:
		transport.kick(peer)
		return
	var theirs_build: String = String(message["build"]).left(64)
	if theirs_build != build_id:
		var reason: String = "The two games are different builds (host %s, joiner %s), so the game is refused." % [build_id, theirs_build]
		_send(peer, "refused", {"reason": reason, "files": []})
		status.emit("Refused a player: %s" % reason)
		return
	if int(message["protocol"]) != NetMessages.PROTOCOL:
		_send(peer, "refused", {"reason": "The two games are different versions.", "files": []})
		return
	var differ: PackedStringArray = RulesHash.differences(_rules, message["rules"])
	if not differ.is_empty():
		var files: Array = Array(differ)
		_send(peer, "refused", {"reason": "The rules data differ, so the game is refused.", "files": files})
		status.emit("Refused a player: the rules data differ:\n%s" % "\n".join(differ))
		return
	var notice: String = ""
	if state == null:
		var errors: PackedStringArray = PackedStringArray()
		var rules: Ruleset = Ruleset.standard()
		var theirs: Warband = Warband.parse(&"player_2", message["warband"], rules.units, rules.items, "The joining warband", errors)
		var ours: Warband = Warband.parse(&"player_1", _warband, rules.units, rules.items, "The host's warband", errors)
		if theirs == null or ours == null:
			_send(peer, "refused", {"reason": "; ".join(errors), "files": []})
			status.emit("Refused a player: %s" % "; ".join(errors))
			return
		var setup: Dictionary = MatchRecord.setup_data(Dice.fresh_seed(), StringName(_scenario_id), StringName(_map_id), [ours, theirs] as Array[Warband])
		state = MatchRecord.start(setup, errors, rules)
		if state == null:
			_send(peer, "refused", {"reason": "; ".join(errors), "files": []})
			status.emit("The match could not be set up: %s" % "; ".join(errors))
			return
	else:
		notice = "Opponent rejoined." if paused else ""
	_client = peer
	_send_record(notice)
	if paused:
		_pause(false, "")
	started.emit(notice)


## Host: sends the whole match to the client (set-up, rejoin, resync).
func _send_record(notice: String) -> void:
	_hashes.clear()
	_hashes[_seq] = StateHash.of(state)
	var fields: Dictionary = {"record": MatchRecord.of(state), "seq": _seq, "you": CLIENT_PLAYER, "notice": notice}
	var bytes: PackedByteArray = NetMessages.encode("setup", fields)
	if bytes.size() > NetMessages.SETUP_MAX_BYTES:
		status.emit("The match is too big to send (%d KB): save it and load it on both sides." % (bytes.size() / 1024))
		return
	transport.send(_client, bytes)


func _on_refused(message: Dictionary) -> void:
	var files: Array = message["files"]
	var lines: PackedStringArray = PackedStringArray()
	for each: Variant in files.slice(0, 40):
		lines.append(str(each).left(120))
	status.emit("%s%s" % [String(message["reason"]).left(400), "\n" + "\n".join(lines) if not lines.is_empty() else ""])
	transport.close()


## Client: the match from the host (first time, rejoin or resync).
func _on_setup(message: Dictionary) -> void:
	var errors: PackedStringArray = PackedStringArray()
	var built: GameState = MatchRecord.build(message["record"], errors)
	if built == null:
		status.emit("The host's match could not be built here: %s" % "; ".join(errors))
		return
	if before_change.is_valid():
		before_change.call()
	state = built
	local_player = int(message["you"])
	_seq = int(message["seq"])
	_early.clear()
	_ask = {}
	_retry = 0.0
	if paused:
		_pause(false, "")
	started.emit(String(message["notice"]).left(200))


# --- Commands ---------------------------------------------------------------


## Sends a command this player made (the UI's send). "" when it went off to
## be applied (the result comes through `applied`), or why not.
func submit(command: Command) -> String:
	if state == null:
		return "The game has not started."
	if paused:
		return "The game is paused: the connection is lost."
	var data: Dictionary = command.to_data()
	if command is OverrideCommand:
		return ask("override", data)
	var sender: int = CommandData.sender_of(command)
	if sender != local_player:
		return "Waiting for your opponent." if sender >= 0 else "Not available online."
	if is_host():
		_host_apply(local_player, local_player, data)
		return ""
	_send(NetTransport.HOST_PEER, "request", {"player": local_player, "cmd": data})
	return ""


## Host: a client's request.
func _on_request(message: Dictionary) -> void:
	if paused or state == null:
		_send(_client, "denied", {"reason": "The game is not running."})
		return
	_host_apply(CLIENT_PLAYER, int(message["player"]), message["cmd"])


## Host: why the game of player `from` may not send the command `data`
## describes (sent as player `claimed`), or "", and the command in `out`.
func permission_error(from: int, claimed: int, data: Dictionary, out: Array) -> String:
	if claimed != from:
		return "You are player %d, not player %d." % [from + 1, claimed + 1]
	var player: int = from
	var errors: PackedStringArray = PackedStringArray()
	var command: Command = CommandData.from_data(data, errors, state.rules)
	if command == null:
		return errors[0]
	var type: String = String(data.get(CommandData.TYPE, ""))
	if NOT_REQUESTS.has(type) or command is OverrideCommand:
		return "\"%s\" cannot be sent online." % type
	if CommandData.sender_of(command) != player:
		return "That is player %d's to send, not yours." % (CommandData.sender_of(command) + 1)
	out.append(command)
	return ""


## Host: checks, applies and broadcasts a command from `player` (ruling 2).
func _host_apply(from: int, claimed: int, data: Dictionary) -> void:
	var out: Array = []
	var error: String = permission_error(from, claimed, data, out)
	if error == "":
		error = _apply_and_broadcast(data)
	if error != "":
		_deny(from, error)


func _deny(player: int, reason: String) -> void:
	if player == local_player:
		refused.emit(reason)
	elif _client != -1:
		_send(_client, "denied", {"reason": reason})


## Host: applies the command as both games will see it (the JSON round trip
## the client gets), and broadcasts it. "" or core's rejection.
func _apply_and_broadcast(data: Dictionary) -> String:
	var wire: Variant = JSON.parse_string(JSON.stringify(data, "", false, true))
	var errors: PackedStringArray = PackedStringArray()
	var command: Command = CommandData.from_data(wire, errors, state.rules)
	if command == null:
		return errors[0]
	if before_change.is_valid():
		before_change.call()
	var result: CommandResult = state.submit(command)
	if not result.ok():
		return result.error
	_step("apply", {"cmd": wire})
	applied.emit(result)
	return ""


## Host: numbers and broadcasts a step, keeping the hash after it.
func _step(type: String, fields: Dictionary) -> void:
	_seq += 1
	_hashes[_seq] = StateHash.of(state)
	_hashes.erase(_seq - 64)
	var message: Dictionary = fields.duplicate()
	message["seq"] = _seq
	if _client != -1:
		_send(_client, type, message)


## Client: a broadcast step; applied strictly in sequence order.
func _on_step(message: Dictionary) -> void:
	if state == null:
		return
	var seq: int = int(message["seq"])
	if seq <= _seq:
		return
	_early[seq] = message
	while _early.has(_seq + 1):
		var next: Dictionary = _early[_seq + 1]
		_early.erase(_seq + 1)
		_seq += 1
		var ok: bool = _client_apply(next)
		_send(NetTransport.HOST_PEER, "ack", {"seq": _seq, "hash": StateHash.of(state) if ok else "refused"})


func _client_apply(message: Dictionary) -> bool:
	if before_change.is_valid():
		before_change.call()
	match String(message["t"]):
		"apply":
			var errors: PackedStringArray = PackedStringArray()
			var command: Command = CommandData.from_data(message["cmd"], errors, state.rules)
			if command == null:
				return false
			var result: CommandResult = state.submit(command)
			applied.emit(result)
			return result.ok()
		"undo":
			var ok: bool = state.undo()
			undone.emit()
			return ok
		_:
			var result: CommandResult = state.redo()
			redone.emit(result)
			return result.ok()


## Host: the client's hash after a step; out of step -> resync (ruling 8).
func _on_ack(message: Dictionary) -> void:
	# Every kept step is checked, not only the newest: an ack that arrives
	# after the host has moved on still shows a desync.
	var seq: int = int(message["seq"])
	if not _hashes.has(seq):
		return
	if String(message["hash"]) != _hashes[seq]:
		_send_record("Out of step with the host: your game was rebuilt from the host's.")
		status.emit("The opponent's game was out of step and has been rebuilt.")


# --- Asks: undo, redo, overrides (ruling 7) ---------------------------------


## The step undo would take back, in words.
func last_step_text() -> String:
	if state == null or not state.can_undo():
		return "nothing"
	return step_text(state.history[state.history.size() - 1].to_data())


## A command in a few words: "move (model 3)".
static func step_text(data: Dictionary) -> String:
	var text: String = String(data.get(CommandData.TYPE, "step")).replace("_", " ")
	if data.has("action_id"):
		text = String(data["action_id"]).capitalize()
	if data.has("model_id"):
		text += " (model %d)" % int(data["model_id"])
	return text


## Asks the opponent to accept an undo, a redo or an override (`cmd`, as data).
func ask(kind: String, cmd: Dictionary = {}) -> String:
	if not connected():
		return "The opponent is not connected."
	if not _ask.is_empty():
		return "Waiting for the answer to the last request."
	var text: String
	match kind:
		"undo":
			if not state.can_undo():
				return "Nothing to undo."
			text = "Opponent asks to undo: %s" % last_step_text()
		"redo":
			if not state.can_redo():
				return "Nothing to redo."
			text = "Opponent asks to redo the undone step"
		_:
			var errors: PackedStringArray = PackedStringArray()
			var command: Command = CommandData.from_data(cmd, errors, state.rules)
			if not command is OverrideCommand:
				return "Not an override."
			var error: String = command.validate(state)
			if error != "":
				return error
			text = "Opponent asks for an override: %s" % step_text(cmd)
	_ask = {"kind": kind, "cmd": cmd, "from": local_player}
	_send(_client if is_host() else NetTransport.HOST_PEER, "ask", {"kind": kind, "text": text, "cmd": cmd})
	return ""


## Whether the opponent's ask waits for this player's answer.
func has_ask() -> bool:
	return not _ask.is_empty() and int(_ask["from"]) != local_player


## Whether this player's own ask waits for the opponent.
func asking() -> bool:
	return not _ask.is_empty() and int(_ask["from"]) == local_player


func _on_ask(message: Dictionary) -> void:
	var from: int = CLIENT_PLAYER if is_host() else HOST_PLAYER
	if not _ask.is_empty() or state == null:
		_send(_client if is_host() else NetTransport.HOST_PEER, "answer", {"accept": false})
		return
	_ask = {"kind": String(message["kind"]), "cmd": message["cmd"], "from": from}
	asked.emit(String(message["kind"]), String(message["text"]).left(200))


## This player answers the opponent's ask.
func answer(accept: bool) -> void:
	if not has_ask():
		return
	if is_host():
		_on_answer(accept)
	else:
		_ask = {}
		_send(NetTransport.HOST_PEER, "answer", {"accept": accept})


## Host: an ask was answered (by the client, or by the host for the
## client's ask): carries it out if accepted, and tells the asker.
func _on_answer(accept: bool) -> void:
	if _ask.is_empty():
		return
	var request: Dictionary = _ask
	_ask = {}
	var asker: int = int(request["from"])
	var done: String = _carry_out(request) if accept else ""
	if done != "":
		accept = false
		_deny(asker, done)
	if asker == local_player:
		answered.emit(accept)
	elif _client != -1:
		_send(_client, "answer", {"accept": accept})


## Host: the accepted undo, redo or override. "" or why it failed.
func _carry_out(request: Dictionary) -> String:
	match String(request["kind"]):
		"undo":
			if before_change.is_valid():
				before_change.call()
			if not state.undo():
				return "Nothing to undo."
			_step("undo", {})
			undone.emit()
		"redo":
			if before_change.is_valid():
				before_change.call()
			var result: CommandResult = state.redo()
			if not result.ok():
				return result.error
			_step("redo", {})
			redone.emit(result)
		_:
			var errors: PackedStringArray = PackedStringArray()
			if not CommandData.from_data(request["cmd"], errors, state.rules) is OverrideCommand:
				return "Not an override."
			return _apply_and_broadcast(request["cmd"])
	return ""
