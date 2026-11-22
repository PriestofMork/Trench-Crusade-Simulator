class_name ConsumableKeyword
extends Keyword
## CONSUMABLE (ruling 3 of brief 013): a campaign rule (the item is lost after
## the game it was used in). It has no effect in a single game yet.


func _init() -> void:
	super(&"consumable", "Consumable", "Campaign only: lost after the game it is used in. No effect in a single game.")
