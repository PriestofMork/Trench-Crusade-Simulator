class_name ScatterMode
extends InteractionMode
## A SCATTER blast missed (core waits for a SCATTER decision; brief 014,
## ruling 8): the opponent sees the ring exactly the scatter distance around
## the original point, its spots in sight of that point marked blue and the
## others red (worked out once when the decision comes up). The spot on the
## ring nearest the mouse follows it, with the blast circle and rings on the
## models it would hit, or the reason it cannot go there. A click on a valid
## spot puts the point there (ScatterCommand). main.gd opens this mode while
## the decision is pending and leaves it once answered.

## Moves of the spot smaller than this keep the preview.
const POINT_STEP: float = 0.05

## The spot under the mouse on the ring, why it is not allowed ("" if it
## is), and what it would hit there.
var _at: Variant = null
var _error: String = ""
var _hits: Array[int] = []
## The decision the ring was drawn for.
var _drawn_for: PendingDecision = null


static func is_pending(state: GameState) -> bool:
	return state.pending != null and state.pending.kind == PendingDecision.Kind.SCATTER


## The spot on the ring under the mouse, or null.
func landing() -> Variant:
	return _at


func shows_sight() -> bool:
	return false


func refresh() -> void:
	var state: GameState = session.state
	var decision: PendingDecision = state.pending
	if decision != _drawn_for:
		_drawn_for = decision
		var spots: Array[Vector3] = Blast.scatter_ring(state, decision.scatter_from, decision.budget)
		var valid: Array[bool] = []
		for spot: Vector3 in spots:
			valid.append(Blast.scatter_error(state, decision.scatter_from, decision.budget, spot) == "")
		session.blast_view.show_scatter(decision.scatter_from, decision.budget, spots, valid, session.state.ground)
	session.message("%s: the blast scatters exactly %d\". Click a blue spot on the ring (it must see the original point)." % [
		UiStyle.player_bb(decision.player), int(decision.budget)
	])


func exit() -> void:
	_at = null
	_error = ""
	_hits = []
	_drawn_for = null
	session.blast_view.clear()
	session.distance_label.visible = false


func click(_screen_position: Vector2) -> bool:
	if _at == null or not is_pending(session.state):
		session.message("Click a blue spot on the scatter ring.")
		return true
	if _error != "":
		session.message(Session.bad(_error))
		return true
	session.send(ScatterCommand.new(session.state.pending.player, _at))
	return true


func hover() -> bool:
	if not is_pending(session.state):
		return true
	var selection: Selection = session.selection
	var point: Variant = selection.hover_override
	if point == null:
		var mouse: Vector2 = selection.mouse()
		point = null if selection.over_ui(mouse) else selection.floor_point(mouse)
	if point == null:
		return true
	var state: GameState = session.state
	var decision: PendingDecision = state.pending
	var spot: Vector3 = _on_ring(point)
	if _at != null and (_at as Vector3).distance_to(spot) <= POINT_STEP:
		return true
	_at = spot
	_error = Blast.scatter_error(state, decision.scatter_from, decision.budget, spot)
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var radius: float = Keywords.blast_radius(attacker.weapon_in(state.rules.items, attack.slot), attacker)
	var landed: Vector3 = Blast.landing(state, spot)
	# Compute on demand: the blast's sight checks only for a spot that is allowed.
	_hits = Blast.hits(state, landed, radius, attacker.player) if _error == "" else ([] as Array[int])
	session.blast_view.show_blast(state, landed, radius, _hits, attacker.player, _error == "")
	var label: Label = session.distance_label
	if _error != "":
		label.text = _error
	else:
		label.text = "Lands here: hits %s" % (", ".join(_hits.map(func(id: int) -> String: return "model %d" % id)) if not _hits.is_empty() else "nobody")
	label.position = session.camera.unproject_position(landed) + Vector2(18, -34)
	label.visible = true
	return true


## The spot on the ring (exactly the scatter distance from the original
## point) in the direction of `point`.
func _on_ring(point: Vector3) -> Vector3:
	var decision: PendingDecision = session.state.pending
	var from: Vector3 = decision.scatter_from
	var offset: Vector2 = Vector2(point.x - from.x, point.z - from.z)
	if offset.length() < 0.001:
		offset = Vector2.RIGHT
	offset = offset.normalized() * decision.budget
	return Vector3(from.x + offset.x, point.y, from.z + offset.y)
