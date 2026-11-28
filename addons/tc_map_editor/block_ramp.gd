@tool
@icon("res://addons/tc_map_editor/icons/block_ramp.svg")
class_name BlockRamp
extends BlockBox
## A rules ramp (brief 016): like BlockBox, but its top rises along its own
## +x axis, from its underside at the -x end to its full height at the +x end
## (docs/rules/terrain.md). Turn it to point the slope where it climbs.


func is_ramp() -> bool:
	return true
