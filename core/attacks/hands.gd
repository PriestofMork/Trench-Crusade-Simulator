class_name Hands
extends RefCounted
## What a model's items take in hands (docs/rules/keywords.md, "Hands";
## rulings 17 to 20 of brief 010). A model has melee hands and ranged hands
## (profile values, 2 each by default). A melee weapon takes its hands in
## melee hands, a ranged weapon in ranged hands, a grenade none; keywords
## change that (Keyword.adjust_hands(): a PISTOL also takes a melee hand, a
## HELD item one of each, a CUMBERSOME weapon always two). A model whose
## keywords let it (Keyword.one_handed_two_hander(): STRONG) carries one
## two-handed melee weapon in one melee hand, unless it always takes two.


## The hands `item` takes for `model`, before the model's own keywords: x
## melee hands, y ranged hands.
static func of_item(item: Weapon, model: ModelState) -> Vector2i:
	var need: Vector2i = Vector2i.ZERO
	# A weapon of several types takes its hands in each (MELEE and RANGED).
	if item.has_kind(Weapon.Kind.MELEE):
		need.x = item.hands
	if item.has_kind(Weapon.Kind.RANGED):
		need.y = item.hands
	for entry: KeywordEntry in Keywords.active(item, [model]):
		need = entry.keyword.adjust_hands(need, item)
	return need


## Hands all of `items` take for `model` (x melee, y ranged), with the
## model's keywords applied.
## A shield beside a two-handed SHIELD COMBO weapon takes no hand of that
## weapon's kind (Keyword.shield_hands_freed(); brief 013).
static func total(items: Array[Weapon], model: ModelState) -> Vector2i:
	var sum: Vector2i = Vector2i.ZERO
	var one_hander_used: bool = not _carries_two_hander_in_one_hand(model)
	var freed: Vector2i = Vector2i.ZERO
	for item: Weapon in items:
		for entry: KeywordEntry in Keywords.active(item, [model]):
			var hands: Vector2i = entry.keyword.shield_hands_freed(item, model)
			freed = Vector2i(maxi(freed.x, hands.x), maxi(freed.y, hands.y))
	for item: Weapon in items:
		var need: Vector2i = of_item(item, model)
		if not one_hander_used and item.is_melee() and need.x >= 2 and not Keywords.always_two_handed(item, model):
			need.x -= 1
			one_hander_used = true
		if item.kind == Weapon.Kind.SHIELD:
			need = Vector2i(maxi(need.x - freed.x, 0), maxi(need.y - freed.y, 0))
		sum += need
	return sum


## Why `items` are too much for `model`'s hands, or "".
static func error(items: Array[Weapon], model: ModelState) -> String:
	var sum: Vector2i = total(items, model)
	if sum.x > model.melee_hands:
		return "Its weapons and equipment take %d melee hands; the model has %d." % [sum.x, model.melee_hands]
	if sum.y > model.ranged_hands:
		return "Its weapons and equipment take %d ranged hands; the model has %d." % [sum.y, model.ranged_hands]
	return ""


## Whether `model` may carry the two-handed melee weapon `item` in one hand
## (STRONG, unless the weapon always takes two).
static func one_handed_allowed(item: Weapon, model: ModelState) -> bool:
	return item.is_melee() and _carries_two_hander_in_one_hand(model) and not Keywords.always_two_handed(item, model)


static func _carries_two_hander_in_one_hand(model: ModelState) -> bool:
	for entry: KeywordEntry in model.active_keywords():
		if entry.keyword.one_handed_two_hander():
			return true
	return false
