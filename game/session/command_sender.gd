class_name CommandSender
extends RefCounted
## Sends commands to core and plays back the events it returns, in order:
## dice in the tray, models sliding, messages, the prompts of pending
## decisions. Also undo and redo, and what follows a restore. Never changes
## the state directly.

## The state changed (a command, undo or redo): game-side caches are gone.
signal state_changed
## A step was undone: the active mode is left and its previews dropped.
signal restored
## Core waits for a decision (after the event that raised it was played).
signal decision_needed(decision: PendingDecision)
## A model starts sliding along a path: the move preview is no longer valid.
signal slide_started

## Every event played, for logs and scripted checks.
var event_log: Array[GameEvent] = []

var _session: Session
## Events waiting to be played back, and whether one is playing (dice, a slide).
## What to do once the command sent last has been applied (send_then()).
var _next: Callable = Callable()
var _queue: Array[GameEvent] = []
var _playing: bool = false
## VP scored since the last tray lines for them (brief 012).
var _vp_lines: PackedStringArray = PackedStringArray()
## Whether the tray shows a morale check that has just been rolled.
var _morale_shown: bool = false
## How long a morale check stays in the tray before the VP lines replace it.
const MORALE_PAUSE_SECONDS: float = 1.2


## Online (brief 015): the match commands go through, or null in hot seat.
var net: NetMatch = null


func _init(session: Session) -> void:
	_session = session


## Online: commands, undo and redo go through `p_net` (host-authoritative);
## what it applies is played back here like a local command.
func attach(p_net: NetMatch) -> void:
	net = p_net
	net.before_change = func() -> void: _session.jobs.wait_all()
	net.applied.connect(_on_net_applied)
	net.undone.connect(_on_net_undone)
	net.redone.connect(_on_net_redone)
	net.refused.connect(_on_net_refused)


func detach() -> void:
	if net == null:
		return
	net.before_change = Callable()
	net.applied.disconnect(_on_net_applied)
	net.undone.disconnect(_on_net_undone)
	net.redone.disconnect(_on_net_redone)
	net.refused.disconnect(_on_net_refused)
	net = null


## Runs a command and plays back its events. Returns "" or why it was rejected.
## Online it is sent to the host; "" then means sent (an override: asked).
func send(command: Command) -> String:
	if net != null:
		var error: String = net.submit(command)
		if error != "":
			_session.message(Session.bad(error))
			_session.refresh_all()
		elif command is OverrideCommand:
			_session.message("Asked your opponent to accept the override…")
		return error
	# Work on a worker reads the state: let it finish first.
	_session.jobs.wait_all()
	var result: CommandResult = _session.state.submit(command)
	if not result.ok():
		_session.message(Session.bad(result.error))
		_session.refresh_all()
		return result.error
	_play_result(result)
	return ""


## Sends `command`, then calls `next` once it has been applied. Online the
## answer comes later (the host applies it first), so nothing may read what the
## command led to right after send(). `next` is dropped if it is refused.
func send_then(command: Command, next: Callable) -> String:
	_next = next
	var error: String = send(command)
	if error != "":
		_next = Callable()
	elif net == null:
		_run_next()
	return error


func _run_next() -> void:
	var next: Callable = _next
	_next = Callable()
	if next.is_valid():
		next.call()


func _play_result(result: CommandResult, message: String = "") -> void:
	_state_changed()
	_session.message(message)
	_queue.append_array(result.events)
	_pump()


func _on_net_applied(result: CommandResult) -> void:
	if result.ok():
		_play_result(result)
		_run_next()
	else:
		_next = Callable()
		_state_changed()
		_session.refresh_all()


func _on_net_undone() -> void:
	_next = Callable()
	var tray: DiceTray = _session.tray
	if tray.is_animating():
		tray.skip()
	_queue.clear()
	_state_changed()
	_after_restore("Undone (accepted).")


func _on_net_redone(result: CommandResult) -> void:
	_play_result(result, "Redone (accepted).")


func _on_net_refused(reason: String) -> void:
	_next = Callable()
	_session.message(Session.bad(reason))
	_session.refresh_all()


## Whether events are still being played back (input to the table waits).
func is_busy() -> bool:
	return _playing or not _queue.is_empty()


## Takes the last step back (not a rule command: core restores its snapshot).
## The views are brought back in line with the restored state.
func undo() -> String:
	var tray: DiceTray = _session.tray
	if tray.is_animating():
		tray.skip()
	if is_busy():
		return "Wait for the move to finish."
	if net != null:
		return _ask("undo", "Asked your opponent to undo: %s…" % net.last_step_text())
	_session.jobs.wait_all()
	if not _session.state.undo():
		_session.message("Nothing to undo.")
		return "Nothing to undo."
	_state_changed()
	_after_restore("Undone.")
	return ""


## Does the last undone step again; it plays back like any command.
func redo() -> String:
	var tray: DiceTray = _session.tray
	if tray.is_animating():
		tray.skip()
	if is_busy():
		return "Wait for the move to finish."
	if net != null:
		return _ask("redo", "Asked your opponent to redo the undone step…")
	_session.jobs.wait_all()
	if not _session.state.can_redo():
		_session.message("Nothing to redo.")
		return "Nothing to redo."
	var result: CommandResult = _session.state.redo()
	_state_changed()
	if not result.ok():
		_session.message(result.error)
		return result.error
	_session.message("Redone.")
	_queue.append_array(result.events)
	_pump()
	return ""


## Shows a state that was not reached by playing events here (a loaded,
## rejoined or rebuilt game): the roll under way and its prompt, if any.
func show_restored(message: String) -> void:
	_after_restore(message)


## Online undo and redo are asks the opponent accepts (ruling 7 of brief 015).
func _ask(kind: String, sent: String) -> String:
	var error: String = net.ask(kind)
	_session.message(Session.bad(error) if error != "" else sent)
	return error


func _after_restore(message: String) -> void:
	_session.prompt.close()
	restored.emit()
	var tray: DiceTray = _session.tray
	tray.close()
	# A restored roll waiting on a marker prompt shows it again.
	var state: GameState = _session.state
	var pending: PendingDecision = state.pending
	if state.active_roll != null:
		tray.begin(state.active_roll)
		if pending != null and pending.kind == PendingDecision.Kind.ROLL_CHOICE and _session.decides(pending):
			tray.ask_choice(pending)
		elif pending != null and pending.kind == PendingDecision.Kind.ROLL_CHOICE:
			tray.show_waiting(Session.waiting_text(pending))
	_session.message(message)
	_session.refresh_all()


## The state changed: game-side caches no longer hold, and the status line
## shows what core waits for now (even while events still play back).
func _state_changed() -> void:
	_session.caches.clear()
	state_changed.emit()
	_session.hud.refresh_status(_session.state)


func _pump() -> void:
	while not _playing and not _queue.is_empty():
		var event: GameEvent = _queue.pop_front()
		event_log.append(event)
		print("event: ", event.describe())
		_play(event)
	if not _playing and _queue.is_empty():
		_session.refresh_all()


func _resume() -> void:
	_playing = false
	_pump()


func _play(event: GameEvent) -> void:
	var hud: Hud = _session.hud
	var tray: DiceTray = _session.tray
	var views: Dictionary[int, ModelView] = _session.views
	if views.has(event.model_id):
		views[event.model_id].note_event(event)
	match event.kind:
		GameEvent.Kind.TURN_STARTED:
			hud.show_message("Turn %d begins." % event.data["turn"])
		GameEvent.Kind.FIRST_PLAYER_CHOSEN:
			hud.show_message("%s activates first." % UiStyle.player_bb(event.player))
		GameEvent.Kind.ACTIVATION_STARTED:
			tray.close()
			if _session.selection.id != event.model_id:
				_session.select_model(event.model_id)
		GameEvent.Kind.MODEL_STOOD_UP:
			hud.show_message("Model %d stands up: half movement this activation." % event.model_id)
		GameEvent.Kind.ROLL_REQUESTED:
			tray.begin(event.roll)
		GameEvent.Kind.ROLL_CHOICE_MADE:
			tray.add_choice(event)
		GameEvent.Kind.DECISION_NEEDED:
			_on_decision(event.decision)
		GameEvent.Kind.ROLL_RESOLVED:
			_playing = true
			tray.show_result(event.result, _resume)
		GameEvent.Kind.MODEL_MOVED:
			_play_move(event)
		GameEvent.Kind.MODEL_FELL:
			_play_fall(event)
		GameEvent.Kind.MOVE_ROLL_POINT:
			hud.show_message("Model %d: %s" % [event.model_id, event.data.get("roll", "")])
		GameEvent.Kind.INJURY_APPLIED:
			var short: String = String(event.data.get("short", ""))
			if event.data.has("converted"):
				# A model keyword changed the result (GOLEM, TOUGH).
				short = "%s; %s" % [String(event.data["converted"]), short]
			tray.show_effect(short)
			hud.show_message(String(event.data.get("text", "")))
		GameEvent.Kind.MODEL_WENT_DOWN:
			views[event.model_id].sync(_session.state.get_model(event.model_id))
		GameEvent.Kind.MODEL_OUT_OF_ACTION:
			views[event.model_id].visible = false
			if _session.selection.id == event.model_id:
				_session.deselect()
		GameEvent.Kind.MARKERS_GAINED:
			hud.show_message("Model %d: %s (+%d)" % [event.model_id, event.data.get("reason", ""), int(event.data.get("count", 0))])
			if event.data.has("keyword"):
				tray.add_effect(String(event.data.get("reason", "")))
			elif event.data.has("ability"):
				# Blessed Stigmata after Regenerate: a line under Regenerate's.
				tray.add_note("%s: +%d %s marker%s" % [
					String(event.data.get("reason", "")), int(event.data.get("count", 0)),
					Markers.label(StringName(event.data.get("marker", ""))).to_lower(), "" if int(event.data.get("count", 0)) == 1 else "s"
				])
		GameEvent.Kind.MARKERS_REMOVED:
			if event.data.has("keyword"):
				# REGENERATE at the start of the activation: automatic, a tray line.
				tray.show_notes("Start of activation", PackedStringArray(["%s: −%d %s marker%s" % [
					String(event.data.get("reason", "")), int(event.data.get("count", 0)),
					Markers.label(StringName(event.data.get("marker", ""))).to_lower(), "" if int(event.data.get("count", 0)) == 1 else "s"
				]]))
			hud.show_message("Model %d: %s removes %d %s marker%s." % [
				event.model_id, event.data.get("reason", ""), int(event.data.get("count", 0)),
				Markers.label(StringName(event.data.get("marker", ""))).to_lower(), "" if int(event.data.get("count", 0)) == 1 else "s"
			])
		GameEvent.Kind.EFFECT_GAINED:
			# Aim after a successful Aim roll.
			tray.add_effect(String(event.data.get("text", "")))
			hud.show_message("Model %d: %s." % [event.model_id, event.data.get("text", "")])
		GameEvent.Kind.CHARGE_REACTION:
			hud.show_message("Model %d is %s: it rolls a D3 and may move before model %d's charge." % [
				event.model_id, String(event.data.get("keyword", "")).to_upper(), int(event.data.get("charger_id", -1))
			])
		GameEvent.Kind.CHARGE_REROUTED:
			var rerouted: String = "Model %d's charge follows model %d" % [event.model_id, int(event.data["declared_id"])]
			if event.data.get("interposed", false):
				rerouted = "Model %d's charge now runs into model %d (in the way of model %d)" % [
					event.model_id, int(event.data["target_id"]), int(event.data["declared_id"])
				]
			hud.show_message("%s: %s." % [rerouted, event.data.get("label", "")])
		GameEvent.Kind.MOVE_STOPPED:
			hud.show_message("Model %d's move stops: %s." % [event.model_id, event.data.get("reason", "")])
		GameEvent.Kind.LEDGE_ROLL:
			tray.set_reason(String(event.data.get("reason", "")))
			hud.show_message(String(event.data.get("reason", "")))
		GameEvent.Kind.ACTIVATION_ENDED:
			var reason: String = event.data.get("reason", "")
			if reason in ["failed risky roll", "went Down", "taken Out of Action"]:
				tray.note_activation_ended()
				hud.show_message("Model %d %s: its activation ends." % [
					event.model_id, "failed a risky roll" if reason == "failed risky roll" else reason
				])
			elif reason.contains("(") and not reason.begins_with("ended"):
				# A weapon keyword ended it after the Shoot ("Reload (Mortar Tube)").
				tray.note_activation_ended()
				tray.add_effect(reason)
				hud.show_message("Model %d: %s, its activation ends." % [event.model_id, reason])
		GameEvent.Kind.OVERRIDE_APPLIED:
			hud.show_message("Override: %s" % event.data.get("text", ""))
		GameEvent.Kind.CHARGE_DECLARED:
			var text: String = "Model %d charges model %d" % [event.model_id, int(event.data["target_id"])]
			if event.data.get("interposed", false):
				text = "Model %d charges model %d (in the way of model %d)" % [
					event.model_id, int(event.data["target_id"]), int(event.data["declared_id"])
				]
			hud.show_message("%s: %s." % [text, event.data.get("label", "")])
		GameEvent.Kind.CHARGE_DISTANCE:
			var reaches: bool = event.data["reaches"]
			if event.data.has("no_bonus"):
				tray.show_notes("Charge", PackedStringArray([
					"%s: no charge D6; the charge is its Movement only." % String(event.data["no_bonus"])
				]))
			tray.show_effect("%s %.1f\" of %.1f\" needed" % [
				"Charge reaches:" if reaches else "Charge falls short:", float(event.data["distance"]), float(event.data["length"])
			])
		GameEvent.Kind.CHARGE_FAILED:
			var why: String = String(event.data.get("reason", ""))
			if why == "not far enough":
				tray.show_effect("Charge failed: %.1f\" of %.1f\"" % [float(event.data["distance"]), float(event.data["length"])])
				hud.show_message("Model %d's charge falls short; it stops outside every enemy's 1\" zone." % event.model_id)
			else:
				# A roll on the way (or going Down) stopped it: the roll in the tray failed the charge.
				tray.show_effect("charge failed")
				hud.show_message("Model %d's charge fails: %s." % [event.model_id, why])
		GameEvent.Kind.CHARGED:
			var charged: Array = event.data["charged"]
			hud.show_message("Model %d is in melee: charged %s." % [
				event.model_id, ", ".join(charged.map(func(id: int) -> String: return "model %d" % id))
			])
		GameEvent.Kind.RETREAT_STARTED:
			hud.show_message("Model %d retreats: free attacks first." % event.model_id)
		GameEvent.Kind.FREE_ATTACK:
			if event.data.get("no_weapon", false):
				tray.show_notes("Free attack", PackedStringArray([
					"Model %d has no melee weapon: no free attack against model %d." % [event.model_id, int(event.data["target_id"])]
				]))
			else:
				hud.show_message("Model %d makes a free melee attack against retreating model %d." % [event.model_id, int(event.data["target_id"])])
		GameEvent.Kind.ATTACK_STARTED:
			var hand: String = " (off-hand)" if event.data.get("off_hand", false) else ""
			if int(event.data.get("number", 1)) > 1 or int(event.data.get("left", 0)) > 0:
				hand += " (attack %d, %d more to come)" % [int(event.data.get("number", 1)), int(event.data.get("left", 0))]
			var against: String = "model %d" % int(event.data["target_id"]) if int(event.data["target_id"]) != -1 else "a point on the ground"
			if event.data.has("blast"):
				hand += " (blast %s\")" % str(event.data["blast"])
			hud.show_message("Model %d attacks %s with the %s%s." % [
				event.model_id, against, String(event.data.get("weapon", "")), hand
			])
		GameEvent.Kind.BLAST_HITS:
			var hit: Array = event.data["hit_ids"]
			var names: String = ", ".join(hit.map(func(id: int) -> String:
				var model: ModelState = _session.state.get_model(id)
				return "model %d%s" % [id, " (own)" if model != null and model.player == event.player else ""]
			)) if not hit.is_empty() else "nobody"
			tray.add_effect("Blast hits: %s" % names)
			hud.show_message("The %s's blast hits %s." % [String(event.data.get("weapon", "")), names])
		GameEvent.Kind.SCATTERED:
			var moved: String = "Scattered %.1f\"" % float(event.data["distance"])
			tray.add_effect(moved)
			hud.show_message("%s." % moved)
		GameEvent.Kind.FUMBLED:
			tray.add_effect("Fumble: it lands at the attacker's feet")
			hud.show_message("Model %d fumbles the %s: it hits itself." % [event.model_id, String(event.data.get("weapon", ""))])
		GameEvent.Kind.SHOT_INTO_MELEE:
			var into: String
			if event.data.get("own", false):
				into = "%d: the shot goes against own model %d" % [int(event.data["roll"]), int(event.data["target_id"])]
				if int(event.data.get("picked_from", 1)) > 1:
					into += " (picked at random of %d)" % int(event.data["picked_from"])
			else:
				into = "%d: the shot goes against model %d" % [int(event.data["roll"]), int(event.data["target_id"])]
			tray.show_effect(into)
			hud.show_message("Shooting into melee: %s." % into)
		GameEvent.Kind.ATTACK_AUTO_HIT:
			var auto: String = "%s: hits model %d automatically (no attack roll, never a critical)" % [
				String(event.data.get("keyword", "")), int(event.data["target_id"])
			]
			tray.set_reason(auto)
			hud.show_message("Model %d's %s %s." % [event.model_id, String(event.data.get("weapon", "")), auto.get_slice(": ", 1)])
		GameEvent.Kind.ATTACKS_LOST:
			tray.add_effect("%d attack%s lost: no legal target left" % [int(event.data["lost"]), "" if int(event.data["lost"]) == 1 else "s"])
			hud.show_message("Model %d: no legal target left for the %s; %d attack%s lost." % [
				event.model_id, String(event.data.get("weapon", "")), int(event.data["lost"]), "" if int(event.data["lost"]) == 1 else "s"
			])
		GameEvent.Kind.ATTACK_MISSED:
			var why: String = String(event.data.get("reason", ""))
			if why != "the attack roll failed":
				tray.show_effect("miss: %s" % why)
			hud.show_message("Model %d misses: %s." % [event.model_id, why])
		GameEvent.Kind.PLAYER_TO_ACT:
			pass
		# Brief 024 (Heretic Legion).
		GameEvent.Kind.HIDDEN_CHANGED:
			if event.data.get("hidden", false):
				tray.add_effect("Hidden")
				hud.show_message("Model %d is hidden: no ranged attack or charge may target it." % event.model_id)
			else:
				hud.show_message("Model %d is no longer hidden: %s." % [event.model_id, String(event.data.get("reason", ""))])
		GameEvent.Kind.MODEL_REMOVED:
			views[event.model_id].visible = false
			if _session.selection.id == event.model_id:
				_session.deselect()
			tray.add_effect("Model %d removed from the game" % event.model_id)
			hud.show_message("Model %d is removed from the game: %s." % [event.model_id, String(event.data.get("reason", ""))])
		GameEvent.Kind.ABILITY_USED:
			tray.add_effect(String(event.data.get("text", "")))
			hud.show_message("Model %d: %s." % [event.model_id, String(event.data.get("text", ""))])
		GameEvent.Kind.LINE_MOVE_OFFERED:
			tray.add_effect("Puppet Master: model %d moves up to %d\"" % [event.model_id, int(event.data.get("inches", 0))])
		GameEvent.Kind.BLOWN_AWAY:
			var blown: String = "Model %d blown %.1f\" of %d\"" % [event.model_id, float(event.data.get("distance", 0.0)), int(event.data.get("inches", 0))]
			if event.data.get("falls", false):
				blown += ", over a ledge"
			elif float(event.data.get("distance", 0.0)) < float(event.data.get("inches", 0)) - 0.05:
				blown += " (stopped: %s)" % String(event.data.get("reason", ""))
			tray.add_effect(blown)
			hud.show_message("Mighty Explosion: %s." % blown)
		_:
			_play_match(event)


## The events of a match (brief 012): deployment, morale, VP, the end.
func _play_match(event: GameEvent) -> void:
	var hud: Hud = _session.hud
	var tray: DiceTray = _session.tray
	match event.kind:
		GameEvent.Kind.MATCH_SET_UP:
			hud.show_message("%s: deployment." % String(event.data.get("scenario", "")))
		GameEvent.Kind.ZONE_CHOSEN:
			if event.player >= 0:
				hud.show_message("%s deploys %s." % [UiStyle.player_bb(event.player), String(event.data.get("zone", ""))])
		GameEvent.Kind.DEPLOYMENT_ORDER:
			hud.show_message("%s: %s" % [UiStyle.player_bb(event.player), String(event.data.get("reason", ""))])
		GameEvent.Kind.MODEL_DEPLOYED:
			_session.sync_views()
			var how: String = "brought in reinforcement" if event.data.get("reserve", false) else "placed"
			hud.show_message("%s %s model %d." % [UiStyle.player_bb(event.player), how, event.model_id])
		# Brief 026: the random scenario.
		GameEvent.Kind.SCENARIO_PART_SET:
			hud.show_message("Scenario %s: %s%s" % [String(event.data.get("part", "")), String(event.data.get("name", "")), " (chosen)" if event.data.get("by_hand", false) else ""])
		GameEvent.Kind.SCENARIO_CONFIRMED:
			if event.data.get("both", false):
				tray.close()
				hud.show_message("Scenario: %s." % String(event.data.get("scenario", "")))
				for line: String in event.data.get("briefing", []):
					hud.show_message(line)
			else:
				hud.show_message("%s confirms the scenario." % UiStyle.player_bb(event.player))
		GameEvent.Kind.MARKER_PLACED:
			var at: Vector3 = event.data.get("at", Vector3.ZERO)
			var what: String = "a tunnel marker" if String(event.data.get("kind", "")) == ObjectiveMarkers.TUNNEL else "objective marker %d" % (int(event.data.get("index", 0)) + 1)
			hud.show_message("%s places %s at (%.1f, %.1f)." % [UiStyle.player_bb(event.player), what, at.x, at.z])
		GameEvent.Kind.MARKER_DROPPED, GameEvent.Kind.RESERVE_ACTIVATED, GameEvent.Kind.RESERVES_COLLAPSED:
			if event.kind == GameEvent.Kind.RESERVES_COLLAPSED:
				_session.sync_views()
			hud.show_message(String(event.data.get("text", "")))
		GameEvent.Kind.GROUPS_SET:
			hud.show_message("%s splits the warband: %d in the second group." % [UiStyle.player_bb(event.player), (event.data.get("second", []) as Array).size()])
		GameEvent.Kind.RESERVES_HELD:
			hud.show_message("%s ends the turn keeping %d reinforcements back." % [UiStyle.player_bb(event.player), int(event.data.get("left", 0))])
		GameEvent.Kind.GAME_LENGTH_ROLLED:
			var ends: bool = event.data.get("ends", false)
			tray.show_effect("Game length: %d — %s" % [int(event.data.get("roll", 0)), "the game ends" if ends else "one more turn"])
			hud.show_message("Game length roll: %d, %s." % [int(event.data.get("roll", 0)), "the game ends now" if ends else "the game goes on"])
		GameEvent.Kind.DEPLOYMENT_FINISHED:
			tray.close()
			hud.show_message("Every model is placed: turn 1 begins.")
		GameEvent.Kind.MORALE_CHECK:
			tray.set_reason(String(event.data.get("reason", "")))
			hud.show_message(String(event.data.get("reason", "")))
		GameEvent.Kind.MORALE_RESULT:
			_morale_shown = true
			tray.show_effect("Morale check %s" % String(event.data.get("text", "")))
			hud.show_message("%s's morale check %s." % [UiStyle.player_bb(event.player), String(event.data.get("text", ""))])
		GameEvent.Kind.WARBAND_SHAKEN:
			hud.show_message("%s's warband is Shaken: every success roll of its models is risky; it checks again next turn." % UiStyle.player_bb(event.player))
		GameEvent.Kind.WARBAND_FLED:
			hud.show_message("%s's warband flees!" % UiStyle.player_bb(event.player))
		GameEvent.Kind.VP_SCORED:
			_vp_lines.append("%s +%d VP: %s" % [UiStyle.player_bb(event.player), int(event.data["amount"]), String(event.data.get("text", ""))])
		GameEvent.Kind.DEED_COMPLETED:
			hud.show_message("Glorious deed, %s: %s — %s" % [
				UiStyle.player_bb(event.player), String(event.data.get("label", "")), String(event.data.get("text", ""))
			])
		GameEvent.Kind.TURN_SCORED:
			_show_vp_lines("End of turn %d: victory points" % int(event.data["turn"]))
		GameEvent.Kind.GAME_ENDED:
			_show_vp_lines("End of the game: victory points")
			hud.show_message(String(event.data.get("reason", "")))
		# Brief 023: New Antioch's rules.
		GameEvent.Kind.FIRETEAM_JOINED:
			hud.show_message("Fireteam: model %d activates with model %d; select either to act, switch after any action." % [event.model_id, int(event.data.get("with_id", -1))])
		GameEvent.Kind.FIRETEAM_SWITCHED:
			if _session.selection.id != event.model_id:
				_session.select_model(event.model_id)
		GameEvent.Kind.ACTIVATION_FORCED:
			hud.show_message("Hold Your Fire!: %s must activate model %d next." % [UiStyle.player_bb(event.player), event.model_id])
		GameEvent.Kind.MINE_SET:
			_session.sync_views()
			hud.show_message("Model %d mined terrain piece %d." % [event.model_id, int(event.data["piece_id"])])
		GameEvent.Kind.MINE_DETONATED:
			_session.sync_views()
			tray.add_effect("mine goes off")
			hud.show_message("A mine goes off under model %d!" % event.model_id)
		GameEvent.Kind.MINE_DEFUSED:
			_session.sync_views()
			hud.show_message("Model %d defuses the mine on piece %d." % [event.model_id, int(event.data["piece_id"])])
		GameEvent.Kind.COVER_CHANGED:
			hud.show_message("Model %d %s." % [event.model_id, "is no longer in cover (it moved)" if event.data.get("lost", false) else "counts as in cover until it moves (%s)" % String(event.data.get("label", ""))])
		GameEvent.Kind.DEPLOYABLE_PLACED:
			_session.sync_views()
			hud.show_message("%s set up %s (model %d)." % [UiStyle.player_bb(event.player), String(event.data.get("item", "")), event.model_id])
		GameEvent.Kind.DEPLOYABLE_REMOVED:
			_session.sync_views()
			hud.show_message("Model %d (%s) is removed: %s." % [event.model_id, String(event.data.get("item", "")), String(event.data.get("reason", ""))])


## The VP scored since the last lines, as tray lines (after a short pause
## when a morale check was just shown, so it can be read).
func _show_vp_lines(title: String) -> void:
	if _vp_lines.is_empty():
		return
	var lines: PackedStringArray = _vp_lines.duplicate()
	_vp_lines.clear()
	var tray: DiceTray = _session.tray
	if _morale_shown and tray.is_inside_tree():
		_morale_shown = false
		_playing = true
		tray.get_tree().create_timer(MORALE_PAUSE_SECONDS).timeout.connect(func() -> void:
			tray.show_notes(title, lines)
			_resume()
		)
		return
	_morale_shown = false
	tray.show_notes(title, lines)


func _on_decision(decision: PendingDecision) -> void:
	if not _session.decides(decision):
		# Online: the prompt is on the deciding player's screen only (ruling 6 of brief 015).
		if decision.kind == PendingDecision.Kind.ROLL_CHOICE:
			_session.tray.show_waiting(Session.waiting_text(decision))
		_session.message(Session.waiting_text(decision))
		decision_needed.emit(decision)
		return
	match decision.kind:
		PendingDecision.Kind.ROLL_CHOICE:
			_session.tray.ask_choice(decision)
		PendingDecision.Kind.MOVE:
			if _session.selection.id != decision.model_id:
				_session.select_model(decision.model_id)
			if decision.on_end.is_valid():
				# A move inside something else (a SKIRMISHER before a charge).
				_session.tray.show_effect("may move up to %.1f\"" % decision.budget)
				_session.message("%s: click inside its area to move it, or %s." % [
					UiStyle.player_bb(decision.player), decision.finish_label if decision.finish_label != "" else "Finish move"
				])
		PendingDecision.Kind.CHARGE_CONTACT:
			if _session.selection.id != decision.model_id:
				_session.select_model(decision.model_id)
			_session.message("Click a spot on the arc to end the charge there (Enter keeps first contact).")
		PendingDecision.Kind.SCATTER:
			# Brief 014: the opponent places the missed blast (ScatterMode).
			if _session.selection.id != decision.model_id:
				_session.select_model(decision.model_id)
			_session.tray.add_effect("scatters exactly %d\"" % int(decision.budget))
	decision_needed.emit(decision)


func _play_move(event: GameEvent) -> void:
	var raw: Array = event.data["path"]
	var path: Array[Vector3] = []
	for point: Vector3 in raw:
		path.append(point)
	var shown: Array[Vector3] = ModelView.shown_path(path, event.data.get("kinds", []), _session.state.height_field())
	slide_started.emit()
	_playing = true
	var end: Vector3 = path[path.size() - 1]
	var view: ModelView = _session.views[event.model_id]
	view.slide_along(shown, func() -> void:
		view.place_at(end)
		_resume()
	)


## A failed jump: up the arc to over the gap, straight down, and over to
## where it can stop.
func _play_fall(event: GameEvent) -> void:
	var from: Vector3 = event.data["from"]
	var over: Vector3 = event.data["over"]
	var to: Vector3 = event.data["to"]
	var shown: Array[Vector3] = [from]
	var far: Vector3 = from + (over - from) * 2.0
	shown.append_array(ModelView.jump_arc(from, far, true))
	shown.append(Vector3(over.x, to.y, over.z))
	shown.append(to)
	var cause: String = String(event.data.get("reason", ""))
	_session.message("Model %d falls %.1f\"%s." % [event.model_id, float(event.data["height"]), " (%s)" % cause if cause != "" else ""])
	slide_started.emit()
	_playing = true
	var view: ModelView = _session.views[event.model_id]
	view.slide_along(shown, func() -> void:
		view.place_at(to)
		_resume()
	)
