import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler
import numpy as np

OUT_DIR = r"D:\Cablefield\assets\icons"
os.makedirs(OUT_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# Color & Shader Helpers (Blender 5.3.1 verified)
# ---------------------------------------------------------------------------
def srgb_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(h, a=1.0):
    h = h.lstrip('#')
    return (
        srgb_lin(int(h[0:2], 16) / 255.0),
        srgb_lin(int(h[2:4], 16) / 255.0),
        srgb_lin(int(h[4:6], 16) / 255.0),
        a,
    )


def get_bsdf(mat):
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if bsdf is None:
        bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled')
        out = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'), None)
        if out is None:
            out = nt.nodes.new('ShaderNodeOutputMaterial')
        nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    return bsdf


def set_sock(node, name, val):
    s = node.inputs.get(name)
    if s is not None:
        s.default_value = val


def make_mat(name, color=(0.5, 0.5, 0.5, 1.0), metallic=0.0, roughness=0.45,
             emission=None, emission_strength=0.0, alpha=1.0, transmission=0.0, ior=1.48):
    mat = bpy.data.materials.new(name)
    bsdf = get_bsdf(mat)
    if isinstance(color, str):
        color = hex_rgba(color)
    elif len(color) == 3:
        color = (color[0], color[1], color[2], 1.0)
    set_sock(bsdf, 'Base Color', color)
    set_sock(bsdf, 'Metallic', metallic)
    set_sock(bsdf, 'Roughness', roughness)
    set_sock(bsdf, 'IOR', ior)
    set_sock(bsdf, 'Alpha', alpha)
    set_sock(bsdf, 'Transmission Weight', transmission)
    if emission is not None and emission_strength > 0.0:
        if isinstance(emission, str):
            emission = hex_rgba(emission)
        elif len(emission) == 3:
            emission = (emission[0], emission[1], emission[2], 1.0)
        set_sock(bsdf, 'Emission Color', emission)
        set_sock(bsdf, 'Emission Strength', emission_strength)
    return mat


def make_screen_mat(name, image, emission_strength=3.6, roughness=0.08):
    mat = bpy.data.materials.new(name)
    bsdf = get_bsdf(mat)
    nt = mat.node_tree
    tex = nt.nodes.new('ShaderNodeTexImage')
    tex.image = image
    tex.interpolation = 'Closest'
    tex.extension = 'CLIP'
    set_sock(bsdf, 'Base Color', (0.01, 0.012, 0.018, 1.0))
    set_sock(bsdf, 'Roughness', roughness)
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Emission Color'])
    set_sock(bsdf, 'Emission Strength', emission_strength)
    return mat


def make_privacy_glass_mat():
    mat = bpy.data.materials.new("Mat_3MPrivacyGlass")
    bsdf = get_bsdf(mat)
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links

    tc = nodes.new('ShaderNodeTexCoord')
    wave = nodes.new('ShaderNodeTexWave')
    wave.wave_type = 'BANDS'
    wave.bands_direction = 'X'
    wave.inputs['Scale'].default_value = 90.0
    wave.inputs['Distortion'].default_value = 0.0
    links.new(tc.outputs['Object'], wave.inputs['Vector'])

    ramp = nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.04, 0.055, 0.075, 1.0)
    ramp.color_ramp.elements[1].color = (0.14, 0.19, 0.24, 1.0)
    links.new(wave.outputs['Fac'], ramp.inputs['Fac'])
    links.new(ramp.outputs['Color'], bsdf.inputs['Base Color'])

    set_sock(bsdf, 'Metallic', 0.22)
    set_sock(bsdf, 'Transmission Weight', 0.52)
    set_sock(bsdf, 'IOR', 1.52)
    set_sock(bsdf, 'Alpha', 0.88)

    rmap = nodes.new('ShaderNodeMapRange')
    rmap.inputs['To Min'].default_value = 0.06
    rmap.inputs['To Max'].default_value = 0.28
    links.new(wave.outputs['Fac'], rmap.inputs['Value'])
    links.new(rmap.outputs['Result'], bsdf.inputs['Roughness'])

    bump = nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.06
    links.new(wave.outputs['Fac'], bump.inputs['Height'])
    links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])
    return mat


# ---------------------------------------------------------------------------
# Procedural Pixel Text Generator (numpy)
# ---------------------------------------------------------------------------
FONT_5X7 = {
    'A': ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    'B': ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    'C': ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    'D': ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    'E': ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    'G': ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    'I': ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    'M': ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    'N': ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    'O': ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    'P': ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    'R': ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    'T': ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    'U': ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    'V': ["10001", "10001", "10001", "10001", "01010", "01010", "00100"],
    'W': ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    'Y': ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    '0': ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    '1': ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    '2': ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    '4': ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    '6': ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
    '8': ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    '%': ["11001", "11010", "00010", "00100", "01000", "01011", "10011"],
    ' ': ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def draw_text(img, text, x0, y0, scale, color):
    h, w, _ = img.shape
    cx = x0
    for ch in text.upper():
        g = FONT_5X7.get(ch, FONT_5X7[' '])
        for gy, row in enumerate(g):
            for gx, bit in enumerate(row):
                if bit == '1':
                    px = cx + gx * scale
                    py = y0 - gy * scale
                    for dy in range(scale):
                        for dx in range(scale):
                            xx, yy = px + dx, py - dy
                            if 0 <= xx < w and 0 <= yy < h:
                                img[yy, xx, :3] = color
        cx += 6 * scale


def draw_rect(img, x0, y0, x1, y1, color):
    h, w, _ = img.shape
    img[max(0, y0):min(h, y1), max(0, x0):min(w, x1), :3] = color


def make_anker_oled():
    W, H = 128, 128
    arr = np.zeros((H, W, 4), dtype=np.float32)
    arr[:, :, 3] = 1.0
    arr[:, :, :3] = (0.01, 0.015, 0.024)

    # Top thin cyan divider
    draw_rect(arr, 10, 114, 118, 117, (0.12, 0.85, 1.0))
    # Big 88%
    draw_text(arr, "88%", 18, 104, 4, (0.95, 0.99, 1.0))
    # Green battery bar
    draw_rect(arr, 14, 62, 114, 72, (0.08, 0.14, 0.18))
    draw_rect(arr, 16, 64, 101, 70, (0.15, 0.96, 0.48))
    # 140W OUT
    draw_text(arr, "140W", 14, 52, 2, (0.20, 0.92, 1.0))
    draw_text(arr, "OUT", 72, 52, 2, (0.65, 0.85, 0.92))
    # Port readouts
    draw_text(arr, "C1 100W", 12, 30, 1, (0.20, 0.92, 1.0))
    draw_text(arr, "C2 40W", 72, 30, 1, (0.98, 0.72, 0.18))
    draw_rect(arr, 10, 12, 118, 14, (0.12, 0.35, 0.45))

    img = bpy.data.images.new("AnkerOLED", width=W, height=H, alpha=False)
    img.pixels.foreach_set(arr.ravel())
    img.pack()
    return img


def make_tach_screen():
    W, H = 128, 56
    arr = np.zeros((H, W, 4), dtype=np.float32)
    arr[:, :, 3] = 1.0
    arr[:, :, :3] = (0.015, 0.018, 0.025)
    draw_rect(arr, 2, 2, 126, 4, (0.12, 0.88, 1.0))
    draw_text(arr, "4200", 8, 44, 4, (0.20, 0.95, 1.0))
    draw_text(arr, "RPM", 104, 24, 1, (1.0, 0.68, 0.16))
    img = bpy.data.images.new("CoolerTach", width=W, height=H, alpha=False)
    img.pixels.foreach_set(arr.ravel())
    img.pack()
    return img


def make_privacy_badge():
    W, H = 128, 48
    arr = np.zeros((H, W, 4), dtype=np.float32)
    arr[:, :, 3] = 1.0
    arr[:, :, :3] = (0.04, 0.06, 0.08)
    draw_rect(arr, 2, 2, 126, 4, (0.25, 0.85, 1.0))
    draw_rect(arr, 2, 44, 126, 46, (0.25, 0.85, 1.0))
    draw_text(arr, "60 PRIVACY", 6, 31, 2, (0.85, 0.96, 1.0))
    img = bpy.data.images.new("PrivacyBadge", width=W, height=H, alpha=False)
    img.pixels.foreach_set(arr.ravel())
    img.pack()
    return img


# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------
def add_box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, bevel=0.0, segments=2):
    sx, sy, sz = size
    mesh = bpy.data.meshes.new(name + "_M")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segments, affect='EDGES', clamp_overlap=True)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def add_cyl(name, r1, depth, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, verts=28, r2=None):
    if r2 is None:
        r2 = r1
    mesh = bpy.data.meshes.new(name + "_M")
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r1, radius2=r2, depth=depth)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    if obj.data.polygons:
        obj.data.polygons.foreach_set('use_smooth', [True] * len(obj.data.polygons))
    return obj


def add_torus(name, major_r, minor_r, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, maj_seg=48, min_seg=14):
    bpy.ops.mesh.primitive_torus_add(major_radius=major_r, minor_radius=minor_r, major_segments=maj_seg, minor_segments=min_seg, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    if obj.data.polygons:
        obj.data.polygons.foreach_set('use_smooth', [True] * len(obj.data.polygons))
    return obj


def add_uv_quad(name, w, h, loc, rot, mat):
    hw, hh = w * 0.5, h * 0.5
    mesh = bpy.data.meshes.new(name + "_M")
    bm = bmesh.new()
    v0 = bm.verts.new((-hw, 0.0, -hh))
    v1 = bm.verts.new((hw, 0.0, -hh))
    v2 = bm.verts.new((hw, 0.0, hh))
    v3 = bm.verts.new((-hw, 0.0, hh))
    f = bm.faces.new((v0, v1, v2, v3))
    uv = bm.loops.layers.uv.new("UVMap")
    for loop, coord in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv].uv = coord
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def add_cable(name, pts, radius, mat, res=14, bev_res=6):
    cd = bpy.data.curves.new(name + "_C", type='CURVE')
    cd.dimensions = '3D'
    cd.resolution_u = res
    cd.bevel_depth = radius
    cd.bevel_resolution = bev_res
    cd.use_fill_caps = True
    sp = cd.splines.new('NURBS')
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (p[0], p[1], p[2], 1.0)
    sp.use_endpoint_u = True
    sp.order_u = min(4, len(pts))
    obj = bpy.data.objects.new(name, cd)
    obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# Cycles Transparent Studio Setup & Auto-Framing
# ---------------------------------------------------------------------------
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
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
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.max_bounces = 8
    scene.cycles.transmission_bounces = 8
    scene.render.film_transparent = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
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
    scene.view_settings.exposure = 0.25

    world = bpy.data.worlds.new("ProductWorld")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs['Color'].default_value = (0.14, 0.17, 0.21, 1.0)
        bg.inputs['Strength'].default_value = 0.55
    return scene


def aim_at(obj, target):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()


def studio_render(filename, view_dir, lens=52.0, margin=1.18):
    scene = bpy.context.scene
    bpy.context.view_layer.update()

    # Convert curves to meshes for exact bounding box
    bpy.ops.object.select_all(action='DESELECT')
    curves = [o for o in scene.objects if o.type == 'CURVE']
    for c in curves:
        c.select_set(True)
    if curves:
        bpy.context.view_layer.objects.active = curves[0]
        bpy.ops.object.convert(target='MESH')
    bpy.context.view_layer.update()

    meshes = [o for o in scene.objects if o.type == 'MESH']
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
    center = (mins + maxs) * 0.5
    size = maxs - mins
    rad = max(size.length, 0.08)

    # 3-point product studio lighting
    def area(name, offset, energy, color, s):
        ld = bpy.data.lights.new(name, type='AREA')
        ld.energy = energy
        ld.color = color
        ld.size = s
        lo = bpy.data.objects.new(name, ld)
        lo.location = center + offset
        aim_at(lo, center)
        scene.collection.objects.link(lo)

    be = (rad ** 2) * 140.0
    area("KeyLight", Vector((-1.3 * rad, -1.6 * rad, 1.35 * rad)), be * 1.45, (0.98, 0.99, 1.0), rad * 1.0)
    area("FillLight", Vector((1.7 * rad, -1.2 * rad, 0.55 * rad)), be * 0.72, (0.86, 0.92, 1.0), rad * 1.4)
    area("RimLight", Vector((0.8 * rad, 1.65 * rad, 1.25 * rad)), be * 1.35, hex_rgba("#A2B3C0")[:3], rad * 0.85)
    area("TopSoft", Vector((0.0, -0.3 * rad, 1.9 * rad)), be * 0.45, (1.0, 1.0, 1.0), rad * 1.3)

    # Auto-frame camera
    vdir = Vector(view_dir).normalized()
    cd = bpy.data.cameras.new("Cam")
    cd.lens = lens
    cd.clip_start = 0.002
    cd.clip_end = 50.0
    cam = bpy.data.objects.new("Cam", cd)
    scene.collection.objects.link(cam)

    fov = 2.0 * math.atan(cd.sensor_width / (2.0 * lens))
    rot_q = (-vdir).to_track_quat('-Z', 'Y')
    right = rot_q @ Vector((1, 0, 0))
    up = rot_q @ Vector((0, 1, 0))
    fwd = rot_q @ Vector((0, 0, 1))

    mx, my, mz = 0.005, 0.005, 0.005
    for cx in (mins.x, maxs.x):
        for cy in (mins.y, maxs.y):
            for cz in (mins.z, maxs.z):
                d = Vector((cx, cy, cz)) - center
                mx = max(mx, abs(d.dot(right)))
                my = max(my, abs(d.dot(up)))
                mz = max(mz, abs(d.dot(fwd)))

    dist = (max(mx, my) * margin) / math.tan(fov * 0.5) + mz * 0.65
    cam.location = center + vdir * dist
    aim_at(cam, center)
    scene.camera = cam

    out_path = os.path.join(OUT_DIR, filename)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print(f"[Product] Saved {out_path} (dist={dist:.3f}m, size={size.x:.3f}x{size.y:.3f}x{size.z:.3f})")


# ---------------------------------------------------------------------------
# 1. Anker Prime 20,000mAh 200W Vertical Tower
# ---------------------------------------------------------------------------
def build_power_bank():
    reset_scene()
    m_body = make_mat("Graphite", "#21252B", metallic=0.35, roughness=0.42)
    m_rib = make_mat("RibDark", "#181B20", metallic=0.25, roughness=0.52)
    m_silver = make_mat("BrushedSilver", "#B4BCC4", metallic=0.92, roughness=0.24)
    m_port = make_mat("PortDark", "#090B0E", roughness=0.5)
    m_cyan = make_mat("CyanTongue", "#1AD9FF", metallic=0.5, roughness=0.25, emission="#1AD9FF", emission_strength=1.2)
    m_cable = make_mat("BraidedDark", "#2A2E35", roughness=0.75)
    m_oled = make_screen_mat("AnkerOLEDMat", make_anker_oled(), emission_strength=3.8)

    w, d, h = 0.0546, 0.04965, 0.1269
    add_box("Body", (w, d, h), (0, 0, h * 0.5), mat=m_body, bevel=0.008, segments=4)

    # Fluted vertical grip ribs along left & right sides
    for side in (-1, 1):
        for ri in range(6):
            ry = -0.015 + ri * 0.006
            add_box(f"Rib_{side}_{ri}", (0.0028, 0.0026, h * 0.78), (side * (w * 0.5 - 0.0005), ry, h * 0.48), mat=m_rib, bevel=0.0007)

    # Chamfered brushed silver top bezel plate
    add_box("TopPlate", (w * 0.90, d * 0.88, 0.006), (0, 0, h + 0.0015), mat=m_silver, bevel=0.0025, segments=3)
    # 2x USB-C + 1x USB-A recessed ports
    for px in (-0.014, 0.0):
        add_box(f"USBC_Rim_{px}", (0.010, 0.0046, 0.003), (px, 0.004, h + 0.004), mat=m_port, bevel=0.001)
        add_box(f"USBC_Tongue_{px}", (0.006, 0.0014, 0.002), (px, 0.004, h + 0.0048), mat=m_cyan)
    add_box("USBA_Rim", (0.014, 0.007, 0.003), (0.015, 0.003, h + 0.004), mat=m_port)
    add_box("USBA_Tongue", (0.011, 0.002, 0.002), (0.015, 0.0045, h + 0.0048), mat=m_cyan)

    # Flush glossy Smart OLED Window on upper front face (-Y)
    add_box("OLED_Window", (0.036, 0.003, 0.044), (0, -d * 0.5 + 0.0002, h * 0.67), mat=m_port, bevel=0.0015)
    add_uv_quad("OLED_Screen", 0.031, 0.031, (0, -d * 0.5 - 0.0015, h * 0.68), (0, 0, 0), m_oled)

    # Flush side power button
    add_box("PowerBtn", (0.0026, 0.010, 0.016), (-w * 0.5 - 0.0006, -0.004, h * 0.72), mat=m_silver, bevel=0.0008)

    # Short braided USB-C cable plugged into C1
    add_box("Plug_Body", (0.011, 0.007, 0.022), (-0.014, 0.004, h + 0.014), mat=m_silver, bevel=0.0018)
    add_box("Plug_Boot", (0.008, 0.006, 0.010), (-0.014, 0.004, h + 0.028), mat=m_rib, bevel=0.001)
    add_cable(
        "BraidedCable",
        [(-0.014, 0.004, h + 0.031), (-0.016, 0.006, h + 0.048), (-0.032, 0.010, h + 0.046), (-0.044, 0.004, h + 0.018), (-0.042, -0.010, h - 0.020)],
        0.0026,
        m_cable,
    )

    studio_render("equip_power_bank.png", view_dir=(-0.78, -1.10, 0.52), lens=54.0, margin=1.18)


# ---------------------------------------------------------------------------
# 2. Bull (GN-H3060) x Xiaomi Surge-Guard Power Strip
# ---------------------------------------------------------------------------
def build_surge_strip():
    reset_scene()
    m_white = make_mat("StripWhite", "#E6EAEE", roughness=0.28)
    m_gray = make_mat("StripTrim", "#C4CCD4", roughness=0.36)
    m_slot = make_mat("SlotDark", "#121519", roughness=0.7)
    m_cyan = make_mat("SurgeHalo", "#22D3EE", emission="#22D3EE", emission_strength=4.8, roughness=0.15)
    m_red = make_mat("LeicaRed", "#E2001A", roughness=0.25)
    m_cord = make_mat("CordCharcoal", "#23272E", roughness=0.45)
    m_orange = make_mat("CordAccent", "#FF5B14", roughness=0.38)
    m_prong = make_mat("PlugMetal", "#CFD6DC", metallic=0.92, roughness=0.22)

    L, W, H = 0.255, 0.068, 0.032
    tilt = math.radians(8.0)
    add_box("Body", (L, W, H), (0, 0, H * 0.5), rot=(tilt, 0, 0), mat=m_white, bevel=0.008, segments=4)
    add_box("TopInlay", (L * 0.90, W * 0.78, 0.004), (0, -0.001, H + 0.0002), rot=(tilt, 0, 0), mat=m_gray, bevel=0.002)

    # 3 wide-spaced Chinese 5-hole combo sockets
    for i in range(3):
        sx = -0.048 + i * 0.062
        # Recessed subtle circular/squircle well
        add_box(f"Well_{i}", (0.040, 0.040, 0.003), (sx, -0.001, H + 0.0012), rot=(tilt, 0, 0), mat=m_white, bevel=0.005)
        # Top 2 parallel vertical slots
        for px in (-0.007, 0.007):
            add_box(f"Slot2_{i}_{px}", (0.0026, 0.009, 0.004), (sx + px, 0.008, H + 0.0022), rot=(tilt, 0, 0), mat=m_slot)
        # Bottom 3 angled V-shape slots (ground top-center + L/N angled)
        add_box(f"SlotG_{i}", (0.0026, 0.009, 0.004), (sx, -0.003, H + 0.0022), rot=(tilt, 0, 0), mat=m_slot)
        add_box(f"SlotL_{i}", (0.0026, 0.010, 0.004), (sx - 0.009, -0.010, H + 0.0022), rot=(tilt, 0, 0.52), mat=m_slot)
        add_box(f"SlotN_{i}", (0.0026, 0.010, 0.004), (sx + 0.009, -0.010, H + 0.0022), rot=(tilt, 0, -0.52), mat=m_slot)

    # Tactile master switch + glowing cyan surge-protection halo ring (high contrast)
    sw_x = -0.100
    add_box("SwitchHalo", (0.031, 0.031, 0.005), (sw_x, 0.002, H + 0.0018), rot=(tilt, 0, 0), mat=m_cyan, bevel=0.006)
    add_box("SwitchCap", (0.019, 0.019, 0.009), (sw_x, 0.002, H + 0.0045), rot=(tilt, 0, 0), mat=m_white, bevel=0.003)

    # Recessed Leica-red thermal overload reset button
    add_cyl("ResetRing", 0.0075, 0.004, (sw_x, -0.018, H + 0.001), rot=(tilt, 0, 0), mat=m_slot)
    add_cyl("ResetBtn", 0.0052, 0.0055, (sw_x, -0.018, H + 0.0022), rot=(tilt, 0, 0), mat=m_red)

    # Strain relief boot + coiled power cord + flat 3-prong Chinese plug
    add_cyl("Boot", 0.008, 0.026, (L * 0.5 + 0.010, 0, 0.014), rot=(0, math.pi / 2, 0), mat=m_orange, r2=0.0055)
    add_cable(
        "PowerCord",
        [
            (L * 0.5 + 0.022, 0.0, 0.014),
            (L * 0.5 + 0.056, 0.012, 0.012),
            (L * 0.5 + 0.052, 0.058, 0.010),
            (0.06, 0.088, 0.010),
            (-0.04, 0.078, 0.010),
            (-0.075, 0.055, 0.011),
        ],
        0.0046,
        m_cord,
    )
    # 3-prong flat Chinese plug
    px, py, pz = -0.095, 0.052, 0.012
    add_box("PlugHead", (0.036, 0.034, 0.018), (px, py, pz), rot=(0, 0, 0.35), mat=m_cord, bevel=0.005)
    add_box("ProngG", (0.002, 0.016, 0.006), (px - 0.019, py + 0.002, pz + 0.005), rot=(0, 0, 0.35), mat=m_prong)
    add_box("ProngL", (0.002, 0.016, 0.006), (px - 0.017, py - 0.006, pz - 0.004), rot=(0, 0.45, 0.35), mat=m_prong)
    add_box("ProngN", (0.002, 0.016, 0.006), (px - 0.021, py + 0.010, pz - 0.004), rot=(0, -0.45, 0.35), mat=m_prong)

    studio_render("equip_surge_strip.png", view_dir=(-0.55, -0.95, 0.88), lens=50.0, margin=1.18)


# ---------------------------------------------------------------------------
# 3. ASUS RT-AX86U Stealth Vertical Gaming Router
# ---------------------------------------------------------------------------
def build_wifi_booster():
    reset_scene()
    m_char = make_mat("StealthCharcoal", "#1F2329", metallic=0.28, roughness=0.42)
    m_dark = make_mat("VentDark", "#121519", roughness=0.58)
    m_red = make_mat("CrimsonTrim", "#C81E2B", metallic=0.45, roughness=0.32)
    m_gold = make_mat("SMAGold", "#E5B84B", metallic=0.95, roughness=0.18)
    m_led_w = make_mat("LED_W", "#EAF6FF", emission="#EAF6FF", emission_strength=6.0)
    m_led_c = make_mat("LED_C", "#22F0C8", emission="#22F0C8", emission_strength=6.0)
    m_led_a = make_mat("LED_A", "#FFB020", emission="#FFB020", emission_strength=5.5)

    # Slanted wide base
    add_box("Base", (0.242, 0.088, 0.026), (0, 0, 0.013), mat=m_dark, bevel=0.005)
    # Main vertical tower slightly raked backward
    rake = math.radians(-10.0)
    add_box("Tower", (0.232, 0.056, 0.168), (0, 0.008, 0.104), rot=(rake, 0, 0), mat=m_char, bevel=0.008, segments=3)
    # Side chamfer armor plates
    for s in (-1, 1):
        add_box(f"SideArmor_{s}", (0.016, 0.062, 0.138), (s * 0.114, 0.008, 0.092), rot=(rake, s * 0.06, 0), mat=m_dark, bevel=0.004)
    # Lower crimson performance lip trim
    add_box("CrimsonLip", (0.214, 0.008, 0.009), (0, -0.026, 0.032), rot=(rake, 0, 0), mat=m_red, bevel=0.002)

    # Sloping front louver air-intake vents
    for vi in range(7):
        vz = 0.066 + vi * 0.016
        vy = -0.020 + (vz - 0.104) * math.sin(-rake)
        add_box(f"Louver_{vi}", (0.165, 0.008, 0.005), (0, vy, vz), rot=(rake + 0.35, 0, 0), mat=m_dark)

    # 3 chunky angular blade antennas with gold-plated SMA connectors
    ant_x = (-0.078, 0.0, 0.078)
    ant_tilt = (-0.18, 0.0, 0.18)
    for i, (ax, at) in enumerate(zip(ant_x, ant_tilt)):
        add_cyl(f"SMA_{i}", 0.0075, 0.014, (ax, 0.024, 0.194), mat=m_gold, verts=16)
        add_box(f"AntHinge_{i}", (0.016, 0.016, 0.018), (ax, 0.024, 0.208), mat=m_dark, bevel=0.003)
        add_box(f"Antenna_{i}", (0.020, 0.010, 0.145), (ax + math.sin(at) * 0.072, 0.028, 0.278), rot=(-0.06, -at, 0), mat=m_char, bevel=0.003)

    # Vertical front strip of tiny status LEDs
    for li, lm in enumerate((m_led_w, m_led_c, m_led_c, m_led_a)):
        lz = 0.056 + li * 0.014
        add_cyl(f"LED_{li}", 0.0032, 0.004, (0.0, -0.022 - (lz - 0.104) * math.sin(rake), lz), rot=(math.pi / 2 + rake, 0, 0), mat=lm)

    studio_render("equip_wifi_booster.png", view_dir=(-0.62, -1.15, 0.42), lens=50.0, margin=1.18)


# ---------------------------------------------------------------------------
# 4. IETS GT500 / Llano Forced-Air Turbine Laptop Cooler
# ---------------------------------------------------------------------------
def build_cooling_pad():
    reset_scene()
    m_body = make_mat("CoolerBlack", "#1D2127", metallic=0.22, roughness=0.46)
    m_foam = make_mat("MemoryFoam", "#2E333A", roughness=0.92)
    m_metal = make_mat("FanMetal", "#8E99A4", metallic=0.88, roughness=0.28)
    m_grille = make_mat("GrilleDark", "#161A20", metallic=0.65, roughness=0.40)
    m_cyan = make_mat("AccentCyan", "#20D6F8", emission="#20D6F8", emission_strength=2.2)
    m_tach = make_screen_mat("TachScreen", make_tach_screen(), emission_strength=4.2)

    slope = math.radians(16.0)
    W, D, H = 0.34, 0.26, 0.052
    add_box("Chassis", (W, D, H), (0, 0, 0.042), rot=(slope, 0, 0), mat=m_body, bevel=0.008, segments=3)
    # Rear lift legs
    for sx in (-0.12, 0.12):
        add_box(f"LiftFoot_{sx}", (0.04, 0.03, 0.048), (sx, 0.095, 0.024), mat=m_body, bevel=0.004)

    # Thick dark-gray memory-foam perimeter seal gasket ring along top surface
    top_z = 0.072
    add_box("Foam_L", (0.034, D * 0.80, 0.022), (-0.138, 0.004, top_z), rot=(slope, 0, 0), mat=m_foam, bevel=0.006)
    add_box("Foam_R", (0.034, D * 0.80, 0.022), (0.138, 0.004, top_z), rot=(slope, 0, 0), mat=m_foam, bevel=0.006)
    add_box("Foam_B", (W * 0.90, 0.032, 0.022), (0, 0.098, top_z + 0.027), rot=(slope, 0, 0), mat=m_foam, bevel=0.006)
    add_box("Foam_F", (W * 0.90, 0.032, 0.022), (0, -0.090, top_z - 0.027), rot=(slope, 0, 0), mat=m_foam, bevel=0.006)

    # Recessed centrifugal turbofan chamber + blades
    add_cyl("FanWell", 0.088, 0.016, (0, 0.004, top_z - 0.006), rot=(slope, 0, 0), mat=m_grille, verts=48)
    add_cyl("FanHub", 0.032, 0.022, (0, 0.004, top_z - 0.002), rot=(slope, 0, 0), mat=m_metal, verts=32)
    add_torus("FanAccent", 0.086, 0.0028, (0, 0.004, top_z + 0.001), rot=(slope, 0, 0), mat=m_cyan)
    for bi in range(10):
        ang = bi * (2.0 * math.pi / 10.0)
        bx = math.cos(ang) * 0.056
        by = 0.004 + math.sin(ang) * 0.056
        bz = top_z - 0.002 + math.sin(ang) * 0.056 * math.sin(slope)
        add_box(f"Blade_{bi}", (0.046, 0.006, 0.014), (bx, by, bz), rot=(slope, 0, ang + 0.48), mat=m_metal, bevel=0.001)

    # Twin fold-out front anti-slip retaining baffles
    for sx in (-0.095, 0.095):
        add_box(f"Baffle_{sx}", (0.052, 0.012, 0.032), (sx, -0.122, 0.036), rot=(slope - 0.12, 0, 0), mat=m_foam, bevel=0.003)

    # Front digital LED tachometer screen + knurled rotary dial
    add_box("TachBezel", (0.068, 0.010, 0.028), (-0.016, -0.132, 0.016), rot=(0.12, 0, 0), mat=m_grille, bevel=0.002)
    add_uv_quad("TachLED", 0.060, 0.024, (-0.016, -0.138, 0.016), (0.12, 0, 0), m_tach)
    add_cyl("DialKnob", 0.012, 0.016, (0.038, -0.135, 0.016), rot=(math.pi / 2 + 0.12, 0, 0), mat=m_metal, verts=24)

    studio_render("equip_cooling_pad.png", view_dir=(-0.62, -1.08, 0.78), lens=50.0, margin=1.18)


# ---------------------------------------------------------------------------
# 5. 3M Bright Screen Magnetic Laptop Privacy Filter
# ---------------------------------------------------------------------------
def build_privacy_screen():
    reset_scene()
    m_glass = make_privacy_glass_mat()
    m_mag = make_mat("MagSilver", "#AEB8C2", metallic=0.90, roughness=0.22)
    m_tab = make_mat("ClearTab", "#D8E8F4", roughness=0.14, transmission=0.80, alpha=0.55)
    m_edge = make_mat("SmokeEdge", "#1A222B", metallic=0.35, roughness=0.28)
    m_badge = make_screen_mat("BadgeMat", make_privacy_badge(), emission_strength=2.8)

    W, H = 0.30, 0.19
    tilt = math.radians(-14.0)
    # Ultra-thin smoked polarized acrylic panel
    add_box("FilterSheet", (W, 0.0028, H), (0, 0, H * 0.5), rot=(tilt, 0, 0), mat=m_glass, bevel=0.001)
    # Thin beveled perimeter frame accent
    add_box("BotLip", (W, 0.0038, 0.004), (0, -math.sin(tilt) * H * 0.5, 0.003), rot=(tilt, 0, 0), mat=m_edge)
    # Slim silver-gray magnetic top attachment strip slightly offset/mounted
    add_box("MagStrip", (W * 1.01, 0.007, 0.012), (0, math.sin(tilt) * H * 0.5 - 0.003, H - 0.002), rot=(tilt, 0, 0), mat=m_mag, bevel=0.002)
    # Twin clear COMPLY flip-attach corner hinge tabs
    for sx in (-0.115, 0.115):
        add_box(f"ComplyTab_{sx}", (0.024, 0.004, 0.022), (sx, math.sin(tilt) * H * 0.5 - 0.006, H + 0.008), rot=(tilt - 0.25, 0, 0), mat=m_tab, bevel=0.001)

    # Small etched corner badge (60° PRIVACY) positioned cleanly in front of tilted sheet
    bz = 0.032
    by_sheet = (bz - H * 0.5) * math.sin(-tilt)
    add_uv_quad("PrivacyBadge", 0.072, 0.026, (W * 0.5 - 0.046, by_sheet - 0.0045, bz), (tilt, 0, 0), m_badge)

    studio_render("equip_privacy_screen.png", view_dir=(-0.72, -1.12, 0.38), lens=50.0, margin=1.20)


# ---------------------------------------------------------------------------
# 6. Copper-Heatpipe VRM / Hardware Overclock Module
# ---------------------------------------------------------------------------
def build_overclock_mod():
    reset_scene()
    m_pcb = make_mat("PCBBlack", "#12171A", roughness=0.52)
    m_gold = make_mat("GoldFingers", "#E5B53A", metallic=0.96, roughness=0.20)
    m_fin = make_mat("AlumFin", "#BCC4CC", metallic=0.94, roughness=0.24)
    m_copper = make_mat("CopperPipe", "#D47A46", metallic=0.96, roughness=0.18)
    m_shroud = make_mat("AnodizedShroud", "#1E242B", metallic=0.72, roughness=0.34)
    m_chip = make_mat("SMDChip", "#14161A", roughness=0.48)
    m_amber = make_mat("QuartzAmber", "#FFB41E", emission="#FFB41E", emission_strength=6.5)

    # Matte-black precision PCB
    pw, pd, ph = 0.145, 0.072, 0.0045
    add_box("PCB", (pw, pd, ph), (0, 0, ph * 0.5), mat=m_pcb, bevel=0.0012)
    # Gold-plated edge contact fingers along front-bottom edge
    for fi in range(18):
        fx = -0.056 + fi * 0.0066
        add_box(f"GoldPin_{fi}", (0.0042, 0.011, 0.005), (fx, -pd * 0.5 - 0.002, ph * 0.5), mat=m_gold)

    # Miniature silver cylindrical capacitors & dark SMD chips along front deck
    for ci in range(5):
        cx = -0.052 + ci * 0.016
        add_cyl(f"Cap_{ci}", 0.0045, 0.011, (cx, -0.020, ph + 0.0055), mat=m_fin, verts=20)
    for si in range(4):
        add_box(f"SMD_{si}", (0.011, 0.008, 0.003), (0.024 + si * 0.014, -0.020, ph + 0.0015), mat=m_chip)

    # Dense parallel stack of 14 brushed aluminum radiator cooling fins
    for i in range(14):
        fx = -0.056 + i * 0.0086
        add_box(f"Fin_{i}", (0.0022, 0.048, 0.046), (fx, 0.008, ph + 0.026), mat=m_fin, bevel=0.0005)

    # Dark anodized aluminum shroud cap on center top
    add_box("Shroud", (0.092, 0.028, 0.010), (0.0, 0.008, ph + 0.050), mat=m_shroud, bevel=0.002)
    # Crisp glowing quartz amber core status LED
    add_box("AmberLED", (0.026, 0.005, 0.004), (0.0, -0.006, ph + 0.052), mat=m_amber, bevel=0.001)

    # Twin curved polished copper heatpipes looping cleanly through fins and out the sides
    for pi, py in enumerate((0.001, 0.016)):
        add_cable(
            f"Heatpipe_{pi}",
            [
                (-0.072, py, ph + 0.014),
                (-0.078, py, ph + 0.036),
                (-0.058, py, ph + 0.044),
                (0.0, py, ph + 0.044),
                (0.058, py, ph + 0.044),
                (0.078, py, ph + 0.036),
                (0.072, py, ph + 0.014),
            ],
            0.0044,
            m_copper,
            res=16,
            bev_res=8,
        )

    studio_render("equip_overclock_mod.png", view_dir=(-0.72, -1.08, 0.62), lens=52.0, margin=1.18)


if __name__ == "__main__":
    build_power_bank()
    build_surge_strip()
    build_wifi_booster()
    build_cooling_pad()
    build_privacy_screen()
    build_overclock_mod()
    print("[Done] All 6 real-world 3D product icons rendered!")
