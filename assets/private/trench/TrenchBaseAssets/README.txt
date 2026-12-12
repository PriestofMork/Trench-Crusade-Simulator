Trench base assets, extracted unchanged from the two Unity bundles they came from.

sandbag_barricade/   from the sandbag bundle (S_ENV_Cover_SM_Sandbag01)
  meshes/S_ENV_Cover_SM_Sandbag01.obj     full 2-layer sandbag barricade (about 2.16 x 0.81 x 0.95 units)
  textures/..._D.png                      colour
  textures/..._N.png                      normal map as stored by Unity (packed: X in alpha, Y in green)
  textures/..._N_rgb.png                  same normal map unpacked to a normal RGB normal map (use this one)

wall_4-0/            from the 4-0-wall bundle (beams, corrugated metal, sandbags, floor, ground)
  meshes/Beam*.obj, Corrugated metal*.obj, S_ENV_Cover_SM_Sandbag01*.obj, SM_Floor_01.obj, ACube.obj
     raw mesh data in the bundle's own local units; the scale/position came from the scene
     transforms, so expect to rescale (they are about 100x smaller than inches).
     Duplicates with different data are numbered _2, _3 ...
  textures/  ground-soil (+ _n), asbestos_sheet (corrugated metal), T_uebpbd3fa (wood/beam),
             SM_Floor_01 base colour, sandbag colour. *_rgb.png = unpacked normal maps.

Not included here (you already have them in "Hexagonal Trench Tiles/Textures"):
  the Poly Haven texture sets (brown_mud_03, old_wood_floor, rough_wood, worn/rusty_corrugated_iron, ...).

Licence: the sandbag model/texture names match a commercial Unity asset pack. Fine for your own
mod; check that pack's licence before shipping it in a game.
