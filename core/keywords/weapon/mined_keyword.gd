class_name MinedKeyword
extends Keyword
## MINED (brief 023; docs/rules/new-antioch.md): a terrain keyword. A
## terrain piece is MINED while it is in GameState.mines (Set Mine); a model
## moving into contact with it sets it off (Mines). Registered so that
## NEGATE(MINED) can name it: a model with it does not set mines off.


func _init() -> void:
	super(&"mined", "Mined", "A model moving into contact sets the mine off: it stops and takes an injury roll with SHRAPNEL.")
