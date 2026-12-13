"""Preview renders (Cycles on the CPU). Only for looking at the models; the game doesn't use them."""

import math

import bpy
from mathutils import Vector

import lib


def setup(scene, resolution=(1280, 800), samples=48):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 88
    scene.view_settings.exposure = -0.6

    world = bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    nodes = world.node_tree.nodes
    links = world.node_tree.links
    bg = nodes.get("Background")
    sky = nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "MULTIPLE_SCATTERING"
    except TypeError:
        sky.sky_type = "NISHITA"
    sky.sun_elevation = math.radians(28)
    sky.sun_rotation = math.radians(215)
    links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.22

    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 3.2
    sun_data.angle = math.radians(2)
    sun_data.color = (1.0, 0.93, 0.85)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(55), 0, math.radians(215 - 180 + 90))
    scene.collection.objects.link(sun)

    ground_mat = bpy.data.materials.new("Ground")
    ground_mat.use_nodes = True
    g = ground_mat.node_tree.nodes.get("Principled BSDF")
    g.inputs["Base Color"].default_value = (0.05, 0.05, 0.055, 1)
    g.inputs["Roughness"].default_value = 0.8
    bpy.ops.mesh.primitive_plane_add(size=2000, location=(0, 0, -0.001))
    ground = bpy.context.active_object
    ground.name = "PreviewGround"
    ground.data.materials.append(ground_mat)


def camera_for(objs, direction=(1.0, 1.2, 0.55), lens=50, margin=1.15, target_z=None):
    lo, hi = lib.bounds(objs)
    center = (lo + hi) / 2
    if target_z is not None:
        center.z = target_z
    radius = (hi - lo).length / 2
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = lens
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    aspect = bpy.context.scene.render.resolution_x / bpy.context.scene.render.resolution_y
    fov = 2 * math.atan(36 / aspect / 2 / lens)  # vertical field of view
    dist = radius * margin / math.sin(fov / 2) * 0.8
    d = Vector(direction).normalized()
    cam.location = center + d * dist
    look = (center - cam.location).normalized()
    cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    sun = bpy.data.objects.get("Sun")
    if sun:  # light from the camera side, a bit to the left, so the preview isn't backlit
        az = math.atan2(d.y, d.x) + math.radians(55)
        to_light = Vector((math.cos(az), math.sin(az), 0.9)).normalized()
        sun.rotation_euler = (-to_light).to_track_quat("-Z", "Y").to_euler()
    cam_data.clip_end = 5000
    return cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
