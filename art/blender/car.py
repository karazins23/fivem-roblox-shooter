"""
Procedural 4-door cars, built to line up with the game's car (src/server/CarBuilder.luau).

Hard points (Blender units = studs, front = +Y, ground = z 0):
  * bounding box exactly 8.0 wide (mirror to mirror) x 16.5 long, so the game's
    automatic fit scales it by 1.0 and the parts land where the game expects them
  * wheels: centre x +-3.35, y +-5, z 1.3, radius 1.3, width 1.0 (the game spins them)
  * door hinges: front doors at y 3.4, rear doors at y -0.8, on the outside of the body
  * seats: front y 0.6, rear y -3.4, x +-1.6, cushion top at z 3.4 (the game's seats)
Side windows are left open (rolled down) so passengers can be seen and can shoot out.
"""

import math

from mathutils import Vector

import lib


def build(style="suv"):
    if style == "suv":
        p = dict(
            roof=6.9,
            hood=3.75,
            belt=4.3,
            ws_base=(3.2, 4.25),
            ws_top=(1.0, 6.75),
            roof_end=-7.4,
            # profile from the nose round the top to the tail
            profile=[
                (8.05, 1.0),
                (8.15, 2.3),
                (8.0, 3.3),
                (7.4, 3.75),
                (3.2, 4.25),
                (1.0, 6.75),
                (0.6, 6.9),
                (-7.4, 6.85),
                (-7.9, 6.55),
                (-8.1, 4.4),
                (-8.15, 1.0),
                (-7.7, 0.85),
                (7.7, 0.85),
            ],
            cabin=[
                (2.9, 1.6),
                (2.9, 4.05),
                (0.85, 6.6),
                (-7.35, 6.6),
                (-7.8, 4.4),
                (-7.8, 1.6),
            ],
            quarter=[(-4.65, 4.45), (-4.65, 6.25), (-7.1, 6.25), (-7.5, 4.45)],
            rear_glass=dict(center=(-8.0, 5.5), size=(5.0, 1.2, 1.7), tilt=-5.4),
            taper=0.16,
        )
    else:  # sedan: lower roof and a separate boot (parked cars only, heads would clip the roof)
        p = dict(
            roof=5.9,
            hood=3.3,
            belt=3.9,
            ws_base=(3.4, 3.8),
            ws_top=(0.8, 5.75),
            roof_end=-4.2,
            profile=[
                (8.05, 1.0),
                (8.15, 2.1),
                (8.0, 2.85),
                (7.5, 3.3),
                (3.4, 3.8),
                (0.8, 5.75),
                (0.3, 5.9),
                (-3.9, 5.85),
                (-4.6, 5.6),
                (-6.6, 4.1),
                (-8.0, 3.95),
                (-8.15, 1.0),
                (-7.7, 0.75),
                (7.7, 0.75),
            ],
            cabin=[
                (3.1, 1.5),
                (3.1, 3.6),
                (0.7, 5.62),
                (-4.0, 5.62),
                (-6.3, 3.9),
                (-6.3, 1.5),
            ],
            quarter=[(-4.65, 4.05), (-4.65, 5.3), (-4.9, 5.3), (-5.9, 4.05)],
            rear_glass=dict(center=(-5.45, 4.85), size=(5.0, 1.1, 1.9), tilt=-56),
            taper=0.16,
        )

    belt = p["belt"]
    roof = p["roof"]
    width = 3.7  # half width of the body
    rise = roof - belt

    def taper(v, base=width):
        """Narrow the glasshouse towards the roof and round the corners of the nose and tail."""
        if v.z > belt:
            t = min((v.z - belt) / rise, 1.0)
            v.x *= 1 - p["taper"] * t
        if 1.0 < v.z <= belt:  # gentle curve in the body sides
            t = (v.z - (belt + 1.0) / 2) / ((belt - 1.0) / 2)
            v.x *= 1 - 0.035 * t * t
        if v.z > p["hood"] - 0.3 and v.y > p["ws_base"][0] - 0.2 and abs(v.x) < width:  # crowned bonnet
            v.z += 0.12 * (1 - (v.x / width) ** 2)
        ay = abs(v.y)
        if ay > 7.0:
            v.x *= 1 - 0.07 * ((ay - 7.0) / 1.25) ** 2
        return v

    def clear_of_corners(value, axis):
        # a cut right next to a corner of the profile leaves slivers that break the bevel
        return all(abs(pt[axis] - value) > 0.25 for pt in p["profile"])

    def cut_loops(obj):
        for z in (1.6, 2.2, 2.8, 3.4, belt - 0.3, belt + 0.05, belt + rise * 0.33, belt + rise * 0.66, roof - 0.1):
            if clear_of_corners(z, 1):
                lib.bisect(obj, (0, 0, z), (0, 0, 1))
        for y in (-7.85, -7.5, -7.0, -5.0, -2.0, 0.0, 2.0, 4.0, 5.0, 6.0, 7.0, 7.5, 7.85):
            if clear_of_corners(y, 0):
                lib.bisect(obj, (0, y, 0), (0, 1, 0))

    # ---- body shell ----------------------------------------------------------------------
    shell = lib.prism("Body", "Paint", p["profile"], -width, width)
    cut_loops(shell)
    lib.deform(shell, taper)
    lib.bevel(shell, 0.38, segments=4, angle=25)

    cabin = lib.prism("cut", "Trim", p["cabin"], -width + 0.3, width - 0.3)
    cut_loops(cabin)
    lib.deform(cabin, taper)
    lib.boolean(shell, cabin)

    # wheel wells (only through the sides, not across the cabin)
    for y in (5.0, -5.0):
        for sx in (-1, 1):
            well = lib.cylinder("cut", "Trim", 1.62, 1.6, (sx * 3.5, y, 1.3), (0, 90, 0), verts=40)
            lib.boolean(shell, well)

    # side windows (one cutter goes through both sides)
    ws0, ws1 = Vector(p["ws_base"]), Vector(p["ws_top"])
    top = roof - 0.6
    def ws_y(z, back=0.45):  # windscreen line moved back to make the A pillar
        t = (z - ws0.y) / (ws1.y - ws0.y)
        return ws0.x + (ws1.x - ws0.x) * t - back

    front_win = [(ws_y(belt + 0.15), belt + 0.15), (ws_y(top), top), (-0.55, top), (-0.55, belt + 0.15)]
    rear_win = [(-1.05, belt + 0.15), (-1.05, top), (-4.15, top), (-4.15, belt + 0.15)]
    for outline in (front_win, rear_win, p["quarter"]):
        lib.boolean(shell, lib.prism("cut", "Trim", outline, -6, 6))

    # windscreen and rear window openings
    d = ws1 - ws0
    ws_len = d.length
    ws_angle = math.degrees(math.atan2(d.y, d.x))  # angle of the screen in the (y, z) plane
    ws_center = (ws0 + ws1) / 2
    ws_rot = (ws_angle, 0, 0)
    lib.boolean(
        shell,
        lib.box("cut", "Trim", (5.0, ws_len - 0.7, 1.2), (0, ws_center.x, ws_center.y), ws_rot),
    )
    rg = p["rear_glass"]
    lib.boolean(
        shell,
        lib.box("cut", "Trim", rg["size"], (0, rg["center"][0], rg["center"][1]), (rg["tilt"], 0, 0)),
    )

    # ---- doors: cut out of the shell ---------------------------------------------------
    door_top = roof - 0.42
    door_bottom = 1.25
    doors = {
        "F": [(3.4, door_bottom), (3.4, ws0.y), (ws_y(door_top, 0.15), door_top), (-0.78, door_top), (-0.78, door_bottom)],
        "R": [
            (-0.82, door_bottom),
            (-0.82, door_top),
            (-4.45, door_top),
            (-4.45, 3.15),
            (-3.35, 2.6),
            (-3.3, door_bottom),
        ],
    }
    for key, outline in doors.items():
        for sx, side in ((-1, "L"), (1, "R")):
            name = "Door" + key + side
            x0, x1 = sorted((sx * 1.5, sx * 5))
            door = lib.copy_object(shell, piece=name)
            inner = lib.offset_polygon(outline, 0.045)
            lib.boolean(door, lib.prism("cut", "Trim", inner, x0, x1), "INTERSECT")
            lib.boolean(shell, lib.prism("cut", "Trim", outline, x0, x1))
            door["piece"] = name

            # handle, belt strip and B-pillar blackout
            handle_y = -0.35 if key == "F" else -3.75
            lib.box(name, "Chrome", (0.1, 0.55, 0.16), (sx * 3.72, handle_y, belt - 0.3), bevel=0.04)
            win = front_win if key == "F" else rear_win
            y_a, y_b = win[0][0], win[3][0] if key == "F" else win[2][0]
            strip = lib.box(name, "Chrome", (0.06, abs(y_a - y_b) + 0.2, 0.07), (sx * 3.68, (y_a + y_b) / 2, belt + 0.1))
            lib.deform(strip, taper)
            pillar_y = -0.66 if key == "F" else -0.94
            pillar = lib.box(name, "Trim", (0.06, 0.24, top - belt - 0.15), (sx * 3.66, pillar_y, (belt + 0.15 + top) / 2))
            lib.deform(pillar, taper)
            if key == "F":
                # door mirror; its tip sets the 8.0 total width
                lib.box(name, "Paint", (0.5, 0.32, 0.42), (sx * 3.75, ws_y(belt + 0.3) - 0.25, belt + 0.38), bevel=0.12)
                lib.box(name, "Chrome", (0.4, 0.03, 0.3), (sx * 3.77, ws_y(belt + 0.3) - 0.42, belt + 0.38))
                lib.box(name, "Indicator", (0.06, 0.2, 0.05), (sx * 3.98, ws_y(belt + 0.3) - 0.2, belt + 0.38))
                lib.box(name, "Trim", (0.3, 0.2, 0.12), (sx * 3.55, ws_y(belt + 0.3) - 0.25, belt + 0.22))
            # inner door card so the open door doesn't look hollow
            card = lib.prism(name, "Interior", lib.offset_polygon(outline, 0.25), sx * 3.32, sx * 3.42)
            lib.boolean(card, lib.prism("cut", "Trim", win, -6, 6))
            lib.deform(card, taper)

    # ---- glass --------------------------------------------------------------------------
    normal = Vector((-d.y, d.x)).normalized()
    if normal.y < 0:
        normal = -normal
    gc = ws_center - normal * 0.18
    lib.box("Body", "Glass", (5.2, ws_len - 0.4, 0.05), (0, gc.x, gc.y), ws_rot)
    lib.box(
        "Body",
        "Glass",
        (rg["size"][0] + 0.3, 0.05, rg["size"][2] + 0.3),
        (0, rg["center"][0] + 0.12, rg["center"][1]),
        (rg["tilt"], 0, 0),
    )
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 3.5, sx * 3.56))
        glass = lib.prism("Body", "Glass", lib.offset_polygon(p["quarter"], -0.1), x0, x1)
        lib.deform(glass, taper)

    # ---- front and rear ----------------------------------------------------------------
    lib.box("Body", "Trim", (6.7, 0.42, 1.0), (0, 8.0, 1.35), bevel=0.15)  # front bumper cladding
    lib.box("Body", "Trim", (6.7, 0.42, 1.0), (0, -8.0, 1.35), bevel=0.15)  # rear bumper cladding
    lib.box("Body", "Plate", (1.7, 0.06, 0.45), (0, 8.22, 1.45), bevel=0.02)
    lib.box("Body", "Plate", (1.7, 0.06, 0.45), (0, -8.22, 1.45), bevel=0.02)
    lamp_z = p["hood"] - 0.62
    grille_top = lamp_z - 0.25
    # black band across the nose that holds the lights and the grille
    band = lib.box("Body", "Trim", (6.4, 0.12, 0.55), (0, 8.06, lamp_z), bevel=0.05)
    lib.deform(band, taper)
    lib.box("Body", "Trim", (3.2, 0.12, grille_top - 2.0), (0, 8.13, (grille_top + 2.0) / 2), bevel=0.05)
    for i in range(4):
        z = 2.15 + i * (grille_top - 2.2) / 3.5
        lib.box("Body", "Chrome", (3.1, 0.05, 0.05), (0, 8.2, z))
    for sx in (-1, 1):
        # headlights: a black housing with a chrome projector, its lens and an LED strip
        lib.box("Body", "Trim", (1.45, 0.1, 0.36), (sx * 2.45, 8.08, lamp_z + 0.04), bevel=0.05)
        lib.cylinder("Body", "Chrome", 0.14, 0.08, (sx * 2.12, 8.13, lamp_z + 0.03), (90, 0, 0), verts=16)
        lib.cylinder("Body", "Light", 0.095, 0.05, (sx * 2.12, 8.17, lamp_z + 0.03), (90, 0, 0), verts=16)
        lib.box("Body", "Light", (0.66, 0.05, 0.07), (sx * 2.72, 8.14, lamp_z + 0.16))
        lib.box("Body", "Light", (0.07, 0.05, 0.24), (sx * 3.06, 8.14, lamp_z + 0.06))
        lib.box("Body", "Indicator", (0.4, 0.12, 0.12), (sx * 2.95, 8.06, lamp_z - 0.28), bevel=0.03)
        # round fog lamps in the bumper with chrome rings
        lib.cylinder("Body", "Chrome", 0.2, 0.06, (sx * 2.45, 8.2, 1.62), (90, 0, 0), verts=16)
        lib.cylinder("Body", "Light", 0.15, 0.06, (sx * 2.45, 8.23, 1.62), (90, 0, 0), verts=16)
        # tail lights wrap the rear corners, with an amber indicator and a white reversing light
        tail_z = belt - 0.25 if style == "suv" else 3.6
        tail_y = -8.09 if style == "suv" else -8.04
        lib.box("Body", "TailLight", (1.6, 0.14, 0.32), (sx * 2.4, tail_y, tail_z), bevel=0.05)
        lib.box("Body", "TailLight", (0.12, 0.6, 0.32), (sx * 3.42, tail_y + 0.35, tail_z), bevel=0.04)
        lib.box("Body", "Indicator", (0.42, 0.05, 0.12), (sx * 1.95, tail_y - 0.07, tail_z - 0.06))
        lib.box("Body", "Plastic", (0.34, 0.05, 0.12), (sx * 2.85, tail_y - 0.07, tail_z - 0.06), hex_color="F4F4F0")
        lib.box("Body", "TailLight", (0.5, 0.05, 0.12), (sx * 2.9, -8.22, 1.62))  # bumper reflectors
        # twin exhaust tips
        for ex in (1.95, 2.35):
            lib.cylinder("Body", "Chrome", 0.14, 0.3, (sx * ex, -8.05, 0.95), (90, 0, 0), verts=14)
            lib.cylinder("Body", "Trim", 0.1, 0.04, (sx * ex, -8.21, 0.95), (90, 0, 0), verts=12)
    lib.box("Body", "TailLight", (1.6, 0.1, 0.08), (0, -8.12 if style == "suv" else -8.06, (belt - 0.25) if style == "suv" else 3.6))
    _details(style, p, belt, roof, lamp_z, grille_top, ws1)

    # wheel arch flares and side skirts (black plastic)
    for y in (5.0, -5.0):
        for sx in (-1, 1):
            ring = lib.arc_points(y, 1.3, 1.92, 10, 170, 24) + list(reversed(lib.arc_points(y, 1.3, 1.62, 10, 170, 24)))
            x0, x1 = sorted((sx * 3.35, sx * 3.82))
            lib.prism("Body", "Trim", ring, x0, x1)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 3.5, sx * 3.78))
        lib.prism("Body", "Trim", [(3.1, 0.85), (3.1, door_bottom), (-3.2, door_bottom), (-3.2, 0.85)], x0, x1)

    if style == "suv":
        for sx in (-1, 1):  # roof rails
            lib.box("Body", "Trim", (0.16, 7.0, 0.12), (sx * 2.55, -3.2, roof + 0.2), bevel=0.04)
            for y in (0.0, -6.4):
                lib.box("Body", "Trim", (0.18, 0.4, 0.25), (sx * 2.55, y, roof + 0.07), bevel=0.05)
        lib.box("Body", "Paint", (5.0, 0.5, 0.14), (0, -7.55, roof - 0.12), bevel=0.06)  # roof spoiler

    # ---- interior -------------------------------------------------------------------------
    cab = p["cabin"]
    lib.box("Body", "Interior", (6.6, cab[0][0] - cab[-1][0], 0.12), (0, (cab[0][0] + cab[-1][0]) / 2, 1.66))
    lib.box("Body", "Interior", (6.4, 0.9, 0.8), (0, cab[0][0] - 0.5, belt - 0.15), bevel=0.15)  # dashboard
    lib.box("Body", "Interior", (0.9, 2.6, 1.2), (0, 1.3, 2.3), bevel=0.15)  # centre console
    for sx in (-1, 1):
        for y in (0.6, -3.4):
            lib.box("Body", "Interior", (1.9, 1.9, 0.6), (sx * 1.6, y, 3.05), bevel=0.18)
            lib.box("Body", "Interior", (1.9, 0.45, 2.1), (sx * 1.6, y - 1.1, 4.25), (-10, 0, 0), bevel=0.15)
            lib.box("Body", "Interior", (1.0, 0.35, 0.6), (sx * 1.6, y - 1.3, min(5.6, roof - 0.95)), (-10, 0, 0), bevel=0.12)
    wheel_ring = [(0.5 + 0.06 * math.cos(a), 0.06 * math.sin(a)) for a in [i * math.pi / 4 for i in range(9)]]
    lib.lathe("Body", "Interior", wheel_ring, 24, (-1.6, cab[0][0] - 1.0, belt + 0.25), (65, 0, 0))
    lib.cylinder("Body", "Interior", 0.08, 1.0, (-1.6, cab[0][0] - 0.75, belt), (65, 0, 0), verts=8)
    if style == "suv":
        # tubs over the rear wheels inside the boot
        for sx in (-1, 1):
            tub = lib.cylinder("Body", "Interior", 1.85, 0.9, (sx * 3.0, -5.0, 1.3), (0, 90, 0), verts=32)
            lib.boolean(tub, lib.cylinder("cut", "Trim", 1.62, 2, (sx * 3.0, -5.0, 1.3), (0, 90, 0), verts=32))
            lib.boolean(tub, lib.box("cut", "Trim", (3, 6, 3), (sx * 3.0, -5.0, 0.15)))

    # ---- wheels ----------------------------------------------------------------------------
    tyre = [
        (0.86, -0.45),
        (1.05, -0.5),
        (1.22, -0.47),
        (1.3, -0.38),
        (1.3, -0.2),
        (1.26, -0.19),
        (1.26, -0.12),
        (1.3, -0.11),
        (1.3, 0.11),
        (1.26, 0.12),
        (1.26, 0.19),
        (1.3, 0.2),
        (1.3, 0.38),
        (1.22, 0.47),
        (1.05, 0.5),
        (0.86, 0.45),
        (0.86, -0.45),
    ]
    rim = [(0.0, 0.05), (0.72, 0.05), (0.74, 0.42), (0.8, 0.47), (0.92, 0.45), (0.86, 0.4), (0.86, -0.42), (0.0, -0.42)]
    for name, (x, y) in {"WheelFL": (-3.35, 5), "WheelFR": (3.35, 5), "WheelRL": (-3.35, -5), "WheelRR": (3.35, -5)}.items():
        rot = (0, 90, 0) if x > 0 else (0, -90, 0)
        sx = 1 if x > 0 else -1
        lib.lathe(name, "Tyre", tyre, 40, (x, y, 1.3), rot)
        lib.lathe(name, "Trim", rim, 32, (x, y, 1.3), rot)  # dark dish behind the spokes
        for i in range(6):
            a = i * 60
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            lib.box(name, "Rim", (0.12, 0.2, 0.6), (x + sx * 0.36, y + 0.47 * ca, 1.3 + 0.47 * sa), (a - 90, 0, 0), bevel=0.03)
        lib.lathe(name, "Rim", [(0.92, 0.46), (0.8, 0.47), (0.74, 0.42), (0.74, 0.3), (0.86, 0.3), (0.92, 0.46)], 32, (x, y, 1.3), rot)
        lib.cylinder(name, "Chrome", 0.22, 0.18, (x + sx * 0.36, y, 1.3), (0, 90, 0), verts=16)
        for k in range(5):  # wheel nuts round the centre cap
            a = math.radians(90 + k * 72)
            lib.cylinder(name, "Chrome", 0.045, 0.1, (x + sx * 0.4, y + 0.31 * math.cos(a), 1.3 + 0.31 * math.sin(a)), (0, 90, 0), verts=8)
        # brake disc and calliper seen through the spokes
        lib.cylinder(name, "DarkMetal", 0.62, 0.08, (x - sx * 0.05, y, 1.3), (0, 90, 0), verts=24)

    return p


def _details(style, p, belt, roof, lamp_z, grille_top, ws_top):
    """Small parts that make the car read as real from up close."""
    suv = style == "suv"
    # grille: dark verticals between the chrome bars and a made-up badge (a ring and an arrow)
    for i in range(9):
        lib.box("Body", "DarkMetal", (0.05, 0.05, grille_top - 2.15), (-1.4 + i * 0.35, 8.17, (grille_top + 2.05) / 2))
    badge_z = (grille_top + 2.0) / 2
    ring = [(0.24 + 0.05 * math.cos(a), 0.05 * math.sin(a)) for a in [i * math.pi / 4 for i in range(9)]]
    lib.lathe("Body", "Chrome", ring, 24, (0, 8.24, badge_z), (90, 0, 0))
    lib.prism("Body", "Chrome", [(-0.13, -0.08), (0.13, -0.08), (0.0, 0.14)], 8.2, 8.27, axis="Y", loc=(0, 0, badge_z))
    # number plates
    lib.text("Body", "Trim", "HOP 247", 0.26, (0, 8.26, 1.45), rot=(90, 0, 180), depth=0.02)
    lib.text("Body", "Trim", "HOP 247", 0.26, (0, -8.26, 1.45), rot=(90, 0, 0), depth=0.02)
    # model name on the tailgate (made up)
    lib.text("Body", "Chrome", "VANTA" if suv else "AVERO", 0.26, (0, -8.17 if suv else -8.07, 3.5 if suv else 3.25), rot=(90, 0, 0), depth=0.03)
    # dark diffuser under the rear bumper
    lib.box("Body", "DarkMetal", (3.4, 0.45, 0.22), (0, -8.02, 0.88), bevel=0.05)
    for x in (-1.2, -0.4, 0.4, 1.2):
        lib.box("Body", "DarkMetal", (0.06, 0.45, 0.32), (x, -8.05, 0.82))
    for sx in (-1, 1):
        # side indicator on the front wings
        lib.box("Body", "Indicator", (0.06, 0.3, 0.1), (sx * 3.72, 6.35, 2.95), bevel=0.02)
    # fuel flap outline on the right rear wing
    flap = [(0.27 + 0.025 * math.cos(a), 0.025 * math.sin(a)) for a in [i * math.pi / 4 for i in range(9)]]
    lib.lathe("Body", "Trim", flap, 20, (3.69, -6.35 if suv else -6.1, belt - 0.6), (0, 90, 0))
    # inside: rear-view mirror, centre screen, gear lever
    lib.box("Body", "Trim", (0.75, 0.08, 0.24), (0, ws_top[0] - 0.55, ws_top[1] - 0.4), bevel=0.04)
    lib.box("Body", "Chrome", (0.65, 0.02, 0.17), (0, ws_top[0] - 0.6, ws_top[1] - 0.4))
    lib.box("Body", "Trim", (0.08, 0.08, 0.3), (0, ws_top[0] - 0.45, ws_top[1] - 0.15))
    dash_back = p["cabin"][0][0] - 0.95
    lib.box("Body", "Plastic", (0.95, 0.06, 0.55), (0, dash_back - 0.02, belt + 0.02), (-12, 0, 0), hex_color="0E1822")
    lib.cylinder("Body", "Interior", 0.05, 0.4, (0, 1.75, 3.05), verts=8)
    lib.sphere("Body", "Chrome", 0.12, (0, 1.75, 3.28), subdiv=1)
    if suv:
        # roof bars across the rails, a fin aerial and a third brake light under the spoiler
        for y in (-1.6, -4.8):
            lib.box("Body", "Trim", (5.3, 0.16, 0.1), (0, y, roof + 0.31), bevel=0.03)
        lib.prism("Body", "Trim", [(-6.05, 0.0), (-5.25, 0.0), (-5.75, 0.36), (-6.05, 0.33)], -0.08, 0.08, loc=(0, 0, roof - 0.03))
        lib.box("Body", "TailLight", (1.2, 0.06, 0.06), (0, -7.83, roof - 0.22))
        lib.box("Body", "Trim", (0.05, 0.05, 1.3), (0.35, -8.0, 5.0), (0, 55, 0))  # rear wiper
    else:
        lib.box("Body", "Paint", (4.6, 0.32, 0.08), (0, -7.86, 4.0), bevel=0.03)  # lip spoiler
