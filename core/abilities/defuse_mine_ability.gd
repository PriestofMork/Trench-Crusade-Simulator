class_name DefuseMineAbility
extends Ability
## Defuse Mine (Combat Engineer; brief 023): moving into contact with a
## MINED piece, its player is asked whether it tries to defuse the mine (a
## risky success roll; Mines carries it out). The model that set the mine
## defuses it with no roll.


func _init() -> void:
	super(&"defuse_mine", "Defuse Mine", "On moving into contact with a mine: may try to defuse it (risky roll; a failure sets it off and ends the activation).")
