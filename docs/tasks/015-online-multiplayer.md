# 015: Online multiplayer

## Goal

Two players on two computers play a match together. One game hosts, the other
joins by address. The rules engine already makes this simple: a match is a seed
plus an ordered list of commands, so both computers apply the same commands and
stay identical. Playing on one computer (hot seat) keeps working.

Read `CLAUDE.md`, `docs/design.md` and "Keep testing lean" in
`docs/tasks/README.md` first.

## Rulings for this brief

Follow them, and restate them in your report.

1. **Transport:** Godot's ENet multiplayer, host and join by IP address and port
   (default port 24565, changeable). All networking lives behind one small
   interface in `game/net/`, so a Steam or relay transport can replace ENet later
   without touching anything else. `core/` knows nothing about networking.
2. **Host is the authority.** The joining game sends a command request to the host.
   The host checks that the sender is allowed to send it (ruling 4), validates it
   with core, applies it, and broadcasts it with a sequence number. Both games apply
   broadcast commands strictly in sequence order. The host's own commands go
   through the same path. A refused command comes back to the sender with the
   reason, shown in the HUD.
3. **Commands as plain data:** every command can be turned into a plain dictionary
   and back (`to_data()` / `from_data()`), with a type name and only basic values
   (numbers, strings, bools, arrays, dictionaries). Messages are JSON text. Never
   send or receive Godot objects or resources (no `var_to_bytes` with objects, no
   `load()` of anything received). Refuse messages over 256 KB and anything that
   does not parse into a known message type.
4. **Who may send what:** each player sends commands only for their own models and
   their own warband, and answers only the pending decisions that belong to them
   (core already knows whose decision each one is). Every command carries the
   sending player, and the host refuses a mismatch.
5. **Lobby:**
   - Host: chooses the scenario and its own warband, and opens the game.
   - Joiner: enters the address and chooses its own warband.
   - Each side sends its warband file content (JSON) to the host; a warband never
     has to exist on the other computer.
   - Both sides send a hash of their rules data (core rules, items, units,
     overrides, scenarios, the terrain table), public and private. On a mismatch
     the host refuses the game and both see which files differ.
   - The host makes the seed (from the dice service; add one function there that
     makes a fresh seed, so randomness stays in one place) and sends the match
     setup (seed, scenario, both warbands, which player is which). Then deployment
     starts as in a local match.
6. **Decisions on the right screen:** prompts (markers, scatter, Shaken-or-flee,
   zone choice, contact position, attack order, ...) appear only on the screen of
   the player who must answer. The other screen shows "Waiting for <player>: <what>".
   Dice and events play on both screens.
7. **Undo online:** undo is a request. The other player sees "Opponent asks to undo
   <last step>" with Accept and Decline. On accept, the host applies the undo and
   broadcasts it. Redo works the same way. The manual override panel also needs the
   opponent's acceptance online.
8. **Keeping in step:** after each applied command both games compute a hash of the
   game state; the client sends its hash with its acknowledgement. On a mismatch the
   host sends its setup and full command list and the client rebuilds its state from
   them (as replay already does), with a HUD notice.
9. **Dropped connection:** the game pauses with "Opponent disconnected". The joiner
   can rejoin with the same address; the host sends the setup and command list and
   play continues. If the host drops, the joiner sees the game paused and can only
   wait or leave.
10. **Save and resume:** the host can save the match (setup plus command list) as
    JSON in `user://saves/`, and later host it again from the save; the joiner then
    joins as usual. Hot-seat matches can be saved and loaded the same way.
11. **Local only:** camera, selection, hover, previews and the movement indicator
    are local and never sent.
12. **Hot seat** stays the default "Local game" on the start screen, unchanged.

## Build

- `game/net/`: transport interface, ENet implementation, message types, the host
  and client sides.
- Command serialisation for every command type in `core/commands/`.
- State hash in core (plain data, deterministic order).
- Start screen: "Local game", "Host online game", "Join online game"; lobby screens
  with address, port, warband choice and a status line; "Load saved game".
- HUD: whose turn it is from this player's point of view ("Your activation" /
  "Opponent's activation"), waiting lines, undo request prompt, disconnect notice.
- `docs/multiplayer.md`: how to play online in plain words: host and join on one
  network; across the internet with Tailscale (both install it, join the same
  tailnet, the joiner uses the host's Tailscale address); or by forwarding the port
  on the host's router, with the warning that this exposes the port to the internet.

## Tests (lean)

- Every command type round-trips through `to_data()` / `from_data()` (one test
  looping over all types with a sample each).
- The host refuses a command sent by the wrong player and a decision answered by
  the wrong player.
- Two in-process game sessions connected through a fake in-memory transport play a
  few commands and end with equal state hashes; a dropped and replayed client ends
  equal too.
- Messages that are too large or malformed are refused.
- Save and load gives the same state hash.

## Done when

- The test command in `CLAUDE.md` passes with public data only, with the output.
- You have run two game windows on this computer (host and join on 127.0.0.1)
  through deployment and a few activations, including a prompt for the non-host
  player and an undo request.
- `docs/multiplayer.md` exists.
- Your report ends with a "How to test by hand" list, including how to start two
  windows from the Godot folder.
- `core/` has no networking, no scene-tree access, and the only random calls are in
  the dice service.

## Out of scope

Steam, relay servers, matchmaking, spectators, chat, more than two players, map
import and models.
