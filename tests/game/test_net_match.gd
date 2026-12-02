extends GutTest
## Brief 015: two games over an in-memory transport stay in step; the host
## refuses the wrong player and bad messages.

var _pair: Array[FakeTransport]
var host: NetMatch
var client: NetMatch
var _client_refusals: PackedStringArray


func before_each() -> void:
	_pair = FakeTransport.pair()
	host = NetMatch.new(NetMatch.Role.HOST, _pair[0])
	client = NetMatch.new(NetMatch.Role.CLIENT, _pair[1])
	_client_refusals = PackedStringArray()
	client.refused.connect(func(reason: String) -> void: _client_refusals.append(reason))
	var ours: Warband = MatchHelper.warband(["field_captain", "drill_trooper"])
	var theirs: Warband = MatchHelper.warband(["drill_trooper", "drill_trooper"], "Joiner")
	assert_eq(host.host_new(24565, "dummy", "no_mans_land", ours.to_data()), "")
	assert_eq(client.join("127.0.0.1", 24565, theirs.to_data()), "")
	_pump()


func _pump() -> void:
	for i: int in 8:
		host.poll()
		client.poll()


func _game_of(player: int) -> NetMatch:
	return client if player == NetMatch.CLIENT_PLAYER else host


## Deploys both sides through the game of whoever decides.
func _deploy() -> void:
	var used: Array[int] = [0, 0]
	for guard: int in 40:
		var pending: PendingDecision = host.state.pending
		if pending == null or pending.kind == PendingDecision.Kind.CHOOSE_FIRST_PLAYER:
			return
		var player: int = pending.player if pending.player >= 0 else NetMatch.HOST_PLAYER
		var command: Command
		match pending.kind:
			PendingDecision.Kind.ROLL_OFF:
				command = RollOffCommand.new(player)
			PendingDecision.Kind.CHOOSE_ZONE:
				command = ChooseZoneCommand.new(player, player)
			PendingDecision.Kind.DEPLOY:
				var spots: Array[Vector3] = MatchHelper.WEST if host.state.match_state.zones[player] == 0 else MatchHelper.EAST
				command = DeployModelCommand.new(player, host.state.match_state.stage_entries(player)[0], spots[used[player]])
				used[player] += 1
		assert_eq(_game_of(player).submit(command), "")
		_pump()


func test_two_games_play_in_step_and_a_dropped_client_rejoins() -> void:
	assert_not_null(client.state, "the client got the set-up")
	assert_eq(StateHash.of(client.state), StateHash.of(host.state))
	_deploy()
	assert_eq(host.state.turn.turn, 1, "deployed")
	assert_gt(host.state.history.size(), 6)
	assert_eq(StateHash.of(client.state), StateHash.of(host.state))
	# The connection drops: both pause; the client rejoins and is rebuilt.
	_pair[0].drop()
	_pump()
	assert_true(host.paused and client.paused)
	assert_ne(host.submit(RollOffCommand.new(0)), "", "nothing goes while paused")
	client.poll(NetMatch.RETRY_SECONDS + 0.1)
	_pump()
	assert_false(host.paused or client.paused)
	assert_eq(StateHash.of(client.state), StateHash.of(host.state))


func test_an_out_of_step_client_is_rebuilt_from_the_host() -> void:
	_deploy()
	client.state.get_model(1).position.x += 0.5
	var pending: PendingDecision = host.state.pending
	var player: int = pending.player if pending.player >= 0 else 0
	if pending.kind == PendingDecision.Kind.ROLL_OFF:
		_game_of(player).submit(RollOffCommand.new(player))
	else:
		_game_of(player).submit(ChooseFirstPlayerCommand.new(player, 0))
	_pump()
	assert_eq(StateHash.of(client.state), StateHash.of(host.state))


func test_a_different_build_is_refused_before_the_rules_data() -> void:
	var pair: Array[FakeTransport] = FakeTransport.pair()
	var other_host: NetMatch = NetMatch.new(NetMatch.Role.HOST, pair[0])
	var joiner: NetMatch = NetMatch.new(NetMatch.Role.CLIENT, pair[1])
	other_host.build_id = "2026-11-29-aaaaaaa"
	joiner.build_id = "2026-11-28-bbbbbbb"
	joiner._rules = {"rules/made_up.json": "x"}
	var lines: PackedStringArray = PackedStringArray()
	joiner.status.connect(func(text: String) -> void: lines.append(text))
	other_host.host_new(24566, "dummy", "no_mans_land", MatchHelper.warband(["drill_trooper"]).to_data())
	joiner.join("127.0.0.1", 24566, MatchHelper.warband(["drill_trooper"]).to_data())
	for i: int in 8:
		other_host.poll()
		joiner.poll()
	assert_null(joiner.state, "not set up")
	var said: String = " | ".join(lines)
	assert_string_contains(said, "2026-11-29-aaaaaaa")
	assert_string_contains(said, "2026-11-28-bbbbbbb")
	assert_false(said.contains("made_up"), "refused before the rules data are compared")


func test_the_host_refuses_the_wrong_player() -> void:
	var host_refusals: PackedStringArray = PackedStringArray()
	host.refused.connect(func(reason: String) -> void: host_refusals.append(reason))
	# A request from the joining game claiming to be player 1.
	_pair[0].inject(NetMessages.encode("request", {"player": 0, "cmd": RollOffCommand.new(0).to_data()}))
	_pump()
	assert_string_contains(" ".join(_client_refusals), "You are player 2")
	# A decision that is the other player's: core refuses it, the sender hears why.
	_deploy_until_zone()
	var pending: PendingDecision = host.state.pending
	var other: int = 1 - pending.player
	var size: int = host.state.history.size()
	var wrong: Command = ChooseZoneCommand.new(other, 0)
	if pending.kind == PendingDecision.Kind.DEPLOY:
		wrong = DeployModelCommand.new(other, 0, Vector3(24, 0, 24))
	assert_eq(_game_of(other).submit(wrong), "")
	_pump()
	assert_eq(host.state.history.size(), size, "not applied")
	var heard: String = " ".join(host_refusals if other == 0 else _client_refusals)
	assert_ne(heard, "", "the sender hears why")


func _deploy_until_zone() -> void:
	for guard: int in 5:
		var pending: PendingDecision = host.state.pending
		if pending.player >= 0:
			return
		host.submit(RollOffCommand.new(0))
		_pump()


func test_bad_messages_are_refused() -> void:
	var before: String = StateHash.of(host.state)
	var big: PackedByteArray = PackedByteArray()
	big.resize(NetMessages.MAX_BYTES + 1)
	big.fill(32)
	for bytes: PackedByteArray in [
		big, "not json".to_utf8_buffer(), NetMessages.encode("teleport"),
		NetMessages.encode("request", {"player": "one", "cmd": {}}),
		NetMessages.encode("request", {"player": 1, "cmd": {"type": "set_markers_override", "model_id": 1, "marker": "blood", "count": 6}}),
		NetMessages.encode("request", {"player": 1, "cmd": {"type": "move", "player": 1, "model_id": 1, "waypoints": "far"}}),
	]:
		host.last_refusal = ""
		_client_refusals.clear()
		_pair[0].inject(bytes)
		_pump()
		assert_true(host.last_refusal != "" or not _client_refusals.is_empty(), bytes.get_string_from_utf8().left(60))
	assert_eq(StateHash.of(host.state), before)


func test_undo_is_a_request_the_opponent_accepts() -> void:
	_deploy()
	var size: int = host.state.history.size()
	assert_eq(client.ask("undo"), "")
	_pump()
	assert_true(host.has_ask())
	host.answer(true)
	_pump()
	assert_eq(host.state.history.size(), size - 1)
	assert_eq(StateHash.of(client.state), StateHash.of(host.state))
	# Declined: nothing changes.
	assert_eq(host.ask("undo"), "")
	_pump()
	client.answer(false)
	_pump()
	assert_eq(host.state.history.size(), size - 1)


## The joiner clicks a destination without pressing Move first: the action and
## the move go out one after the other (this crashed the joiner's game).
func test_the_joiner_moves_by_clicking_a_destination() -> void:
	_deploy()
	for guard: int in 10:
		if host.state.pending == null or host.state.pending.kind == PendingDecision.Kind.CHOOSE_FIRST_PLAYER:
			break
		host.submit(RollOffCommand.new(0))
		_pump()
	if host.state.pending != null:
		var chooser: int = host.state.pending.player
		assert_eq(_game_of(chooser).submit(ChooseFirstPlayerCommand.new(chooser, NetMatch.CLIENT_PLAYER)), "")
		_pump()
	var model: ModelState = null
	for each: ModelState in client.state.models:
		if each.player == NetMatch.CLIENT_PLAYER and TurnFlow.activation_error(client.state, each.player, each) == "":
			model = each
			break
	assert_not_null(model, "the joiner may activate a model")
	var main: Node3D = load("res://game/main.tscn").instantiate()
	main.net = client
	main.include_private = false
	add_child_autoqfree(main)
	await wait_process_frames(3)
	main.select_model(model.id)
	for i: int in 600:
		if main.move.is_reach_ready():
			break
		await wait_process_frames(1)
	assert_true(main.move.is_reach_ready())
	var start: Vector3 = model.position
	var step: float = 2.0 if start.x < 0.0 or start.x < 24.0 else -2.0
	assert_eq(main.move.move_selected_to(start + Vector3(step, 0.0, 0.0)), "")
	_pump()
	assert_gt(host.state.get_model(model.id).position.distance_to(start), 1.0, "the host moved it")
	assert_eq(StateHash.of(client.state), StateHash.of(host.state))
