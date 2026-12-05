class_name TearItDownAbility
extends Ability
## Tear it Down! (Field Shrine; brief 023): enemies may shoot, charge and
## fight the set-up piece as an enemy model; any hit or blast removes it, with
## no injury roll. Carried out by Deployables and Attacks; nothing to hook here.


func _init() -> void:
	super(&"tear_it_down", "Tear it Down!", "Enemies may attack the shrine like a model; any hit or blast removes it.")
