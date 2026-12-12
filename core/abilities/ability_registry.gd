class_name AbilityRegistry
extends RefCounted
## Every ability the game knows, by id (ruling 6 of brief 011). Each ability
## is its own file under core/abilities/; adding one is a new file plus a
## line in _build(). Units and items list abilities as tags (brief 013b;
## TagRegistry finds them by label or id); an unknown one is refused.

static var _standard: AbilityRegistry = null

var _abilities: Dictionary[StringName, Ability] = {}


## The abilities of this game (built once; never changed by callers).
static func standard() -> AbilityRegistry:
	if _standard == null:
		_standard = AbilityRegistry.new()
		_standard._build()
	return _standard


func _build() -> void:
	for ability: Ability in [
		AimAbility.new(), AgileAbility.new(), BlessedStigmataAbility.new(),
		# Brief 013 (New Antioch).
		AbsoluteFaithAbility.new(), OnwardChristianSoldiersAbility.new(), GodIsWithUsAbility.new(),
		ShockChargeAbility.new(), AssaultDrillAbility.new(), FinishTheFallenAbility.new(), ExpertMedicAbility.new(),
		TreatAbility.new(), RopesAndPitonsAbility.new(), FanfareAbility.new(), InuredToPainAbility.new(),
		BullsEyeAbility.new(), LiquidFireAbility.new(), AlloyShotAbility.new(), FocusedFireAbility.new(),
		QuickBurstsAbility.new(), SteadfastAbility.new(), BulkyAbility.new(),
		# Brief 023 (New Antioch special rules).
		HoldYourFireAbility.new(), TrenchMoleAbility.new(), BattlefieldDemolitionAbility.new(), FortifyAbility.new(),
		SetMineAbility.new(), DefuseMineAbility.new(), BallisticBoxArmourAbility.new(), DespatchAbility.new(),
		SurveyTheLandAbility.new(), SiteOfWorshipAbility.new(), TearItDownAbility.new(), DugInAbility.new(),
		# Brief 024 (Heretic Legion).
		PuppetMasterAbility.new(), HideAbility.new(), StealthGeneratorAbility.new(), UnholyHymnsAbility.new(),
		HereticLegionnaireAbility.new(), LopingDashAbility.new(), AssaultBeastAbility.new(), LevitateAbility.new(),
		AbioticLifeAbility.new(), ArtilleryWitchBatteryAbility.new(), DuckAbility.new(), InfernalStrikeAbility.new(),
		MightyExplosionAbility.new(), LawOfHellAbility.new(), DarkBlessingAbility.new(), SilentAbility.new(),
		HarrowingAssaultAbility.new(), EvilPowerAbility.new(), TalismanAbility.new(), FieryExodusAbility.new(),
	]:
		add(ability)


func add(ability: Ability) -> void:
	_abilities[ability.id] = ability


func get_ability(id: StringName) -> Ability:
	return _abilities.get(id)


func has(id: StringName) -> bool:
	return _abilities.has(id)


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_abilities.keys())
	result.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	return result


## Registers every ability's rules in `rules` (Ability.install()).
func install(rules: Ruleset) -> void:
	for id: StringName in ids():
		_abilities[id].install(rules)
