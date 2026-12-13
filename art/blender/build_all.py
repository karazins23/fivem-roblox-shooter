"""
Build every model, export it as .glb and render a preview.

    python art/blender/build_all.py            # everything
    python art/blender/build_all.py SUV Tree   # only some models (by name)
    python art/blender/build_all.py --no-render

Needs Blender's Python module (pip install bpy) or run inside Blender:
    blender --background --python art/blender/build_all.py -- SUV
"""

import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402,F401  (load Blender before mathutils)
import buildings  # noqa: E402
import car  # noqa: E402
import lib  # noqa: E402
import props  # noqa: E402
import render  # noqa: E402
import weapons  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
EXPORTS = os.path.join(ROOT, "art", "exports")
PREVIEWS = os.path.join(ROOT, "art", "previews")

# name -> (category folder in assets/Models, build function, camera direction)
ASSETS = {
    "TeamCar": ("Car", lambda: car.build("suv"), (1.0, 1.25, 0.45)),
    "Sedan": ("Car", lambda: car.build("sedan"), (1.0, 1.25, 0.45)),
    "Storefronts": ("Buildings", buildings.storefronts, (0.9, 1.2, 0.35)),
    "CornerShop": ("Buildings", buildings.corner_shop, (0.9, 1.2, 0.35)),
    "Apartments": ("Buildings", buildings.apartments, (1.0, 1.1, 0.5)),
    "OfficeTower": ("Buildings", buildings.office_tower, (1.0, 1.1, 0.45)),
    "StreetLight": ("StreetLights", props.street_light, (1.0, 1.4, 0.35)),
    "Barrier": ("Barriers", props.barrier, (0.8, -1.2, 0.5)),
    "TreeOak": ("Trees", lambda: props.tree(seed=3), (1.0, -1.2, 0.3)),
    "TreePlane": ("Trees", lambda: props.tree(seed=11, tall=True), (1.0, -1.2, 0.3)),
    "Crate": ("Props", props.crate, (1.0, -0.8, 0.6)),
    "Container": ("Props", props.container, (1.0, 0.9, 0.5)),
    "Dumpster": ("Props", props.dumpster, (0.9, 1.2, 0.55)),
    "Barrel": ("Props", props.barrel, (1.0, -0.6, 0.5)),
    "Bench": ("Props", props.bench, (0.8, 1.2, 0.5)),
    "TrashBin": ("Props", props.trash_bin, (0.6, 1.2, 0.5)),
    "Cone": ("Props", props.cone, (1.0, -0.8, 0.45)),
    "Hedge": ("Props", props.hedge, (0.7, -1.2, 0.5)),
    "Fountain": ("Props", props.fountain, (1.0, -1.1, 0.6)),
    "Rifle": ("Weapons", weapons.rifle, (1.0, 0.3, 0.35)),
    "Pistol": ("Weapons", weapons.pistol, (1.0, 0.3, 0.35)),
}


def main(argv):
    names = [a for a in argv if not a.startswith("--")] or list(ASSETS)
    do_render = "--no-render" not in argv
    summary = []
    for name in names:
        category, build, cam_dir = ASSETS[name]
        start = time.time()
        scene = lib.reset_scene()
        build()
        objs, report = lib.finish(name)
        lo, hi = lib.bounds(objs)
        if category == "Weapons":  # stand it on the preview floor (the game uses the markers)
            for obj in objs:
                obj.data.transform(lib.Matrix.Translation((0, 0, 0.02 - lo.z)))
            lo, hi = lib.bounds(objs)
        path = os.path.join(EXPORTS, category, name + ".glb")
        lib.export_glb(path, name)
        total = sum(t for _, t in report)
        biggest = max(report, key=lambda r: r[1])
        summary.append(
            f"{name:12s} {category:12s} parts {len(objs):3d}  tris {total:6d}  biggest {biggest[0]} {biggest[1]}"
            f"  size {hi.x - lo.x:.2f} x {hi.y - lo.y:.2f} x {hi.z - lo.z:.2f}"
        )
        if do_render:
            render.setup(scene)
            render.camera_for(objs, cam_dir)
            render.render(os.path.join(PREVIEWS, name + ".jpg"))
            if category == "Car":  # and one from the back
                render.camera_for(objs, (-1.0, -1.3, 0.5))
                render.render(os.path.join(PREVIEWS, name + "_rear.jpg"))
        print(summary[-1], f"({time.time() - start:.0f}s)", flush=True)
    print("\n".join(summary))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    main(argv)
