# Hopout Shooter (Roblox)

A ranked, 5v5, third-person shooter for Roblox, inspired by FiveM "hopout" servers.
Every round both teams start in their garage, jump in their cars, drive around the city hunting
each other, then hop out and fight. One life per round. First team to win 5 rounds wins the match.

This is an early **prototype**: greybox city, two guns, drivable cars, a full round loop and a
stubbed Elo system. Nothing is pretty yet. It's built so we can test whether the game is fun.

---

## What's in the prototype

| Feature | Status |
| --- | --- |
| 5v5 teams (Blue vs Red), auto-balanced each match | Working |
| City map: 6x6 blocks of buildings with floors and windows, parking lots, parks, alleys, street lights, parked cars; both halves mirrored | Working |
| 3 drivable cars per team, custom handling with 5 gears and handbrake drifts | Working (needs tuning in Studio) |
| Getting in/out takes about a second (door opens, you climb in/out); no shooting until you're out | Working |
| Cars with opening doors, lights, bumpers, wheels that spin and steer | Working |
| Passengers can shoot from cars, drivers can't | Working |
| Cars can be shot until they break down (smoke, can't drive) | Working |
| Cars pass through people, so nobody gets run over | Working |
| Free third-person camera; over-the-shoulder only while aiming; sprint | Working |
| Rifle (auto) and Pistol (semi-auto): recoil, spread bloom, muzzle flash, headshots | Working |
| Server checks every shot (no shooting through walls, no fast-fire, no infinite ammo) | Working |
| Round loop: 3 min rounds, last team standing, first to 5 | Working |
| Practice dummies when you test alone | Working |
| Elo on the player list, updated after each match | Working, but **not saved** (resets when the server closes) |
| Saving data (ProfileStore), matchmaking, sounds, real art, minimap | Not yet |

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
2. You spawn on foot in the blue garage (south-west corner) next to 3 blue cars.
   Walk up to one and press **F** to get in. You can't drive or shoot for the first 5 seconds.
3. "GO!": drive with **W A S D**, **Space** for the handbrake. The red garage is in the opposite
   (north-east) corner of the city.
4. Press **F** to hop out. Shoot the red dummies. When all 3 are down, Blue wins the round.
5. First to 5 rounds wins the match, then it starts over.

Stop with **Shift+F5**.

### 4. Playtest with several players (on your own PC)
**Test tab → Clients and Servers →** pick **2 Players** (or more) → **Start**.
Studio opens a server window and one window per player. Each player is put on a team.
Get in the same car with two players to try shooting as a passenger.
Click **Cleanup** in the Test tab to close them all.

### Controls

| Key | On foot | In a car |
| --- | --- | --- |
| Mouse | Look around (camera is free) | Look around |
| Right mouse (hold) | Aim over the shoulder | Aim (passengers only) |
| Left mouse | Shoot (hip fire if not aiming) | Shoot (passengers only) |
| W A S D | Move | Gas / brake / reverse, steer (driver) |
| Left Shift | Sprint | |
| Space | Jump | Handbrake (driver) |
| F | Get in the nearest car | Get out |
| R | Reload | Reload |
| 1 / 2 | Rifle / Pistol | Rifle / Pistol |
| Left Alt (hold) | Free the mouse cursor | Free the mouse cursor |

### Tuning the feel
Almost everything about how the game feels is a number in `src/shared/Config.luau`:
- **Cars:** `Config.Car` (top speed, gears, acceleration, turn rate, grip, drift grip, suspension, car health)
- **Getting in/out:** `ENTER_CAR_TIME`, `EXIT_CAR_TIME`, `EXIT_SHOOT_DELAY`
- **Walking:** `WALK_SPEED`, `SPRINT_SPEED`, `AIM_WALK_SPEED`, `JUMP_HEIGHT`
- **Camera:** `CAMERA_DISTANCE`, `CAR_CAMERA_DISTANCE`, `AIM_SHOULDER_OFFSET`, `FOV`, `AIM_FOV`
- **Guns:** `src/shared/Weapons.luau` (damage, fire rate, spread, bloom, recoil)
- **Map:** change `MAP_SEED` in `src/server/MapBuilder.luau` for a different random city

Save the file and press Play again.

---

## Where things are

```
default.project.json      Tells Rojo where each folder goes inside Roblox
rokit.toml                Tool versions (rojo, selene, stylua)
src/
  shared/                 -> ReplicatedStorage.Shared (both server and client use these)
    Config.luau           ALL the game rules and feel numbers
    Weapons.luau          Gun stats: damage, fire rate, magazine, spread, recoil...
    CarPhysics.luau       Car handling (suspension, grip, engine, steering)
    Elo.luau              Ranked rating math
  server/                 -> ServerScriptService.Server
    init.server.luau      Starts everything
    RoundService.luau     The match loop: spawning, round wins, match end
    VehicleService.luau   Spawning cars, getting in/out (with animation), who simulates each car, car damage
    CarBuilder.luau       Builds a car out of parts
    CombatService.luau    Checks every shot and deals damage
    MapBuilder.luau       Builds the greybox city out of blocks
    TeamService.luau      Blue / Red / Spectators, team balancing
    RankedService.luau    Elo, kills, deaths on the player list
    DataService.luau      Saving (STUB: swap in ProfileStore later)
    Dummies.luau          Practice targets for solo testing
  client/                 -> StarterPlayerScripts.Client
    init.client.luau      Starts everything on the player's side
    CameraController.luau Free camera, over-the-shoulder aim
    MovementController.luau  Walk / sprint / aim speeds
    VehicleController.luau   F key, driving your car, handbrake
    WeaponController.luau Shooting, reloading, switching guns
    WheelAnimator.luau    Spins and steers car wheels
    Hud.luau              Score, timer, crosshair, ammo, car speed, prompts, teammate markers
    Effects.luau          Tracers, muzzle flash, bullet impacts
```

### How shooting stays fair
The client aims and draws the tracer instantly (so it feels good), then sends the shot to the server.
The server checks: Are you alive and not driving? Is the round live? Do you have ammo? Are you firing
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
- Tune car handling and gun feel after playtests (all in `Config.luau` / `Weapons.luau`)
- Minimap with teammates and your team's cars
- Spectate a teammate after you die
- Gun and engine sounds, arm animations that hold the gun
- Save Elo with [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) (`DataService.luau` is ready for it)
- Switch networking to [Blink](https://github.com/1Axen/blink) once the remotes settle
- A real (hand-built) map
