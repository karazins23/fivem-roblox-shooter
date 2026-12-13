"""
Shared helpers for the procedural Blender models.

Conventions (these matter for the game, see README "Models made in Blender"):
  * 1 Blender unit = 1 Roblox stud. Ground is z = 0. The build scripts make the FRONT of
    a model point to +Y. export_glb turns the model round before it writes the file, so
    the front faces glTF's forward (+Z), which Studio's importer turns into Roblox's
    forward (-Z). (Without the turn every car came out backwards.)
  * Invisible marker parts (<Piece>_Marker) tell the game where things are: Front_Marker
    is the front of a model, Grip_Marker and Muzzle_Marker are where a gun is held and
    where its bullets come out.
  * Every exported object is named  <Piece>_<Material>[_<RRGGBB>]
    for example Body_Paint, DoorFL_Chrome, Facade_Brick_8E4B3A.
    The game reads the <Material> word and gives the MeshPart that Roblox material
    (Brick, Glass, Neon, ...) and the colour. That way the models look right in Roblox
    without uploading any textures.
  * Pieces whose name starts with Door.. or Wheel.. are the moving parts of a car.

Run everything with build_all.py.
"""

import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

# --------------------------------------------------------------------------------------
# Materials. key -> (preview colour, roughness, metallic, extra)
# The game has its own table with the same keys (src/server/ModelLibrary.luau).
# --------------------------------------------------------------------------------------
MATERIALS = {
    "Paint": ((0.012, 0.03, 0.09), 0.25, 0.0, {"coat": 1.0}),
    "Trim": ((0.025, 0.025, 0.028), 0.55, 0.0, {}),
    "Chrome": ((0.8, 0.8, 0.82), 0.12, 1.0, {}),
    "Glass": ((0.02, 0.03, 0.04), 0.03, 0.0, {"alpha": 0.55}),
    "Light": ((1.0, 0.95, 0.85), 0.2, 0.0, {"emit": 6.0}),
    "TailLight": ((0.8, 0.02, 0.02), 0.2, 0.0, {"emit": 4.0}),
    "Indicator": ((1.0, 0.45, 0.05), 0.2, 0.0, {"emit": 3.0}),
    "Tyre": ((0.018, 0.018, 0.018), 0.85, 0.0, {}),
    "Rim": ((0.55, 0.56, 0.58), 0.3, 1.0, {}),
    "Interior": ((0.03, 0.03, 0.032), 0.9, 0.0, {}),
    "Plate": ((0.85, 0.85, 0.82), 0.5, 0.0, {}),
    "Concrete": ((0.55, 0.54, 0.51), 0.9, 0.0, {"noise": 0.15}),
    "Brick": ((0.45, 0.2, 0.14), 0.9, 0.0, {"brick": True}),
    "Plaster": ((0.75, 0.72, 0.66), 0.85, 0.0, {"noise": 0.08}),
    "Window": ((0.03, 0.05, 0.07), 0.05, 0.3, {}),
    "Metal": ((0.35, 0.36, 0.38), 0.4, 1.0, {}),
    "DarkMetal": ((0.06, 0.06, 0.065), 0.45, 0.9, {}),
    "Wood": ((0.3, 0.18, 0.1), 0.7, 0.0, {}),
    "Fabric": ((0.5, 0.1, 0.08), 0.95, 0.0, {}),
    "Neon": ((1.0, 0.3, 0.5), 0.3, 0.0, {"emit": 8.0}),
    "Tiles": ((0.6, 0.6, 0.58), 0.3, 0.0, {}),
    "Leaves": ((0.12, 0.25, 0.07), 0.8, 0.0, {"noise": 0.25}),
    "Bark": ((0.16, 0.11, 0.07), 0.95, 0.0, {"noise": 0.2}),
    "Pavement": ((0.45, 0.45, 0.44), 0.9, 0.0, {"noise": 0.1}),
    "Rubber": ((0.02, 0.02, 0.022), 0.8, 0.0, {}),
    "Plastic": ((0.6, 0.6, 0.6), 0.45, 0.0, {}),
    "Grass": ((0.08, 0.2, 0.05), 0.9, 0.0, {"noise": 0.2}),
    "Water": ((0.05, 0.12, 0.14), 0.02, 0.0, {"alpha": 0.7}),
    "Marker": ((1.0, 0.0, 1.0), 0.5, 0.0, {}),
}


def hex_to_rgb(hex_color):
    h = hex_color.lstrip("#")
    srgb = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    # sRGB -> linear for Blender
    return tuple((c / 12.92) if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb)


_material_cache = {}


def material(key, hex_color=None):
    name = key + ("_" + hex_color if hex_color else "")
    if name in _material_cache and _material_cache[name].name in bpy.data.materials:
        return _material_cache[name]
    color, rough, metal, extra = MATERIALS[key]
    if hex_color:
        color = hex_to_rgb(hex_color)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if "coat" in extra:
        bsdf.inputs["Coat Weight"].default_value = extra["coat"]
        bsdf.inputs["Coat Roughness"].default_value = 0.03
    if "emit" in extra:
        bsdf.inputs["Emission Color"].default_value = (*color, 1)
        bsdf.inputs["Emission Strength"].default_value = extra["emit"]
    if "alpha" in extra:
        bsdf.inputs["Transmission Weight"].default_value = 0.0
        bsdf.inputs["Alpha"].default_value = extra["alpha"]
    # Preview-only surface detail (the game uses Roblox's own material textures instead)
    if extra.get("brick"):
        brick = nodes.new("ShaderNodeTexBrick")
        coord = nodes.new("ShaderNodeTexCoord")
        geo = nodes.new("ShaderNodeNewGeometry")
        sep = nodes.new("ShaderNodeSeparateXYZ")
        links.new(coord.outputs["Object"], sep.inputs["Vector"])
        # bricks run along x on walls facing +-Y and along y on walls facing +-X
        sepn = nodes.new("ShaderNodeSeparateXYZ")
        links.new(geo.outputs["Normal"], sepn.inputs["Vector"])
        absn = nodes.new("ShaderNodeMath")
        absn.operation = "ABSOLUTE"
        links.new(sepn.outputs["X"], absn.inputs[0])
        side = nodes.new("ShaderNodeMix")
        side.data_type = "FLOAT"
        links.new(absn.outputs[0], side.inputs["Factor"])
        links.new(sep.outputs["X"], side.inputs[2])
        links.new(sep.outputs["Y"], side.inputs[3])
        comb = nodes.new("ShaderNodeCombineXYZ")
        links.new(side.outputs[0], comb.inputs["X"])
        links.new(sep.outputs["Z"], comb.inputs["Y"])
        mapping = nodes.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (0.5, 0.5, 0.5)
        links.new(comb.outputs["Vector"], mapping.inputs["Vector"])
        links.new(mapping.outputs["Vector"], brick.inputs["Vector"])
        brick.inputs["Color1"].default_value = (*color, 1)
        brick.inputs["Color2"].default_value = (*(c * 0.75 for c in color), 1)
        brick.inputs["Mortar"].default_value = (0.5, 0.48, 0.45, 1)
        brick.inputs["Scale"].default_value = 1.0
        brick.inputs["Mortar Size"].default_value = 0.03
        brick.inputs["Brick Width"].default_value = 0.8
        brick.inputs["Row Height"].default_value = 0.27
        links.new(brick.outputs["Color"], bsdf.inputs["Base Color"])
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.4
        links.new(brick.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    elif "noise" in extra:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 0.6
        noise.inputs["Detail"].default_value = 8
        ramp = nodes.new("ShaderNodeMix")
        ramp.data_type = "RGBA"
        ramp.inputs["Factor"].default_value = extra["noise"] * 2
        coord = nodes.new("ShaderNodeTexCoord")
        links.new(coord.outputs["Object"], noise.inputs["Vector"])
        mult = nodes.new("ShaderNodeMix")
        mult.data_type = "RGBA"
        mult.blend_type = "MULTIPLY"
        mult.inputs["Factor"].default_value = extra["noise"] * 3
        mult.inputs[6].default_value = (*color, 1)
        links.new(noise.outputs["Color"], mult.inputs[7])
        links.new(mult.outputs[2], bsdf.inputs["Base Color"])
    _material_cache[name] = mat
    return mat


# --------------------------------------------------------------------------------------
# Scene
# --------------------------------------------------------------------------------------
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _material_cache.clear()
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    return scene


# --------------------------------------------------------------------------------------
# Geometry. Every helper returns a new mesh object tagged with a piece name and material.
# Pieces with the same (piece, material, colour) are joined into one object at the end.
# --------------------------------------------------------------------------------------
def _new_object(bm, piece, mat_key, hex_color=None, smooth_angle=None):
    mesh = bpy.data.meshes.new(piece)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(piece, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["piece"] = piece
    obj["mat"] = mat_key
    obj["hex"] = hex_color or ""
    obj.data.materials.append(material(mat_key, hex_color))
    if smooth_angle is not None:
        set_smooth(obj, smooth_angle)
    return obj


def set_smooth(obj, angle_deg=35):
    obj["smooth"] = angle_deg


def _transform(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    m = Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    if scale is not None:
        m = m @ Matrix.Diagonal((*scale, 1))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)


def box(piece, mat, size, loc, rot=(0, 0, 0), bevel=0.0, segments=2, hex_color=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=min(bevel, min(size) * 0.49),
            segments=segments,
            profile=0.5,
            affect="EDGES",
        )
    _transform(bm, loc, rot)
    return _new_object(bm, piece, mat, hex_color, 30 if bevel > 0 else None)


def marker(piece, loc):
    """A small invisible helper part, e.g. marker("Front", (0, 20, 1)) -> Front_Marker."""
    return box(piece, "Marker", (0.2, 0.2, 0.2), loc)


def cylinder(piece, mat, radius, depth, loc, rot=(0, 0, 0), verts=24, hex_color=None, radius2=None):
    """Cylinder along local Z. rot=(0,90,0) points it along X."""
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        segments=verts,
        radius1=radius,
        radius2=radius if radius2 is None else radius2,
        depth=depth,
    )
    _transform(bm, loc, rot)
    return _new_object(bm, piece, mat, hex_color, 40)


def sphere(piece, mat, radius, loc, scale=(1, 1, 1), subdiv=2, hex_color=None, jitter=0.0, seed=0):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    if jitter:
        from mathutils import noise

        offset = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
        for v in bm.verts:  # lumpy but smooth, like a clump of leaves
            v.co *= 1 + jitter * noise.noise(v.co / radius * 1.6 + offset)
    _transform(bm, loc, (0, 0, 0), scale)
    return _new_object(bm, piece, mat, hex_color, 80)


def prism(piece, mat, outline, x0, x1, hex_color=None, axis="X", loc=(0, 0, 0), rot=(0, 0, 0)):
    """Extrude a 2D outline. axis X: outline is (y, z) points, extruded from x0 to x1.
    axis Z: outline is (x, y) points, extruded from z = x0 to z = x1.
    axis Y: outline is (x, z) points, extruded from y = x0 to y = x1."""
    bm = bmesh.new()
    if axis == "X":
        pts = [Vector((x0, p[0], p[1])) for p in outline]
        step = Vector((x1 - x0, 0, 0))
    elif axis == "Y":
        pts = [Vector((p[0], x0, p[1])) for p in outline]
        step = Vector((0, x1 - x0, 0))
    else:
        pts = [Vector((p[0], p[1], x0)) for p in outline]
        step = Vector((0, 0, x1 - x0))
    verts = [bm.verts.new(p) for p in pts]
    face = bm.faces.new(verts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=step, verts=moved)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    _transform(bm, loc, rot)
    return _new_object(bm, piece, mat, hex_color)


def lathe(piece, mat, profile, segments, loc, rot=(0, 0, 0), hex_color=None):
    """Spin a (radius, height) profile around the local Z axis."""
    bm = bmesh.new()
    rings = []
    for i in range(segments):
        a = 2 * math.pi * i / segments
        ring = [bm.verts.new((r * math.cos(a), r * math.sin(a), h)) for r, h in profile]
        rings.append(ring)
    for i in range(segments):
        a, b = rings[i], rings[(i + 1) % segments]
        for j in range(len(profile) - 1):
            quad = [a[j], b[j], b[j + 1], a[j + 1]]
            if len(set(quad)) == 4:
                try:
                    bm.faces.new(quad)
                except ValueError:
                    pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _transform(bm, loc, rot)
    return _new_object(bm, piece, mat, hex_color, 50)


def text(piece, mat, string, size, loc, rot=(90, 0, 0), depth=0.15, hex_color=None, align="CENTER"):
    curve = bpy.data.curves.new(piece, "FONT")
    curve.body = string
    curve.size = size
    curve.resolution_u = 3  # few points per letter curve (the default makes thousands of triangles)
    curve.extrude = depth / 2
    curve.align_x = align
    curve.align_y = "CENTER"
    tmp = bpy.data.objects.new("tmp_text", curve)
    bpy.context.scene.collection.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    _transform(bm, loc, rot)
    return _new_object(bm, piece, mat, hex_color)


def arc_points(cx, cy, r, a0, a1, n):
    return [
        (cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
        for i in range(n + 1)
    ]


def offset_polygon(points, d):
    """Move every edge of a simple polygon inward by d (counter-clockwise points)."""
    n = len(points)
    area = sum(points[i][0] * points[(i + 1) % n][1] - points[(i + 1) % n][0] * points[i][1] for i in range(n))
    sign = 1 if area > 0 else -1
    out = []
    for i in range(n):
        p0, p1, p2 = Vector(points[i - 1]), Vector(points[i]), Vector(points[(i + 1) % n])
        e0 = (p1 - p0).normalized()
        e1 = (p2 - p1).normalized()
        n0 = Vector((-e0.y, e0.x)) * sign
        n1 = Vector((-e1.y, e1.x)) * sign
        bis = n0 + n1
        if bis.length < 1e-6:
            bis = n0
        bis.normalize()
        cos_half = max(bis.dot(n0), 0.3)
        q = p1 + bis * (d / cos_half)
        out.append((q.x, q.y))
    return out


# --------------------------------------------------------------------------------------
# Modifiers
# --------------------------------------------------------------------------------------
def apply_modifiers(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.clear()
    obj.data = mesh
    if old.users == 0:
        bpy.data.meshes.remove(old)


def _box_of(obj):
    lo, hi = bounds([obj])
    return lo, hi


def boolean(target, cutter, operation="DIFFERENCE", keep_cutter=False):
    """Boolean with a sanity check: the result of a cut or an intersection can never be
    bigger than the target. If one solver gets it wrong, try the other."""
    lo0, hi0 = _box_of(target)
    backup = target.data.copy()
    for solver in ("MANIFOLD", "EXACT"):
        mod = target.modifiers.new("bool", "BOOLEAN")
        mod.operation = operation
        mod.solver = solver
        mod.object = cutter
        apply_modifiers(target)
        if operation == "UNION" or not target.data.vertices:
            ok = operation == "UNION" or operation == "INTERSECT"
        else:
            lo, hi = _box_of(target)
            ok = all(lo[i] >= lo0[i] - 1e-3 and hi[i] <= hi0[i] + 1e-3 for i in range(3))
        if ok:
            break
        print(f"boolean {operation} on {target.get('piece')} failed with {solver}, retrying")
        target.data = backup.copy()
    bpy.data.meshes.remove(backup)
    if not keep_cutter:
        bpy.data.objects.remove(cutter)


def lumpy(obj, voxel=0.35, amount=0.25, scale=1.2, seed=0):
    """Remesh into even little faces and push them in and out with noise, like a bush."""
    from mathutils import noise

    mod = obj.modifiers.new("remesh", "REMESH")
    mod.mode = "VOXEL"
    mod.voxel_size = voxel
    apply_modifiers(obj)
    offset = Vector((seed * 5.1, seed * 2.3, seed * 7.7))
    mesh = obj.data
    normals = [v.normal.copy() for v in mesh.vertices]
    for v, n in zip(mesh.vertices, normals):
        v.co += n * amount * noise.noise(v.co * scale + offset)
    mesh.update()
    set_smooth(obj, 80)
    return obj


def bevel(obj, width, segments=3, angle=35, harden=True):
    mod = obj.modifiers.new("bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(angle)
    mod.harden_normals = False
    apply_modifiers(obj)


def copy_object(obj, piece=None, mat=None):
    new = obj.copy()
    new.data = obj.data.copy()
    bpy.context.scene.collection.objects.link(new)
    if piece:
        new["piece"] = piece
    if mat:
        new["mat"] = mat
        new.data.materials.clear()
        new.data.materials.append(material(mat))
    return new


def deform(obj, fn):
    """fn(Vector) -> Vector applied to every vertex."""
    for v in obj.data.vertices:
        v.co = fn(v.co.copy())
    obj.data.update()


def bisect(obj, plane_co, plane_no):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=plane_co, plane_no=plane_no)
    bm.to_mesh(obj.data)
    bm.free()


def mirror_x(obj):
    """Return a copy mirrored across x = 0 (same piece/material)."""
    new = copy_object(obj)
    bm = bmesh.new()
    bm.from_mesh(new.data)
    bmesh.ops.scale(bm, vec=(-1, 1, 1), verts=bm.verts)
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(new.data)
    bm.free()
    return new


# --------------------------------------------------------------------------------------
# Finishing: join pieces, shade, name, count triangles, export
# --------------------------------------------------------------------------------------
TRI_LIMIT = 20000  # Roblox MeshPart limit


def _material_key(mat):
    """("Plaster", "D9C7A8") from a material made by material(); None if it isn't one."""
    name = mat.name.split(".")[0] if mat else ""
    key, _, hex_color = name.partition("_")
    return (key, hex_color) if key in MATERIALS else None


def _split_by_material(obj):
    """Booleans copy the cutter's material onto the faces they cut (the inside of a window
    recess, a door gap, a wheel well). Move those faces into their own object, so every
    exported object has exactly one material: Studio's importer would otherwise split the
    mesh itself and give the second half a name the game doesn't understand."""
    used = sorted({poly.material_index for poly in obj.data.polygons})
    if len(obj.data.materials) <= 1 or used == [0]:
        return
    for index in used:
        if index == 0:
            continue
        key = _material_key(obj.data.materials[index])
        if key is None:
            continue
        part = copy_object(obj)
        part["mat"], part["hex"] = key
        for mesh, keep in ((part.data, index), (obj.data, None)):
            bm = bmesh.new()
            bm.from_mesh(mesh)
            if keep is None:
                doomed = [f for f in bm.faces if f.material_index == index]
            else:
                doomed = [f for f in bm.faces if f.material_index != keep]
            bmesh.ops.delete(bm, geom=doomed, context="FACES")
            bm.to_mesh(mesh)
            bm.free()


def finish(asset_name):
    """Join objects that share piece+material+colour. Returns the final objects."""
    for obj in list(bpy.context.scene.objects):
        if obj.type == "MESH" and "piece" in obj:
            _split_by_material(obj)
    groups = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH" or "piece" not in obj:
            continue
        name = obj["piece"] + "_" + obj["mat"] + ("_" + obj["hex"] if obj["hex"] else "")
        groups.setdefault(name, []).append(obj)
    final = []
    for name, objs in sorted(groups.items()):
        smooth = max((o.get("smooth", 0) or 0) for o in objs)
        if len(objs) > 1:
            with bpy.context.temp_override(
                active_object=objs[0], selected_editable_objects=objs, selected_objects=objs
            ):
                bpy.ops.object.join()
        obj = objs[0]
        obj.name = name
        obj.data.name = name
        # exactly one material per object (see _split_by_material)
        obj.data.materials.clear()
        obj.data.materials.append(material(obj["mat"], obj["hex"] or None))
        for poly in obj.data.polygons:
            poly.material_index = 0
        obj.hide_render = obj["mat"] == "Marker"
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
        bm.to_mesh(obj.data)
        bm.free()
        # smooth shading with sharp edges kept sharp
        obj.data.shade_smooth()
        angle = math.radians(smooth if smooth else 30)
        try:
            obj.data.set_sharp_from_angle(angle=angle)
        except AttributeError:
            pass
        final.append(obj)
    report = []
    for obj in final:
        obj.data.calc_loop_triangles()
        tris = len(obj.data.loop_triangles)
        report.append((obj.name, tris))
        if tris > TRI_LIMIT:
            raise RuntimeError(f"{asset_name}/{obj.name} has {tris} triangles (limit {TRI_LIMIT})")
    return final, report


def export_glb(path, name):
    """Write the scene as a .glb. The model is turned round (front from +Y to -Y) for the
    file only, and the glTF scene is named after the model, so Studio names it right."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    scene = bpy.context.scene
    old_name = scene.name
    scene.name = name
    turn = Matrix.Rotation(math.pi, 4, "Z")
    meshes = {o.data for o in scene.objects if o.type == "MESH"}
    for mesh in meshes:  # objects sit at the origin, so turning the mesh turns the model
        mesh.transform(turn)
    try:
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format="GLB",
            use_selection=False,
            export_apply=True,
            export_yup=True,
            export_texcoords=False,
            export_normals=True,
            export_materials="EXPORT",
            export_extras=False,
            export_cameras=False,
            export_lights=False,
        )
    finally:
        for mesh in meshes:
            mesh.transform(turn.inverted())
        scene.name = old_name


def bounds(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for obj in objs:
        for v in obj.data.vertices:
            co = obj.matrix_world @ v.co
            lo = Vector(map(min, lo, co))
            hi = Vector(map(max, hi, co))
    return lo, hi
