class_name GraphicsSettings
extends RefCounted
## The one graphics choice (brief 018): anti-aliasing. Project setting
## "trench_crusade/graphics/anti_aliasing" (Project Settings, Advanced):
## "FXAA" (default; about 10 ms faster than 4x MSAA on Relic Hunt with an
## integrated GPU), "MSAA 2x", "MSAA 4x" or "Off".

const SETTING: String = "trench_crusade/graphics/anti_aliasing"
const CHOICES: PackedStringArray = ["FXAA", "MSAA 2x", "MSAA 4x", "Off"]


## Applies the chosen anti-aliasing to `viewport`.
static func apply(viewport: Viewport) -> void:
	var choice: String = String(ProjectSettings.get_setting(SETTING, "FXAA"))
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	match choice:
		"MSAA 2x":
			viewport.msaa_3d = Viewport.MSAA_2X
		"MSAA 4x":
			viewport.msaa_3d = Viewport.MSAA_4X
		"Off":
			pass
		_:
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
