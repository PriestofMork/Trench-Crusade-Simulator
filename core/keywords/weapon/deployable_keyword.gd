class_name DeployableKeyword
extends Keyword
## DEPLOYABLE (brief 023; an item keyword): battlekit set up on the table
## during the game as a piece of its own (the Field Shrine). After its
## carrier is deployed, its player may set it up (Deployables).


func _init() -> void:
	super(&"deployable", "Deployable", "Set up on the table as a piece of its own after its carrier is deployed.")


func deploys_as_piece() -> bool:
	return true
