# Art: models made in Blender

Everything here is made by Python scripts that drive Blender, so the models can be changed
by editing numbers and run again. No hand modelling was done.

| Folder | What's in it |
| --- | --- |
| `blender/` | The scripts. `build_all.py` builds everything. |
| `exports/` | The finished models as `.glb` files, sorted by the game folder they belong in. Import these into Studio (see the main README). |
| `previews/` | Pictures of every model, rendered in Blender, plus `StreetScene.jpg` with several together. |

![Street scene](previews/StreetScene.jpg)

## The models

| Model | Notes |
| --- | --- |
| TeamCar | Original SUV. 4 doors and 4 wheels as separate parts. Projector headlights with LED strips, fog lamps, badge, number plates, roof bars, fin aerial, twin exhausts, diffuser, wheel nuts, mirror and screen inside. Side windows open (rolled down) so passengers can shoot out. Tall enough for seated characters. |
| Sedan | Original 4-door saloon with the same details, for parked cars (its roof is too low for the game's seated characters). |
| Storefronts | 3 storeys of brick over 4 shops (NOODLE HOUSE, 24/7 MART, PHONE FIX, BARBER). The front shops have lit rooms with shelves and a counter behind clear glass. Fire escape, water tank, air-con boxes, pipes, satellite dish. |
| CornerShop | 2 storeys of plaster, shops on 3 sides (lit rooms at the front), a rooftop billboard. |
| Apartments | 6 storeys, balconies with glass railings, lit and curtained windows, entrance steps and canopy. |
| OfficeTower | 10 storeys of glass bands and concrete over a glass lobby with a lift core, reception desk and plants. |
| StreetLight | 20 studs tall, the arm points forward. |
| Barrier | Concrete road barrier with red/white stripes, 10 studs long. |
| TreeOak, TreePlane | Low-poly street trees. |
| Rifle | Original carbine with a red-dot sight, slotted handguard, skeleton stock and a tan curved magazine. |
| Pistol | Original polymer pistol with slide serrations, sights and an accessory rail. |
| Crate | 5-stud wooden crate with braces, metal corners and stencils. |
| Container | 20-stud shipping container: corrugated walls, doors with locking bars (the game paints each one). |
| Dumpster | Green street dumpster with one lid propped open. |
| Barrel | Steel oil drum (the game paints each group). |
| Bench, TrashBin, Cone, Hedge, Fountain | Park and street clutter. |

Run `python art/blender/build_all.py` to see the triangle count of every model. Every part stays far
under Roblox's limit of 20,000 triangles per MeshPart.

## Rules the scripts follow (keep these if you change them)

* **1 Blender unit = 1 stud.** The ground is at height 0.
* **The scripts build the front pointing to +Y.** `export_glb` turns the model round before it
  writes the file, so the front faces glTF's forward (+Z), which Studio's importer turns into
  Roblox's forward. (The first exports skipped this turn, so the car came out backwards.)
* **Invisible marker parts** (`<Piece>_Marker`): `Front_Marker` marks the front of a building or
  bench, so the game can turn it to face the street; `Grip_Marker` and `Muzzle_Marker` tell the game
  where the hand holds a gun and where the bullets come out.
* **One material per part.** Booleans copy the cutter's material onto the faces they cut (window
  recesses, door gaps, wheel wells); `finish()` moves those faces into their own part, so the
  importer never splits a mesh by itself.
* **Part names are `<Piece>_<Material>` or `<Piece>_<Material>_<RRGGBB>`**, like `Body_Paint`,
  `Facade_Brick_8E4B3A`. The game (`src/server/ModelLibrary.luau`, table `LOOKS`) turns the
  material word into a Roblox material and colour, so no textures need uploading. Material words:
  Paint, Trim, Chrome, Glass, Light, TailLight, Indicator, Tyre, Rim, Interior, Plate, Concrete,
  Brick, Plaster, Window, Metal, DarkMetal, Wood, Fabric, Neon, Tiles, Leaves, Bark, Pavement,
  Rubber, Plastic, Grass, Water, Marker.
* **Cars**: parts whose names start with `DoorFL/DoorFR/DoorRL/DoorRR` swing with the doors, parts
  starting with `WheelFL...` spin with the wheels, and `..._Paint` parts get the team colour. The
  car is exactly 8 x 16.5 studs with wheels at x ±3.35, y ±5, height 1.3 and door hinges at y 3.4
  and -0.8, so it lines up with the game's invisible physics car (`src/server/CarBuilder.luau`).

## Rebuilding the models

You only need this if you want to change the models. Install Python 3.13, then in a terminal in the
project folder:

```
pip install bpy==5.3.1
python art/blender/build_all.py            # everything (about 12 minutes)
python art/blender/build_all.py TeamCar    # just one model
python art/blender/build_all.py --no-render
python art/blender/scene.py                # the street scene picture
```

`bpy` is Blender itself as a Python module. You can also use a normal Blender install:
`blender --background --python art/blender/build_all.py -- TeamCar`.

After rebuilding, import the new `.glb` into Studio again and overwrite the `.rbxm`.

## What procedural models can't do

These are clean, simple shapes with flat Roblox materials. They will not look like a hand-made
car or building from an artist: there are no painted textures (dirt, rust, posters), and the
shapes are built from boxes, extrusions, lathes and bevels. For a "hero" look later, a common path is to keep these as the base and replace the
team car with a hand-modelled or bought asset that follows the same part names.
