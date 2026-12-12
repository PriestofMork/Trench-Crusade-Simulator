# Brief: dynamic trench builder for a Trench Crusade style game (Godot 4)

You are building a system where the player paints trenches onto the ground and the game generates
the trench walls, floor dressing and ramps automatically. This brief contains every rule and number
from a previous, hand-tuned asset set (hexagonal tabletop tiles for Tabletop Simulator). Reproduce
that look, but procedurally and on free-form layouts instead of fixed hex tiles.

Look at `references/` first. `insp_*` images are the target look. `ours_*` are renders of the
previous tile set (the look the owner already approved). `ours_04_..._BAD` shows a bug to avoid.
`sketch_ramps.png` shows the three ramp layouts the owner wants.

---

## 1. Units and core dimensions

- Work in **inches** (1 Godot unit = 1 inch, or scale everything by 0.0254 for metres; keep it a single constant).
- Trench **depth is always 2.0"** (raised ground top is 2.0" above the trench floor).
- Trench **width is variable, 2" to 4"** (the hex set used exactly 2.67"; that is no longer a constraint).
- Everything below is given relative to the trench floor (z = 0) and the wall line (the outline of the painted trench).

## 2. What the player does

1. Paints **trench** cells on a grid (suggested 0.25" to 0.5" cells). Painted = lowered to z 0, unpainted = z 2.
2. Paints a **wall style** per area: `board` (reinforced: wood, corrugated metal, sandbags) or `mud`
   (unreinforced earth wall). Optional third style `bank`: a sloped earth mound/bank instead of a vertical wall.
3. Paints **ramps**: a ramp brush on a trench cell run makes a slope from floor up to the raised ground.
4. Places or auto-fills **duckboards** along trench floors.

## 3. Pipeline (recommended architecture)

1. **Mask**: 2D grid of cells {raised, trench, ramp} + per-cell wall style.
2. **Outline**: extract the trench/raised boundary as closed polylines (marching squares), simplify
   (Ramer-Douglas-Peucker, tolerance about 0.1"), then lightly smooth. Corners stay corners.
3. **Variation** (section 7): add kinks and shift corners, mostly outward (wider trench).
4. **Ground**: a height mesh (or HeightMapShape3D + mesh). Trench cells at 0, raised at 2, ramps sloped.
   The vertical step is hidden by the wall meshes. Wall meshes sit on the outline.
5. **Walls**: for each outline segment run, generate the wall for its style (sections 4 and 5).
   Rebuild only the chunks that changed when the player paints (chunk the map, e.g. 8"x8").
6. **Dressing**: duckboards along the trench centreline (medial axis / skeleton of the trench mask).
7. **Collision**: heightfield for ground and ramps. Walls need no detailed collision; the step in the
   heightfield is the collision. Duckboards: a thin box or none (they are decor).
8. **Materials**: tiling PBR textures + shader-side weathering (section 8). Nothing needs baking in Godot.

Use `SurfaceTool`/`ArrayMesh` for generated geometry and `MultiMeshInstance3D` for repeated parts
(boards, beams, sandbag modules, duckboard planks).

## 4. Board wall (reinforced trench wall)

Cross-section, from the trench floor up, built along each wall run (direction `u`, normal `n` pointing into the trench):

- **Lean**: the wall top sets back **0.4"** away from the trench; the bottom stays on the wall line.
  Implement as a shear: every vertex moves back by `0.4 * (z / 2.0)` along `-n`. At corners, interpolate the
  offset (miter), clamp it so near-straight kinks do not explode (divide by `max(cos(half_angle), 0.6)`).
- **Lower half, corrugated metal**: from z 0 to z **1.04**, horizontal corrugations (waves run along the wall,
  the wave goes up the sheet). Wave pitch **0.12"**, amplitude **0.02"**, sheet sits **0.05"** in front of the wall line.
  Texture: `worn_corrugated_iron` (16 waves per texture repeat). Rare variant: `rusty_corrugated_iron`.
- **Upper half, boards**: horizontal boards from z 1.0 up to z 2.02.
  - Row height random **0.17" to 0.23"**, gap between rows 0 to 0.012".
  - Board length random **0.9" to 2.1"**, staggered joints (each row starts at a random offset 0 to 0.6").
  - Thickness **0.045"**, front face 0.035" to 0.045" in front of the wall line, tiny random roll (±0.8°).
  - Texture `old_wood_floor` (29 boards per texture height; pick a random board row of the texture per board).
- **Beams (posts)**: square **0.19" to 0.21"** (about one board high), straight, faces parallel to the wall,
  set into the wall so about half the beam stands proud (front face about **0.18"** in front of the wall line).
  Height: level with the top board (z 2.0), under the sandbags, leaning with the wall.
  - One beam exactly **on every corner**, turned to the corner bisector.
  - Between corners: evenly spaced, `n = round(L / 1.05)` bays, minimum 0.45" apart.
  - Texture `rough_wood`; avoid its cross-grain cracks (use V range 0.487 to 1.075 of the texture). Darker red-brown tint.
- **Sandbag cap**: one row of sandbags lying on top of the wall, front edge overhanging **0.12"** toward the trench,
  sitting at z 1.97. Use a sandbag-row module (about 2.0" long, 0.79" deep, 0.25" high).
  - **Never scale a module to fit.** Lay modules at natural length end to end, trim the overhanging bags
    exactly at run ends (clip the polygons against the end plane).
  - Small random yaw ±2° and height scale 0.92 to 1.08 per module.
  - **Corners**: clip both rows on the corner's miter line (bisector plane) so they meet exactly with no overlap.
    `ours_04_sandbag_corner_overlap_BAD.png` shows what happens otherwise.
  - **Reflex corners** (raised ground wraps around the corner, the bag rows would leave a wedge gap):
    extend each row past the corner by `min(0.8, 0.95 * tan(turn_angle / 2) + 0.05)` inches, then miter-clip.
- **Mud**: only at the bottom of the trench (splash on metal from the floor up to about 0.45", beams to 0.6").
  No mud band higher up on the boards.

Reference look: `insp_03`, `insp_04`, `ours_01`, `ours_02`.

## 5. Mud wall (unreinforced earth wall)

One texture everywhere: `brown_mud_03` (top, edge and wall face). Must stay cheap: the previous hex
pieces were under 10k triangles each.

- Vertical wall (no lean). Grid spacing about **0.075"** along and up the wall.
- **Rounded top edge**: a quarter-round brow, **0.30" horizontal x 0.22" vertical**, about 5 segments. The wall top
  rolls over into the ground surface; the bumps continue over the brow so the edge height is not level.
- **Displacement** outward (into the trench) of every wall vertex at world point `p` (inches):
  ```
  big  = noise3(p * 0.5)  mapped to 0..1        # broad slumps and bulges
  mid  = noise3(p * 1.6)  in -1..1              # lumps
  tex  = brown_mud_03 displacement map, triplanar on the two vertical planes, 3.5" repeat, 0..1
  foot = h*h * (0.10 + noise01(p * 1.4) * 0.16), h = max(0, 1 - z / 0.45)   # slumped earth at the foot
  d    = 0.02 + big*0.18 + mid*0.07 + tex*0.10 + foot
  ```
  Calm the displacement on the brow by `(1 - brow_fraction)`. Use one shared 3D noise field for the whole map
  so walls stay continuous around corners.
- UVs along the brow use arc length (no texture stretching over the edge).
- Fine detail comes from the normal map only.

Reference look: `ours_03` (mud wall on the right).

Optional `bank` style (mound / unreinforced slope): same displacement, but the face slopes at 35° to 50°
instead of vertical, with a wider rounded top.

## 6. Ramps

- Trench width, rising from the floor (z 0) to the raised top (z 2), straight run, slope about **23° to 37°**.
- Mud wedge with **cross planks** on the slope (same plank look as duckboards), sloped collision.
- Where a wall meets the top of a ramp it simply ends; no beam there.
- Three layouts the owner wants (see `sketch_ramps.png`): straight from a trench end, ramp notch out of the side
  of a straight trench, and a ramp that widens as it climbs. In a free-form system all three fall out of the
  ramp brush; just make sure walls end cleanly against the ramp.

## 7. Variation (makes it look hand-built, not procedural)

- No long dead-straight runs: on runs longer than about 1.4", add **1 to 3 kinks**.
  - 80%: push the kink point **outward** (away from the trench) by 0.08" to 0.45".
  - 20%: inward by 0.03" to 0.12".
- Shift inner corners: outward up to **0.6"**, inward at most **0.15"**; convex corner tips (pointing into the
  trench) may reach further in, up to **0.45"**.
  A wider trench is fine, a narrower one is not.
- Never create a corner sharper than about 72° of turn, never a segment shorter than 0.12".
- Board walls: rare special bays (between two beams). Most of the trench must stay normal.
  - per wall run: all boards, no corrugated metal: 12%
  - per bay: corrugated metal floor to top: 4%
  - per bay: 1 to 3 missing boards (mud wall shows behind): 5%
  - per bay: diagonal square brace beam (0.14"): 3.5%
  - per bay: rough worn white painted cross (decal, not geometry): 2.5%
- Inspiration for kinks and irregularity: `insp_05`, `insp_06`.

## 8. Materials and weathering

All textures are CC0 from Poly Haven (polyhaven.com), 2K, PNG, OpenGL normals (`_nor_gl`):

| Use | Texture | Tint target (avg sRGB) | Notes |
|---|---|---|---|
| ground, mud walls, floor | brown_mud_03 | (78, 64, 48) | 3.5" world-space repeat, normal strength 1.5 |
| wall boards | old_wood_floor | (86, 66, 50) | 29 boards per texture height |
| beams | rough_wood | (80, 52, 36) | avoid crack band (see 4) |
| corrugated metal | worn_corrugated_iron | as is | 16 waves per repeat |
| rare corrugated | rusty_corrugated_iron | as is | |
| duckboards, ramp planks | old_wood_floor | (104, 72, 48) | then heavy mud (below) |
| sandbags | sandbag texture (see 10) | (178, 150, 100) | sand-tan |

Tint method: multiply the texture by `(target / texture_average) ^ 2.2` per channel (linear space).

Surface settings: wet mud **smoothness about 0.4 to 0.55, metallic 0**. Wood **smoothness about 0.1**, no strong
specular. Nothing metallic except a little on the corrugated iron.

**Weathering shader** (applied to wood, beams, metal, sandbags; mix toward tinted mud colour (66, 52, 38)):
```
f  = 0.55 * smoothstep(0.48, 0.62, noise(p * 2.2))     # large muddy regions
   + 0.30 * smoothstep(0.45, 0.65, noise(p * 9.0))     # splotches
   + 1.44 * (1 - ambient_occlusion(radius 0.18"))      # dirt in corners and crevices
   + 0.45 * smoothstep(0.4, 0.95, normal.z)             # dust on up-facing surfaces
   + 0.90 * clamp(1 - z / 0.5, 0, 1)                    # splash at the trench bottom
mud_amount = smoothstep(0.2, 0.75, f) * 0.85            # sandbags: x0.7
```
In Godot use a cheap AO approximation (vertex colour AO baked at generation time, or SSAO) for the crevice term.
Height/parallax maps work in Godot and may be used, but real geometry is preferred for large shapes.

**Duckboard mud**: mud everywhere, heaviest along the trench centreline (foot traffic), with some clearly cleaner
splotches (low-frequency noise, scale 2.6, subtracts mud). Wood shows through mostly near plank ends.

## 9. Duckboards

- Cross planks: length = **trench width - 0.27"** (2.4" for a 2.67" trench), width **0.293"**, gaps **0.04"**,
  thickness 0.045", all planks the same length, ends aligned (neat, well built).
- Two runners underneath along the trench: 0.12" wide, 0.05" high, at ±(plank length / 2 - 0.35").
- Anti z-fighting: every plank gets a tiny random roll (±0.5°), pitch (±0.35°) and height offset (0 to 0.008"),
  so overlapping duckboard sections never share a plane.
- Around bends, fan the planks (rotate each plank to the local centreline direction) instead of keeping them parallel.
- Variant "long planks" (poorly reinforced): 2 or 3 long planks 0.26" wide running **along** the middle of the trench,
  slightly crooked (±2° yaw/roll), 0.06" gaps.
- Reference: `insp_02`, `insp_03`.

## 10. Assets to source or build

- **Boards, beams, corrugated sheets, duckboard planks**: generate procedurally (boxes and a sine-profile sheet).
- **Sandbag row module**: the previous set used the top row of a commercial sandbag barricade from a Unity asset
  pack (`S_ENV_Cover_SM_Sandbag01`). Check its licence before shipping a game; otherwise make an original one:
  a row of 4 to 5 lumpy pillow shapes (deformed rounded boxes, about 0.5" x 0.8" x 0.25" each) with a hessian texture
  (Poly Haven `hessian_230`), tinted sand-tan.
- **Textures**: download from Poly Haven by the names in section 8 (2K is enough).

## 11. Lessons from the previous version (do not repeat)

- Do not scale sandbag modules to fit a run; it looks squashed.
- Do not let bag rows overshoot corners; miter-clip them.
- Corner and end beams must be straight, square and parallel to the wall, not random leaning logs.
- Mud only at the bottom of reinforced walls, not as a band halfway up.
- Mud walls: no separate "mud slab" geometry on top; the wall itself is mud, with a rounded, uneven top edge.
- Keep everything slightly irregular; perfectly straight, perfectly level lines read as artificial.
- Wet mud is glossy, never metallic; wood is matte.

## 12. Deliverables expected from you

1. Godot 4 project with a painting tool (trench, ramp, style brushes) on a test map.
2. Chunked, incremental regeneration so painting stays interactive.
3. Board wall, mud wall (and optional bank) generators following sections 4, 5, 7.
4. Duckboard and ramp generators (sections 6, 9).
5. One shared weathering shader (section 8).
6. A debug toggle that shows the outline polylines, kinks and beam positions.
