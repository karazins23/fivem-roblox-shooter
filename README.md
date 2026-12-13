# Hopout Shooter (Roblox)

A ranked, 5v5, third-person shooter for Roblox, inspired by FiveM "hopout" servers.
Every round, both teams pull up in a car, hop out, and fight. First team to win 4 rounds wins the match.

This is the **first playable prototype**: greybox map, two guns, cars that drive in, a full
round loop, and a stubbed Elo system. Nothing is pretty yet. It's built so we can test whether the game is fun.

---

## What's in the prototype

| Feature | Status |
| --- | --- |
| 5v5 teams (Blue vs Red), auto-balanced each match | Working |
| Cars pull up every round, you hop out with **Space** | Working (scripted drive, not player-driven yet) |
| Over-the-shoulder third-person camera, aim with right mouse | Working |
| Rifle (auto) and Pistol (semi-auto), reload, headshots | Working |
| Server checks every shot (no shooting through walls, no fast-fire, no infinite ammo) | Working |
| Round loop: last team standing, 90 s timer, first to 4 | Working |
| Practice dummies when you test alone | Working |
| Elo on the player list, updated after each match | Working, but **not saved** (resets when the server closes) |
| Saving data (ProfileStore), matchmaking, sounds, real art | Not yet |

---

## One-time setup (about 15 minutes)

You need four things: **Roblox Studio**, **Rokit** (installs our tools), **Rojo** (copies the code into Studio), and this code on your computer.

### 1. Install Roblox Studio
Download it from <https://create.roblox.com/> and sign in.

### 2. Get this code onto your computer
Easiest way if you don't use git yet: install [GitHub Desktop](https://desktop.github.com/), sign in, then
**File → Clone repository → `karazins23/fivem-roblox-shooter`**. Remember the folder it saves to.

(If you use the command line: `git clone https://github.com/karazins23/fivem-roblox-shooter.git`)

### 3. Install Rokit (the tool manager)
Rokit installs the exact tool versions this project uses (they're listed in `rokit.toml`).
Follow the install steps on <https://github.com/rojo-rbx/rokit#installation>:

- **Windows:** download the `windows` zip from the [Rokit releases page](https://github.com/rojo-rbx/rokit/releases),
  unzip it, open a terminal in that folder and run `.\rokit.exe self-install`.
- **Mac:** use the one-line install command from the Rokit README.

Close and reopen your terminal afterwards.

### 4. Install the project's tools
Open a terminal **in the project folder** (in GitHub Desktop: *Repository → Open in Command Prompt / Terminal*) and run:

```sh
rokit install
```

This installs `rojo`, `selene` and `stylua`. Check it worked:

```sh
rojo --version
```

### 5. Install the Rojo plugin in Studio
Still in the project folder, run:

```sh
rojo plugin install
```

Restart Studio. You should now see a **Rojo** button in the **Plugins** tab.
(If you already installed the Rojo plugin from the Creator Store, that's fine too, as long as it says version 7.)

### 6. (Optional but nice) VS Code
Install [VS Code](https://code.visualstudio.com/), open the project folder, and accept the
"install recommended extensions" pop-up. You'll get autocomplete and error highlighting for Luau.

---

## Every time you work on the game

### 1. Make the place file (only the first time)

```sh
rojo build -o HopoutShooter.rbxlx
```

Then double-click `HopoutShooter.rbxlx` to open it in Studio. (Place files are ignored by git, so this stays on your computer.)

### 2. Start syncing

In the terminal, in the project folder:

```sh
rojo serve
```

Leave that terminal open. In Studio: **Plugins → Rojo → Connect**.
Now any change you save in the `src` folder appears in Studio straight away.

> **The code lives in the `src` folder, not in Studio.** If you edit a script inside Studio while Rojo is
> connected, your change will be overwritten. Always edit the `.luau` files.

### 3. Playtest alone
Press **F5** (or **Home → Play**). You'll be put on Blue. Red has no players, so it gets 3 target dummies.

What should happen:
1. "Match starting..." for 5 seconds.
2. You spawn sitting in a blue car outside the map, and it drives in (you can't get out while it moves).
3. "HOP OUT!" appears: press **Space** to jump out (after 1.5 s you're pushed out anyway).
4. Shoot the red dummies. When all 3 are down, Blue wins the round.
5. First to 4 rounds wins the match, then it starts over.

Stop with **Shift+F5**.

### 4. Playtest with several players (on your own PC)
**Test tab → Clients and Servers →** pick **2 Players** (or more) → **Start**.
Studio opens a server window and one window per player. Each player is put on a team, and the two
cars pull up from opposite sides. Click **Cleanup** in the Test tab to close them all.

### Controls

| Key | Action |
| --- | --- |
| Mouse | Look / aim |
| Left mouse | Shoot |
| Right mouse (hold) | Aim (zoom in, tighter spread) |
| R | Reload |
| 1 / 2 | Rifle / Pistol |
| Space | Hop out of the car (once it has stopped), jump |
| Left Alt (hold) | Free the mouse cursor |

---

## Where things are

```
default.project.json      Tells Rojo where each folder goes inside Roblox
rokit.toml                Tool versions (rojo, selene, stylua)
src/
  shared/                 -> ReplicatedStorage.Shared (both server and client use these)
    Config.luau           ALL the game rules: team size, round time, rounds to win, camera...
    Weapons.luau          Gun stats: damage, fire rate, magazine, spread...
    Elo.luau              Ranked rating math
  server/                 -> ServerScriptService.Server
    init.server.luau      Starts everything
    RoundService.luau     The match loop: cars, hop-out, round wins, match end
    CombatService.luau    Checks every shot and deals damage
    CarBuilder.luau       Builds the car and drives it
    MapBuilder.luau       Builds the greybox map out of blocks
    TeamService.luau      Blue / Red / Spectators, team balancing
    RankedService.luau    Elo, kills, deaths on the player list
    DataService.luau      Saving (STUB: swap in ProfileStore later)
    Dummies.luau          Practice targets for solo testing
  client/                 -> StarterPlayerScripts.Client
    init.client.luau      Starts everything on the player's side
    CameraController.luau Over-the-shoulder camera
    WeaponController.luau Shooting, reloading, switching guns
    RideController.luau   Stops you jumping out while the car is moving
    Hud.luau              Score, timer, banner, crosshair, ammo, kill feed
    Effects.luau          Bullet tracers
```

**Easy first tweaks:** open `src/shared/Config.luau` or `src/shared/Weapons.luau`, change a number, save, and press Play again.

### How shooting stays fair
The client aims and draws the tracer instantly (so it feels good), then sends the shot to the server.
The server checks: Are you alive and out of the car? Is the round live? Do you have ammo? Are you firing
faster than the gun allows? Did the shot start at your head? Is there a wall in the way? Is the target near
where you said? Only then does it deal damage. See the top of `CombatService.luau`.

---

## Checking code quality

```sh
selene src        # finds mistakes (first run downloads Roblox's API list)
stylua src        # formats the code
```

---

## Next steps (ideas, not done yet)
- Player-driven cars (one driver per team) instead of the scripted pull-up
- Save Elo with [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) (`DataService.luau` is ready for it)
- Switch networking to [Blink](https://github.com/1Axen/blink) once the remotes settle
- Gun sounds, muzzle flash, hit effects, arm animations that hold the gun
- Spectate a teammate after you die
- A real map
