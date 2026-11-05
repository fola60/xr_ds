"""Builds the server, CPU and RAM stick models and exports them as .glb for Godot.

Run from the project root:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P art_source/build_models.py

Outputs:
    devices/models/server.glb   parts/models/cpu.glb   parts/models/ram_stick.glb
    art_source/models.blend     art_source/renders/*.png (preview renders)

Units are metres, origin at the bottom centre, front facing -Y in Blender (+Z in Godot).
Objects that the game switches on and off are named for it: RamStick1-4, Heatsink1GHz,
Heatsink2GHz, CoreLight1-2, QueueLed1-32 (row by row from the bottom, one row per GB),
StatusLed and Stripe.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


# --- Materials -------------------------------------------------------------------------------

def material(name, color, metallic=0.0, roughness=0.5):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1.0) # Used by preview renders.
    if hasattr(m, "use_nodes"):
        m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return m


# --- Building blocks -------------------------------------------------------------------------

def _object(name, mesh, loc, mat, parent, coll):
    ob = bpy.data.objects.new(name, mesh)
    ob.location = loc
    mesh.materials.append(mat)
    coll.objects.link(ob)
    ob.parent = parent
    return ob


def box(name, size, loc, mat, parent, coll, bevel=0.0):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bm.to_mesh(me)
    bm.free()
    ob = _object(name, me, loc, mat, parent, coll)
    if bevel:
        mod = ob.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return ob


def cylinder(name, radius, depth, loc, mat, parent, coll, rotation=(0, 0, 0), segments=16):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=depth)
    bm.to_mesh(me)
    bm.free()
    ob = _object(name, me, loc, mat, parent, coll)
    ob.rotation_euler = rotation
    return ob


def group(name, loc, parent, coll):
    ob = bpy.data.objects.new(name, None)
    ob.location = loc
    coll.objects.link(ob)
    ob.parent = parent
    return ob


# --- Shared components (used in the server and as standalone part models) ---------------------

def ram_stick(name, loc, parent, coll, M):
    """A DIMM standing up: 28 cm long, 8 cm tall, with chips on both sides and gold contacts."""
    g = group(name, loc, parent, coll)
    box(f"{name}_PCB", (0.008, 0.28, 0.068), (0, 0, 0.046), M["board"], g, coll)
    box(f"{name}_Contacts", (0.0085, 0.26, 0.012), (0, 0, 0.012), M["gold"], g, coll)
    # Red heat spreaders on both sides make the sticks easy to spot and count.
    for side in (-1, 1):
        box(f"{name}_Spreader{'L' if side < 0 else 'R'}", (0.004, 0.27, 0.056), (side * 0.006, 0, 0.05), M["spreader"], g, coll)
    box(f"{name}_SpreaderTop", (0.016, 0.27, 0.006), (0, 0, 0.081), M["spreader"], g, coll)
    return g


def cpu(name, loc, parent, coll, M):
    """A CPU on its socket, with both heatsinks (the game shows one) and two core lights."""
    g = group(name, loc, parent, coll)
    box(f"{name}_Socket", (0.18, 0.18, 0.008), (0, 0, 0.004), M["board"], g, coll)
    box(f"{name}_Package", (0.12, 0.12, 0.012), (0, 0.01, 0.014), M["chip"], g, coll)

    # 1 GHz: a low aluminium heatsink.
    h1 = group("Heatsink1GHz", (0, 0.01, 0.02), g, coll)
    box("Heatsink1GHz_Base", (0.1, 0.1, 0.012), (0, 0, 0.006), M["aluminium"], h1, coll)
    for i in range(5):
        box(f"Heatsink1GHz_Fin{i}", (0.1, 0.006, 0.026), (0, -0.04 + i * 0.02, 0.025), M["aluminium"], h1, coll)

    # 2 GHz: a tall copper heatsink with gold fins.
    h2 = group("Heatsink2GHz", (0, 0.01, 0.02), g, coll)
    box("Heatsink2GHz_Base", (0.13, 0.13, 0.018), (0, 0, 0.009), M["copper"], h2, coll)
    for i in range(9):
        box(f"Heatsink2GHz_Fin{i}", (0.13, 0.006, 0.09), (0, -0.06 + i * 0.015, 0.063), M["gold"], h2, coll)

    # One light per core, in front of the package.
    for i, x in enumerate((-0.025, 0.025)):
        box(f"CoreLight{i + 1}", (0.03, 0.02, 0.008), (x, -0.07, 0.012), M["led_off"], g, coll)
    return g


# --- Models ----------------------------------------------------------------------------------

def build_server(coll, M):
    root = group("Server", (0, 0, 0), None, coll)
    # Chassis: open top so the parts inside are visible from above.
    box("Base", (0.8, 0.8, 0.03), (0, 0, 0.015), M["dark_metal"], root, coll, bevel=0.006)
    box("WallLeft", (0.03, 0.78, 0.3), (-0.385, 0.01, 0.18), M["metal"], root, coll, bevel=0.004)
    box("WallRight", (0.03, 0.78, 0.3), (0.385, 0.01, 0.18), M["metal"], root, coll, bevel=0.004)
    box("WallBack", (0.8, 0.03, 0.3), (0, 0.385, 0.18), M["metal"], root, coll, bevel=0.004)
    box("FrontPanel", (0.8, 0.04, 0.4), (0, -0.38, 0.2), M["dark_metal"], root, coll, bevel=0.006)
    box("Board", (0.72, 0.7, 0.01), (0, 0.02, 0.035), M["board"], root, coll)

    # Power supply on the left, with a grille.
    psu = box("PSU", (0.24, 0.3, 0.14), (-0.24, 0.18, 0.11), M["metal"], root, coll, bevel=0.004)
    for i in range(6):
        box(f"PSU_Grille{i}", (0.2, 0.012, 0.004), (-0.24, 0.07 + i * 0.044, 0.182), M["dark_metal"], root, coll)

    cpu("Cpu", (0, 0.06, 0.04), root, coll, M)

    # Four RAM slots; the game shows one stick per GB.
    for i, x in enumerate((0.17, 0.22, 0.27, 0.32)):
        box(f"RamSlot{i + 1}", (0.016, 0.3, 0.02), (x, 0.05, 0.05), M["chip"], root, coll)
        ram_stick(f"RamStick{i + 1}", (x, 0.05, 0.054), root, coll, M)

    # Front: queue lights in 4 rows of 8 (one row per GB of RAM), status light, colour stripe, handles.
    n = 1
    for row, z in enumerate((0.09, 0.15, 0.21, 0.27)):
        for col in range(8):
            box(f"QueueLed{n}", (0.045, 0.012, 0.035), (-0.32 + col * 0.06, -0.403, z), M["led_off"], root, coll)
            n += 1
    cylinder("StatusLed", 0.022, 0.012, (0.3, -0.403, 0.3), M["led_off"], root, coll, rotation=(math.pi / 2, 0, 0))
    box("Stripe", (0.76, 0.006, 0.02), (0, -0.402, 0.375), M["stripe"], root, coll)
    for x in (-0.37, 0.37):
        box(f"Handle{'L' if x < 0 else 'R'}", (0.035, 0.03, 0.14), (x, -0.415, 0.2), M["aluminium"], root, coll, bevel=0.005)
    return root


# --- Export and preview ----------------------------------------------------------------------

def export(root, path):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in [root, *root.children_recursive]:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = root
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True, export_yup=True)
    print("exported", path)


def set_hidden(root, name, hidden):
    for ob in root.children_recursive:
        if ob.name == name:
            for o in [ob, *ob.children_recursive]:
                o.hide_render = hidden


def render(path, cam_loc, target, lens=50):
    scene = bpy.context.scene
    cam = scene.camera
    cam.location = cam_loc
    cam.data.lens = lens
    direction = Vector(target) - Vector(cam_loc)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def materials():
    return {
        "metal": material("Metal", (0.42, 0.44, 0.47), 0.6, 0.4),
        "dark_metal": material("DarkMetal", (0.12, 0.13, 0.15), 0.5, 0.5),
        "aluminium": material("Aluminium", (0.75, 0.77, 0.8), 0.8, 0.3),
        "copper": material("Copper", (0.8, 0.45, 0.25), 0.9, 0.3),
        "gold": material("Gold", (0.95, 0.75, 0.25), 0.9, 0.25),
        "board": material("Board", (0.08, 0.38, 0.18), 0.0, 0.6),
        "chip": material("Chip", (0.05, 0.05, 0.06), 0.1, 0.5),
        "spreader": material("Spreader", (0.75, 0.12, 0.12), 0.5, 0.35),
        "led_off": material("LedOff", (0.1, 0.1, 0.1), 0.0, 0.4),
        "stripe": material("Stripe", (0.3, 0.7, 1.0), 0.0, 0.4),
    }


def setup_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.render.resolution_x, scene.render.resolution_y = 1100, 800
    scene.world = bpy.data.worlds.new("World")
    scene.world.color = (0.35, 0.37, 0.4)
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(cam)
    scene.camera = cam


def build_model(name, build, glb_path, renders):
    """Builds one model in a fresh session, exports it, saves its .blend, then renders previews.
    renders: list of (filename, camera location, target, lens, objects to hide)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    coll = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(coll)
    root = build(coll, materials())
    export(root, os.path.join(ROOT, glb_path))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, f"art_source/{name.lower()}.blend"))
    setup_render()
    for filename, cam_loc, target, lens, hidden in renders:
        for ob in root.children_recursive:
            ob.hide_render = False
        for h in hidden:
            set_hidden(root, h, True)
        render(os.path.join(ROOT, "art_source/renders", filename), cam_loc, target, lens)


def main():
    build_model("Server", build_server, "devices/models/server.glb", [
        ("server_front.png", (1.1, -1.6, 1.1), (0, 0, 0.18), 50, ["Heatsink1GHz"]),
        ("server_top.png", (0.0, -0.35, 1.6), (0, 0.02, 0.05), 40, ["Heatsink1GHz"]),
        ("server_standing_view.png", (0.25, -1.1, 1.6), (0, 0.05, 0.1), 35, ["Heatsink1GHz", "RamStick3", "RamStick4"]),
    ])
    build_model("CPU", lambda coll, M: cpu("CPU", (0, 0, 0), None, coll, M), "parts/models/cpu.glb", [
        ("cpu_1ghz.png", (0.3, -0.45, 0.35), (0, 0, 0.03), 50, ["Heatsink2GHz"]),
        ("cpu_2ghz.png", (0.3, -0.45, 0.35), (0, 0, 0.05), 50, ["Heatsink1GHz"]),
    ])
    build_model("RAM", lambda coll, M: ram_stick("RamStick", (0, 0, 0), None, coll, M), "parts/models/ram_stick.glb", [
        ("ram_stick.png", (0.35, -0.4, 0.25), (0, 0, 0.04), 50, []),
    ])


main()
