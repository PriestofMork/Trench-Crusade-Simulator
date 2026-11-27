class_name QuickBurstsAbility
extends Ability
## Quick Bursts (Submachine Gun; ruling 7 of brief 013): two separate Shoot
## actions with the item in one activation. That is the item's own
## SHOOT ACTIONS(2) tag (ruling 22 of brief 010; the importer sets it); the
## ability itself only names it in the panel.


func _init() -> void:
	super(&"quick_bursts", "Quick Bursts", "The model may take two separate Shoot actions with this weapon in one activation.")
