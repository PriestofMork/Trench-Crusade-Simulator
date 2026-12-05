class_name SiteOfWorshipAbility
extends Ability
## Site of Worship (Field Shrine; brief 023): set up after its carrier is
## deployed (DEPLOYABLE, Deployables); each one on the table counts as 3 more
## standing models for its player's morale, 9 at most in all.


func _init() -> void:
	super(&"site_of_worship", "Site of Worship", "Set up in your zone after its carrier deploys; each on the table counts as 3 extra standing models for morale (9 at most).")


func morale_bonus() -> int:
	return 3


func morale_bonus_cap() -> int:
	return 9
