import json
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view

BLEND_PATH = r"D:\Cablefield\assets\models\source\classroom_prototype.blend"
PREVIEW_DIR = r"D:\Cablefield\assets\previews"
PROPS_DIR = os.path.join(PREVIEW_DIR, "props")
FP_BASE_PATH = os.path.join(PREVIEW_DIR, "blender_fp_base.png")
PINS_JSON_PATH = os.path.join(PREVIEW_DIR, "topdown_pins.json")

os.makedirs(PROPS_DIR, exist_ok=True)


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def configure_cycles(res_x, res_y, samples=64):
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    prefs = bpy.context.preferences.addons['cycles'].preferences
    device_used = 'CPU'
    for dtype in ('OPTIX', 'CUDA'):
        try:
            prefs.compute_device_type = dtype
            prefs.get_devices()
            non_cpu = [d for d in prefs.devices if d.type == dtype]
            if non_cpu:
                for d in prefs.devices:
                    d.use = (d.type == dtype)
                device_used = dtype
                break
        except Exception:
            pass
    scene.cycles.device = 'GPU' if device_used != 'CPU' else 'CPU'
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.max_bounces = 8
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    try:
        scene.view_settings.view_transform = 'AgX'
        try:
            scene.view_settings.look = 'AgX - Medium High Contrast'
        except Exception:
            pass
    except Exception:
        scene.view_settings.view_transform = 'Filmic'
    scene.view_settings.exposure = 0.0
    print(f"[Cycles] {res_x}x{res_y} samples={samples} device={device_used}")


def aim_at(obj, target):
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()


def export_topdown_pins():
    scene = bpy.context.scene
    cam = bpy.data.objects.get("Cam_Topdown")
    if cam is None:
        raise RuntimeError("Cam_Topdown not found in blend file!")
    scene.camera = cam
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 800

    landmarks = {
        "breaker_box": (4.13, 2.20, 1.45),
        "wifi_router": (4.08, -0.80, 2.55),
        "hero_strip": (0.29, -3.06, 0.77),
        "mini_itx": (2.45, -1.36, 0.92),
        "teacher_boss": (1.15, 1.35, 1.45),
        "floor_strip_2": (1.25, -0.65, 0.03),
    }

    pins = {}
    for key, pos in landmarks.items():
        co = world_to_camera_view(scene, cam, Vector(pos))
        x_px = round(float(co.x * 1280.0), 1)
        y_px = round(float((1.0 - co.y) * 800.0), 1)
        pins[key] = {"x_px": x_px, "y_px": y_px, "world": list(pos), "ndc_z": round(float(co.z), 3)}
        print(f"[Pin] {key}: ({x_px}, {y_px})")

    with open(PINS_JSON_PATH, "w", encoding="utf-8") as f:
        json.dump(pins, f, indent=2)
    print(f"[Pins] Saved {PINS_JSON_PATH}")


def render_first_person_hud_base():
    bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
    scene = bpy.context.scene
    configure_cycles(1280, 800, samples=64)

    # Export topdown pins first while Cam_Topdown is untouched
    export_topdown_pins()

    # Temporarily hide Hero Chair so seated FP camera is never clipped
    for obj in scene.objects:
        if any(obj.name.startswith(p) for p in ("Hero_Seat", "Hero_Backrest", "Hero_CLeg", "Hero_BackPost")):
            obj.hide_render = True

    cdata = bpy.data.cameras.new("Cam_FirstPersonHUD_Data")
    cdata.lens = 21.0
    cdata.clip_start = 0.05
    cdata.clip_end = 100.0
    cam_fp = bpy.data.objects.new("Cam_FirstPersonHUD", cdata)
    scene.collection.objects.link(cam_fp)
    cam_fp.location = (-0.06, -3.72, 1.32)
    aim_at(cam_fp, (0.28, 0.15, 0.84))

    scene.camera = cam_fp
    scene.render.filepath = FP_BASE_PATH
    bpy.ops.render.render(write_still=True)
    print(f"[Render] Saved {FP_BASE_PATH}")


def world_bbox(objs):
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for obj in objs:
        if obj.type != 'MESH':
            continue
        mw = obj.matrix_world
        for corner in obj.bound_box:
            wc = mw @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
    return mins, maxs


def setup_studio_env(center, size, floor_z):
    scene = bpy.context.scene
    # Dark slate #0E1820 world shader
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputWorld')
    bg = nt.nodes.new('ShaderNodeBackground')
    bg.inputs['Color'].default_value = (
        srgb_to_linear(0.055),
        srgb_to_linear(0.094),
        srgb_to_linear(0.125),
        1.0,
    )
    bg.inputs['Strength'].default_value = 0.85
    nt.links.new(bg.outputs['Background'], out.inputs['Surface'])

    # Hide all existing lights
    for o in scene.objects:
        if o.type == 'LIGHT':
            o.hide_render = True

    # Matte dark studio floor slightly below lowest Z
    floor_size = max(size.x, size.y, size.z, 0.5) * 14.0
    mesh = bpy.data.meshes.new("StudioFloor_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=floor_size * 0.5)
    bm.to_mesh(mesh)
    bm.free()
    floor = bpy.data.objects.new("StudioFloor", mesh)
    floor.location = (center.x, center.y, floor_z)
    scene.collection.objects.link(floor)

    mat_f = bpy.data.materials.new("StudioFloorMat")
    bsdf = next(n for n in mat_f.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = (
        srgb_to_linear(0.045),
        srgb_to_linear(0.075),
        srgb_to_linear(0.102),
        1.0,
    )
    bsdf.inputs['Roughness'].default_value = 0.72
    floor.data.materials.append(mat_f)

    radius = max(size.length, 0.25)

    def add_area(name, loc, energy, color, s_area):
        ld = bpy.data.lights.new(name, type='AREA')
        ld.energy = energy
        ld.color = color
        ld.size = s_area
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        aim_at(lo, center)
        scene.collection.objects.link(lo)
        return lo

    # Scale area light energy cleanly with distance^2
    base_e = max(12.0, (radius ** 2) * 95.0)
    add_area("StudioKey", center + Vector((-1.4 * radius, -1.6 * radius, 1.45 * radius)), base_e * 1.4, (1.0, 0.94, 0.85), radius * 1.1)
    add_area("StudioFill", center + Vector((1.8 * radius, -1.2 * radius, 0.85 * radius)), base_e * 0.55, (0.80, 0.90, 1.0), radius * 1.4)
    add_area("StudioRim", center + Vector((0.8 * radius, 1.7 * radius, 1.35 * radius)), base_e * 0.95, (0.35, 0.88, 1.0), radius * 0.9)


def render_prop_portrait(filename, match_fn, view_dir, lens=45.0, margin=1.30, custom_floor_z=None, pre_hook=None):
    bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
    scene = bpy.context.scene
    configure_cycles(600, 420, samples=48)

    if pre_hook is not None:
        pre_hook(scene)
        bpy.context.view_layer.update()

    prop_objs = []
    for obj in scene.objects:
        if obj.type == 'MESH' and match_fn(obj):
            obj.hide_render = False
            prop_objs.append(obj)
        else:
            obj.hide_render = True

    if not prop_objs:
        raise RuntimeError(f"No objects matched for {filename}")

    mins, maxs = world_bbox(prop_objs)
    center = (mins + maxs) * 0.5
    size = maxs - mins
    floor_z = custom_floor_z if custom_floor_z is not None else (mins.z - 0.002)

    setup_studio_env(center, size, floor_z)

    # Frame camera nicely around bounding sphere
    vdir = Vector(view_dir).normalized()
    cdata = bpy.data.cameras.new(f"Cam_{filename}_Data")
    cdata.lens = lens
    cdata.clip_start = 0.01
    cdata.clip_end = 100.0
    cam = bpy.data.objects.new(f"Cam_{filename}", cdata)
    scene.collection.objects.link(cam)

    # Compute distance from projected extents along camera right/up
    aspect = 600.0 / 420.0
    fov_h = 2.0 * math.atan(cdata.sensor_width / (2.0 * lens))
    fov_v = 2.0 * math.atan((cdata.sensor_width / aspect) / (2.0 * lens))

    rot_q = (-vdir).to_track_quat('-Z', 'Y')
    right = rot_q @ Vector((1, 0, 0))
    up = rot_q @ Vector((0, 1, 0))
    fwd = rot_q @ Vector((0, 0, 1))  # points toward camera

    max_dx, max_dy, max_dz = 0.01, 0.01, 0.01
    for cx in (mins.x, maxs.x):
        for cy in (mins.y, maxs.y):
            for cz in (mins.z, maxs.z):
                d = Vector((cx, cy, cz)) - center
                max_dx = max(max_dx, abs(d.dot(right)))
                max_dy = max(max_dy, abs(d.dot(up)))
                max_dz = max(max_dz, abs(d.dot(fwd)))

    dist_h = (max_dx * margin) / math.tan(fov_h * 0.5)
    dist_v = (max_dy * margin) / math.tan(fov_v * 0.5)
    dist = max(dist_h, dist_v) + max_dz * 0.65

    cam.location = center + vdir * dist
    aim_at(cam, center)
    scene.camera = cam

    out_path = os.path.join(PROPS_DIR, filename)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print(f"[Prop] Saved {out_path} ({len(prop_objs)} meshes, dist={dist:.2f}m)")


def mini_itx_hook(scene):
    # Place HeroPowerBank cleanly beside the Mini-ITX keyboard for the prop portrait
    target_shift = Vector((2.62 - (-0.31), -1.58 - (-3.14), 0.75 - 0.75))
    for obj in scene.objects:
        if obj.name.startswith("HeroPowerBank"):
            obj.location = obj.location + target_shift
            obj.rotation_euler = (0.0, 0.0, 0.12)


# 1. FP Base + Topdown Pins
render_first_person_hud_base()

# 2. 6 Studio Prop Portraits
render_prop_portrait(
    "prop_desk_laptop.png",
    lambda o: (
        o.name.startswith("Hero_")
        or o.name.startswith("HeroLaptop")
        or o.name.startswith("HeroPowerBank")
        or o.name.startswith("HeroPhone")
        or o.name.startswith("HeroNotebook")
        or o.name.startswith("HeroPen")
        or o.name == "HeroCable_BankToPhone"
    ),
    view_dir=(-0.72, -1.05, 0.52),
    lens=42.0,
    margin=1.24,
)

render_prop_portrait(
    "prop_power_strip.png",
    lambda o: (
        o.name.startswith("HeroPowerStrip")
        or o.name.startswith("HeroPowerBrick")
        or o.name in ("HeroCable_StripToBrick", "HeroCable_BrickToLaptop")
    ),
    view_dir=(-0.78, -0.92, 0.68),
    lens=50.0,
    margin=1.32,
    custom_floor_z=0.748,
)

render_prop_portrait(
    "prop_breaker_box.png",
    lambda o: (
        o.name.startswith("Breaker")
        or o.name.startswith("Conduit")
        or o.name.startswith("Outlet_RightMain")
    ),
    view_dir=(-1.05, -0.58, 0.24),
    lens=45.0,
    margin=1.28,
)

render_prop_portrait(
    "prop_wifi_router.png",
    lambda o: o.name.startswith("WiFiRouter") or o.name.startswith("WiFiRing"),
    view_dir=(-1.10, -0.68, 0.26),
    lens=45.0,
    margin=1.26,
    custom_floor_z=1.70,
)

render_prop_portrait(
    "prop_mini_itx_pc.png",
    lambda o: o.name.startswith("MiniITX") or o.name.startswith("HeroPowerBank"),
    view_dir=(-0.58, -1.05, 0.44),
    lens=45.0,
    margin=1.26,
    custom_floor_z=0.748,
    pre_hook=mini_itx_hook,
)

render_prop_portrait(
    "prop_teacher_boss.png",
    lambda o: o.name.startswith("Teacher_"),
    view_dir=(-0.92, -0.78, 0.42),
    lens=42.0,
    margin=1.24,
    custom_floor_z=0.0,
)

print("[Done] All Option 1 Blender renders and pins exported!")
