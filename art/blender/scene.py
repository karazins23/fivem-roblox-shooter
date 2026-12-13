"""Render one street scene with several of the models together (preview only)."""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import buildings  # noqa: E402
import car  # noqa: E402
import lib  # noqa: E402
import props  # noqa: E402
import render  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def place(build, loc, rot_z=0.0, paint=None):
    before = set(bpy.context.scene.objects)
    build()
    objs, _ = lib.finish("scene")
    objs = [o for o in objs if o not in before]
    m = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(rot_z), 4, "Z")
    for o in objs:
        o.matrix_world = m @ o.matrix_world
        del o["piece"]
        if paint and o.name.split(".")[0].endswith("_Paint"):
            mat = bpy.data.materials.new("paint")
            mat.use_nodes = True
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            bsdf.inputs["Base Color"].default_value = (*lib.hex_to_rgb(paint), 1)
            bsdf.inputs["Roughness"].default_value = 0.25
            bsdf.inputs["Coat Weight"].default_value = 1.0
            o.data.materials[0] = mat
    return objs


def main():
    scene = lib.reset_scene()
    # sidewalk and road
    lib.box("Walk", "Pavement", (200, 30, 0.5), (0, 15, 0.25))
    road_y = -18
    place(lambda: None, (0, 0, 0))  # finish the sidewalk on its own
    place(buildings.storefronts, (-24, 52, 0.5), 180)
    place(buildings.corner_shop, (26, 50, 0.5), 180)
    place(buildings.apartments, (-75, 50, 0.5), 180)
    place(buildings.office_tower, (80, 60, 0.5), 180)
    place(lambda: car.build("suv"), (-8, road_y + 4, 0), 90, paint="B4141E")
    place(lambda: car.build("sedan"), (22, road_y + 6, 0), -90, paint="D9D9DE")
    place(lambda: car.build("suv"), (-40, road_y - 6, 0), -80, paint="1E4FA0")
    place(props.street_light, (-55, 2, 0.5), 180)
    place(props.street_light, (35, 2, 0.5), 180)
    place(props.barrier, (8, road_y - 14, 0), 25)
    place(lambda: props.tree(seed=3), (-2, 6, 0.5))
    place(lambda: props.tree(seed=11, tall=True), (48, 8, 0.5))
    place(props.dumpster, (-44, 24, 0.5), 180)
    for x, y in ((-37.5, 25.5), (-35.2, 24.8)):
        place(props.barrel, (x, y, 0.5), paint="B4231E")
    place(props.bench, (14, 9, 0.5), 180)
    place(props.trash_bin, (19.5, 9, 0.5))
    place(props.crate, (-20, road_y - 17, 0))
    place(lambda: props.crate(4.0), (-15.5, road_y - 16, 0), 20)
    for x in (1.5, 14.5):
        place(props.cone, (x, road_y - 14 + (x - 8) * 0.47, 0))
    # leftover "piece" objects (the sidewalk) need finishing too
    for o in lib.finish("scene")[0]:
        del o["piece"]
    render.setup(scene, resolution=(1600, 900), samples=64)
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 28
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (30, -75, 16)
    look = (Vector((-12, 20, 14)) - cam.location).normalized()
    cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    cam_data.clip_end = 3000
    scene.camera = cam
    sun = bpy.data.objects.get("Sun")
    to_light = Vector((0.6, -0.8, 0.75)).normalized()
    sun.rotation_euler = (-to_light).to_track_quat("-Z", "Y").to_euler()
    render.render(os.path.join(ROOT, "art", "previews", "StreetScene.jpg"))


if __name__ == "__main__":
    main()
