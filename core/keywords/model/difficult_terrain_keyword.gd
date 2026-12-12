class_name DifficultTerrainKeyword
extends Keyword
## DIFFICULT TERRAIN (brief 024): named only so a model can have NEGATE
## (DIFFICULT TERRAIN) (the War Wolf). There is no difficult terrain in the
## game yet, so neither has any effect.


func _init() -> void:
	super(&"difficult_terrain", "Difficult Terrain", "No effect until difficult terrain exists in the game.", Value.NONE, Holder.MODEL)
