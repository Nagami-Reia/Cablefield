"""Generate high-craft macOS Sequoia/Sonoma wallpaper and authentic macOS app icons (4x supersampled)."""
import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_DIR = r"D:\Cablefield\assets\macos"
SCRATCH_SHEET = r"C:\Users\xue\.gemini\antigravity\brain\aa7eeceb-a444-47ce-833b-2b24898e3e54\scratch\macos_icons_sheet.png"
os.makedirs(OUT_DIR, exist_ok=True)


def squircle_mask(size: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)
    return mask


def linear_gradient(w: int, h: int, top_col, bot_col) -> Image.Image:
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        r = int(top_col[0] + (bot_col[0] - top_col[0]) * t)
        g = int(top_col[1] + (bot_col[1] - top_col[1]) * t)
        b = int(top_col[2] + (bot_col[2] - top_col[2]) * t)
        a = int(top_col[3] + (bot_col[3] - top_col[3]) * t)
        for x in range(w):
            px[x, y] = (r, g, b, a)
    return img


def make_squircle_base(sz: int, top_col, bot_col, border_col=(255, 255, 255, 65)) -> Image.Image:
    grad = linear_gradient(sz, sz, top_col, bot_col)
    rad = int(sz * 0.225)
    mask = squircle_mask(sz, rad)
    out = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    out.paste(grad, (0, 0), mask)
    # Subtle top-edge macOS glass rim highlight
    rim = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim)
    rd.rounded_rectangle([2, 2, sz - 3, sz - 3], radius=rad - 2, outline=border_col, width=max(3, sz // 80))
    out = Image.alpha_composite(out, rim)
    return out


def save_icon(hi_img: Image.Image, name: str, target: int = 128) -> Image.Image:
    final = hi_img.resize((target, target), Image.Resampling.LANCZOS)
    final.save(os.path.join(OUT_DIR, name))
    return final


def generate_wallpaper() -> None:
    """Smooth dark macOS Sequoia/Sonoma silk-slate & deep pine-teal atmospheric wallpaper (1280x800)."""
    w, h = 1280, 800
    img = Image.new("RGBA", (w, h), (7, 11, 17, 255))
    px = img.load()
    for y in range(h):
        ny = y / float(h)
        for x in range(w):
            nx = x / float(w)
            # Layered smooth silk folds (analytic trigonometric waves + radial studio glow)
            w1 = math.sin(nx * 3.8 + ny * 1.9 + 0.6) * 0.5 + 0.5
            w2 = math.sin(nx * 6.2 - ny * 3.1 + 1.8) * 0.5 + 0.5
            w3 = math.cos((nx - 0.55) * 4.5 + (ny - 0.35) * 5.0) * 0.5 + 0.5
            ridge = max(0.0, 1.0 - abs(ny - (0.52 + 0.14 * math.sin(nx * 4.2 + 0.4))) * 4.2)
            ridge2 = max(0.0, 1.0 - abs(ny - (0.36 + 0.12 * math.cos(nx * 3.5 - 0.8))) * 5.0)
            glow = math.exp(-((nx - 0.58) ** 2 / 0.16 + (ny - 0.42) ** 2 / 0.18))
            glow2 = math.exp(-((nx - 0.24) ** 2 / 0.14 + (ny - 0.68) ** 2 / 0.16))

            r = 8 + 18 * ny + 20 * ridge * w1 + 12 * glow + 10 * glow2
            g = 14 + 28 * ny + 44 * ridge * (0.5 + 0.5 * w2) + 26 * ridge2 + 28 * glow + 16 * glow2
            b = 22 + 42 * ny + 62 * ridge * (0.4 + 0.6 * w3) + 40 * ridge2 + 46 * glow + 34 * glow2

            # Subtle dark vignette around perimeter
            dx = (nx - 0.5) * 2.0
            dy = (ny - 0.5) * 2.0
            vig = max(0.55, 1.0 - 0.32 * (dx * dx + dy * dy))
            px[x, y] = (
                max(0, min(255, int(r * vig))),
                max(0, min(255, int(g * vig))),
                max(0, min(255, int(b * vig))),
                255,
            )
    img = img.filter(ImageFilter.GaussianBlur(radius=1.2))
    img.save(os.path.join(OUT_DIR, "wallpaper_sequoia_dark.png"))


def build_finder(sz: int = 512) -> Image.Image:
    # Classic dual-tone macOS Finder smiling face squircle
    base = make_squircle_base(sz, (64, 178, 255, 255), (22, 108, 224, 255))
    ov = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    # Right lighter half with signature curved nose profile
    pts = [
        (sz * 0.53, 0),
        (sz, 0),
        (sz, sz),
        (sz * 0.49, sz),
        (sz * 0.49, sz * 0.60),
        (sz * 0.43, sz * 0.57),
        (sz * 0.48, sz * 0.28),
    ]
    d.polygon(pts, fill=(224, 240, 255, 238))
    mask = squircle_mask(sz, int(sz * 0.225))
    ov_clipped = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    ov_clipped.paste(ov, (0, 0), mask)
    base = Image.alpha_composite(base, ov_clipped)

    d2 = ImageDraw.Draw(base)
    # Nose contour line
    d2.line([(sz * 0.53, sz * 0.08), (sz * 0.48, sz * 0.55), (sz * 0.55, sz * 0.56)], fill=(18, 42, 74, 150), width=10)
    # Two eyes
    d2.rounded_rectangle([sz * 0.26, sz * 0.29, sz * 0.33, sz * 0.44], radius=16, fill=(14, 32, 58, 245))
    d2.rounded_rectangle([sz * 0.67, sz * 0.29, sz * 0.74, sz * 0.44], radius=16, fill=(14, 32, 58, 245))
    # Friendly curved smile
    d2.arc([sz * 0.20, sz * 0.38, sz * 0.80, sz * 0.80], start=22, end=158, fill=(14, 32, 58, 240), width=22)
    return base


def build_safari(sz: int = 512) -> Image.Image:
    base = make_squircle_base(sz, (246, 249, 252, 255), (218, 226, 236, 255), (255, 255, 255, 180))
    d = ImageDraw.Draw(base)
    cx, cy = sz * 0.5, sz * 0.5
    r = sz * 0.40
    # Blue compass dial with layered depth
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(24, 134, 242, 255))
    r_in = r * 0.94
    d.ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=(38, 166, 254, 255))
    # Precision compass degree ticks
    for deg in range(0, 360, 10):
        ang = math.radians(deg)
        inner = r * (0.76 if deg % 30 == 0 else 0.84)
        outer = r * 0.92
        d.line(
            [(cx + math.cos(ang) * inner, cy + math.sin(ang) * inner),
             (cx + math.cos(ang) * outer, cy + math.sin(ang) * outer)],
            fill=(240, 248, 255, 230 if deg % 30 == 0 else 150),
            width=7 if deg % 30 == 0 else 4,
        )
    # Red north-east needle & white south-west needle
    ang = math.radians(-45)
    perp = ang + math.pi * 0.5
    tip_len = r * 0.82
    half_w = r * 0.16
    p_ne = (cx + math.cos(ang) * tip_len, cy + math.sin(ang) * tip_len)
    p_sw = (cx - math.cos(ang) * tip_len, cy - math.sin(ang) * tip_len)
    p_l = (cx + math.cos(perp) * half_w, cy + math.sin(perp) * half_w)
    p_r = (cx - math.cos(perp) * half_w, cy - math.sin(perp) * half_w)
    # Shadow
    d.polygon([(p[0] + 6, p[1] + 10) for p in (p_ne, p_l, p_sw, p_r)], fill=(10, 48, 96, 95))
    d.polygon([p_ne, p_l, p_r], fill=(236, 46, 56, 255))
    d.polygon([p_sw, p_l, p_r], fill=(246, 249, 252, 255))
    d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=(210, 218, 226, 255))
    return base


def build_keynote(sz: int = 512) -> Image.Image:
    base = make_squircle_base(sz, (52, 168, 252, 255), (20, 94, 216, 255))
    d = ImageDraw.Draw(base)
    # White presentation board + lectern stand
    d.polygon([(sz * 0.18, sz * 0.24), (sz * 0.82, sz * 0.24), (sz * 0.76, sz * 0.56), (sz * 0.24, sz * 0.56)], fill=(245, 248, 252, 255))
    # Tiny bar chart inside slide
    d.rounded_rectangle([sz * 0.30, sz * 0.42, sz * 0.38, sz * 0.51], radius=4, fill=(56, 189, 248, 255))
    d.rounded_rectangle([sz * 0.42, sz * 0.34, sz * 0.50, sz * 0.51], radius=4, fill=(37, 99, 235, 255))
    d.rounded_rectangle([sz * 0.54, sz * 0.38, sz * 0.62, sz * 0.51], radius=4, fill=(251, 191, 36, 255))
    # Stand stem & base
    d.rectangle([sz * 0.46, sz * 0.56, sz * 0.54, sz * 0.78], fill=(232, 240, 248, 255))
    d.rounded_rectangle([sz * 0.30, sz * 0.75, sz * 0.70, sz * 0.82], radius=14, fill=(245, 248, 252, 255))
    return base


def build_monitor(sz: int = 512) -> Image.Image:
    base = make_squircle_base(sz, (38, 46, 56, 255), (14, 18, 24, 255), (162, 179, 192, 95))
    d = ImageDraw.Draw(base)
    # Dark inner OLED bezel + subtle grid
    d.rounded_rectangle([sz * 0.11, sz * 0.15, sz * 0.89, sz * 0.85], radius=38, fill=(8, 12, 16, 255), outline=(66, 82, 98, 255), width=6)
    for g in range(1, 5):
        gy = sz * (0.15 + 0.70 * g / 5.0)
        d.line([(sz * 0.14, gy), (sz * 0.86, gy)], fill=(32, 46, 58, 160), width=3)
    # Crisp emerald ECG pulse waveform
    pts = [
        (sz * 0.15, sz * 0.54),
        (sz * 0.30, sz * 0.54),
        (sz * 0.38, sz * 0.38),
        (sz * 0.46, sz * 0.68),
        (sz * 0.56, sz * 0.26),
        (sz * 0.65, sz * 0.64),
        (sz * 0.72, sz * 0.54),
        (sz * 0.85, sz * 0.54),
    ]
    d.line(pts, fill=(69, 216, 130, 90), width=26, joint="curve")
    d.line(pts, fill=(69, 216, 130, 255), width=13, joint="curve")
    return base


def build_terminal(sz: int = 512) -> Image.Image:
    base = make_squircle_base(sz, (195, 202, 210, 255), (118, 126, 136, 255), (255, 255, 255, 160))
    d = ImageDraw.Draw(base)
    d.rounded_rectangle([sz * 0.08, sz * 0.08, sz * 0.92, sz * 0.92], radius=int(sz * 0.16), fill=(22, 26, 31, 255))
    # Crisp >_ prompt
    d.line([(sz * 0.22, sz * 0.27), (sz * 0.42, sz * 0.40), (sz * 0.22, sz * 0.53)], fill=(244, 246, 248, 255), width=28, joint="curve")
    d.rounded_rectangle([sz * 0.48, sz * 0.48, sz * 0.72, sz * 0.55], radius=8, fill=(244, 246, 248, 255))
    return base


def build_settings(sz: int = 512) -> Image.Image:
    base = make_squircle_base(sz, (186, 194, 204, 255), (104, 114, 126, 255), (255, 255, 255, 160))
    d = ImageDraw.Draw(base)
    cx, cy = sz * 0.5, sz * 0.5
    # Outer precision machined gear teeth
    for i in range(12):
        ang = math.radians(i * 30)
        x1 = cx + math.cos(ang) * sz * 0.34
        y1 = cy + math.sin(ang) * sz * 0.34
        d.ellipse([x1 - 24, y1 - 24, x1 + 24, y1 + 24], fill=(46, 54, 64, 255))
    d.ellipse([cx - sz * 0.33, cy - sz * 0.33, cx + sz * 0.33, cy + sz * 0.33], fill=(56, 65, 76, 255))
    d.ellipse([cx - sz * 0.26, cy - sz * 0.26, cx + sz * 0.26, cy + sz * 0.26], fill=(168, 178, 190, 255))
    # Spokes
    for i in range(6):
        ang = math.radians(i * 60)
        d.line([(cx, cy), (cx + math.cos(ang) * sz * 0.27, cy + math.sin(ang) * sz * 0.27)], fill=(56, 65, 76, 255), width=22)
    d.ellipse([cx - sz * 0.11, cy - sz * 0.11, cx + sz * 0.11, cy + sz * 0.11], fill=(42, 48, 56, 255))
    d.ellipse([cx - sz * 0.055, cy - sz * 0.055, cx + sz * 0.055, cy + sz * 0.055], fill=(210, 218, 226, 255))
    return base


def build_stronghold_app(sz: int = 512) -> Image.Image:
    # Dedicated Stronghold Protocol tactical app icon for Dock
    base = make_squircle_base(sz, (26, 34, 44, 255), (10, 14, 20, 255), (162, 179, 192, 120))
    d = ImageDraw.Draw(base)
    cx, cy = sz * 0.5, sz * 0.5
    # Tactical shield hexagon
    hex_pts = []
    for i in range(6):
        ang = math.radians(i * 60 - 90)
        hex_pts.append((cx + math.cos(ang) * sz * 0.34, cy + math.sin(ang) * sz * 0.34))
    d.polygon(hex_pts, fill=(22, 34, 48, 255), outline=(56, 189, 248, 255))
    d.line(hex_pts + [hex_pts[0]], fill=(56, 189, 248, 255), width=12)
    # Inner amber chevron / stronghold rook emblem
    d.polygon([(cx, cy - sz * 0.20), (cx + sz * 0.18, cy + sz * 0.04), (cx, cy + sz * 0.18), (cx - sz * 0.18, cy + sz * 0.04)], fill=(255, 180, 30, 255))
    d.polygon([(cx, cy - sz * 0.09), (cx + sz * 0.08, cy + sz * 0.03), (cx, cy + sz * 0.09), (cx - sz * 0.08, cy + sz * 0.03)], fill=(12, 18, 26, 255))
    return base


def build_trash(sz: int = 512) -> Image.Image:
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Translucent frosted metallic mesh wastebasket
    body = [(sz * 0.22, sz * 0.20), (sz * 0.78, sz * 0.20), (sz * 0.70, sz * 0.88), (sz * 0.30, sz * 0.88)]
    d.polygon(body, fill=(140, 152, 166, 165), outline=(215, 224, 234, 230))
    d.line(body + [body[0]], fill=(215, 224, 234, 230), width=10)
    # Top rim oval
    d.ellipse([sz * 0.22, sz * 0.15, sz * 0.78, sz * 0.26], fill=(180, 192, 206, 220), outline=(235, 242, 248, 255), width=8)
    # Mesh ribs
    for xfrac in (0.34, 0.44, 0.56, 0.66):
        d.line([(sz * xfrac, sz * 0.26), (sz * (0.5 + (xfrac - 0.5) * 0.72), sz * 0.84)], fill=(86, 98, 112, 180), width=7)
    for yfrac in (0.42, 0.58, 0.74):
        inset = 0.22 + (yfrac - 0.20) * 0.11
        d.line([(sz * inset, sz * yfrac), (sz * (1.0 - inset), sz * yfrac)], fill=(86, 98, 112, 150), width=6)
    return img


def build_apple_mark(sz: int = 256) -> Image.Image:
    """Clean geometric fruit/leaf silhouette for macOS menu bar (zero broken Unicode tofu)."""
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Two overlapping organic lobes + stem leaf
    d.ellipse([sz * 0.18, sz * 0.30, sz * 0.60, sz * 0.84], fill=(244, 246, 248, 255))
    d.ellipse([sz * 0.40, sz * 0.30, sz * 0.82, sz * 0.84], fill=(244, 246, 248, 255))
    # Subtle top indent & bite cutout
    d.ellipse([sz * 0.43, sz * 0.22, sz * 0.57, sz * 0.37], fill=(0, 0, 0, 0))
    d.ellipse([sz * 0.72, sz * 0.40, sz * 0.96, sz * 0.66], fill=(0, 0, 0, 0))
    # Leaf
    d.polygon([(sz * 0.51, sz * 0.27), (sz * 0.56, sz * 0.12), (sz * 0.68, sz * 0.10), (sz * 0.62, sz * 0.24)], fill=(244, 246, 248, 255))
    return img


def main() -> None:
    generate_wallpaper()
    icons = [
        ("dock_finder.png", build_finder()),
        ("dock_safari.png", build_safari()),
        ("dock_stronghold.png", build_stronghold_app()),
        ("dock_keynote.png", build_keynote()),
        ("dock_monitor.png", build_monitor()),
        ("dock_terminal.png", build_terminal()),
        ("dock_settings.png", build_settings()),
        ("dock_trash.png", build_trash()),
        ("apple_logo.png", build_apple_mark()),
    ]
    saved = []
    for fname, hi in icons:
        tgt = 64 if fname == "apple_logo.png" else 128
        saved.append((fname, save_icon(hi, fname, tgt)))

    # Contact sheet for immediate visual inspection
    sheet = Image.new("RGBA", (1120, 420), (12, 16, 22, 255))
    wp = Image.open(os.path.join(OUT_DIR, "wallpaper_sequoia_dark.png")).resize((420, 262), Image.Resampling.LANCZOS)
    sheet.paste(wp, (24, 70))
    d = ImageDraw.Draw(sheet)
    try:
        f = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 18)
        fs = ImageFont.truetype(r"C:\Windows\Fonts\consola.ttf", 12)
    except Exception:
        f = ImageFont.load_default()
        fs = f
    d.text((24, 22), "NEON REBUILD — macOS SEQUOIA WALLPAPER & APP ICONS (4x Supersampled)", fill=(244, 246, 248, 255), font=f)
    for i, (fname, im) in enumerate(saved):
        col = i % 5
        row = i // 5
        x = 476 + col * 126
        y = 70 + row * 150
        d.rounded_rectangle([x - 6, y - 6, x + 102, y + 102], radius=16, fill=(22, 28, 36, 255), outline=(60, 74, 88, 255), width=1)
        im_show = im.resize((96, 96), Image.Resampling.LANCZOS)
        sheet.paste(im_show, (x, y), im_show)
        d.text((x - 4, y + 108), fname.replace(".png", ""), fill=(190, 200, 212, 255), font=fs)
    sheet.save(SCRATCH_SHEET)
    print("Generated macOS assets & sheet:", SCRATCH_SHEET)


if __name__ == "__main__":
    main()
