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

| Model | Triangles | Notes |
| --- | --- | --- |
| TeamCar | ~21k in 47 parts | Original SUV. 4 doors, 4 wheels as separate parts. Side windows open (rolled down) so passengers can shoot out. Tall enough for seated characters. |
| Sedan | ~20k in 47 parts | Original 4-door saloon, for parked cars (its roof is too low for the game's seated characters). |
| Storefronts | ~11k | 3 storeys of brick over 4 shops (NOODLE HOUSE, 24/7 MART, PHONE FIX, BARBER), fire escape, water tank. |
| CornerShop | ~10k | 2 storeys of plaster, shops on 3 sides, a rooftop billboard. |
| Apartments | ~10k | 6 storeys, balconies with glass railings, entrance steps and canopy. |
| OfficeTower | ~3k | 10 storeys of glass bands and concrete, tall lobby, antenna. |
| StreetLight | ~0.8k | 20 studs tall, the arm points forward. |
| Barrier | ~0.5k | Concrete road barrier with red/white stripes, 10 studs long. |
| TreeOak, TreePlane | ~3.5k each | Low-poly street trees. |

Every part is far under Roblox's limit of 20,000 triangles per MeshPart.

## Rules the scripts follow (keep these if you change them)

* **1 Blender unit = 1 stud.** The ground is at height 0.
* **The front points to +Y in Blender**, which becomes Roblox's forward after import.
* **Part names are `<Piece>_<Material>` or `<Piece>_<Material>_<RRGGBB>`**, like `Body_Paint`,
  `Facade_Brick_8E4B3A`. The game (`src/server/ModelLibrary.luau`, table `LOOKS`) turns the
  material word into a Roblox material and colour, so no textures need uploading. Material words:
  Paint, Trim, Chrome, Glass, Light, TailLight, Indicator, Tyre, Rim, Interior, Plate, Concrete,
  Brick, Plaster, Window, Metal, DarkMetal, Wood, Fabric, Neon, Tiles, Leaves, Bark, Pavement.
* **Cars**: parts whose names start with `DoorFL/DoorFR/DoorRL/DoorRR` swing with the doors, parts
  starting with `WheelFL...` spin with the wheels, and `..._Paint` parts get the team colour. The
  car is exactly 8 x 16.5 studs with wheels at x ±3.35, y ±5, height 1.3 and door hinges at y 3.4
  and -0.8, so it lines up with the game's invisible physics car (`src/server/CarBuilder.luau`).

## Rebuilding the models

You only need this if you want to change the models. Install Python 3.13, then in a terminal in the
project folder:

```
pip install bpy==5.3.1
python art/blender/build_all.py            # everything (about 5 minutes)
python art/blender/build_all.py TeamCar    # just one model
python art/blender/build_all.py --no-render
python art/blender/scene.py                # the street scene picture
```

`bpy` is Blender itself as a Python module. You can also use a normal Blender install:
`blender --background --python art/blender/build_all.py -- TeamCar`.

After rebuilding, import the new `.glb` into Studio again and overwrite the `.rbxm`.

## What procedural models can't do

These are clean, simple shapes with flat Roblox materials. They will not look like a hand-made
car or building from an artist: there are no painted textures (dirt, rust, posters), no fine
details like door seals or badges, and the shapes are built from boxes, extrusions and
bevels. For a "hero" look later, a common path is to keep these as the base and replace the
team car with a hand-modelled or bought asset that follows the same part names.
