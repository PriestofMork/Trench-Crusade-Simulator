# 025: Main menu art

## Goal

The start screen's main menu looks like the owner's mockup,
`assets/private/ui/menu/mockup.webp`. It has:
- the painted background, filling the window;
- the title card at the top centre;
- five picture buttons stacked in the middle: PLAY, WARBAND BUILDER,
  RULES COMPENDIUM, OPTIONS, EXIT.

Read `CLAUDE.md`, `docs/design.md` and "Keep testing lean" in
`docs/tasks/README.md` first.

## The art (private)

All the art is in `assets/private/ui/menu/`, which is gitignored. Never move it
into a tracked folder.

| File | Use |
|---|---|
| `background.jpg` | Full-window background, 16:9 |
| `title.png` | Title card, 1389×322 |
| `play.png`, `warband_builder.png`, `rules_compendium.png`, `options.png`, `exit.png` | Buttons, normal |
| `*_hover.png` | Same buttons when hovered or focused |
| `mockup.webp` | The target look. Reference only; don't display it |

**Hover images:** they are wider than the normal ones because of the ornaments
on either side. Centre both on the same point, so the word itself doesn't move.

**Missing art:** without the private folder (a fresh clone, or the tests), the
menu still works. Show the same buttons as text in the temporary style below, on
a plain dark background.

## Rulings

1. **Layout:**
   - It scales with the window size and keeps the mockup's proportions.
   - The background covers the window, cropping rather than stretching.
   - The title and buttons stay centred.
   - Keyboard and controller focus uses the hover image.
2. **The five buttons:**
   - **PLAY** opens a second menu with the existing entries: Local game, Host
     online game, Join online game, Load saved game.
   - **WARBAND BUILDER** opens the existing builder.
   - **RULES COMPENDIUM** opens a placeholder page that says "Coming soon" and
     has a Back button.
   - **OPTIONS** opens a placeholder page holding the existing tool entries,
     Test table and Fitting room, and a Back button.
   - **EXIT** quits.
3. **Temporary style:** every button and heading that has no art yet uses one
   shared temporary style, defined in one place so it can be swapped for real art
   later. That covers the PLAY submenu, the placeholder pages, Back, and the
   setup and online pages that sit on top of the background.
   - The look: text in cream (about `#ECE9DF`) with a thick grey outline (about
     `#8A8A8A`), turning salmon (about `#FFA59A`) on hover.
   - Use the default font. Don't download or add a font; the owner may pick one
     later.
4. **Other screens:** the setup, online, load and builder screens keep working
   as they do now. Only their buttons and headings take the temporary style
   where they sit on the menu background. Don't redesign them.
5. **Report the art list:** list every place that uses the temporary style, as a
   short list of the art the owner still needs to make (each button or heading,
   with its text). The owner will make the real art from that list.

## Tests (lean)

One short test: with the art missing, the start screen builds, and each of the
five buttons opens the right page. Use the existing start-screen test if there
is one.

## Done when

- The test command in `CLAUDE.md` passes.
- With the private art, the menu matches the mockup at 1920×1080 and still looks
  right at 1280×720.
- The report (under about 30 lines) has the list of art still needed and ends
  with a "How to test by hand" list.

## Out of scope

- A real Options screen (settings) and a real Rules Compendium.
- Restyling the match UI, the builder's insides or the fitting room.
- Music and sound.
