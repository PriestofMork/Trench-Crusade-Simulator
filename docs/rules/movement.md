# Movement

## Move

- The model moves up to its Movement characteristic in inches.
- The move may be made in several steps (part of the distance, then more). It is
  finished as soon as the model does anything else; movement left over is lost.
- Climbing and jumping are done as part of a move.
- A model may only come within 1" of an enemy model by charging.
- A model may move through friendly models' bases freely, but may not end its
  movement with its base overlapping another base.
- A model may not move through enemy models' bases.

## Open terrain, walls and low obstacles

See `terrain.md`. In short: walls up to 3" are climbed without a roll by paying
their height; low obstacles up to 1" are free to cross; anything higher, or tagged
Sheer, is a sheer surface and needs the climb below.

## Climb

- A model whose base touches a sheer surface may attempt to climb up or down it.
  (The tabletop rule allows 1" of slack; the digital game does not need it.)
- It must have enough movement left to clear the whole surface; it can never end
  part-way up.
- Make a risky success roll when the model reaches the surface.
  - Success: the model is moved to the top or bottom of the surface, with its base
    placed directly above (or below) the point where it touched the surface. If the
    surface is slanted, it is placed at the closest point on the top (or bottom).
    It may carry on moving with whatever movement it has left. It may pass through a
    spot where it could not stop (such as a corner), but must end the move somewhere
    it can (see "Where a model can be" in `terrain.md`).
  - Failure: the model stays where it attempted the climb, and its activation ends.
- Cost: the vertical distance climbed, in inches of movement.

## Jump over a gap

- Declared as part of a move. The model's base must be at the ledge.
- The gap may be no wider than half the model's Movement characteristic, and the
  distance moved to the ledge plus the gap width may not exceed what the model can
  move.
- Make a risky success roll at the ledge.
  - Success: the model is moved to the far side and may continue with any movement
    it has left.
  - Failure: the model falls, and its activation ends.
- **Ledges of unequal height:**
  - Far side lower: on a successful jump, also apply the rules for jumping down.
  - Far side higher: add the extra height to the gap width. If that total is more
    than the model can jump or move, the jump is impossible.

## Jump down

- A model may jump down as part of a move. It costs no movement.
- A drop of 3" or more counts as falling: make the injury roll, and then the model
  may carry on with its move.

## Falling

- The model is moved to the closest space it can legally occupy on the first flat
  surface beneath the position it fell from.
- A fall of less than 3" has no effect.
- A fall of 3" or more causes an injury roll against the model at +1 die for every
  full 3" fallen (3–5" is +1, 6–8" is +2, 9–11" is +3).

## Dash

- A risky success roll. On a success the model moves up to its Movement
  characteristic again.

## Charge

- Target: an enemy model the charger can see, within 12".
- The charger moves up to its Movement characteristic + d6 inches.
- The path must be as straight as possible, but may bend to avoid things such as
  dangerous terrain.
- The charge ends when the charger's base touches the target's base.
- If the distance is not enough to reach the target, the charger stops where its
  movement runs out, along the charge path, stepping back if needed to the last
  point there that is outside every enemy's 1" zone (it may only come within 1" of
  an enemy by reaching its charge target).
- **Interposing:** if the path would bring the charger within 1" of a different enemy
  model, the charger must charge that model instead.
- **Multi-charge:** after touching the target's base, the charger may spend remaining
  movement sliding around that base while staying in contact. If that brings it
  within 1" of further enemy models, it may stop there and counts as having charged
  every enemy model it is now within 1" of.

## Melee and Retreat

- A model is in melee while within 1" of an enemy model.
- Retreat is a move action that lets the model leave the 1" zone. Before it leaves,
  every enemy model within 1" makes a free melee attack action against it.

### Details (confirmed)

- The order is: declare the target, roll the D6, then move along the shortest path
  to the target.
- A charge moves like any other movement: it may climb, jump gaps and drop, with
  the usual rolls and the usual results of failing them. A failed roll on the way
  also means the charge has failed.
- The player chooses, when declaring, whether the charge may take routes that need
  rolls or must use the shortest roll-free route. The Drop / Climb down choice
  applies as for a Move.
- A charge can always be declared against a visible enemy within 12", even if it
  cannot succeed. It then fails as described above.
- If no position in base contact with the target exists at all (for example it
  stands on a pillar no wider than its base), the charger heads for the position
  closest to the target where it can stop. If it ends within 1" of the target it is
  in melee and the target counts as charged.
- An enemy interposes only if its 1" zone is entered before the target's own 1" zone.
  One entered afterwards is part of a multi-charge instead. An interposing model
  becomes the target even if it is not visible or is further than 12" away.
- **Base contact** means the two bases touch seen from above and the two cylinders
  overlap in height: the model standing higher has its feet below the top of the
  model standing lower. They do not have to stand on the same level. Example: a
  model more than 2" tall can be charged by, or charge, a model on a 2" step right
  next to it.
- Sliding around the target may change level, as long as contact is kept the whole
  way and the movement needs no roll.
- Exactly 1" apart is within melee ("within" always includes the exact distance).
- Down models are ordinary models with the Down effect (see `markers.md`): they
  count as in melee and make the free attack against a retreating model.
- After the free attacks, the retreat move ends outside every enemy's 1" zone. The
  player may instead choose not to move at all (the model stays where it is, still
  in melee). If a free attack puts it Down, its activation ends where it is.

Brief 007 built an earlier reading of several of these points; brief 008b brings
the game in line.

## Open questions

1. Does a model in melee have any way to move other than Retreat? (Assumed: no.)
2. A model that goes Down from a fall mid-move: its move ends there. (Assumed.)
3. Difficult and dangerous terrain.

Slopes, steps and what counts as a sheer surface are defined in `terrain.md`.
