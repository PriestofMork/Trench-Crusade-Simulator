class_name KeywordEntry
extends RefCounted
## One keyword as listed on an item or model: the keyword and its value
## (null, a number, or an Array of keyword names; see Keyword.Value). Never
## changed once read.

var keyword: Keyword
var value: Variant = null


func _init(p_keyword: Keyword, p_value: Variant = null) -> void:
	keyword = p_keyword
	value = p_value


func id() -> StringName:
	return keyword.id


## "Automatic (3)".
func text() -> String:
	return keyword.text(value)


## As written in data: "AUTOMATIC(3)" (Keyword.tag_text()).
func tag_text() -> String:
	return keyword.tag_text(value)
