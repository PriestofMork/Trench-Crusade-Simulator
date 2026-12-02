# Terrain

How terrain is classified for movement. Line-of-sight effects are in
`line-of-sight.md`.

## Tunable values

Kept in one place in the code, like the cylinder heights.

| Value | Start |
|---|---|
| Low obstacle: highest thing that is free to cross | 1" |
| Open climb: highest wall climbed without a roll | 3" |
| Steep slope: a slope steeper than this is a wall | 70° |

## Tags

Every terrain piece starts untagged, which means open terrain. A piece can be tagged:

| Tag | Effect |
|---|---|
| (none) | Open. Its height decides how it is crossed, as below. |
| Sheer | Always needs a climb roll, whatever its height. |
| Ladder | Never needs a climb roll, whatever its height (ladders, stairs, ropes). |
| Impassable | Cannot be crossed, climbed or stood on. |

## Slopes

- A slope of up to the steep angle is walked. The cost is the distance along the slope.
- A steeper slope is a wall, and is treated by its height like any other wall.

## Shaped ground

- The ground itself can rise and fall, above and below table level. It is a floor
  like any other: standing, sight, falling, ledges and cover all work on it.
- Ground up to the steep angle is a slope. Steeper ground is a wall of its height.
- Ground that rises at least 1/2" gives cover like a piece. The ground a model stands
  on does not, but the wall of the trench it stands in does.

## Walls and steps (going up)

The height of a wall is the vertical distance from the floor the model is on to the
top it is climbing to.

- **Up to the open climb height (3"):** an open climb. No roll. The model touches
  the wall, pays the height in movement, arrives on top directly above the point it
  touched, and carries on with its remaining movement in one smooth move.
- **Higher, or tagged Sheer:** a sheer surface. Climbing it is a risky roll as
  described in `movement.md`.
- In both cases the model must have enough movement to reach the top; it never ends
  part-way up.

## Low obstacles

- A low obstacle is anything up to 1" high (boxes, sandbags).
- A model that crosses a low obstacle and comes down off it in the same move pays
  nothing for it.
- A model that ends its move on top of a low obstacle pays the obstacle's height.
  In practice: crossing low obstacles is free, and stopping on one adds its height
  to the cost of the move. A model that started the move on that obstacle pays nothing.

## Going down

- **Drop of less than 3":** a free hop down with no effect.
- **Drop of 3" or more,** the model chooses:
  - **Drop:** costs no movement, but counts as falling. Make the injury roll (see
    `movement.md`); if the model survives standing it may carry on moving, and if it
    goes Down its activation ends.
  - **Climb down a ladder** (a face tagged Ladder): no roll; pays the height, the
    same as going up.
  - **Climb down a sheer surface:** a risky climb roll, paying the height, as for
    climbing up.
- **Choosing in the digital game:** the player picks a descent mode for the selected
  model, "Drop" or "Climb down", and can switch at any time before committing a
  move. The movement area is redrawn for the chosen mode, so the player sees how far
  the model can get each way. In "Climb down" mode drops of 3" or more are never
  used; in "Drop" mode sheer climbs down are never used. Ladders and drops of less
  than 3" are available in both modes.

## Gaps and jumps

- A gap is any stretch between two ledges where the floor is lower than the lower
  ledge, however shallow.
- The whole width of the base must clear terrain along the jump, not only its centre.
- A model that fails a jump falls from the middle of the gap, at take-off height,
  onto the highest floor beneath.
- The injury roll for a fall is rolled by the falling model's opponent.

## Where a model can be

**While moving**
- The centre of the base must be over the floor the model is moving on.
- The base may overhang a drop freely.
- The base may not overlap terrain higher than its floor, except the wall it is
  climbing at that moment. A model on the ground cannot stand partly inside a
  sandbag or any other obstacle.
- So a model can climb at a corner or cross a narrow beam, even where it could not
  stop.

**Where the move ends**
- At least half of the base's area must be over the floor the model stands on.
  The floor is the whole level surface, not one terrain piece: where pieces meet at
  the same height (a row of sandbags, a platform built from several boxes, a ramp
  meeting a platform), the area over all of them counts together. Ground that is
  lower than the model's floor never counts as support.
- Headroom: the gap between the floor and anything above it must be at least the
  model's cylinder height.
- The base may not overlap another model's base or terrain higher than its floor.
- A low obstacle or ledge top that is too small to hold half the base can be crossed
  but not stopped on.
- If a failed roll or a fall would leave a model where it cannot stop, it is moved
  to the closest position where it can.

## Open questions

1. Difficult and dangerous terrain.
