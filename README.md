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
| Real 3D models: drop car, building and tree models into `assets/Models` (see below) | Ready for models |
| Realistic lighting: Future lighting, sky, sun rays, bloom, depth of field, reflections | Working |
| Saving data (ProfileStore), matchmaking, sounds, minimap | Not yet |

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

## Making it look real: adding 3D models

Everything you see right now is built from code out of plain blocks. A realistic look needs
real 3D models (meshes with textures). You don't need to code anything for this: drop models
into the right folder and the game uses them automatically. It scales them to fit, puts them
in place, and deletes any scripts hidden inside them.

| Folder in the repo | What to put there | Where the game uses it |
| --- | --- | --- |
| `assets/Models/Car/` | Car models | The one named `TeamCar` (or else the first one) replaces the body of the team cars. All of them are used for parked cars on the streets, in random colours. |
| `assets/Models/Buildings/` | Building models | Every building spot in the city picks one and scales it to fit. |
| `assets/Models/Trees/` | Tree models | Trees in the parks. |
| `assets/Models/StreetLights/` | One street light | The lights on the street corners. |
| `assets/Models/Barriers/` | One road barrier | The concrete barriers used as cover. |
| `assets/Models/Weapons/` | `Rifle` and `Pistol` | The gun in your hand. Needs `Grip_Marker` and `Muzzle_Marker` parts (the Blender guns have them). |
| `assets/Models/Props/` | `Crate`, `Container`, `Dumpster`, `Barrel`, `Bench`, `TrashBin`, `Cone`, `Hedge`, `Fountain` | Cover and street clutter: crates and containers in the yards, dumpsters and oil drums in the alleys, benches round the park fountains, cones next to barriers. |

If a folder (or a prop) is missing, the game keeps using the block version.

### The easy way: use the models already made in Blender

The repo already has 21 models made with Blender in `art/exports/` (pictures in `art/previews/`):

| File | Save it in Studio as |
| --- | --- |
| `art/exports/Car/TeamCar.glb` (SUV, doors open, wheels spin) | `assets/Models/Car/TeamCar.rbxm` |
| `art/exports/Car/Sedan.glb` (parked cars only) | `assets/Models/Car/Sedan.rbxm` |
| `art/exports/Buildings/Storefronts.glb`, `CornerShop.glb`, `Apartments.glb`, `OfficeTower.glb` | `assets/Models/Buildings/<same name>.rbxm` |
| `art/exports/StreetLights/StreetLight.glb` | `assets/Models/StreetLights/StreetLight.rbxm` |
| `art/exports/Barriers/Barrier.glb` | `assets/Models/Barriers/Barrier.rbxm` |
| `art/exports/Trees/TreeOak.glb`, `TreePlane.glb` | `assets/Models/Trees/<same name>.rbxm` |
| `art/exports/Weapons/Rifle.glb`, `Pistol.glb` | `assets/Models/Weapons/<same name>.rbxm` |
| `art/exports/Props/Crate.glb`, `Container.glb`, `Dumpster.glb`, `Barrel.glb`, `Bench.glb`, `TrashBin.glb`, `Cone.glb`, `Hedge.glb`, `Fountain.glb` | `assets/Models/Props/<same name>.rbxm` |

You don't need Blender for this. Do it once per file (start with `TeamCar.glb` to try it):

1. Pull the latest code in GitHub Desktop, open your place in Studio and start Rojo as usual.
2. **Home** tab (or **File** menu) → **Import 3D**. Pick the `.glb` file from your project's `art/exports/` folder.
   (You can pick several at once; they go into an import queue.)
3. A preview window opens. Leave the settings as they are (Scale Unit: *Studs*, nothing ticked under
   *Merge Meshes*). The file should show **no errors**; small warnings are fine. Click **Import**.
4. The model appears in the Workspace, already named after the file (for example `TeamCar`).
   Click the arrow next to it in the Explorer: you should see parts with names like `Body_Paint`,
   `DoorFL_Paint`, `WheelFL_Tyre`. **Don't rename them**: the game reads those names to give each part
   the right material (paint, glass, chrome, neon...) and colour, to make the doors swing open and the
   wheels spin, to paint the car in your team's colour, and (the invisible `..._Marker` parts) to know
   where the front of a model is and where your hand holds a gun.
   (In Studio, before you press Play, the model may look plain or white. That's normal.)
5. Right-click the model → **Save to File…** and save it in the folder from the table, for example
   `assets/Models/Car/TeamCar.rbxm`. Then delete the model from the Workspace.
6. Press **F5**. Walk to your car: it's an SUV in your team colour. Press F to get in and watch the door swing.
7. Commit the new `.rbxm` files in GitHub Desktop.

The game works out which way a model faces by itself (a car's headlights are its front), so cars
can't end up driving backwards any more, even if the importer turns a model round.

**Honest note on quality:** these models are generated by code (procedural), not sculpted by an artist.
They are smooth, have real windows, doors, wheel arches, headlights with LED strips, number plates,
shop interiors, signs and balconies, and use Roblox's own materials (brick, concrete, glass, metal,
neon), so they look a lot better than blocks. They are still simple and a bit "clean" compared with
hand-made game art (no dirt, no detailed textures, original designs, no real brands). To change them
or make more, see `art/README.md`.

### Step by step: add a car from the Toolbox
1. In Studio, open the **Toolbox** (View tab → Toolbox) and choose **Models**.
2. Search for something like `sedan`, `car`, `muscle car` or `suv`. A good model:
   - is made by a **verified creator** (blue check mark) or has lots of likes and uses,
   - looks smooth (made of meshes, not hundreds of blocks),
   - is not huge (it's fine if it's a bit big or small, because the game resizes it).
3. Click it to insert it into the game. In the **Explorer**, click the arrow next to it to see what's inside.
4. **Safety check (important):** free models sometimes hide scripts that can hurt your game
   (backdoors, viruses, lag). Type `script` into the Explorer search box. If anything inside your
   model shows up, delete it. A car or building model should contain **no** scripts.
   (The game also deletes scripts from these models automatically, but don't rely on that alone.)
5. Make sure the thing you inserted is a **Model** (the icon looks like a little box). Rename it, for example `Sedan`.
6. Right-click it → **Save to File…** (or *Save as Local File*) and save it as
   `assets/Models/Car/Sedan.rbxm` inside your project folder.
7. Delete it from the Workspace. Rojo picks up the new file by itself. Press **F5**: your team cars now look like that model.
8. If the car still looks like it drives **backwards** (a Toolbox car without parts called
   `..._Light` and `..._TailLight`): select the model, go to Properties → Attributes → **+**,
   add a boolean attribute named `TurnAround`, tick it, and save the file again (same name, overwrite).
   Use a number attribute `ScaleMultiplier` (like `1.2`) to make it bigger or smaller.
9. In GitHub Desktop, commit the new `.rbxm` file so it's saved in the repo.

Buildings and trees work the same way: save them into `assets/Models/Buildings/` or `assets/Models/Trees/`.
For buildings, pick models that are one building (not a whole city), and add a few different
ones so the city isn't the same building everywhere.

### Graphics settings
The game uses Roblox's best lighting ("Future"), with shadows, sun rays and reflections. To see it
properly, set your graphics high: in Studio, **File → Studio Settings → Rendering → Editor Quality Level**
to a high level, and in a play test press **Esc → Settings → Graphics Quality** and turn it up.

---

## Where things are

```
default.project.json      Tells Rojo where each folder goes inside Roblox
rokit.toml                Tool versions (rojo, selene, stylua)
assets/Models/            Your 3D models (.rbxm): Car, Buildings, Trees, Weapons, Props, ...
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
    ModelLibrary.luau     Uses your 3D models from assets/Models (cleans, turns, scales and places them)
    GunModels.luau        Puts the 3D gun model in your character's hand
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
