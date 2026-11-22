class_name BayonetLugKeyword
extends Keyword
## BAYONET LUG (ruling 5 of brief 013): a Bayonet can be fitted to this
## weapon. The Bayonet's restriction names this keyword (a needs_item_keyword
## rule: NeedsItemKeywordRule), checked when the loadout is.


func _init() -> void:
	super(&"bayonet_lug", "Bayonet Lug", "A Bayonet may be taken only with a weapon that has this.", Value.NONE, Holder.ITEM, RANGED_KINDS)
