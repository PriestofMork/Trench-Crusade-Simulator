class_name RandomScenario
extends RefCounted
## Builds the scenario a set of rolled parts makes (brief 026, ruling 2): an
## ordinary Scenario with the deployment's zones, game length, reserve rule
## and INFILTRATOR rule, the victory condition's VP sources and markers, and
## the four glorious deeds worth the victory condition's deed VP. Each part
## is data (RandomParts) plus small registered rules (VP sources, reserve
## rules).


## The scenario of `parts`, or null with the reason in `errors`.
static func build(parts: Dictionary, errors: PackedStringArray, data: RandomParts = null) -> Scenario:
	if data == null:
		data = RandomParts.standard()
	var error: String = data.parts_error(parts)
	if error != "":
		errors.append(error)
		return null
	var deployment: Dictionary = data.deployment(String(parts[RandomParts.DEPLOYMENT]))
	var victory: Dictionary = data.victory(String(parts[RandomParts.VICTORY]))
	var battlefield: Dictionary = data.battlefield(String(parts[RandomParts.BATTLEFIELD]))
	var scenario: Scenario = Scenario.new()
	scenario.id = &"random"
	scenario.parts = parts.duplicate(true)
	scenario.name = "%s: %s" % [deployment["name"], victory["name"]]
	scenario.table_width = data.table.x
	scenario.table_depth = data.table.y
	for i: int in (deployment["zones"] as Array).size():
		var zone: DeploymentZone = DeploymentZone.parse(deployment["zones"][i], "%s, zone %d" % [deployment["name"], i + 1], errors)
		if zone == null:
			return null
		scenario.zones.append(zone)
	scenario.zone_roll_off = true
	scenario.infiltrators_last = String(deployment.get("infiltrators", "own")) == "own"
	scenario.turns = int(deployment.get("turns", 6))
	scenario.end_roll_turn = int(deployment.get("end_roll_turn", 0))
	scenario.reserve_rule = StringName(String(deployment.get("reserves", "")))
	scenario.markers = int(victory.get("markers", 0))
	var registry: VpRegistry = VpRegistry.standard()
	for raw: Variant in victory.get("vp", []):
		var source: VpSource = registry.create(StringName(String(raw["source"])))
		if source == null:
			errors.append("Unknown VP source '%s'." % raw["source"])
			return null
		source.configure(raw, String(victory["name"]), errors)
		scenario.vp_sources.append(source)
	for id: Variant in parts[RandomParts.DEEDS]:
		var deed: VpSource = registry.create(StringName(String(id)))
		if deed == null:
			errors.append("Unknown glorious deed '%s'." % id)
			return null
		deed.configure({"vp": int(victory.get("deed_vp", 1))}, String(id), errors)
		scenario.vp_sources.append(deed)
	scenario.briefing = briefing(parts, data)
	scenario.briefing.insert(1, "Battlefield: %s (any map; nothing is checked)." % battlefield["name"])
	return scenario


## The briefing lines for `parts` (complete or not).
static func briefing(parts: Dictionary, data: RandomParts = null) -> PackedStringArray:
	if data == null:
		data = RandomParts.standard()
	var lines: PackedStringArray = PackedStringArray()
	var deployment: Dictionary = data.deployment(String(parts.get(RandomParts.DEPLOYMENT, "")))
	if not deployment.is_empty():
		var length: String = "6 turns" if int(deployment.get("end_roll_turn", 0)) == 0 else "6 turns; after turn 5 a D6 ends the game on 1-2"
		lines.append("Deployment: %s (%s). %s" % [deployment["name"], length, _deployment_text(String(deployment["id"]))])
	var victory: Dictionary = data.victory(String(parts.get(RandomParts.VICTORY, "")))
	if not victory.is_empty():
		lines.append("Victory: %s. %s" % [victory["name"], _victory_text(String(victory["id"]))])
	return lines


static func _deployment_text(id: String) -> String:
	match id:
		"standard":
			return "Zones 12\" deep on the West and East edges."
		"flank_attack":
			return "Zones 12\" deep on half the West edge (north) and half the East edge (south)."
		"tunnels":
			return "Each player places a tunnel marker in the enemy half; half of each warband comes in through it (no Dash), and those not in by the end of turn 3 are Out of Action."
		"fog_of_war":
			return "The starting group (more models, every base of 40mm or more) deploys West or East; every reinforcement comes in during turn 1, at an edge a D6 picks."
		"chance_encounter":
			return "Zones 9\" deep on the West and East edges; no one starts on the table: half of each warband comes in during turn 1, the rest during turn 2."
		"long_distance":
			return "Zones are triangles with 8\" sides in the north-west and south-east corners."
	return ""


static func _victory_text(id: String) -> String:
	match id:
		"attritional_battle":
			return "VP for every enemy model taken Out of Action (its ducats ÷ 10 and glory ÷ 3, rounded up); 10 VP per glorious deed."
		"take_and_hold":
			return "Six markers; 3 VP per marker held at the end of turn 3, 5 VP each at the end of the game; 1 VP per glorious deed."
	return ""
