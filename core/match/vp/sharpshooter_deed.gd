class_name SharpshooterDeed
extends SniperDeed
## Sharpshooter (brief 026): Sniper against any enemy model: a ranged attack
## with both the long range and the cover modifier takes it Out of Action.
## BLAST attacks and attacks that hit with no roll (no modifiers) do not count.


func _init() -> void:
	label = "Sharpshooter"
	meaning = "Take an enemy model Out of Action with a ranged attack at long range against a target in cover (not BLAST)."
	keyword = ""


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.data.get(Cause.BLAST, false):
		return
	super(state, match_state, event, events)
