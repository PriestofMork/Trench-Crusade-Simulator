class_name ActivationStart
extends Resolution
## The start of an activation held up by a decision of an activation-start
## rule (REGENERATE; ruling 6 of brief 010b): what the activation goes on
## with once it is answered, the first action that started it (the
## parameters of its BeginActionCommand) or ending it at once
## (EndActivationCommand). Lives on GameState.resolution while the
## ACTIVATION_CHOICE decision waits; undo snapshots copy it.

var player: int = -1
## The action, or &"" when the activation ends at once.
var action_id: StringName = &""
var target_id: int = -1
var allow_rolls: bool = false
var descent_mode: Transitions.DescentMode = Transitions.DescentMode.DROP
var weapon_slot: int = -1
## The activation-start rule that asked (an index into Ruleset.activation_rules).
var rule_index: int = -1


func copy() -> Resolution:
	var result: ActivationStart = ActivationStart.new()
	copy_into(result)
	result.player = player
	result.action_id = action_id
	result.target_id = target_id
	result.allow_rolls = allow_rolls
	result.descent_mode = descent_mode
	result.weapon_slot = weapon_slot
	result.rule_index = rule_index
	return result
