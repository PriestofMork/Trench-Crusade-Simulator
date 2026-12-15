# 026b: Battle screen UI pass

## Goal

Two people sharing one screen should always know three things at a glance:
- whose turn it is and what the game is waiting for;
- which model is selected and what it can do now;
- where the score stands.

Every common action should take one click or one key. Nothing may overlap, and
the screen should look like one game, not a pile of debug panels.

This is a layout and convenience pass on the match screen (`game/main.gd`,
`game/ui/`, the model labels in `game/views/`). It is not new art: the owner
will make real art later. Keep the look in one place so it can be swapped out.

Read `CLAUDE.md`, `docs/design.md` and "Keep testing lean" in
`docs/tasks/README.md` first.

## What is wrong now (seen in a real match at 1600×900)

1. **Overlaps:**
   - The hot-seat box (Hot seat / Save game / Leave) is drawn on top of the
     Shoot and Fight buttons, so they can't be clicked.
   - The message line runs into the model panel.
   - The centre prompts cover the middle of the table, where the action is.
2. **Duplication:**
   - The current decision is written in the status panel (top left) and again
     in the centre prompt.
   - The turn appears in the status panel and again in the match panel.
3. **Buttons don't look like buttons:**
   - Action buttons are plain text with no frame.
   - Disabled buttons are only a slightly greyer text, and don't say why
     they're disabled.
   - Descent and End activation take full-width rows.
4. **The model panel is a wall of text:**
   - The model is called "Model 1".
   - All keywords and weapon details are always shown.
   - The panel takes a third of the screen height.
5. **The match panel lists every deed** as "Sniper: · P1 · P2", which is noise
   until someone completes the deed. Objectives repeat "nobody".
6. **Table labels are cryptic:**
   - "2 Bl1 DOWN done", and model ids instead of names.
   - The objective rings carry a second line saying "nobody".
7. **Debug tools sit in the main panel:**
   - Sight overview and Rules cylinders take space players rarely need.
   - The key help is one tiny line at the bottom right.
8. **The dice tray stays up forever,** stacked on the match panel. Once it is
   replaced, there's no way to look back at earlier rolls.
9. **No easy way to find models:**
   - You must find your own models on the table to select them.
   - Nothing lists which models are still to activate.
10. **Hot seat handover is silent:** when the other player is up, only a small
    label changes.

## Rulings

1. **One theme:**
   - All battle-screen styling comes from one place: a `Theme` built in one
     script (extend `UiStyle` or add `game/ui/battle_theme.gd`). Remove
     per-node overrides where the theme covers them.
   - Panels: dark warm brown-black, slightly transparent, with a thin bronze
     border, in keeping with the menu art.
   - Buttons:
     - visible frame and fill, with clear hover and pressed states;
     - disabled buttons clearly faded, with a tooltip saying why (the reason
       core or the mode already knows, e.g. "Already moved", "No enemy in
       range");
     - the key in small dim text on the button ("Shoot  T").
   - Player colours stay as they are (red and blue text colours).
   - Default font only.
2. **Fixed screen regions.** Each panel has one place, and nothing overlaps
   at 1280×720, 1600×900, 1920×1080 or 2560×1440:

   | Region | Holds |
   |---|---|
   | Top centre | **Turn bar**: "Turn 2 of 6", who is to act (or who must decide), in that player's colour, large. Both players' VP either side, like a scoreboard, with "Shaken" under a Shaken warband. Online: a small "You are Player 2" / connection badge. |
   | Top left | Small buttons: Undo, Redo, and a **menu button** (≡). The menu holds: Save game, Leave, Overrides (O), Sight overview (V), Rules cylinders (L), Key help (H). |
   | Right edge | **Scenario panel**: scenario name, then Objectives and Glorious deeds as sections that can be folded (folding is remembered for the match). Objectives show who controls them, with nothing written for "nobody". A deed shows a ✔ in a player's colour only once that player has done it; the deed name's tooltip keeps its rule text. Random scenarios: the 026 reserves list and End turn stay, inside this panel. |
   | Top right, above the scenario panel | **Dice tray**: appears when a roll plays and stays readable as now. After a few seconds, or a click, it shrinks to one line ("Injury roll: 7, goes Down"). A **Log** button opens the last 30 roll results and event lines, scrollable. |
   | Bottom left | **Unit card** (see 3). |
   | Bottom centre | **Action bar** (see 4), with the confirm prompt directly above it. |
   | Above the action bar | Messages as short toasts that fade after about 4 seconds. They never overlap other panels. |
   | Centre | Only true decisions that stop the game (roll-off, morale, zone pick, attack choice, scenario and split-warband panels). Place them in the upper third, not over the middle of the table. The decision text is shown only here, never also in another panel. |
   | Left edge | **Roster** (see 5). |

3. **Unit card (compact):**
   - First line: the model's name (its unit name; add a number only if two
     models share a name, e.g. "Trench Infiltrator 2"), its player colour, and
     state chips: Activating, Activated, Down, Shaken.
   - Second line: Move, Ranged, Melee, Armour, base size.
   - Then one row per weapon: name and its keywords. Hover keeps the existing
     rule tooltips.
   - Blood, Blessing and Infection appear only when not zero, as coloured
     counters.
   - Keywords, abilities and "Used: Move, Shoot" go behind a "Details" fold,
     closed by default.
   - It is no taller than about a quarter of the screen at 1600×900.
4. **Action bar:**
   - One row of equal-sized framed buttons. Each shows the action name and its
     key.
   - It shows only actions this model could ever take. Actions it cannot take
     right now are faded, with the reason as a tooltip.
   - Descent (C) and the charge "climbs and jumps" switch become toggle
     buttons in the same row.
   - **End activation** is the last button, set apart and highlighted, with the
     key **Space** (new).
   - The weapon picker (shoot/fight) appears as a row just above the bar.
   - With no model selected, the bar shows nothing but a hint ("Select a model:
     click it, or Tab").
5. **Roster:**
   - A slim column of the acting player's models. Each row: name, state (ready /
     activated / Down / Out of Action / in reserve), dimmed when done.
   - Click selects the model and moves the camera to it; double-click selects
     it and zooms in.
   - **Tab** selects the next ready model of the acting player, and
     **Shift+Tab** the previous one.
   - A header switch shows the enemy warband instead (read only, for checking
     their stats).
6. **Camera convenience:**
   - **F2 or Home** centres the camera on the selected model. (Don't use F,
     which is Fight.)
   - Selecting through the roster or Tab glides the camera there.
   - Clicking a model on the table does not move the camera.
7. **Hot seat handover:**
   - When the player to act changes, show a banner for about 1.5 seconds in the
     middle-top: "Player 2 (blue) — your activation", in their colour. It
     doesn't block input.
   - The turn bar keeps the colour.
   - Online, show it only when it becomes this screen's turn.
8. **Table labels:**
   - Above each model: a coloured ring under its base in its player's colour
     (dimmed once activated).
   - A small label shows only:
     - its name, when hovered or selected;
     - "Down" as a clear marker;
     - Blood markers as a red number badge.
   - Drop "done"/"active" words: the ring dimming and the roster show it.
   - Objective rings: the name only, with the ring coloured by whoever
     controls it (as now). Remove the "nobody" line.
   - Labels must stay readable and not pile up when models stand close; it's
     fine to hide the names of non-hovered models when zoomed out.
9. **Key help:**
   - H (and the menu entry) opens a small overlay listing every key and mouse
     control, read from one list so it stays correct.
   - The bottom-right help line goes away.
   - Esc, when nothing is open, in a mode or selected, opens the menu.
   - Esc keeps its current meanings first: cancel the prompt, leave the mode,
     deselect.
10. **UI scale:** an Options entry "Interface size" (90% to 150%, saved with the
    other graphics settings), applied to the battle screen's UI only.
    - Default: 100% at 1080p-sized windows and larger on bigger screens, so
      text is never tiny on a 1440p or 4K screen.
    - The owner's screen is 2880×1800 at Windows scaling; check it reads well
      there.
11. **Out of scope:**
    - No change to `core/` or to any rule.
    - Don't redesign the warband builder, the start screen or the fitting room.
    - The 026 scenario and split-warband panels only take the new theme and the
      centre placement.
    - No new art files or fonts.
12. **Keep scripted checks working:**
    - Keep the existing node names that tests and `tools/capture_*.gd` click
      (`Action_shoot`, `EndActivationButton`, `ConfirmMoveButton`,
      `MoraleShaken`, `Zone0`, …).
    - Keep `text()` helpers on panels returning the same information, so tests
      and `capture_match.gd` still pass. If a capture tool must change,
      change it.

## Done when

- `tools/capture_match.gd` runs with 0 failures, at 1600×900 and at
  1280×720.
- Look at its screenshots (save them outside the repo) and check by eye:
  - nothing overlaps;
  - the decision text appears once;
  - the Shoot and Fight buttons are visible.
- Include three of the screenshots in the report: a selected model with the
  action bar, a centre decision, and the dice tray collapsed with the Log open.
- The full GUT suite passes. Add tests only for plain logic you add, such as
  the name numbering or the next-ready-model order. Don't add UI pixel tests.
- The report ends with **How to test by hand**: a short list of what to try in a
  hot-seat match and in a random-scenario match.
