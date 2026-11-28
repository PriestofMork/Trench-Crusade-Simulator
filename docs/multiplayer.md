# Playing online

Two players on two computers play one match. One game **hosts**, the other
**joins** by the host's address. Both computers need the same version of the
game and the same rules data (the `data/` folder, including `data/private/` if
you use it). If the rules data differ, the host refuses the game and both
screens list the files that differ.

The game uses **UDP port 24565** by default. You can change it on the host and
join screens; both sides must use the same port.

## Starting a game

1. **Host:** on the start screen choose **Host online game**, pick the scenario
   and your warband, and press **Open game**. The screen says it is waiting.
2. **Joiner:** choose **Join online game**, type the host's address, pick your
   warband and press **Join**.
3. Once the joiner is connected, both games open the table and deployment
   starts. The host is Player 1, the joiner Player 2.

Your warband file never has to exist on the other computer: its contents are
sent to the host when you join.

## While you play

- Prompts appear only on the screen of the player who has to answer. The other
  screen shows "Waiting for …". Dice and events play on both screens.
- **Undo and redo** are requests: the opponent sees what you want to take back
  and presses Accept or Decline. Manual overrides (the O panel) work the same way.
- If the connection drops, the game pauses. The joiner's game keeps trying to
  reconnect to the same address; the joiner can also close the game and join
  again. When it is back, play goes on where it stopped.
- **Save game** (host only, online) writes the match to the save folder. Later,
  **Load saved game → Host it online** opens it again and the joiner joins as
  usual. Hot-seat games can be saved and loaded the same way.

Save files live in Godot's user folder for this game, under `saves/`
(on Windows: `%APPDATA%\Godot\app_userdata\Trench Crusade Simulator\saves`).

## On the same network (LAN)

Both computers are at home or on the same Wi-Fi. The joiner uses the host's
local address, such as `192.168.1.23`. To find it on the host:
Windows: run `ipconfig` and use the "IPv4 Address"; macOS: System Settings →
Network; Linux: `ip addr`.

The first time the host opens a game, Windows may ask whether to let the game
through the firewall. Allow it for private networks.

To try it on one computer, start the game twice: host in one window and join
`127.0.0.1` in the other.

## Across the internet with Tailscale (recommended)

[Tailscale](https://tailscale.com) makes a private network between your
computers without touching the router.

1. Both players install Tailscale and sign in.
2. Join the same tailnet: the host shares their computer with the joiner
   (Tailscale's "Share" feature), or both sign in to the same account.
3. The host opens the game as usual.
4. The joiner uses the host's **Tailscale address** (it starts with `100.`, shown
   in the Tailscale app), and the usual port.

Nothing is opened to the rest of the internet.

## Across the internet by forwarding the port

If you cannot use Tailscale, the host can forward the port on their router:

1. In the router's settings, forward **UDP port 24565** (or the port you chose)
   to the host computer's local address.
2. The joiner uses the host's public address (search "what is my IP" on the
   host computer).

**Warning:** this opens that port to the whole internet for as long as the
forwarding rule exists. The game only accepts plain, checked game messages and
refuses anything else, but any computer on the internet can reach it. Remove
the rule when you have finished playing. Tailscale avoids this.
