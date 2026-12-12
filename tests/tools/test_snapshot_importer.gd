extends GutTest
## The snapshot importer (brief 013, rulings 1 to 4) on a small invented
## fixture (tests/fixtures/snapshot/): units, items and the faction file come
## out in our format; what has no mapping is still imported, marked not
## implemented and reported; mercenaries, exploration and "special" items are
## left out; public data is refused as the output.

const FIXTURE: String = "res://tests/fixtures/snapshot"
const OUT: String = "user://import_test"

var report: SnapshotImporter.Report


func before_all() -> void:
	_clear(OUT)
	report = SnapshotImporter.new().run(FIXTURE, "fc_testers", OUT)


func after_all() -> void:
	_clear(OUT)


func _clear(folder: String) -> void:
	for sub: String in ["units", "items", "factions"]:
		var path: String = folder.path_join(sub)
		if not DirAccess.dir_exists_absolute(path):
			continue
		for file: String in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(file))


func _read(relative: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT.path_join(relative)))
	return parsed if parsed is Dictionary else {}


func test_the_files_come_out_in_our_format() -> void:
	assert_eq(report.errors, PackedStringArray())
	assert_eq(Array(DirAccess.get_files_at(OUT.path_join("units"))), ["test_captain.json"], "the mercenary is left out")
	assert_eq(Array(DirAccess.get_files_at(OUT.path_join("items"))), ["test_bomb.json", "test_plate.json", "test_rifle.json"], "no exploration item")
	var captain: Dictionary = _read("units/test_captain.json")
	assert_eq(captain["tags"], ["TEST LEAGUE", "ELITE", "TOUGH", "NEGATE(FEAR)", "Aim"], "brief 013b: one tag list")
	assert_eq(captain["pre_equipped"], ["test_plate"], "fixed kit")
	assert_eq(captain["equipment_rules"], [], "fixed armour fills the slot: no rule of its own")
	var rifle: Dictionary = _read("items/test_rifle.json")
	assert_eq(rifle["tags"], ["RANGED(24)", "2-HANDED", "+1 DICE", "BAYONET LUG"], "type, hands, range and numbers, then keywords")
	assert_false(rifle.has("keywords"), "no old fields")
	assert_eq(_read("items/test_plate.json")["tags"], ["ARMOUR(2)"])
	assert_eq(_read("items/test_bomb.json")["tags"], ["GRENADE", "RANGED(6)", "USES PER GAME(1)", "SCATTER", "BLAST(2)"], "Heavy Explosive is USES PER GAME(1)")
	var faction: Dictionary = _read("factions/testers.json")
	assert_eq(faction["units"]["test_captain"], {"cost": 60.0, "min": 1.0, "max": 1.0})
	assert_eq(faction["items"]["test_rifle"]["restrictions"], [{"rule": "warband_limit", "count": 2.0}])
	assert_eq(faction["items"]["test_plate"]["restrictions"], [{"rule": "model_keyword", "keywords": ["ELITE"]}])
	assert_eq(report.unmapped_restrictions, PackedStringArray(["Test Bomb: banned keyword kw_testers"]))


func test_the_files_load_as_units_and_items() -> void:
	var items: ItemCatalog = ItemCatalog.from_folder(OUT.path_join("items"))
	assert_eq(items.errors, PackedStringArray())
	var units: UnitCatalog = UnitCatalog.from_folders(OUT.path_join("units"), "", items)
	assert_eq(units.errors, PackedStringArray())
	assert_eq(units.get_unit(&"test_captain").base_mm, 32)
	var bomb: Weapon = items.get_item(&"test_bomb")
	assert_eq(bomb.unusable_reason(), "", "BLAST and SCATTER are implemented (brief 014)")
	assert_eq(items.get_item(&"test_plate").unusable_reason(), "", "armour is never unusable")


func test_unknown_keywords_and_abilities_are_marked_and_reported() -> void:
	var captain: Dictionary = _read("units/test_captain.json")
	assert_eq(captain["not_implemented"][0]["name"], "Mystery Move")
	assert_eq(captain["not_implemented"][0]["text"], "Does something odd.")
	var rifle: Dictionary = _read("items/test_rifle.json")
	assert_eq(rifle["not_implemented"][0]["name"], "WOBBLY")
	assert_eq(report.not_implemented_abilities, PackedStringArray(["Test Captain: Mystery Move (ab_mystery)"]))
	assert_true(report.not_implemented_keywords.has("Test Rifle: WOBBLY (kw_wobbly)"))
	assert_true(report.text().contains("Mystery Move"))


func test_public_data_is_refused_as_the_output() -> void:
	assert_ne(SnapshotImporter.output_error("res://data/units"), "")
	assert_ne(SnapshotImporter.output_error("res://data"), "")
	assert_eq(SnapshotImporter.output_error("res://data/private"), "")
	var refused: SnapshotImporter.Report = SnapshotImporter.new().run(FIXTURE, "fc_testers", "res://data/items")
	assert_eq(refused.errors.size(), 1)
	assert_false(FileAccess.file_exists("res://data/items/test_rifle.json"))


## Brief 024: factions are imported side by side; an item both use comes
## out byte for byte the same from either import.
func test_two_factions_sharing_an_item_write_the_same_file() -> void:
	var other: String = "user://import_test_rivals"
	var rivals: SnapshotImporter.Report = SnapshotImporter.new().run(FIXTURE, "fc_rivals", other)
	assert_eq(rivals.errors.size(), 0, "\n".join(rivals.errors))
	var mine: String = FileAccess.get_file_as_string(OUT.path_join("items/test_rifle.json"))
	assert_ne(mine, "")
	assert_eq(FileAccess.get_file_as_string(other.path_join("items/test_rifle.json")), mine)
	_clear(other)
