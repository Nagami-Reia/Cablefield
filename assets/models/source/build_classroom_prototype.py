import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler
import numpy as np

# ---------------------------------------------------------------------------
# Output paths
# ---------------------------------------------------------------------------
BASE_DIR = r"D:\Cablefield\assets"
SRC_DIR = os.path.join(BASE_DIR, "models", "source")
GLTF_DIR = os.path.join(BASE_DIR, "models", "gltf")
PREVIEW_DIR = os.path.join(BASE_DIR, "previews")

BLEND_PATH = os.path.join(SRC_DIR, "classroom_prototype.blend")
FULL_GLB_PATH = os.path.join(GLTF_DIR, "classroom_prototype.glb")
KIT_GLB_PATH = os.path.join(GLTF_DIR, "desk_workstation_kit.glb")

RENDER_OVERVIEW = os.path.join(PREVIEW_DIR, "blender_classroom_overview.png")
RENDER_CLOSEUP = os.path.join(PREVIEW_DIR, "blender_desk_cable_closeup.png")
RENDER_TOPDOWN = os.path.join(PREVIEW_DIR, "blender_topdown_cablegrid.png")

for d in (SRC_DIR, GLTF_DIR, PREVIEW_DIR):
    os.makedirs(d, exist_ok=True)


# ---------------------------------------------------------------------------
# Clean scene & collections
# ---------------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rng = random.Random(42)

COLLECTIONS = {}
for cname in (
    "Room",
    "BackWall",
    "Ceiling",
    "Furniture",
    "HeroWorkstation",
    "Devices",
    "Infrastructure",
    "Cablefield",
    "TeacherBoss",
    "Lighting",
    "Cameras",
):
    col = bpy.data.collections.new(cname)
    scene.collection.children.link(col)
    COLLECTIONS[cname] = col


def link_obj(obj, col_name):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    COLLECTIONS[col_name].objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# Shader / Material Helpers (Blender 5.3.1 safe)
# ---------------------------------------------------------------------------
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


def set_sock(node, name, value):
    sock = node.inputs.get(name)
    if sock is not None:
        sock.default_value = value


def make_mat(
    name,
    color=(0.8, 0.8, 0.8, 1.0),
    metallic=0.0,
    roughness=0.5,
    emission=None,
    emission_strength=0.0,
    alpha=1.0,
    transmission=0.0,
    ior=1.45,
    specular=0.5,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    bsdf = get_bsdf(mat)
    if len(color) == 3:
        color = (color[0], color[1], color[2], 1.0)
    set_sock(bsdf, 'Base Color', color)
    set_sock(bsdf, 'Metallic', metallic)
    set_sock(bsdf, 'Roughness', roughness)
    set_sock(bsdf, 'IOR', ior)
    set_sock(bsdf, 'Alpha', alpha)
    set_sock(bsdf, 'Transmission Weight', transmission)
    set_sock(bsdf, 'Specular IOR Level', specular)
    if emission is not None and emission_strength > 0.0:
        if len(emission) == 3:
            emission = (emission[0], emission[1], emission[2], 1.0)
        set_sock(bsdf, 'Emission Color', emission)
        set_sock(bsdf, 'Emission Strength', emission_strength)
    if alpha < 0.999 or transmission > 0.01:
        if hasattr(mat, "blend_method"):
            try:
                mat.blend_method = 'BLEND'
            except Exception:
                pass
        if hasattr(mat, "surface_render_method"):
            try:
                mat.surface_render_method = 'BLENDED'
            except Exception:
                pass
    return mat


def make_wood_floor_mat():
    mat = bpy.data.materials.new("Mat_WoodFloor")
    bsdf = get_bsdf(mat)
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links

    tex_coord = nodes.new('ShaderNodeTexCoord')
    mapping = nodes.new('ShaderNodeMapping')
    mapping.inputs['Scale'].default_value = (2.8, 0.9, 1.0)
    links.new(tex_coord.outputs['Object'], mapping.inputs['Vector'])

    brick = nodes.new('ShaderNodeTexBrick')
    brick.offset = 0.5
    brick.offset_frequency = 2
    brick.inputs['Scale'].default_value = 3.2
    brick.inputs['Mortar Size'].default_value = 0.012
    brick.inputs['Mortar Smooth'].default_value = 0.1
    brick.inputs['Bias'].default_value = 0.0
    brick.inputs['Brick Width'].default_value = 1.1
    brick.inputs['Row Height'].default_value = 0.22
    brick.inputs['Color1'].default_value = (0.43, 0.27, 0.14, 1.0)
    brick.inputs['Color2'].default_value = (0.31, 0.19, 0.09, 1.0)
    brick.inputs['Mortar'].default_value = (0.11, 0.07, 0.035, 1.0)
    links.new(mapping.outputs['Vector'], brick.inputs['Vector'])

    wave = nodes.new('ShaderNodeTexWave')
    wave.wave_type = 'BANDS'
    wave.bands_direction = 'Y'
    wave.inputs['Scale'].default_value = 14.0
    wave.inputs['Distortion'].default_value = 4.5
    wave.inputs['Detail'].default_value = 3.0
    links.new(mapping.outputs['Vector'], wave.inputs['Vector'])

    noise = nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 18.0
    noise.inputs['Detail'].default_value = 6.0
    noise.inputs['Roughness'].default_value = 0.55
    links.new(mapping.outputs['Vector'], noise.inputs['Vector'])

    mix_grain = nodes.new('ShaderNodeMix')
    mix_grain.data_type = 'RGBA'
    mix_grain.blend_type = 'MULTIPLY'
    mix_grain.inputs['Factor'].default_value = 0.28
    links.new(brick.outputs['Color'], mix_grain.inputs[6])
    links.new(wave.outputs['Color'], mix_grain.inputs[7])
    links.new(mix_grain.outputs[2], bsdf.inputs['Base Color'])

    rough_map = nodes.new('ShaderNodeMapRange')
    rough_map.inputs['From Min'].default_value = 0.0
    rough_map.inputs['From Max'].default_value = 1.0
    rough_map.inputs['To Min'].default_value = 0.28
    rough_map.inputs['To Max'].default_value = 0.48
    links.new(noise.outputs['Fac'], rough_map.inputs['Value'])
    links.new(rough_map.outputs['Result'], bsdf.inputs['Roughness'])

    bump = nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.08
    bump.inputs['Distance'].default_value = 0.005
    mix_bump = nodes.new('ShaderNodeMath')
    mix_bump.operation = 'ADD'
    links.new(brick.outputs['Fac'], mix_bump.inputs[0])
    scale_grain = nodes.new('ShaderNodeMath')
    scale_grain.operation = 'MULTIPLY'
    scale_grain.inputs[1].default_value = 0.15
    links.new(wave.outputs['Fac'], scale_grain.inputs[0])
    links.new(scale_grain.outputs['Value'], mix_bump.inputs[1])
    links.new(mix_bump.outputs['Value'], bump.inputs['Height'])
    links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])
    return mat


def make_desk_wood_mat():
    mat = bpy.data.materials.new("Mat_BirchWood")
    bsdf = get_bsdf(mat)
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links

    tc = nodes.new('ShaderNodeTexCoord')
    wave = nodes.new('ShaderNodeTexWave')
    wave.wave_type = 'BANDS'
    wave.bands_direction = 'X'
    wave.inputs['Scale'].default_value = 9.0
    wave.inputs['Distortion'].default_value = 3.2
    wave.inputs['Detail'].default_value = 3.0
    links.new(tc.outputs['Object'], wave.inputs['Vector'])

    ramp = nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.15
    ramp.color_ramp.elements[0].color = (0.58, 0.41, 0.23, 1.0)
    ramp.color_ramp.elements[1].position = 0.85
    ramp.color_ramp.elements[1].color = (0.74, 0.56, 0.34, 1.0)
    links.new(wave.outputs['Fac'], ramp.inputs['Fac'])
    links.new(ramp.outputs['Color'], bsdf.inputs['Base Color'])

    set_sock(bsdf, 'Roughness', 0.36)
    bump = nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.03
    links.new(wave.outputs['Fac'], bump.inputs['Height'])
    links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])
    return mat


def make_wall_mat(name, base_rgb, noise_strength=0.04, roughness=0.78):
    mat = bpy.data.materials.new(name)
    bsdf = get_bsdf(mat)
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    tc = nodes.new('ShaderNodeTexCoord')
    noise = nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 6.0
    noise.inputs['Detail'].default_value = 4.0
    links.new(tc.outputs['Object'], noise.inputs['Vector'])
    ramp = nodes.new('ShaderNodeValToRGB')
    r, g, b = base_rgb
    ramp.color_ramp.elements[0].color = (max(0, r - noise_strength), max(0, g - noise_strength), max(0, b - noise_strength), 1.0)
    ramp.color_ramp.elements[1].color = (min(1, r + noise_strength), min(1, g + noise_strength), min(1, b + noise_strength), 1.0)
    links.new(noise.outputs['Fac'], ramp.inputs['Fac'])
    links.new(ramp.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, 'Roughness', roughness)
    return mat


def make_image_screen_mat(name, image, emission_strength=2.4, closest=False, base_color=(0.01, 0.01, 0.02, 1.0), roughness=0.14):
    mat = bpy.data.materials.new(name)
    bsdf = get_bsdf(mat)
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links

    tex = nodes.new('ShaderNodeTexImage')
    tex.image = image
    tex.interpolation = 'Closest' if closest else 'Linear'
    tex.extension = 'CLIP'

    set_sock(bsdf, 'Base Color', base_color)
    set_sock(bsdf, 'Roughness', roughness)
    set_sock(bsdf, 'Specular IOR Level', 0.45)
    links.new(tex.outputs['Color'], bsdf.inputs['Emission Color'])
    set_sock(bsdf, 'Emission Strength', emission_strength)
    return mat


# ---------------------------------------------------------------------------
# Procedural Image Generators (numpy)
# ---------------------------------------------------------------------------
FONT_5X7 = {
    'A': ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    'B': ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    'C': ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    'D': ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    'E': ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    'F': ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    'G': ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    'H': ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    'I': ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    'L': ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    'M': ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    'N': ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    'O': ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    'P': ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    'R': ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    'S': ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    'T': ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    'U': ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    'V': ["10001", "10001", "10001", "10001", "01010", "01010", "00100"],
    'W': ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    'X': ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    'Y': ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    '0': ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    '1': ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    '2': ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    '3': ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    '4': ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    '5': ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    '6': ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
    '7': ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    '8': ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    '9': ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
    '-': ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    '+': ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
    '=': ["00000", "00000", "11111", "00000", "11111", "00000", "00000"],
    ':': ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
    '!': ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    ' ': ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
    '/': ["00001", "00001", "00010", "00100", "01000", "10000", "10000"],
    '.': ["00000", "00000", "00000", "00000", "00000", "00110", "00110"],
}


def draw_text(img, text, x0, y0, scale, color, alpha=1.0):
    h, w, _ = img.shape
    cx = x0
    for ch in text.upper():
        glyph = FONT_5X7.get(ch, FONT_5X7[' '])
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == '1':
                    px = cx + gx * scale
                    py = y0 - gy * scale  # y0 is top row in Blender image coords
                    for dy in range(scale):
                        for dx in range(scale):
                            yy = py - dy
                            xx = px + dx
                            if 0 <= xx < w and 0 <= yy < h:
                                img[yy, xx, 0] = img[yy, xx, 0] * (1 - alpha) + color[0] * alpha
                                img[yy, xx, 1] = img[yy, xx, 1] * (1 - alpha) + color[1] * alpha
                                img[yy, xx, 2] = img[yy, xx, 2] * (1 - alpha) + color[2] * alpha
        cx += 6 * scale


def draw_line(img, x0, y0, x1, y1, color, thickness=1, alpha=1.0):
    h, w, _ = img.shape
    steps = max(abs(x1 - x0), abs(y1 - y0), 1) * 2
    for i in range(steps + 1):
        t = i / steps
        x = int(round(x0 + (x1 - x0) * t))
        y = int(round(y0 + (y1 - y0) * t))
        for dy in range(-thickness // 2, thickness // 2 + 1):
            for dx in range(-thickness // 2, thickness // 2 + 1):
                xx, yy = x + dx, y + dy
                if 0 <= xx < w and 0 <= yy < h:
                    img[yy, xx, 0] = img[yy, xx, 0] * (1 - alpha) + color[0] * alpha
                    img[yy, xx, 1] = img[yy, xx, 1] * (1 - alpha) + color[1] * alpha
                    img[yy, xx, 2] = img[yy, xx, 2] * (1 - alpha) + color[2] * alpha


def draw_rect(img, x0, y0, x1, y1, color):
    h, w, _ = img.shape
    xa, xb = max(0, int(x0)), min(w, int(x1))
    ya, yb = max(0, int(y0)), min(h, int(y1))
    if xa < xb and ya < yb:
        img[ya:yb, xa:xb, 0] = color[0]
        img[ya:yb, xa:xb, 1] = color[1]
        img[ya:yb, xa:xb, 2] = color[2]


def build_space_shooter_image():
    W, H = 160, 100
    arr = np.zeros((H, W, 4), dtype=np.float32)
    arr[:, :, 3] = 1.0

    # Deep navy gradient (bottom y=0 slightly brighter indigo, top y=H-1 deep space)
    for y in range(H):
        t = y / (H - 1)
        arr[y, :, 0] = 0.02 + 0.02 * (1 - t)
        arr[y, :, 1] = 0.03 + 0.05 * (1 - t)
        arr[y, :, 2] = 0.11 + 0.10 * (1 - t)

    # Stars
    srng = random.Random(101)
    for _ in range(95):
        sx = srng.randint(1, W - 2)
        sy = srng.randint(6, H - 12)
        bright = srng.choice([0.45, 0.72, 1.0])
        col = srng.choice([(bright, bright, bright), (0.6 * bright, 0.9 * bright, bright), (bright, 0.85 * bright, 0.6 * bright)])
        arr[sy, sx, :3] = col

    # Top HUD bar (y=88..99)
    draw_rect(arr, 0, 88, W, H, (0.04, 0.07, 0.17))
    draw_rect(arr, 0, 87, W, 88, (0.10, 0.88, 1.0))

    # Score text + bar
    draw_text(arr, "04820", 6, 97, 1, (0.25, 1.0, 0.92))
    draw_rect(arr, 44, 91, 108, 96, (0.08, 0.16, 0.28))
    draw_rect(arr, 45, 92, 92, 95, (0.2, 0.95, 0.55))

    # 3 red pixel hearts
    heart = [
        "0110110",
        "1111111",
        "1111111",
        "0111110",
        "0011100",
        "0001000",
    ]
    for hi in range(3):
        hx = 128 + hi * 10
        hy = 96
        for ry, row in enumerate(heart):
            for rx, bit in enumerate(row):
                if bit == '1':
                    arr[hy - ry, hx + rx, :3] = (1.0, 0.22, 0.32)

    # Alien sprites (3 rows)
    alien_a = [
        "0010000100",
        "0001001000",
        "0011111100",
        "0110110110",
        "1111111111",
        "1011111101",
        "1010000101",
        "0001101100",
    ]
    alien_b = [
        "0001111000",
        "0111111110",
        "1111111111",
        "1110110111",
        "1111111111",
        "0011001100",
        "0110110110",
        "1100000011",
    ]
    row_colors = [
        (1.0, 0.22, 0.72),   # pink top
        (0.32, 1.0, 0.38),   # lime mid
        (1.0, 0.58, 0.14),   # orange low
    ]
    for ri in range(3):
        ay = 79 - ri * 14
        col = row_colors[ri]
        sprite = alien_a if ri % 2 == 0 else alien_b
        for ci in range(7):
            if ri == 2 and ci == 3:
                continue  # destroyed alien replaced by explosion!
            ax = 20 + ci * 18 + (4 if ri == 1 else 0)
            for ry, row in enumerate(sprite):
                for rx, bit in enumerate(row):
                    if bit == '1':
                        yy = ay - ry
                        xx = ax + rx
                        if 0 <= xx < W and 0 <= yy < H:
                            arr[yy, xx, :3] = col

    # Explosion burst at destroyed alien (row 2, col 3)
    ex, ey = 79, 47
    burst_pts = [
        (0, 0), (1, 0), (-1, 0), (0, 1), (0, -1),
        (2, 2), (-2, 2), (2, -2), (-2, -2),
        (4, 1), (-4, 1), (4, -2), (-4, -2),
        (1, 4), (-1, 4), (0, -5), (5, 4), (-5, 3),
        (6, 0), (-6, -1),
    ]
    for dx, dy in burst_pts:
        col = (1.0, 0.96, 0.35) if abs(dx) + abs(dy) <= 3 else (1.0, 0.42, 0.08)
        draw_rect(arr, ex + dx, ey + dy, ex + dx + 2, ey + dy + 2, col)

    # Shield barriers (3 green retro bunkers)
    shield_col = (0.18, 0.92, 0.62)
    for sx in (26, 72, 118):
        draw_rect(arr, sx, 22, sx + 16, 28, shield_col)
        draw_rect(arr, sx + 2, 28, sx + 14, 30, shield_col)
        draw_rect(arr, sx + 5, 22, sx + 11, 25, (0.02, 0.05, 0.14))  # arch cutout

    # Enemy downward laser bolt
    draw_rect(arr, 112, 34, 114, 42, (1.0, 0.25, 0.55))

    # Player ship near bottom center
    px, py = 74, 8
    ship = [
        "000001100000",
        "000011110000",
        "000011110000",
        "001111111100",
        "011110011110",
        "111111111111",
        "110111111011",
        "100010010001",
    ]
    for ry, row in enumerate(ship):
        for rx, bit in enumerate(row):
            if bit == '1':
                col = (0.20, 0.95, 1.0) if ry >= 3 else (0.95, 0.98, 1.0)
                arr[py + (7 - ry), px + rx, :3] = col
    # Engine glow
    draw_rect(arr, px + 4, py - 2, px + 8, py, (1.0, 0.62, 0.15))

    # Bright cyan laser beam shooting upward toward explosion
    draw_rect(arr, 79, 17, 81, 46, (0.15, 0.95, 1.0))
    draw_rect(arr, 80, 17, 80, 46, (1.0, 1.0, 1.0))
    # Secondary side shots
    draw_rect(arr, 52, 26, 54, 34, (0.15, 0.95, 1.0))

    img = bpy.data.images.new("SpaceShooterScreen", width=W, height=H, alpha=False)
    img.pixels.foreach_set(arr.ravel())
    img.pack()
    return img


def build_chalkboard_image():
    W, H = 920, 260
    arr = np.zeros((H, W, 4), dtype=np.float32)
    arr[:, :, 3] = 1.0

    # Deep dusty slate green base
    nrng = np.random.default_rng(7)
    noise = nrng.normal(0.0, 0.015, (H, W)).astype(np.float32)
    arr[:, :, 0] = np.clip(0.075 + noise, 0.03, 0.16)
    arr[:, :, 1] = np.clip(0.185 + noise * 1.1, 0.10, 0.30)
    arr[:, :, 2] = np.clip(0.130 + noise, 0.06, 0.24)

    # Subtle eraser dust streaks horizontally
    for _ in range(18):
        cy = int(nrng.integers(20, H - 20))
        x0 = int(nrng.integers(10, W - 260))
        x1 = min(W - 10, x0 + int(nrng.integers(80, 260)))
        arr[cy - 4:cy + 4, x0:x1, :3] += 0.032

    chalk = (0.90, 0.92, 0.87)
    chalk_y = (0.98, 0.90, 0.50)
    chalk_b = (0.62, 0.88, 0.96)
    chalk_r = (0.98, 0.62, 0.56)

    # Title
    draw_text(arr, "CLASS 3-B", 38, 228, 4, chalk_y, 0.92)
    draw_line(arr, 38, 192, 275, 192, chalk_y, 2, 0.78)

    # Equations on left
    draw_text(arr, "P = V X I", 44, 165, 3, chalk, 0.86)
    draw_text(arr, "V = I X R", 44, 128, 3, chalk, 0.86)
    draw_text(arr, "MAX: 15A!", 44, 88, 3, chalk_r, 0.90)
    draw_text(arr, "NO EXTENSION CORDS", 44, 48, 2, chalk_y, 0.82)

    # Center circuit diagram
    draw_text(arr, "OVERLOAD TEST", 360, 226, 3, chalk_b, 0.85)
    # Outer loop
    draw_line(arr, 375, 168, 595, 168, chalk, 3, 0.82)
    draw_line(arr, 375, 76, 595, 76, chalk, 3, 0.82)
    draw_line(arr, 375, 76, 375, 168, chalk, 3, 0.82)
    draw_line(arr, 595, 76, 595, 168, chalk, 3, 0.82)
    # Resistor zigzag on top
    pts = [(445, 168), (455, 180), (470, 156), (485, 180), (500, 156), (515, 180), (525, 168)]
    for i in range(len(pts) - 1):
        draw_line(arr, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], chalk_y, 3, 0.85)
    draw_text(arr, "R", 478, 198, 2, chalk_y, 0.85)
    draw_text(arr, "120V", 320, 130, 2, chalk_b, 0.85)

    # Right column schedule / warning
    draw_text(arr, "EXAM: FRI", 675, 224, 3, chalk, 0.86)
    draw_text(arr, "CH 4 - POWER", 675, 178, 2, chalk, 0.78)
    draw_text(arr, "CH 5 - SAFETY", 675, 148, 2, chalk, 0.78)
    draw_text(arr, "NO PHONES", 675, 108, 3, chalk_r, 0.86)
    draw_text(arr, "WATCH CIRCUIT", 675, 68, 2, chalk_y, 0.82)

    arr = np.clip(arr, 0.0, 1.0)
    img = bpy.data.images.new("ChalkboardTex", width=W, height=H, alpha=False)
    img.pixels.foreach_set(arr.ravel())
    img.pack()
    return img


def build_monitor_ui_image(accent=(0.15, 0.90, 1.0), seed=12):
    W, H = 128, 72
    arr = np.zeros((H, W, 4), dtype=np.float32)
    arr[:, :, 3] = 1.0
    arr[:, :, 0] = 0.03
    arr[:, :, 1] = 0.05
    arr[:, :, 2] = 0.11

    # Header bar
    draw_rect(arr, 0, H - 10, W, H, (0.08, 0.14, 0.25))
    draw_rect(arr, 4, H - 7, 46, H - 3, accent)
    # Panels
    draw_rect(arr, 6, 8, 56, H - 16, (0.06, 0.11, 0.20))
    draw_rect(arr, 62, 8, 122, H - 16, (0.06, 0.10, 0.18))
    # Mini bars / radar
    brng = random.Random(seed)
    for i in range(6):
        bw = brng.randint(14, 42)
        y = 14 + i * 7
        draw_rect(arr, 10, y, 10 + bw, y + 4, accent if i % 2 == 0 else (0.95, 0.65, 0.18))
    # Graph lines
    prev = (68, 20)
    for gx in range(76, 118, 8):
        ny = brng.randint(16, 48)
        draw_line(arr, prev[0], prev[1], gx, ny, accent, 2, 0.95)
        prev = (gx, ny)

    img = bpy.data.images.new(f"MonitorUI_{seed}", width=W, height=H, alpha=False)
    img.pixels.foreach_set(arr.ravel())
    img.pack()
    return img


# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------
def add_box(name, size, loc, col_name, mat=None, rot=(0.0, 0.0, 0.0), bevel=0.0, segments=2):
    sx, sy, sz = size
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
    if bevel > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel,
            segments=segments,
            affect='EDGES',
            clamp_overlap=True,
        )
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    if mat is not None:
        obj.data.materials.append(mat)
    link_obj(obj, col_name)
    return obj


def add_cylinder(name, radius, depth, loc, col_name, mat=None, rot=(0.0, 0.0, 0.0), vertices=20):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=vertices,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    if mat is not None:
        obj.data.materials.append(mat)
    link_obj(obj, col_name)
    return obj


def add_sphere(name, radius, loc, col_name, mat=None, scale=(1.0, 1.0, 1.0), segments=18, rings=12):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.scale = scale
    if mat is not None:
        obj.data.materials.append(mat)
    link_obj(obj, col_name)
    return obj


def add_uv_quad(name, width, height, loc, rot, col_name, mat):
    """Creates a quad in local XZ plane facing -Y (normal points toward -Y).
    Right-side up when viewed from -Y looking toward +Y:
      bottom-left (-w/2, 0, -h/2) -> UV (0, 0)
      bottom-right (+w/2, 0, -h/2) -> UV (1, 0)
      top-right (+w/2, 0, +h/2) -> UV (1, 1)
      top-left (-w/2, 0, +h/2) -> UV (0, 1)
    """
    hw, hh = width * 0.5, height * 0.5
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    v0 = bm.verts.new((-hw, 0.0, -hh))
    v1 = bm.verts.new((hw, 0.0, -hh))
    v2 = bm.verts.new((hw, 0.0, hh))
    v3 = bm.verts.new((-hw, 0.0, hh))
    f = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(f.loops, uvs):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    link_obj(obj, col_name)
    return obj


def add_torus(name, major_r, minor_r, loc, rot, col_name, mat, maj_seg=40, min_seg=12):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=maj_seg,
        minor_segments=min_seg,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    link_obj(obj, col_name)
    return obj


def add_cable(name, points, radius, col_name, mat, resolution=10, bevel_res=4):
    curve_data = bpy.data.curves.new(name + "_Curve", type='CURVE')
    curve_data.dimensions = '3D'
    curve_data.resolution_u = resolution
    curve_data.bevel_depth = radius
    curve_data.bevel_resolution = bevel_res
    curve_data.use_fill_caps = True

    spline = curve_data.splines.new(type='NURBS')
    spline.points.add(len(points) - 1)
    for i, pt in enumerate(points):
        spline.points[i].co = (pt[0], pt[1], pt[2], 1.0)
    spline.use_endpoint_u = True
    spline.order_u = min(4, len(points))

    obj = bpy.data.objects.new(name, curve_data)
    obj.data.materials.append(mat)
    link_obj(obj, col_name)
    return obj


def set_smooth(obj):
    if obj.type == 'MESH' and obj.data.polygons:
        obj.data.polygons.foreach_set('use_smooth', [True] * len(obj.data.polygons))
        obj.data.update()


# ---------------------------------------------------------------------------
# Materials palette
# ---------------------------------------------------------------------------
MAT_FLOOR = make_wood_floor_mat()
MAT_DESK_WOOD = make_desk_wood_mat()
MAT_WALL_UPPER = make_wall_mat("Mat_WallUpper", (0.86, 0.82, 0.72), noise_strength=0.03, roughness=0.82)
MAT_WALL_LOWER = make_wall_mat("Mat_WallLower", (0.36, 0.49, 0.46), noise_strength=0.025, roughness=0.70)
MAT_TRIM_DARK = make_mat("Mat_TrimDark", (0.19, 0.12, 0.07), roughness=0.45)
MAT_CEILING = make_wall_mat("Mat_Ceiling", (0.90, 0.89, 0.85), noise_strength=0.02, roughness=0.88)

MAT_STEEL_DARK = make_mat("Mat_SteelDark", (0.16, 0.18, 0.21), metallic=0.82, roughness=0.35)
MAT_ALUM = make_mat("Mat_Aluminum", (0.68, 0.71, 0.74), metallic=0.88, roughness=0.28)
MAT_WINDOW_FRAME = make_mat("Mat_WindowFrame", (0.17, 0.20, 0.23), metallic=0.65, roughness=0.38)
MAT_DOOR_WOOD = make_mat("Mat_DoorWood", (0.38, 0.24, 0.13), roughness=0.45)
MAT_GLASS = make_mat("Mat_Glass", (0.86, 0.94, 0.99), roughness=0.06, transmission=0.92, alpha=0.22, ior=1.45)

MAT_LAPTOP_BODY = make_mat("Mat_LaptopBody", (0.10, 0.11, 0.13), metallic=0.78, roughness=0.28)
MAT_LAPTOP_KEY = make_mat("Mat_LaptopKey", (0.05, 0.05, 0.06), roughness=0.55)
MAT_RGB_CYAN = make_mat("Mat_RGB_Cyan", (0.1, 0.9, 1.0), emission=(0.1, 0.9, 1.0), emission_strength=3.2, roughness=0.2)
MAT_RGB_MAGENTA = make_mat("Mat_RGB_Magenta", (1.0, 0.15, 0.72), emission=(1.0, 0.15, 0.72), emission_strength=3.0, roughness=0.2)
MAT_LED_RED = make_mat("Mat_LED_Red", (1.0, 0.15, 0.08), emission=(1.0, 0.18, 0.06), emission_strength=6.5, roughness=0.2)
MAT_LED_ORANGE = make_mat("Mat_LED_Orange", (1.0, 0.42, 0.06), emission=(1.0, 0.45, 0.08), emission_strength=5.5, roughness=0.2)
MAT_LED_GREEN = make_mat("Mat_LED_Green", (0.15, 1.0, 0.35), emission=(0.15, 1.0, 0.35), emission_strength=5.0, roughness=0.2)
MAT_LED_CYAN = make_mat("Mat_LED_Cyan", (0.12, 0.92, 1.0), emission=(0.12, 0.92, 1.0), emission_strength=5.5, roughness=0.2)

MAT_STRIP_CREAM = make_mat("Mat_StripCream", (0.87, 0.84, 0.78), roughness=0.38)
MAT_SOCKET_DARK = make_mat("Mat_SocketDark", (0.06, 0.06, 0.07), roughness=0.65)
MAT_PLUG_BLACK = make_mat("Mat_PlugBlack", (0.07, 0.075, 0.085), roughness=0.45)
MAT_TAPE_YELLOW = make_mat("Mat_TapeYellow", (0.94, 0.78, 0.18), roughness=0.42, alpha=0.88)
MAT_TAPE_SILVER = make_mat("Mat_TapeSilver", (0.64, 0.67, 0.70), metallic=0.35, roughness=0.46)

MAT_CABLE_ORANGE = make_mat("Mat_CableOrange", (1.0, 0.31, 0.02), roughness=0.34, specular=0.6)
MAT_CABLE_YELLOW = make_mat("Mat_CableYellow", (0.96, 0.71, 0.03), roughness=0.36, specular=0.55)
MAT_CABLE_BLACK = make_mat("Mat_CableBlack", (0.09, 0.10, 0.12), roughness=0.35, specular=0.55)
MAT_CABLE_CYAN = make_mat("Mat_CableCyan", (0.02, 0.72, 0.86), roughness=0.32, specular=0.6)

MAT_LIGHT_DIFFUSER = make_mat("Mat_LightDiffuser", (1.0, 0.96, 0.88), emission=(1.0, 0.95, 0.86), emission_strength=4.5, roughness=0.25)
MAT_ROUTER_WHITE = make_mat("Mat_RouterWhite", (0.88, 0.90, 0.93), roughness=0.28)
MAT_WIFI_RING = make_mat("Mat_WiFiRing", (0.10, 0.92, 1.0), emission=(0.10, 0.92, 1.0), emission_strength=3.6, alpha=0.34, roughness=0.2)
MAT_HAZARD_YELLOW = make_mat("Mat_HazardYellow", (0.96, 0.78, 0.06), roughness=0.4)
MAT_CORK = make_wall_mat("Mat_Cork", (0.58, 0.40, 0.22), noise_strength=0.06, roughness=0.88)
MAT_LOCKER = make_mat("Mat_Locker", (0.28, 0.38, 0.44), metallic=0.45, roughness=0.42)
MAT_PAPER_WHITE = make_mat("Mat_PaperWhite", (0.93, 0.91, 0.86), roughness=0.78)
MAT_PAPER_BLUE = make_mat("Mat_PaperBlue", (0.52, 0.72, 0.90), roughness=0.75)
MAT_PAPER_PINK = make_mat("Mat_PaperPink", (0.92, 0.56, 0.62), roughness=0.75)
MAT_PAPER_YELLOW = make_mat("Mat_PaperYellow", (0.96, 0.88, 0.45), roughness=0.75)
MAT_MUG_CREAM = make_mat("Mat_MugCream", (0.86, 0.30, 0.22), roughness=0.25)

MAT_SPACE_SCREEN = make_image_screen_mat("Mat_SpaceShooterScreen", build_space_shooter_image(), emission_strength=2.6, closest=True)
MAT_CHALKBOARD = make_image_screen_mat("Mat_Chalkboard", build_chalkboard_image(), emission_strength=0.08, closest=False, base_color=(0.08, 0.20, 0.14, 1.0), roughness=0.86)
# Also wire chalkboard color into Base Color so it responds naturally to sunlight!
cb_bsdf = get_bsdf(MAT_CHALKBOARD)
cb_tex = next(n for n in MAT_CHALKBOARD.node_tree.nodes if n.type == 'TEX_IMAGE')
MAT_CHALKBOARD.node_tree.links.new(cb_tex.outputs['Color'], cb_bsdf.inputs['Base Color'])

MAT_MONITOR_CYAN = make_image_screen_mat("Mat_MonitorCyan", build_monitor_ui_image((0.15, 0.92, 1.0), 12), emission_strength=2.0)
MAT_MONITOR_AMBER = make_image_screen_mat("Mat_MonitorAmber", build_monitor_ui_image((1.0, 0.68, 0.15), 24), emission_strength=1.8)
MAT_MONITOR_GREEN = make_image_screen_mat("Mat_MonitorGreen", build_monitor_ui_image((0.25, 0.98, 0.48), 36), emission_strength=1.8)

# Teacher materials
MAT_SKIN = make_mat("Mat_Skin", (0.86, 0.68, 0.54), roughness=0.62)
MAT_HAIR = make_mat("Mat_Hair", (0.14, 0.11, 0.09), roughness=0.72)
MAT_BLAZER = make_mat("Mat_Blazer", (0.11, 0.15, 0.25), roughness=0.78)
MAT_SHIRT = make_mat("Mat_Shirt", (0.93, 0.93, 0.95), roughness=0.72)
MAT_TIE = make_mat("Mat_Tie", (0.68, 0.09, 0.12), roughness=0.62)
MAT_TROUSERS = make_mat("Mat_Trousers", (0.13, 0.14, 0.17), roughness=0.82)
MAT_SHOES = make_mat("Mat_Shoes", (0.06, 0.05, 0.045), roughness=0.35)
MAT_VISION_CONE = make_mat("Mat_VisionCone", (1.0, 0.26, 0.10), emission=(1.0, 0.24, 0.08), emission_strength=2.2, alpha=0.23, roughness=0.4)


# ---------------------------------------------------------------------------
# 1. Classroom Shell (Room, BackWall, Ceiling)
# ---------------------------------------------------------------------------
def build_classroom_shell():
    # Floor (X in [-4.2, 4.2], Y in [-5.0, 5.0], top surface at Z=0.0)
    add_box("Floor", (8.6, 10.2, 0.12), (0.0, 0.0, -0.06), "Room", MAT_FLOOR)

    # Front wall (Y = +5.0)
    add_box("FrontWall_Lower", (8.6, 0.16, 1.10), (0.0, 5.08, 0.55), "Room", MAT_WALL_LOWER)
    add_box("FrontWall_Upper", (8.6, 0.16, 2.10), (0.0, 5.08, 2.15), "Room", MAT_WALL_UPPER)
    add_box("FrontWall_Base", (8.4, 0.04, 0.10), (0.0, 4.98, 0.05), "Room", MAT_TRIM_DARK)
    add_box("FrontWall_Rail", (8.4, 0.05, 0.05), (0.0, 4.98, 1.10), "Room", MAT_TRIM_DARK)

    # Right wall (X = +4.2)
    add_box("RightWall_Lower", (0.16, 10.2, 1.10), (4.28, 0.0, 0.55), "Room", MAT_WALL_LOWER)
    add_box("RightWall_Upper", (0.16, 10.2, 2.10), (4.28, 0.0, 2.15), "Room", MAT_WALL_UPPER)
    add_box("RightWall_Base", (0.04, 10.0, 0.10), (4.18, 0.0, 0.05), "Room", MAT_TRIM_DARK)
    add_box("RightWall_Rail", (0.05, 10.0, 0.05), (4.18, 0.0, 1.10), "Room", MAT_TRIM_DARK)

    # Left wall (X = -4.2) with 3 REAL recessed window openings at Y=-2.6, 0.0, +2.6
    # Opening size: width=1.5m (half=0.75), Z in [0.95, 2.55]
    win_centers = [-2.6, 0.0, 2.6]
    win_w = 1.50
    win_z0, win_z1 = 0.95, 2.55
    wall_t = 0.22
    wx = -4.20 - wall_t * 0.5

    # Continuous band below windows (Z=0..0.95)
    add_box("LeftWall_Bottom", (wall_t, 10.2, win_z0), (wx, 0.0, win_z0 * 0.5), "Room", MAT_WALL_LOWER)
    # Continuous band above windows (Z=2.55..3.20)
    top_h = 3.20 - win_z1
    add_box("LeftWall_Top", (wall_t, 10.2, top_h), (wx, 0.0, win_z1 + top_h * 0.5), "Room", MAT_WALL_UPPER)

    # Piers between windows
    pier_ranges = [
        (-5.10, win_centers[0] - win_w * 0.5),
        (win_centers[0] + win_w * 0.5, win_centers[1] - win_w * 0.5),
        (win_centers[1] + win_w * 0.5, win_centers[2] - win_w * 0.5),
        (win_centers[2] + win_w * 0.5, 5.10),
    ]
    for i, (y0, y1) in enumerate(pier_ranges):
        cy = 0.5 * (y0 + y1)
        sy = y1 - y0
        add_box(f"LeftWall_PierLow_{i}", (wall_t, sy, 1.10 - win_z0), (wx, cy, win_z0 + (1.10 - win_z0) * 0.5), "Room", MAT_WALL_LOWER)
        add_box(f"LeftWall_PierUp_{i}", (wall_t, sy, win_z1 - 1.10), (wx, cy, 1.10 + (win_z1 - 1.10) * 0.5), "Room", MAT_WALL_UPPER)
        add_box(f"LeftWall_PierRail_{i}", (0.05, sy, 0.05), (-4.18, cy, 1.10), "Room", MAT_TRIM_DARK)

    add_box("LeftWall_Base", (0.04, 10.0, 0.10), (-4.18, 0.0, 0.05), "Room", MAT_TRIM_DARK)

    # Window frames, mullions, wooden sills
    for i, yc in enumerate(win_centers):
        cz = 0.5 * (win_z0 + win_z1)
        zh = win_z1 - win_z0
        # Outer frame
        add_box(f"WinFrame_Bot_{i}", (0.14, win_w, 0.05), (wx, yc, win_z0 + 0.025), "Room", MAT_WINDOW_FRAME)
        add_box(f"WinFrame_Top_{i}", (0.14, win_w, 0.05), (wx, yc, win_z1 - 0.025), "Room", MAT_WINDOW_FRAME)
        add_box(f"WinFrame_L_{i}", (0.14, 0.05, zh), (wx, yc - win_w * 0.5 + 0.025, cz), "Room", MAT_WINDOW_FRAME)
        add_box(f"WinFrame_R_{i}", (0.14, 0.05, zh), (wx, yc + win_w * 0.5 - 0.025, cz), "Room", MAT_WINDOW_FRAME)
        # Mullions
        add_box(f"WinMullion_V_{i}", (0.05, 0.04, zh - 0.1), (wx, yc, cz), "Room", MAT_WINDOW_FRAME)
        add_box(f"WinMullion_H_{i}", (0.05, win_w - 0.1, 0.04), (wx, yc, cz + 0.12), "Room", MAT_WINDOW_FRAME)
        # Wooden interior sill
        add_box(f"WinSill_{i}", (0.30, win_w + 0.12, 0.04), (-4.17, yc, win_z0 - 0.01), "Room", MAT_TRIM_DARK, bevel=0.006)

    # Back wall (Y = -5.0) placed in BackWall collection so Cam 3 can hide cleanly
    add_box("BackWall_Lower", (8.6, 0.16, 1.10), (0.0, -5.08, 0.55), "BackWall", MAT_WALL_LOWER)
    add_box("BackWall_Upper", (8.6, 0.16, 2.10), (0.0, -5.08, 2.15), "BackWall", MAT_WALL_UPPER)
    add_box("BackWall_Base", (8.4, 0.04, 0.10), (0.0, -4.98, 0.05), "BackWall", MAT_TRIM_DARK)
    add_box("BackWall_Rail", (8.4, 0.05, 0.05), (0.0, -4.98, 1.10), "BackWall", MAT_TRIM_DARK)

    # Back wall cork bulletin board
    add_box("CorkBoard_Frame", (2.88, 0.06, 1.18), (-0.4, -4.95, 1.85), "BackWall", MAT_TRIM_DARK, bevel=0.008)
    add_box("CorkBoard_Panel", (2.74, 0.04, 1.04), (-0.4, -4.93, 1.85), "BackWall", MAT_CORK)
    paper_mats = [MAT_PAPER_WHITE, MAT_PAPER_BLUE, MAT_PAPER_PINK, MAT_PAPER_YELLOW]
    for pi in range(9):
        px = -1.45 + (pi % 5) * 0.52 + rng.uniform(-0.08, 0.08)
        pz = 1.62 + (pi // 5) * 0.42 + rng.uniform(-0.06, 0.06)
        add_box(f"BulletinNote_{pi}", (0.24, 0.01, 0.30), (px, -4.90, pz), "BackWall", paper_mats[pi % 4], rot=(0, rng.uniform(-0.08, 0.08), 0))

    # Low steel storage lockers along back-right corner
    for li in range(3):
        lx = 2.45 + li * 0.52
        add_box(f"Locker_{li}", (0.50, 0.48, 1.38), (lx, -4.74, 0.69), "BackWall", MAT_LOCKER, bevel=0.008)
        add_box(f"LockerHandle_{li}", (0.03, 0.03, 0.14), (lx + 0.16, -4.49, 0.92), "BackWall", MAT_ALUM)

    # Front raised teacher platform
    add_box("TeacherPlatform", (5.6, 1.8, 0.16), (0.0, 4.10, 0.08), "Room", MAT_TRIM_DARK, bevel=0.012)
    add_box("TeacherPlatform_Top", (5.52, 1.72, 0.02), (0.0, 4.10, 0.16), "Room", MAT_DESK_WOOD, bevel=0.005)

    # Chalkboard on front wall
    add_box("Chalkboard_Frame", (4.76, 0.08, 1.44), (0.0, 4.95, 1.78), "Room", MAT_TRIM_DARK, bevel=0.01)
    add_uv_quad("Chalkboard_Surface", 4.60, 1.30, (0.0, 4.905, 1.78), (0.0, 0.0, 0.0), "Room", MAT_CHALKBOARD)
    # Aluminum chalk tray + chalks + eraser
    add_box("ChalkTray", (4.60, 0.11, 0.028), (0.0, 4.86, 1.11), "Room", MAT_ALUM, bevel=0.004)
    for ci, col_m in enumerate((MAT_PAPER_WHITE, MAT_PAPER_YELLOW, MAT_PAPER_PINK, MAT_PAPER_WHITE)):
        add_cylinder(f"Chalk_{ci}", 0.007, 0.075, (-1.1 + ci * 0.16, 4.85, 1.132), "Room", col_m, rot=(0.0, math.pi / 2, 0.08 * ci))
    add_box("ChalkEraser", (0.14, 0.055, 0.036), (0.95, 4.85, 1.142), "Room", MAT_STEEL_DARK, bevel=0.004)

    # Teacher podium
    add_box("Podium_Base", (0.58, 0.42, 0.04), (0.0, 3.85, 0.18), "Room", MAT_TRIM_DARK, bevel=0.005)
    add_box("Podium_Body", (0.48, 0.34, 0.96), (0.0, 3.85, 0.68), "Room", MAT_TRIM_DARK, bevel=0.008)
    add_box("Podium_Top", (0.64, 0.48, 0.04), (0.0, 3.85, 1.17), "Room", MAT_DESK_WOOD, rot=(0.12, 0.0, 0.0), bevel=0.006)
    add_box("Podium_Paper", (0.28, 0.21, 0.012), (-0.06, 3.84, 1.20), "Room", MAT_PAPER_WHITE, rot=(0.12, 0.0, 0.10))
    add_cylinder("Podium_Mug", 0.042, 0.10, (0.20, 3.82, 1.24), "Room", MAT_MUG_CREAM)

    # Right wall classroom door
    add_box("DoorFrame", (0.12, 1.06, 2.18), (4.16, 4.10, 1.09), "Room", MAT_TRIM_DARK, bevel=0.008)
    add_box("DoorPanel", (0.06, 0.94, 2.08), (4.14, 4.10, 1.04), "Room", MAT_DOOR_WOOD, bevel=0.006)
    add_box("DoorGlassFrame", (0.08, 0.42, 0.62), (4.13, 4.10, 1.56), "Room", MAT_TRIM_DARK)
    add_box("DoorGlass", (0.02, 0.36, 0.56), (4.13, 4.10, 1.56), "Room", MAT_GLASS)
    add_cylinder("DoorHandle", 0.016, 0.12, (4.09, 3.74, 0.98), "Room", MAT_ALUM, rot=(math.pi / 2, 0.0, 0.0))

    # Ceiling collection
    add_box("CeilingSlab", (8.6, 10.2, 0.14), (0.0, 0.0, 3.27), "Ceiling", MAT_CEILING)
    for fx in (-2.0, 2.0):
        for fy in (-2.8, 0.0, 2.8):
            add_box(f"LightHousing_{fx}_{fy}", (0.34, 1.28, 0.06), (fx, fy, 3.00), "Ceiling", MAT_ALUM, bevel=0.008)
            add_box(f"LightDiffuser_{fx}_{fy}", (0.28, 1.20, 0.025), (fx, fy, 2.965), "Ceiling", MAT_LIGHT_DIFFUSER)
            for ry in (-0.42, 0.42):
                add_cylinder(f"LightRod_{fx}_{fy}_{ry}", 0.008, 0.22, (fx, fy + ry, 3.12), "Ceiling", MAT_STEEL_DARK)


# ---------------------------------------------------------------------------
# 2. Infrastructure (Breaker Box, Outlets, Wi-Fi Router)
# ---------------------------------------------------------------------------
def build_infrastructure():
    # Circuit Breaker Box at (4.13, 2.20, 1.45)
    bx, by, bz = 4.13, 2.20, 1.45
    add_box("Breaker_Cabinet", (0.14, 0.48, 0.64), (bx, by, bz), "Infrastructure", MAT_ALUM, bevel=0.012)
    add_box("Breaker_Door", (0.025, 0.42, 0.56), (bx - 0.072, by, bz), "Infrastructure", MAT_STEEL_DARK, bevel=0.006)
    add_box("Breaker_Recess", (0.03, 0.30, 0.28), (bx - 0.082, by, bz - 0.02), "Infrastructure", MAT_SOCKET_DARK)

    # 8 toggle breaker switches
    for i in range(8):
        sy = by - 0.11 + (i % 4) * 0.073
        sz = bz + 0.04 if i < 4 else bz - 0.07
        add_box(f"BreakerSwitch_{i}", (0.035, 0.042, 0.024), (bx - 0.095, sy, sz), "Infrastructure", MAT_PLUG_BLACK, rot=(0.0, -0.25 if i % 3 == 0 else 0.25, 0.0))

    # Warning LED (red) + green status LEDs
    add_sphere("Breaker_RedLED", 0.014, (bx - 0.092, by - 0.12, bz + 0.20), "Infrastructure", MAT_LED_RED)
    add_sphere("Breaker_GreenLED1", 0.011, (bx - 0.092, by - 0.05, bz + 0.20), "Infrastructure", MAT_LED_GREEN)
    add_sphere("Breaker_GreenLED2", 0.011, (bx - 0.092, by + 0.01, bz + 0.20), "Infrastructure", MAT_LED_GREEN)
    # Hazard stripe plaque
    add_box("Breaker_Hazard", (0.01, 0.24, 0.08), (bx - 0.088, by + 0.06, bz - 0.21), "Infrastructure", MAT_HAZARD_YELLOW)
    for si in range(4):
        add_box(f"Breaker_Stripe_{si}", (0.012, 0.022, 0.075), (bx - 0.090, by - 0.01 + si * 0.05, bz - 0.21), "Infrastructure", MAT_PLUG_BLACK, rot=(0.45, 0.0, 0.0))

    # Conduit pipes down to right wall outlet box at (4.15, 1.60, 0.35)
    add_cylinder("Conduit_MainV", 0.016, 1.02, (4.15, 2.08, 0.66), "Infrastructure", MAT_STEEL_DARK)
    add_cylinder("Conduit_SubV", 0.013, 0.82, (4.15, 2.24, 0.78), "Infrastructure", MAT_STEEL_DARK)
    add_box("Conduit_Elbow", (0.04, 0.56, 0.04), (4.15, 1.84, 0.35), "Infrastructure", MAT_STEEL_DARK, bevel=0.006)

    # Wall outlet boxes
    for name, (ox, oy, oz) in (
        ("Outlet_RightMain", (4.15, 1.60, 0.35)),
        ("Outlet_RightBack", (4.15, -2.00, 0.35)),
        ("Outlet_LeftBack", (-4.15, -2.00, 0.35)),
    ):
        side = -1.0 if ox > 0 else 1.0
        add_box(name, (0.06, 0.14, 0.16), (ox, oy, oz), "Infrastructure", MAT_STRIP_CREAM, bevel=0.008)
        for sz in (-0.032, 0.032):
            add_box(f"{name}_Sock_{sz:.2f}", (0.02, 0.05, 0.038), (ox + side * 0.026, oy, oz + sz), "Infrastructure", MAT_SOCKET_DARK)

    # Campus Wi-Fi Router at (4.08, -0.80, 2.55)
    rx, ry, rz = 4.08, -0.80, 2.55
    add_box("WiFiRouter_Body", (0.12, 0.34, 0.065), (rx, ry, rz), "Infrastructure", MAT_ROUTER_WHITE, bevel=0.012)
    add_box("WiFiRouter_Front", (0.02, 0.28, 0.038), (rx - 0.056, ry, rz), "Infrastructure", MAT_STEEL_DARK)
    # 3 angled black antennas
    for ai, (ay, ang) in enumerate(((-0.12, -0.22), (0.0, 0.0), (0.12, 0.22))):
        add_cylinder(f"WiFiRouter_Ant_{ai}", 0.010, 0.24, (rx - 0.01, ry + ay, rz + 0.13), "Infrastructure", MAT_PLUG_BLACK, rot=(ang, -0.18, 0.0))
    # Router LED dots
    for li, mat_l in enumerate((MAT_LED_CYAN, MAT_LED_CYAN, MAT_LED_ORANGE, MAT_LED_GREEN)):
        add_sphere(f"WiFiRouter_LED_{li}", 0.008, (rx - 0.068, ry - 0.08 + li * 0.05, rz), "Infrastructure", mat_l)
    # 3 concentric translucent cyan signal rings radiating toward the room
    for ri, rad in enumerate((0.28, 0.48, 0.70)):
        ring = add_torus(
            f"WiFiRing_{ri}",
            rad,
            0.009,
            (rx - 0.12 - ri * 0.14, ry, rz - 0.02 - ri * 0.05),
            (0.0, math.pi * 0.42, 0.0),
            "Infrastructure",
            MAT_WIFI_RING,
        )
        set_smooth(ring)


# ---------------------------------------------------------------------------
# 3. Student Desks & Chairs + Hero Workstation Kit
# ---------------------------------------------------------------------------
def build_student_desk(prefix, x, y, col_name):
    # Top surface at Z=0.75, thickness 0.03
    add_box(f"{prefix}_DeskTop", (0.78, 0.54, 0.03), (x, y, 0.735), col_name, MAT_DESK_WOOD, bevel=0.008)
    # Under-desk shelf at Z=0.58
    add_box(f"{prefix}_Shelf", (0.64, 0.38, 0.02), (x, y + 0.02, 0.58), col_name, MAT_STEEL_DARK, bevel=0.004)
    # Front privacy bar
    add_box(f"{prefix}_Modesty", (0.68, 0.02, 0.18), (x, y + 0.21, 0.64), col_name, MAT_STEEL_DARK, bevel=0.003)
    # 4 steel tube legs resting EXACTLY at Z=0.0 -> center Z=0.36, height=0.72
    for lx in (-0.33, 0.33):
        for ly in (-0.21, 0.21):
            add_cylinder(f"{prefix}_Leg_{lx:.2f}_{ly:.2f}", 0.017, 0.72, (x + lx, y + ly, 0.36), col_name, MAT_STEEL_DARK)
            add_cylinder(f"{prefix}_Foot_{lx:.2f}_{ly:.2f}", 0.021, 0.016, (x + lx, y + ly, 0.008), col_name, MAT_PLUG_BLACK)


def build_student_chair(prefix, x, y, col_name, yaw=0.0):
    # Helper to rotate offsets around chair center (x, y)
    c, s = math.cos(yaw), math.sin(yaw)

    def place(ox, oy, oz):
        return (x + ox * c - oy * s, y + ox * s + oy * c, oz)

    # Seat top at Z=0.44
    add_box(f"{prefix}_Seat", (0.40, 0.38, 0.028), place(0.0, 0.0, 0.426), col_name, MAT_DESK_WOOD, rot=(0.0, 0.0, yaw), bevel=0.008)
    # 4 steel legs resting EXACTLY at Z=0.0 -> center Z=0.21, height=0.42
    for lx in (-0.17, 0.17):
        for ly in (-0.16, 0.16):
            add_cylinder(f"{prefix}_CLeg_{lx:.2f}_{ly:.2f}", 0.012, 0.42, place(lx, ly, 0.21), col_name, MAT_STEEL_DARK)
    # Back uprights rising to Z=0.78
    for lx in (-0.17, 0.17):
        add_cylinder(f"{prefix}_BackPost_{lx:.2f}", 0.012, 0.36, place(lx, -0.17, 0.60), col_name, MAT_STEEL_DARK)
    # Backrest wooden panel
    add_box(f"{prefix}_Backrest", (0.40, 0.028, 0.18), place(0.0, -0.17, 0.71), col_name, MAT_DESK_WOOD, rot=(0.0, 0.0, yaw), bevel=0.008)


def build_power_strip(prefix, loc, yaw, col_name, num_plugs=3, tape=False, overload=False):
    px, py, pz = loc
    c, s = math.cos(yaw), math.sin(yaw)

    def wpos(ox, oy, oz):
        return (px + ox * c - oy * s, py + ox * s + oy * c, pz + oz)

    # Main beveled molded body (0.26 x 0.068 x 0.036, bottom resting at pz)
    add_box(f"{prefix}_Body", (0.068, 0.26, 0.036), wpos(0.0, 0.0, 0.018), col_name, MAT_STRIP_CREAM, rot=(0.0, 0.0, yaw), bevel=0.006)
    # 6 dark recessed sockets
    for i in range(6):
        sy = -0.088 + i * 0.032
        add_box(f"{prefix}_Socket_{i}", (0.038, 0.022, 0.008), wpos(0.0, sy, 0.035), col_name, MAT_SOCKET_DARK, rot=(0.0, 0.0, yaw))
    # Glowing red/orange rocker power switch
    sw_mat = MAT_LED_RED if overload else MAT_LED_ORANGE
    add_box(f"{prefix}_Switch", (0.030, 0.022, 0.014), wpos(0.0, 0.105, 0.037), col_name, sw_mat, rot=(0.0, 0.0, yaw), bevel=0.002)
    # Tiny overload LED
    add_sphere(f"{prefix}_LED", 0.0055, wpos(0.020, 0.105, 0.038), col_name, MAT_LED_RED if overload else MAT_LED_ORANGE)

    # Chunky plugged-in black adapters
    plug_indices = [0, 2, 4][:num_plugs]
    plug_world_tops = []
    for idx, si in enumerate(plug_indices):
        sy = -0.088 + si * 0.032
        h = 0.038 if idx % 2 == 0 else 0.030
        add_box(f"{prefix}_Plug_{idx}", (0.036, 0.028, h), wpos(0.0, sy, 0.036 + h * 0.5), col_name, MAT_PLUG_BLACK, rot=(0.0, 0.0, yaw), bevel=0.004)
        plug_world_tops.append(wpos(0.0, sy, 0.036 + h))

    # Optional tape strips holding power strip to desk edge
    if tape:
        add_box(f"{prefix}_Tape1", (0.10, 0.024, 0.004), wpos(0.0, -0.10, 0.037), col_name, MAT_TAPE_YELLOW, rot=(0.0, 0.0, yaw + 0.12))
        add_box(f"{prefix}_Tape2", (0.10, 0.024, 0.004), wpos(0.0, 0.055, 0.037), col_name, MAT_TAPE_SILVER, rot=(0.0, 0.0, yaw - 0.10))

    return plug_world_tops


def build_laptop(prefix, loc, yaw, col_name, screen_mat, rgb_strip=False, lid_deg=112.0):
    lx, ly, lz = loc
    c, s = math.cos(yaw), math.sin(yaw)

    def wpos(ox, oy, oz):
        return (lx + ox * c - oy * s, ly + ox * s + oy * c, lz + oz)

    # Base (0.36 x 0.25 x 0.022), bottom at lz
    add_box(f"{prefix}_Base", (0.36, 0.25, 0.022), wpos(0.0, 0.0, 0.011), col_name, MAT_LAPTOP_BODY, rot=(0.0, 0.0, yaw), bevel=0.004)
    # Trackpad
    add_box(f"{prefix}_Trackpad", (0.105, 0.068, 0.003), wpos(0.0, -0.072, 0.0225), col_name, MAT_STEEL_DARK, rot=(0.0, 0.0, yaw))
    # Key rows
    for kr in range(4):
        ky = -0.015 + kr * 0.028
        add_box(f"{prefix}_KeyRow_{kr}", (0.295, 0.021, 0.005), wpos(0.0, ky, 0.0235), col_name, MAT_LAPTOP_KEY, rot=(0.0, 0.0, yaw), bevel=0.001)
    if rgb_strip:
        add_box(f"{prefix}_RGBFront", (0.30, 0.008, 0.005), wpos(0.0, -0.122, 0.008), col_name, MAT_RGB_CYAN, rot=(0.0, 0.0, yaw))
        add_box(f"{prefix}_RGBKeys", (0.305, 0.006, 0.003), wpos(0.0, 0.088, 0.0225), col_name, MAT_RGB_MAGENTA, rot=(0.0, 0.0, yaw))

    # Hinge at rear of base (+0.120 in local Y, +0.020 in local Z)
    tilt = math.radians(lid_deg - 90.0)  # tilted backward from vertical (+Y direction)
    lid_len = 0.235
    half = lid_len * 0.5
    lid_center_local_y = 0.118 + math.sin(tilt) * half
    lid_center_local_z = 0.020 + math.cos(tilt) * half

    # Lid rotation: rotate around local X by -tilt so top leans toward +Y!
    lid_rot = Euler((-tilt, 0.0, yaw), 'XYZ')
    add_box(f"{prefix}_Lid", (0.356, 0.012, lid_len), wpos(0.0, lid_center_local_y, lid_center_local_z), col_name, MAT_LAPTOP_BODY, rot=lid_rot, bevel=0.003)

    # Screen quad slightly in front of lid (-Y local normal)
    normal_off = 0.0072
    scr_y = lid_center_local_y - math.cos(tilt) * normal_off
    scr_z = lid_center_local_z + math.sin(tilt) * normal_off
    add_uv_quad(f"{prefix}_Screen", 0.326, 0.204, wpos(0.0, scr_y, scr_z), lid_rot, col_name, screen_mat)


def build_all_desks_and_hero():
    cols_x = [-2.4, 0.0, 2.4]
    rows_y = [1.8, 0.2, -1.4, -3.0]

    for r_idx, ry in enumerate(rows_y):
        for c_idx, cx in enumerate(cols_x):
            is_hero = (c_idx == 1 and r_idx == 3)
            col_name = "HeroWorkstation" if is_hero else "Furniture"
            prefix = "Hero" if is_hero else f"Desk_R{r_idx}C{c_idx}"
            build_student_desk(prefix, cx, ry, col_name)

            if is_hero:
                # Scoot hero chair slightly back & angled so camera sightline is wide open
                build_student_chair(prefix, cx - 0.14, ry - 0.56, col_name, yaw=0.18)
            else:
                cyaw = rng.uniform(-0.10, 0.10)
                cslide = rng.uniform(-0.08, 0.04)
                build_student_chair(prefix, cx + rng.uniform(-0.03, 0.03), ry - 0.43 + cslide, col_name, yaw=cyaw)

    # ---- Hero Workstation Kit contents on (0.0, -3.0, 0.75) ----
    z_top = 0.75
    build_laptop("HeroLaptop", (-0.08, -2.96, z_top), 0.14, "HeroWorkstation", MAT_SPACE_SCREEN, rgb_strip=True, lid_deg=110.0)

    # Hero overloaded 6-socket power strip on right edge
    hero_plugs = build_power_strip("HeroPowerStrip", (0.29, -3.06, z_top), -0.32, "HeroWorkstation", num_plugs=3, tape=True, overload=True)

    # Chunky laptop power brick
    add_box("HeroPowerBrick", (0.056, 0.118, 0.030), (0.14, -2.86, z_top + 0.015), "HeroWorkstation", MAT_PLUG_BLACK, rot=(0.0, 0.0, -0.22), bevel=0.004)
    add_sphere("HeroPowerBrick_LED", 0.005, (0.155, -2.81, z_top + 0.031), "HeroWorkstation", MAT_LED_GREEN)

    # Portable power bank (cleanly separated on front-left corner)
    add_box("HeroPowerBank", (0.072, 0.132, 0.022), (-0.31, -3.14, z_top + 0.011), "HeroWorkstation", MAT_STEEL_DARK, rot=(0.0, 0.0, 0.25), bevel=0.005)
    for di in range(4):
        add_sphere(f"HeroPowerBank_LED_{di}", 0.0042, (-0.325 + di * 0.011, -3.09, z_top + 0.023), "HeroWorkstation", MAT_LED_CYAN)

    # Smartphone cleanly clear of laptop left edge
    add_box("HeroPhone", (0.072, 0.148, 0.010), (-0.35, -2.88, z_top + 0.005), "HeroWorkstation", MAT_PLUG_BLACK, rot=(0.0, 0.0, -0.22), bevel=0.003)
    add_uv_quad("HeroPhone_Screen", 0.062, 0.130, (-0.35, -2.88, z_top + 0.0108), (-math.pi / 2, 0.0, -0.22), "HeroWorkstation", MAT_MONITOR_CYAN)

    # Small spiral notebook & pen tucked cleanly in front-center-right
    add_box("HeroNotebook", (0.145, 0.185, 0.014), (0.15, -3.15, z_top + 0.007), "HeroWorkstation", MAT_PAPER_BLUE, rot=(0.0, 0.0, 0.16), bevel=0.002)
    add_cylinder("HeroPen", 0.005, 0.135, (0.155, -3.13, z_top + 0.019), "HeroWorkstation", MAT_MUG_CREAM, rot=(0.0, math.pi / 2, 0.55))

    # Short cables inside HeroWorkstation kit routed cleanly on desk surface
    add_cable(
        "HeroCable_StripToBrick",
        [hero_plugs[0], (0.28, -2.99, z_top + 0.036), (0.25, -2.94, z_top + 0.012), (0.19, -2.91, z_top + 0.010), (0.15, -2.90, z_top + 0.013)],
        0.0055,
        "HeroWorkstation",
        MAT_CABLE_BLACK,
    )
    add_cable(
        "HeroCable_BrickToLaptop",
        [(0.12, -2.84, z_top + 0.014), (0.09, -2.85, z_top + 0.009), (0.08, -2.88, z_top + 0.012)],
        0.0045,
        "HeroWorkstation",
        MAT_CABLE_BLACK,
    )
    # Orange cable loops neatly along front edge AROUND the notebook to the power bank
    add_cable(
        "HeroCable_StripToBank",
        [
            hero_plugs[1],
            (0.32, -3.16, z_top + 0.025),
            (0.28, -3.24, z_top + 0.008),
            (0.10, -3.255, z_top + 0.007),
            (-0.14, -3.24, z_top + 0.007),
            (-0.27, -3.19, z_top + 0.009),
        ],
        0.0045,
        "HeroWorkstation",
        MAT_CABLE_ORANGE,
    )
    add_cable(
        "HeroCable_BankToPhone",
        [(-0.33, -3.07, z_top + 0.009), (-0.37, -3.01, z_top + 0.007), (-0.34, -2.95, z_top + 0.008)],
        0.0035,
        "HeroWorkstation",
        MAT_CABLE_CYAN,
    )
    # Short dangling feed cable from hero strip down along hero right desk leg to floor
    add_cable(
        "HeroCable_FeedToFloor",
        [hero_plugs[2], (0.37, -3.10, z_top + 0.02), (0.38, -3.18, z_top - 0.08), (0.34, -3.21, 0.42), (0.34, -3.21, 0.04), (0.38, -3.08, 0.013)],
        0.0095,
        "HeroWorkstation",
        MAT_CABLE_ORANGE,
    )


# ---------------------------------------------------------------------------
# 4. Other Classroom Devices (Mini-ITX PC + Secondary Laptops/Books)
# ---------------------------------------------------------------------------
def build_devices():
    z_top = 0.75
    # Smuggled Mini-ITX Desktop PC Tower at (2.4, -1.4, 0.75)
    add_box("MiniITX_Tower", (0.21, 0.36, 0.31), (2.62, -1.36, z_top + 0.155), "Devices", MAT_STEEL_DARK, bevel=0.010)
    add_box("MiniITX_GlassSide", (0.012, 0.28, 0.23), (2.51, -1.36, z_top + 0.155), "Devices", MAT_GLASS)
    fan = add_torus("MiniITX_FanRing", 0.055, 0.009, (2.528, -1.33, z_top + 0.17), (0.0, math.pi / 2, 0.0), "Devices", MAT_RGB_CYAN)
    set_smooth(fan)
    add_sphere("MiniITX_PowerLED", 0.006, (2.62, -1.54, z_top + 0.28), "Devices", MAT_LED_CYAN)

    # Monitor + keyboard + mouse
    add_box("MiniITX_StandBase", (0.14, 0.12, 0.014), (2.26, -1.26, z_top + 0.007), "Devices", MAT_STEEL_DARK, bevel=0.003)
    add_box("MiniITX_StandStem", (0.036, 0.024, 0.16), (2.26, -1.22, z_top + 0.085), "Devices", MAT_STEEL_DARK)
    add_box("MiniITX_Monitor", (0.46, 0.022, 0.28), (2.26, -1.25, z_top + 0.24), "Devices", MAT_LAPTOP_BODY, rot=(0.0, 0.0, -0.15), bevel=0.005)
    add_uv_quad("MiniITX_Screen", 0.43, 0.25, (2.256, -1.263, z_top + 0.24), (0.0, 0.0, -0.15), "Devices", MAT_MONITOR_CYAN)
    add_box("MiniITX_Keyboard", (0.28, 0.10, 0.014), (2.25, -1.48, z_top + 0.007), "Devices", MAT_LAPTOP_KEY, rot=(0.0, 0.0, -0.12), bevel=0.002)
    add_sphere("MiniITX_Mouse", 0.028, (2.43, -1.50, z_top + 0.014), "Devices", MAT_PLUG_BLACK, scale=(0.85, 1.35, 0.55))

    # Secondary laptops on 4 other desks
    build_laptop("SecLaptop_1", (-2.42, -2.96, z_top), -0.12, "Devices", MAT_MONITOR_AMBER)
    build_laptop("SecLaptop_2", (-2.38, -1.38, z_top), 0.10, "Devices", MAT_MONITOR_GREEN)
    build_laptop("SecLaptop_3", (0.02, 0.24, z_top), -0.06, "Devices", MAT_MONITOR_CYAN)
    build_laptop("SecLaptop_4", (2.36, 1.82, z_top), -0.18, "Devices", MAT_MONITOR_AMBER)

    # Textbooks / notebooks scattered on desks
    book_spots = [
        (-2.15, 1.78, MAT_PAPER_PINK),
        (-2.22, 1.78, MAT_PAPER_BLUE),
        (0.18, 1.82, MAT_PAPER_YELLOW),
        (0.22, -1.38, MAT_PAPER_BLUE),
        (-2.16, 0.18, MAT_PAPER_WHITE),
        (2.18, 0.22, MAT_PAPER_PINK),
    ]
    for bi, (bx, by, bm) in enumerate(book_spots):
        add_box(f"Book_{bi}", (0.18, 0.24, 0.024), (bx, by, z_top + 0.012 + (bi % 2) * 0.012), "Devices", bm, rot=(0.0, 0.0, rng.uniform(-0.25, 0.25)), bevel=0.002)


# ---------------------------------------------------------------------------
# 5. Unauthorized Cable Grid (Cablefield)
# ---------------------------------------------------------------------------
def build_cablefield():
    # 3 Daisy-chained Floor Power Strips resting cleanly at Z=0.0
    s1_plugs = build_power_strip("FloorStrip_1", (3.15, 0.90, 0.0), -0.35, "Cablefield", num_plugs=3, overload=False)
    s2_plugs = build_power_strip("FloorStrip_2", (1.25, -0.65, 0.0), 0.55, "Cablefield", num_plugs=3, overload=True)
    s3_plugs = build_power_strip("FloorStrip_3", (0.95, -2.45, 0.0), 0.22, "Cablefield", num_plugs=2, overload=True)

    # Main Trunk (Safety Orange, heavy cord resting at Z=0.013)
    # Right wall outlet (4.15, 1.60, 0.35) -> floor -> FloorStrip_1
    add_cable(
        "Cable_Trunk_WallToS1",
        [
            (4.12, 1.60, 0.35),
            (4.06, 1.60, 0.16),
            (4.04, 1.56, 0.014),
            (3.75, 1.32, 0.014),
            (3.40, 1.05, 0.014),
            (3.15, 0.90, 0.018),
        ],
        0.0125,
        "Cablefield",
        MAT_CABLE_ORANGE,
    )
    # FloorStrip_1 -> FloorStrip_2 (across right aisle)
    add_cable(
        "Cable_Trunk_S1ToS2",
        [
            s1_plugs[0],
            (2.90, 0.55, 0.014),
            (2.35, 0.10, 0.014),
            (1.78, -0.32, 0.014),
            (1.42, -0.58, 0.014),
            (1.25, -0.65, 0.018),
        ],
        0.012,
        "Cablefield",
        MAT_CABLE_ORANGE,
    )
    # Flat silver duct tape strips securing trunk across the aisle at Z=0.004
    for ti, (tx, ty, tang) in enumerate(((2.38, 0.12, 0.72), (1.84, -0.28, 0.65), (1.08, -1.65, -0.25))):
        add_box(f"DuctTape_{ti}", (0.26, 0.075, 0.006), (tx, ty, 0.004), "Cablefield", MAT_TAPE_SILVER, rot=(0.0, 0.0, tang), bevel=0.001)

    # FloorStrip_2 -> FloorStrip_3
    add_cable(
        "Cable_Trunk_S2ToS3",
        [
            s2_plugs[0],
            (1.16, -1.10, 0.014),
            (1.08, -1.65, 0.014),
            (1.04, -2.08, 0.014),
            (0.95, -2.45, 0.018),
        ],
        0.0115,
        "Cablefield",
        MAT_CABLE_ORANGE,
    )
    # FloorStrip_3 -> Hero desk feed endpoint (0.38, -3.08, 0.013)
    add_cable(
        "Cable_Trunk_S3ToHero",
        [
            s3_plugs[0],
            (0.84, -2.72, 0.013),
            (0.62, -2.98, 0.013),
            (0.38, -3.08, 0.013),
        ],
        0.0105,
        "Cablefield",
        MAT_CABLE_ORANGE,
    )

    # Secondary branches
    # FloorStrip_1 -> Mini-ITX PC desk (2.4, -1.4)
    add_cable(
        "Cable_Branch_S1ToPC",
        [
            s1_plugs[1],
            (3.12, 0.25, 0.012),
            (2.96, -0.60, 0.012),
            (2.74, -1.15, 0.012),
            (2.72, -1.18, 0.42),
            (2.68, -1.24, 0.78),
        ],
        0.0095,
        "Cablefield",
        MAT_CABLE_YELLOW,
    )
    # FloorStrip_2 -> Center desk (0.0, 0.2)
    add_cable(
        "Cable_Branch_S2ToMid",
        [
            s2_plugs[1],
            (0.85, -0.45, 0.012),
            (0.42, -0.15, 0.012),
            (0.28, 0.05, 0.012),
            (0.28, 0.05, 0.45),
            (0.18, 0.20, 0.75),
        ],
        0.009,
        "Cablefield",
        MAT_CABLE_YELLOW,
    )
    # FloorStrip_2 -> Left-center desk (-2.4, -1.4)
    add_cable(
        "Cable_Branch_S2ToLeft",
        [
            s2_plugs[2],
            (0.45, -0.92, 0.012),
            (-0.65, -1.08, 0.012),
            (-1.62, -1.20, 0.012),
            (-2.08, -1.26, 0.012),
            (-2.08, -1.26, 0.42),
            (-2.22, -1.36, 0.75),
        ],
        0.009,
        "Cablefield",
        MAT_CABLE_BLACK,
    )
    # Yellow caution cable from Left wall outlet (-4.15, -2.0, 0.35) -> Back-left desk (-2.4, -3.0)
    add_cable(
        "Cable_LeftWallToBackLeft",
        [
            (-4.12, -2.00, 0.35),
            (-4.04, -2.00, 0.14),
            (-4.00, -2.05, 0.013),
            (-3.45, -2.42, 0.013),
            (-2.90, -2.78, 0.013),
            (-2.72, -2.86, 0.013),
            (-2.72, -2.86, 0.40),
            (-2.58, -2.92, 0.75),
        ],
        0.010,
        "Cablefield",
        MAT_CABLE_YELLOW,
    )
    # Cyan Cat6 Ethernet cable: router drop (4.08, -0.80) -> Mini-ITX PC & Hero desk
    add_cable(
        "Cable_Ethernet_RouterToPC",
        [
            (4.08, -0.80, 2.50),
            (4.12, -0.80, 1.35),
            (4.12, -0.82, 0.014),
            (3.45, -0.95, 0.012),
            (2.85, -1.22, 0.012),
            (2.74, -1.22, 0.45),
            (2.65, -1.28, 0.78),
        ],
        0.0085,
        "Cablefield",
        MAT_CABLE_CYAN,
    )
    add_cable(
        "Cable_Ethernet_RouterToHero",
        [
            (4.10, -0.82, 0.013),
            (3.55, -1.75, 0.011),
            (2.35, -2.18, 0.011),
            (1.18, -2.42, 0.011),
            (0.45, -2.88, 0.011),
            (0.32, -2.86, 0.40),
            (0.08, -2.92, 0.75),
        ],
        0.008,
        "Cablefield",
        MAT_CABLE_CYAN,
    )


# ---------------------------------------------------------------------------
# 6. Stylized Teacher Boss + Patrol Vision Cone
# ---------------------------------------------------------------------------
def build_teacher_boss():
    tx, ty = 1.15, 1.35
    # Aim teacher directly toward hero back-row desk (0.0, -3.0)
    dx, dy = 0.0 - tx, -3.0 - ty
    # Local +Y is forward face; rotate Z so local +Y aligns with (dx, dy)
    yaw = math.atan2(-dx, dy)
    c, s = math.cos(yaw), math.sin(yaw)

    def wp(ox, oy, oz):
        return (tx + ox * c - oy * s, ty + ox * s + oy * c, oz)

    # Shoes & legs resting cleanly at Z=0.0
    for side in (-0.11, 0.11):
        add_box(f"Teacher_Shoe_{side:.2f}", (0.11, 0.24, 0.08), wp(side, 0.04, 0.04), "TeacherBoss", MAT_SHOES, rot=(0.0, 0.0, yaw), bevel=0.02)
        add_cylinder(f"Teacher_Leg_{side:.2f}", 0.072, 0.76, wp(side, 0.0, 0.46), "TeacherBoss", MAT_TROUSERS)

    # Pelvis / waist
    add_box("Teacher_Hips", (0.34, 0.20, 0.16), wp(0.0, 0.0, 0.88), "TeacherBoss", MAT_TROUSERS, rot=(0.0, 0.0, yaw), bevel=0.045)
    # Torso blazer
    add_box("Teacher_Torso", (0.39, 0.23, 0.52), wp(0.0, 0.0, 1.20), "TeacherBoss", MAT_BLAZER, rot=(0.0, 0.0, yaw), bevel=0.065, segments=3)
    # Rounded shoulder caps
    for side in (-0.20, 0.20):
        sh = add_sphere(f"Teacher_Shoulder_{side:.2f}", 0.088, wp(side, 0.0, 1.38), "TeacherBoss", MAT_BLAZER, scale=(0.95, 1.0, 0.92))
        set_smooth(sh)
    # White shirt V + crimson tie
    add_box("Teacher_Shirt", (0.14, 0.04, 0.30), wp(0.0, 0.11, 1.28), "TeacherBoss", MAT_SHIRT, rot=(0.0, 0.0, yaw))
    add_box("Teacher_Tie", (0.048, 0.025, 0.28), wp(0.0, 0.128, 1.25), "TeacherBoss", MAT_TIE, rot=(0.0, 0.0, yaw))

    # Neck & head (total height ~1.76m)
    add_cylinder("Teacher_Neck", 0.056, 0.10, wp(0.0, 0.0, 1.48), "TeacherBoss", MAT_SKIN)
    head = add_sphere("Teacher_Head", 0.132, wp(0.0, 0.0, 1.62), "TeacherBoss", MAT_SKIN, scale=(0.92, 0.96, 1.08))
    set_smooth(head)
    # Short swept hair
    hair = add_sphere("Teacher_Hair", 0.138, wp(0.0, -0.015, 1.67), "TeacherBoss", MAT_HAIR, scale=(0.96, 1.00, 0.72))
    set_smooth(hair)
    # Distinct black-rimmed glasses
    for gx in (-0.048, 0.048):
        add_box(f"Teacher_GlassRim_{gx:.2f}", (0.068, 0.014, 0.042), wp(gx, 0.122, 1.62), "TeacherBoss", MAT_PLUG_BLACK, rot=(0.0, 0.0, yaw), bevel=0.004)
    add_box("Teacher_GlassBridge", (0.032, 0.014, 0.010), wp(0.0, 0.124, 1.626), "TeacherBoss", MAT_PLUG_BLACK, rot=(0.0, 0.0, yaw))
    # Stern eyebrows
    add_box("Teacher_BrowL", (0.055, 0.016, 0.013), wp(-0.048, 0.124, 1.658), "TeacherBoss", MAT_HAIR, rot=(0.0, -0.18, yaw))
    add_box("Teacher_BrowR", (0.055, 0.016, 0.013), wp(0.048, 0.124, 1.658), "TeacherBoss", MAT_HAIR, rot=(0.0, 0.18, yaw))

    # Left arm holding clipboard (+X local)
    add_cylinder("Teacher_ArmL", 0.054, 0.44, wp(0.25, 0.06, 1.24), "TeacherBoss", MAT_BLAZER, rot=(0.55, 0.0, yaw))
    add_sphere("Teacher_HandL", 0.042, wp(0.25, 0.22, 1.12), "TeacherBoss", MAT_SKIN)
    add_box("Teacher_Clipboard", (0.22, 0.016, 0.30), wp(0.24, 0.28, 1.14), "TeacherBoss", MAT_TRIM_DARK, rot=(0.95, 0.0, yaw - 0.18), bevel=0.003)
    add_box("Teacher_ClipPaper", (0.19, 0.008, 0.25), wp(0.24, 0.292, 1.148), "TeacherBoss", MAT_PAPER_WHITE, rot=(0.95, 0.0, yaw - 0.18))

    # Right arm holding wooden/red-tipped classroom pointer (-X local)
    add_cylinder("Teacher_ArmR", 0.054, 0.46, wp(-0.26, 0.05, 1.23), "TeacherBoss", MAT_BLAZER, rot=(0.48, 0.0, yaw))
    add_sphere("Teacher_HandR", 0.042, wp(-0.26, 0.21, 1.11), "TeacherBoss", MAT_SKIN)
    add_cylinder("Teacher_Pointer", 0.010, 0.68, wp(-0.28, 0.48, 1.02), "TeacherBoss", MAT_DESK_WOOD, rot=(1.32, 0.0, yaw + 0.08))
    add_cylinder("Teacher_PointerTip", 0.011, 0.09, wp(-0.30, 0.80, 0.94), "TeacherBoss", MAT_LED_RED, rot=(1.32, 0.0, yaw + 0.08))

    # Patrol Vision Cone wedge fan at Z=0.018 (length 2.4m, arc 52 deg)
    mesh = bpy.data.meshes.new("VisionCone_Mesh")
    bm = bmesh.new()
    v_origin = bm.verts.new((0.0, 0.0, 0.0))
    segs = 20
    half_ang = math.radians(26.0)
    cone_len = 2.45
    arc_verts = []
    for i in range(segs + 1):
        a = -half_ang + (2.0 * half_ang) * (i / segs)
        arc_verts.append(bm.verts.new((math.sin(a) * cone_len, math.cos(a) * cone_len, 0.0)))
    for i in range(segs):
        bm.faces.new((v_origin, arc_verts[i + 1], arc_verts[i]))
    bm.to_mesh(mesh)
    bm.free()

    cone = bpy.data.objects.new("Teacher_VisionCone", mesh)
    cone.location = (tx, ty, 0.018)
    cone.rotation_euler = (0.0, 0.0, yaw)
    cone.data.materials.append(MAT_VISION_CONE)
    link_obj(cone, "TeacherBoss")


# ---------------------------------------------------------------------------
# 7. Lighting & World
# ---------------------------------------------------------------------------
def add_light(name, ltype, loc, rot=(0.0, 0.0, 0.0), energy=100.0, color=(1.0, 1.0, 1.0), size=1.0, size_y=None, angle=0.05):
    ldata = bpy.data.lights.new(name + "_Data", type=ltype)
    ldata.energy = energy
    ldata.color = color
    if ltype == 'SUN':
        ldata.angle = angle
    elif ltype == 'AREA':
        ldata.shape = 'RECTANGLE' if size_y is not None else 'SQUARE'
        ldata.size = size
        if size_y is not None:
            ldata.size_y = size_y
    elif ltype == 'POINT':
        ldata.shadow_soft_size = size
    obj = bpy.data.objects.new(name, ldata)
    obj.location = loc
    obj.rotation_euler = rot
    link_obj(obj, "Lighting")
    return obj


def aim_at(obj, target):
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()


def build_lighting():
    # Warm afternoon sky world shader
    world = bpy.data.worlds.new("CablefieldWorld")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputWorld')
    bg = nt.nodes.new('ShaderNodeBackground')
    bg.inputs['Strength'].default_value = 0.45
    tc = nt.nodes.new('ShaderNodeTexCoord')
    sep = nt.nodes.new('ShaderNodeSeparateXYZ')
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.95, 0.78, 0.56, 1.0)
    ramp.color_ramp.elements[1].position = 0.55
    ramp.color_ramp.elements[1].color = (0.48, 0.68, 0.92, 1.0)
    nt.links.new(tc.outputs['Generated'], sep.inputs['Vector'])
    nt.links.new(sep.outputs['Z'], ramp.inputs['Fac'])
    nt.links.new(ramp.outputs['Color'], bg.inputs['Color'])
    nt.links.new(bg.outputs['Background'], out.inputs['Surface'])

    # Warm late-afternoon SUN streaming from left (-X) through the 3 windows
    sun = add_light("Sun_Afternoon", 'SUN', (-8.0, -0.5, 4.2), energy=7.2, color=(1.0, 0.84, 0.62), angle=math.radians(2.0))
    aim_at(sun, (1.4, 0.4, 0.4))

    # 3 soft window area portal/fill lights
    for i, yc in enumerate((-2.6, 0.0, 2.6)):
        area = add_light(f"WindowFill_{i}", 'AREA', (-4.05, yc, 1.75), energy=95.0, color=(0.92, 0.96, 1.0), size=1.4, size_y=1.4)
        aim_at(area, (1.2, yc, 0.85))

    # Subtle ceiling bounce lights for interior legibility
    for i, (cx, cy) in enumerate(((-1.2, -1.8), (1.8, 1.8), (2.2, -1.6))):
        add_light(f"CeilingFill_{i}", 'AREA', (cx, cy, 2.86), energy=26.0, color=(0.86, 0.92, 1.0), size=1.8, size_y=1.8)

    # Small emissive practical accents
    add_light("Accent_HeroStrip", 'POINT', (0.33, -3.05, 0.81), energy=1.3, color=(1.0, 0.40, 0.12), size=0.04)
    add_light("Accent_LaptopBounce", 'POINT', (-0.06, -3.08, 0.92), energy=2.0, color=(0.25, 0.78, 1.0), size=0.14)
    add_light("Accent_MiniITX", 'POINT', (2.42, -1.36, 0.92), energy=1.8, color=(0.18, 0.90, 1.0), size=0.08)
    add_light("Accent_WiFi", 'POINT', (3.85, -0.80, 2.52), energy=1.2, color=(0.18, 0.92, 1.0), size=0.10)


# ---------------------------------------------------------------------------
# 8. Cameras & Cycles GPU Setup
# ---------------------------------------------------------------------------
def make_camera(name, loc, target, lens=28.0, dof_dist=None, fstop=3.5):
    cdata = bpy.data.cameras.new(name + "_Data")
    cdata.lens = lens
    cdata.clip_start = 0.05
    cdata.clip_end = 100.0
    if dof_dist is not None:
        cdata.dof.use_dof = True
        cdata.dof.focus_distance = dof_dist
        cdata.dof.aperture_fstop = fstop
    cobj = bpy.data.objects.new(name, cdata)
    cobj.location = loc
    aim_at(cobj, target)
    link_obj(cobj, "Cameras")
    return cobj


def configure_cycles():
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
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6

    scene.render.resolution_x = 1280
    scene.render.resolution_y = 800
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
    print(f"[Cycles] Configured device_type={device_used}, device={scene.cycles.device}, samples={scene.cycles.samples}")


# ---------------------------------------------------------------------------
# Build everything
# ---------------------------------------------------------------------------
build_classroom_shell()
build_infrastructure()
build_all_desks_and_hero()
build_devices()
build_cablefield()
build_teacher_boss()
build_lighting()

cam_overview = make_camera("Cam_Overview", (-3.45, -4.30, 2.15), (0.65, 1.05, 0.90), lens=24.0)
cam_closeup = make_camera("Cam_Closeup", (-0.68, -3.72, 1.24), (0.04, -2.98, 0.85), lens=38.0, dof_dist=1.04, fstop=3.5)
cam_topdown = make_camera("Cam_Topdown", (-4.00, -5.80, 6.80), (0.20, -0.35, 0.25), lens=26.0)

configure_cycles()

# Convert all cable curves to real meshes so glTF exports every cable cleanly!
bpy.ops.object.select_all(action='DESELECT')
curve_objs = [o for o in scene.objects if o.type == 'CURVE']
for co in curve_objs:
    co.select_set(True)
if curve_objs:
    bpy.context.view_layer.objects.active = curve_objs[0]
    bpy.ops.object.convert(target='MESH')
bpy.ops.object.select_all(action='DESELECT')
print(f"[Convert] Converted {len(curve_objs)} cable curves to meshes.")

# Render Cam 1: Overview
scene.camera = cam_overview
scene.render.filepath = RENDER_OVERVIEW
bpy.ops.render.render(write_still=True)
print(f"[Render] Saved {RENDER_OVERVIEW}")

# Render Cam 2: Close-up
scene.camera = cam_closeup
scene.render.filepath = RENDER_CLOSEUP
bpy.ops.render.render(write_still=True)
print(f"[Render] Saved {RENDER_CLOSEUP}")

# Render Cam 3: Top-down tactical cutaway (hide Ceiling + BackWall temporarily)
COLLECTIONS["Ceiling"].hide_render = True
COLLECTIONS["BackWall"].hide_render = True
for o in COLLECTIONS["Ceiling"].objects:
    o.hide_render = True
for o in COLLECTIONS["BackWall"].objects:
    o.hide_render = True

scene.camera = cam_topdown
scene.render.filepath = RENDER_TOPDOWN
bpy.ops.render.render(write_still=True)
print(f"[Render] Saved {RENDER_TOPDOWN}")

# Immediately restore ALL hidden collections & objects!
COLLECTIONS["Ceiling"].hide_render = False
COLLECTIONS["BackWall"].hide_render = False
for o in COLLECTIONS["Ceiling"].objects:
    o.hide_render = False
for o in COLLECTIONS["BackWall"].objects:
    o.hide_render = False

# Set default camera back to overview
scene.camera = cam_overview

# Pack all procedural textures & save .blend
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
print(f"[Save] Saved {BLEND_PATH}")

# Export full scene glTF (.glb) - exclude cameras/lights
bpy.ops.object.select_all(action='DESELECT')
for o in scene.objects:
    if o.type == 'MESH':
        o.select_set(True)
bpy.ops.export_scene.gltf(
    filepath=FULL_GLB_PATH,
    export_format='GLB',
    export_apply=True,
    use_selection=True,
    export_yup=True,
)
print(f"[Export] Saved {FULL_GLB_PATH}")

# Export standalone HeroWorkstation kit glTF (.glb)
bpy.ops.object.select_all(action='DESELECT')
hero_meshes = [o for o in COLLECTIONS["HeroWorkstation"].objects if o.type == 'MESH']
for o in hero_meshes:
    o.select_set(True)
bpy.ops.export_scene.gltf(
    filepath=KIT_GLB_PATH,
    export_format='GLB',
    export_apply=True,
    use_selection=True,
    export_yup=True,
)
print(f"[Export] Saved {KIT_GLB_PATH} ({len(hero_meshes)} meshes)")

# Stats summary
total_objs = len(scene.objects)
total_meshes = sum(1 for o in scene.objects if o.type == 'MESH')
total_mats = len(bpy.data.materials)
print(f"[Stats] objects={total_objs}, meshes={total_meshes}, materials={total_mats}")
