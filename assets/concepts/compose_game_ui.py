import json
import math
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

PREVIEWS_DIR = r"D:\Cablefield\assets\previews"
PROPS_DIR = os.path.join(PREVIEWS_DIR, "props")
OUT_DIR = r"D:\Cablefield\assets\concepts"
os.makedirs(OUT_DIR, exist_ok=True)

FP_BASE_PATH = os.path.join(PREVIEWS_DIR, "blender_fp_base.png")
TOPDOWN_BASE_PATH = os.path.join(PREVIEWS_DIR, "blender_topdown_cablegrid.png")
PINS_JSON_PATH = os.path.join(PREVIEWS_DIR, "topdown_pins.json")

OUT_HUD = os.path.join(OUT_DIR, "ui_gameplay_hud.png")
OUT_TACTICAL = os.path.join(OUT_DIR, "ui_cable_tactical_view.png")
OUT_PROPS = os.path.join(OUT_DIR, "model_prop_sheet.png")

FONT_BOLD = r"C:\Windows\Fonts\segoeuib.ttf"
FONT_REG = r"C:\Windows\Fonts\segoeui.ttf"
FONT_MONO_B = r"C:\Windows\Fonts\consolab.ttf"
FONT_MONO = r"C:\Windows\Fonts\consola.ttf"

# Color palette (RGBA)
BG_CARD = (14, 24, 32, 222)        # #0E1820 translucent
BG_CARD_DARK = (9, 16, 22, 236)
BORDER_CYAN = (32, 210, 240, 175)
BORDER_SLATE = (92, 128, 148, 130)
TEXT_WHITE = (240, 247, 252, 255)
TEXT_MUTED = (158, 182, 198, 255)
ACCENT_CYAN = (32, 218, 248, 255)
ACCENT_AMBER = (248, 174, 38, 255)
ACCENT_ORANGE = (255, 108, 28, 255)
ACCENT_RED = (244, 68, 72, 255)
ACCENT_GREEN = (52, 224, 138, 255)


def fnt(path, size):
    return ImageFont.truetype(path, int(size))


def add_vignette(base_rgba, strength=0.45):
    w, h = base_rgba.size
    vig = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = ImageDraw.Draw(vig)
    # Top edge gradient
    top_h = int(h * 0.22)
    for y in range(top_h):
        a = int(255 * strength * ((1.0 - y / top_h) ** 1.8))
        px.line([(0, y), (w, y)], fill=(8, 14, 20, a))
    # Bottom edge gradient
    bot_h = int(h * 0.24)
    for y in range(bot_h):
        yy = h - 1 - y
        a = int(255 * (strength * 0.95) * ((1.0 - y / bot_h) ** 1.8))
        px.line([(0, yy), (w, yy)], fill=(8, 14, 20, a))
    return Image.alpha_composite(base_rgba, vig)


def draw_panel(draw, box, radius=20, fill=BG_CARD, outline=BORDER_SLATE, width=2):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def draw_pill(draw, xy, text, font, bg, fg, pad_x=16, pad_y=6, radius=10, outline=None, width=2):
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x0, y0 = xy
    box = (x0, y0, x0 + tw + pad_x * 2, y0 + th + pad_y * 2)
    draw.rounded_rectangle(box, radius=radius, fill=bg, outline=outline, width=width)
    draw.text((x0 + pad_x, y0 + pad_y - bbox[1]), text, font=font, fill=fg)
    return box


def draw_bar(draw, box, frac, fg_start, fg_end=None, bg=(28, 42, 54, 230), radius=8, segments=0):
    x0, y0, x1, y1 = box
    draw.rounded_rectangle(box, radius=radius, fill=bg)
    frac = max(0.0, min(1.0, frac))
    fill_w = int((x1 - x0) * frac)
    if fill_w > 2:
        if fg_end is None:
            draw.rounded_rectangle((x0, y0, x0 + fill_w, y1), radius=radius, fill=fg_start)
        else:
            steps = max(2, fill_w // 6)
            for i in range(steps):
                t = i / max(1, steps - 1)
                sx0 = x0 + int((fill_w * i) / steps)
                sx1 = x0 + int((fill_w * (i + 1)) / steps) + 1
                col = tuple(int(fg_start[c] * (1 - t) + fg_end[c] * t) for c in range(4))
                r = radius if (i == 0 or i == steps - 1) else 0
                draw.rectangle((sx0, y0 + 1, min(sx1, x0 + fill_w), y1 - 1), fill=col)
            # Crisp thin outline over bar
            draw.rounded_rectangle(box, radius=radius, outline=(255, 255, 255, 35), width=2)
    if segments > 1:
        for s in range(1, segments):
            sx = x0 + int((x1 - x0) * (s / segments))
            draw.line([(sx, y0), (sx, y1)], fill=(12, 20, 28, 220), width=3)


def draw_wifi_icon(draw, x, y, scale=1.0, active_bars=2):
    # 4 vertical signal bars
    bw = int(9 * scale)
    gap = int(5 * scale)
    heights = [12, 20, 28, 36]
    for i, bh in enumerate(heights):
        bh_s = int(bh * scale)
        bx0 = x + i * (bw + gap)
        by1 = y + int(36 * scale)
        by0 = by1 - bh_s
        col = ACCENT_AMBER if i < active_bars else (68, 92, 108, 160)
        draw.rounded_rectangle((bx0, by0, bx0 + bw, by1), radius=max(2, int(2 * scale)), fill=col)


def tint_dark(col, strength=0.22):
    """Pre-blends an accent color over dark slate #0E1820 so alpha stays fully crisp."""
    br, bg, bb = 14, 24, 32
    r = int(br * (1 - strength) + col[0] * strength)
    g = int(bg * (1 - strength) + col[1] * strength)
    b = int(bb * (1 - strength) + col[2] * strength)
    return (r, g, b, 242)


def draw_hotbar_icon(draw, kind, cx, cy, col, S):
    if kind == "cable":
        # Stylized plug + curved cord (compact so it never touches slot label)
        draw.rounded_rectangle((cx - 14 * S, cy - 16 * S, cx + 14 * S, cy + 2 * S), radius=5 * S, outline=col, width=3 * S)
        draw.line([(cx - 6 * S, cy - 25 * S), (cx - 6 * S, cy - 16 * S)], fill=col, width=3 * S)
        draw.line([(cx + 6 * S, cy - 25 * S), (cx + 6 * S, cy - 16 * S)], fill=col, width=3 * S)
        draw.arc((cx - 16 * S, cy - 2 * S, cx + 16 * S, cy + 20 * S), start=0, end=180, fill=col, width=3 * S)
    elif kind == "hide":
        # Eye with diagonal slash
        draw.arc((cx - 26 * S, cy - 16 * S, cx + 26 * S, cy + 16 * S), start=0, end=360, fill=col, width=3 * S)
        draw.ellipse((cx - 8 * S, cy - 8 * S, cx + 8 * S, cy + 8 * S), outline=col, width=3 * S)
        draw.line([(cx - 22 * S, cy + 18 * S), (cx + 22 * S, cy - 18 * S)], fill=col, width=4 * S)
    elif kind == "wifi":
        for r in (10, 20, 30):
            draw.arc((cx - r * S, cy - r * S + 10 * S, cx + r * S, cy + r * S + 10 * S), start=220, end=320, fill=col, width=4 * S)
        draw.ellipse((cx - 4 * S, cy + 10 * S, cx + 4 * S, cy + 18 * S), fill=col)
    elif kind == "distract":
        # Sound wave / chime
        draw.polygon([(cx - 22 * S, cy - 6 * S), (cx - 8 * S, cy - 6 * S), (cx + 6 * S, cy - 20 * S), (cx + 6 * S, cy + 20 * S), (cx - 8 * S, cy + 6 * S), (cx - 22 * S, cy + 6 * S)], outline=col, width=3 * S)
        draw.arc((cx + 8 * S, cy - 14 * S, cx + 20 * S, cy + 14 * S), start=300, end=60, fill=col, width=3 * S)
        draw.arc((cx + 12 * S, cy - 22 * S, cx + 28 * S, cy + 22 * S), start=300, end=60, fill=col, width=3 * S)


# ---------------------------------------------------------------------------
# 1. Gameplay First-Person HUD (1280x800, 2x supersampled)
# ---------------------------------------------------------------------------
def build_gameplay_hud():
    base = Image.open(FP_BASE_PATH).convert("RGBA")
    base = add_vignette(base, strength=0.46)

    S = 2
    W, H = 1280 * S, 800 * S
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)

    # --- Top-center: Teacher Boss Bar ---
    bw, bh = 520 * S, 96 * S
    bx0 = (W - bw) // 2
    by0 = 20 * S
    draw_panel(d, (bx0, by0, bx0 + bw, by0 + bh), radius=16 * S, fill=(14, 24, 32, 224), outline=(244, 68, 72, 165), width=2 * S)
    # Top alert accent stripe
    d.rounded_rectangle((bx0 + 2 * S, by0 + 2 * S, bx0 + bw - 2 * S, by0 + 6 * S), radius=3 * S, fill=ACCENT_RED)

    d.text((bx0 + 20 * S, by0 + 13 * S), "MATH TEACHER", font=fnt(FONT_BOLD, 17 * S), fill=TEXT_WHITE)
    draw_pill(d, (bx0 + 162 * S, by0 + 11 * S), "PATROL ALERT", fnt(FONT_BOLD, 11 * S), tint_dark(ACCENT_AMBER, 0.24), ACCENT_AMBER, pad_x=10 * S, pad_y=4 * S, radius=6 * S, outline=(248, 174, 38, 210), width=1 * S)
    draw_pill(d, (bx0 + bw - 116 * S, by0 + 11 * S), "BELL 03:45", fnt(FONT_MONO_B, 12 * S), (24, 40, 54, 230), ACCENT_CYAN, pad_x=10 * S, pad_y=4 * S, radius=6 * S, outline=(32, 210, 240, 140), width=1 * S)

    # HP Bar
    draw_bar(d, (bx0 + 20 * S, by0 + 44 * S, bx0 + bw - 20 * S, by0 + 66 * S), 0.74, (218, 42, 54, 255), (255, 108, 46, 255), radius=7 * S, segments=10)
    d.text((bx0 + 24 * S, by0 + 70 * S), "SURVIVE OR ELIMINATE", font=fnt(FONT_BOLD, 10 * S), fill=TEXT_MUTED)
    d.text((bx0 + bw - 102 * S, by0 + 69 * S), "740 / 1000", font=fnt(FONT_MONO_B, 11 * S), fill=TEXT_WHITE)

    # --- Top-left: Grid Load & Wi-Fi Telemetry Card ---
    lx0, ly0 = 24 * S, 20 * S
    lw, lh = 310 * S, 132 * S
    draw_panel(d, (lx0, ly0, lx0 + lw, ly0 + lh), radius=14 * S, fill=BG_CARD, outline=BORDER_CYAN, width=2 * S)
    d.text((lx0 + 16 * S, ly0 + 12 * S), "GRID LOAD", font=fnt(FONT_BOLD, 12 * S), fill=TEXT_MUTED)
    d.text((lx0 + 96 * S, ly0 + 8 * S), "86%", font=fnt(FONT_MONO_B, 20 * S), fill=ACCENT_AMBER)
    draw_pill(d, (lx0 + 168 * S, ly0 + 11 * S), "BREAKER RISK", fnt(FONT_BOLD, 10 * S), tint_dark(ACCENT_RED, 0.28), (255, 118, 120, 255), pad_x=9 * S, pad_y=3 * S, radius=5 * S, outline=ACCENT_RED, width=1 * S)
    draw_bar(d, (lx0 + 16 * S, ly0 + 38 * S, lx0 + lw - 16 * S, ly0 + 54 * S), 0.86, ACCENT_AMBER, ACCENT_RED, radius=5 * S, segments=12)
    d.text((lx0 + 16 * S, ly0 + 58 * S), "13.8A / 15.0A MAX  ·  CIRCUIT #2", font=fnt(FONT_MONO, 10.5 * S), fill=TEXT_MUTED)

    # Divider
    d.line([(lx0 + 16 * S, ly0 + 80 * S), (lx0 + lw - 16 * S, ly0 + 80 * S)], fill=(70, 100, 120, 110), width=1 * S)

    draw_wifi_icon(d, lx0 + 16 * S, ly0 + 88 * S, scale=0.82 * S, active_bars=2)
    d.text((lx0 + 66 * S, ly0 + 87 * S), "CAMPUS WI-FI", font=fnt(FONT_BOLD, 11 * S), fill=TEXT_WHITE)
    d.ellipse((lx0 + 162 * S, ly0 + 92 * S, lx0 + 170 * S, ly0 + 100 * S), fill=ACCENT_AMBER)
    d.text((lx0 + 66 * S, ly0 + 105 * S), "280 ms  |  12% LOSS", font=fnt(FONT_MONO_B, 11.5 * S), fill=ACCENT_AMBER)

    # --- Bottom-left: Device Status Card ---
    bl_x0, bl_y0 = 24 * S, H - 150 * S
    bl_w, bl_h = 300 * S, 126 * S
    draw_panel(d, (bl_x0, bl_y0, bl_x0 + bl_w, bl_y0 + bl_h), radius=14 * S, fill=BG_CARD, outline=BORDER_SLATE, width=2 * S)

    # Battery
    d.text((bl_x0 + 16 * S, bl_y0 + 14 * S), "LAPTOP BATTERY", font=fnt(FONT_BOLD, 11 * S), fill=TEXT_MUTED)
    d.text((bl_x0 + bl_w - 116 * S, bl_y0 + 13 * S), "62% · CHARGING", font=fnt(FONT_MONO_B, 10 * S), fill=ACCENT_GREEN)
    draw_bar(d, (bl_x0 + 16 * S, bl_y0 + 34 * S, bl_x0 + bl_w - 16 * S, bl_y0 + 46 * S), 0.62, ACCENT_GREEN, ACCENT_CYAN, radius=4 * S)

    # Thermal
    d.text((bl_x0 + 16 * S, bl_y0 + 54 * S), "THERMAL", font=fnt(FONT_BOLD, 11 * S), fill=TEXT_MUTED)
    d.text((bl_x0 + bl_w - 58 * S, bl_y0 + 53 * S), "74°C", font=fnt(FONT_MONO_B, 11 * S), fill=ACCENT_AMBER)
    draw_bar(d, (bl_x0 + 16 * S, bl_y0 + 73 * S, bl_x0 + bl_w - 16 * S, bl_y0 + 84 * S), 0.74, ACCENT_AMBER, ACCENT_ORANGE, radius=4 * S)

    # Strip #3 Overload badge
    d.text((bl_x0 + 16 * S, bl_y0 + 95 * S), "STRIP #3", font=fnt(FONT_BOLD, 12 * S), fill=TEXT_WHITE)
    draw_pill(d, (bl_x0 + 92 * S, bl_y0 + 92 * S), "OVERLOAD", fnt(FONT_BOLD, 11 * S), tint_dark(ACCENT_RED, 0.30), (255, 118, 120, 255), pad_x=10 * S, pad_y=3 * S, radius=5 * S, outline=ACCENT_RED, width=1 * S)

    # --- Bottom-right: Compact 4-slot Action Hotbar ---
    slots = [
        ("1", "CABLE", "cable", True),
        ("2", "HIDE", "hide", False),
        ("3", "WI-FI", "wifi", False),
        ("4", "DISTRACT", "distract", False),
    ]
    sw, sh, gap = 82 * S, 86 * S, 12 * S
    total_w = len(slots) * sw + (len(slots) - 1) * gap
    hx0 = W - 24 * S - total_w
    hy0 = H - 110 * S
    for i, (key, label, icon, active) in enumerate(slots):
        sx0 = hx0 + i * (sw + gap)
        outline = ACCENT_ORANGE if active else BORDER_SLATE
        fill = (24, 34, 44, 236) if active else BG_CARD
        draw_panel(d, (sx0, hy0, sx0 + sw, hy0 + sh), radius=12 * S, fill=fill, outline=outline, width=(3 if active else 2) * S)
        # Key cap badge
        d.rounded_rectangle((sx0 + 6 * S, hy0 + 6 * S, sx0 + 24 * S, hy0 + 22 * S), radius=4 * S, fill=(ACCENT_ORANGE if active else (46, 64, 78, 220)))
        d.text((sx0 + 11 * S, hy0 + 6 * S), key, font=fnt(FONT_MONO_B, 11 * S), fill=(12, 16, 20, 255) if active else TEXT_WHITE)
        ic_col = ACCENT_ORANGE if active else TEXT_WHITE
        draw_hotbar_icon(d, icon, sx0 + sw // 2, hy0 + 38 * S, ic_col, S)
        tb = d.textbbox((0, 0), label, font=fnt(FONT_BOLD, 10 * S))
        tw = tb[2] - tb[0]
        d.text((sx0 + (sw - tw) // 2, hy0 + 65 * S), label, font=fnt(FONT_BOLD, 10 * S), fill=(ACCENT_ORANGE if active else TEXT_MUTED))

    ov_small = ov.resize((1280, 800), Image.Resampling.LANCZOS)
    final = Image.alpha_composite(base, ov_small).convert("RGB")
    final.save(OUT_HUD, quality=95)
    print(f"[UI] Saved {OUT_HUD}")


# ---------------------------------------------------------------------------
# 2. Tactical Cable Grid View (1280x800, 2x supersampled + exact JSON pins)
# ---------------------------------------------------------------------------
def build_tactical_view():
    base = Image.open(TOPDOWN_BASE_PATH).convert("RGBA")
    base = add_vignette(base, strength=0.35)

    with open(PINS_JSON_PATH, "r", encoding="utf-8") as f:
        pins = json.load(f)

    S = 2
    W, H = 1280 * S, 800 * S
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)

    # Subtle blueprint corner reticle brackets
    b_col = (32, 218, 248, 90)
    m = 14 * S
    bl = 28 * S
    for (cx, cy, dx, dy) in ((m, m, 1, 1), (W - m, m, -1, 1), (m, H - m, 1, -1), (W - m, H - m, -1, -1)):
        d.line([(cx, cy), (cx + dx * bl, cy)], fill=b_col, width=2 * S)
        d.line([(cx, cy), (cx, cy + dy * bl)], fill=b_col, width=2 * S)

    # Top-left mode pill
    draw_panel(d, (24 * S, 20 * S, 415 * S, 64 * S), radius=12 * S, fill=BG_CARD_DARK, outline=BORDER_CYAN, width=2 * S)
    d.ellipse((40 * S, 36 * S, 52 * S, 48 * S), fill=ACCENT_CYAN)
    d.text((62 * S, 31 * S), "TACTICAL GRID VIEW · CLASS 3-B", font=fnt(FONT_BOLD, 14 * S), fill=TEXT_WHITE)
    draw_pill(d, (428 * S, 25 * S), "BELL 03:45", fnt(FONT_MONO_B, 13 * S), BG_CARD_DARK, ACCENT_CYAN, pad_x=14 * S, pad_y=8 * S, radius=10 * S, outline=BORDER_CYAN, width=2 * S)

    # Pixel-accurate leader-line callout pins (never overlapping right Inspector at x >= 990)
    callouts = [
        ("breaker_box", "BREAKER BOX #2", ACCENT_RED, (558, 42)),
        ("wifi_router", "WI-FI ROUTER", ACCENT_CYAN, (782, 166)),
        ("teacher_boss", "TEACHER PATROL", ACCENT_AMBER, (365, 224)),
        ("mini_itx", "MINI-ITX RIG (420W)", ACCENT_CYAN, (648, 286)),
        ("floor_strip_2", "FLOOR STRIP #2", ACCENT_ORANGE, (445, 426)),
        ("hero_strip", "OVERLOADED STRIP", ACCENT_RED, (556, 594)),
    ]
    pin_font = fnt(FONT_BOLD, 11.5 * S)
    for key, label, col, (lx, ly) in callouts:
        p = pins[key]
        px, py = p["x_px"] * S, p["y_px"] * S
        lx_s, ly_s = lx * S, ly * S

        # Measure pill
        tb = d.textbbox((0, 0), label, font=pin_font)
        tw, th = tb[2] - tb[0], tb[3] - tb[1]
        pw, ph = tw + 24 * S, th + 14 * S
        # Anchor leader line from nearest side of label box
        anchor_x = lx_s + pw if (lx_s + pw < px) else lx_s
        anchor_y = ly_s + ph // 2
        elbow_x = (anchor_x + px) // 2

        # Soft dark drop line + colored crisp line
        d.line([(anchor_x, anchor_y), (elbow_x, anchor_y), (px, py)], fill=(8, 12, 16, 200), width=5 * S)
        d.line([(anchor_x, anchor_y), (elbow_x, anchor_y), (px, py)], fill=col, width=2 * S)

        # Glowing double-ring pin dot at exact 3D projected pixel
        d.ellipse((px - 10 * S, py - 10 * S, px + 10 * S, py + 10 * S), fill=(col[0], col[1], col[2], 65), outline=col, width=2 * S)
        d.ellipse((px - 4 * S, py - 4 * S, px + 4 * S, py + 4 * S), fill=TEXT_WHITE)

        # Pill label
        d.rounded_rectangle((lx_s, ly_s, lx_s + pw, ly_s + ph), radius=7 * S, fill=(10, 18, 25, 236), outline=col, width=2 * S)
        d.text((lx_s + 12 * S, ly_s + 7 * S - tb[1]), label, font=pin_font, fill=TEXT_WHITE)

    # Right-side GRID INSPECTOR panel (width ~268px)
    ix0, iy0 = W - 290 * S, 20 * S
    iw, ih = 266 * S, 434 * S
    draw_panel(d, (ix0, iy0, ix0 + iw, iy0 + ih), radius=14 * S, fill=BG_CARD_DARK, outline=BORDER_CYAN, width=2 * S)
    d.rounded_rectangle((ix0 + 2 * S, iy0 + 2 * S, ix0 + iw - 2 * S, iy0 + 6 * S), radius=3 * S, fill=ACCENT_CYAN)

    d.text((ix0 + 18 * S, iy0 + 18 * S), "GRID INSPECTOR", font=fnt(FONT_BOLD, 15 * S), fill=TEXT_WHITE)
    draw_pill(d, (ix0 + iw - 86 * S, iy0 + 17 * S), "CRITICAL", fnt(FONT_BOLD, 10 * S), tint_dark(ACCENT_RED, 0.30), (255, 118, 120, 255), pad_x=9 * S, pad_y=3 * S, radius=5 * S, outline=ACCENT_RED, width=1 * S)

    d.line([(ix0 + 18 * S, iy0 + 50 * S), (ix0 + iw - 18 * S, iy0 + 50 * S)], fill=(70, 100, 120, 110), width=1 * S)

    # Breaker #2 load
    d.text((ix0 + 18 * S, iy0 + 62 * S), "Breaker #2", font=fnt(FONT_BOLD, 12 * S), fill=TEXT_MUTED)
    d.text((ix0 + iw - 118 * S, iy0 + 61 * S), "14.2A / 15.0A", font=fnt(FONT_MONO_B, 12 * S), fill=ACCENT_RED)
    draw_bar(d, (ix0 + 18 * S, iy0 + 86 * S, ix0 + iw - 18 * S, iy0 + 104 * S), 0.94, ACCENT_AMBER, ACCENT_RED, radius=6 * S, segments=10)
    d.text((ix0 + 18 * S, iy0 + 110 * S), "LOAD 94%  ·  EST. 950W ACTIVE", font=fnt(FONT_MONO, 10 * S), fill=ACCENT_AMBER)

    d.line([(ix0 + 18 * S, iy0 + 136 * S), (ix0 + iw - 18 * S, iy0 + 136 * S)], fill=(70, 100, 120, 110), width=1 * S)

    # Connected nodes list
    d.text((ix0 + 18 * S, iy0 + 148 * S), "CONNECTED NODES", font=fnt(FONT_BOLD, 11 * S), fill=TEXT_MUTED)
    nodes = [
        ("Gaming Laptop", "180W", ACCENT_CYAN),
        ("Mini-ITX Rig", "420W", ACCENT_AMBER),
        ("Floor Strips x3", "240W", ACCENT_ORANGE),
        ("Desk Devices", "110W", ACCENT_GREEN),
    ]
    ny = iy0 + 178 * S
    for nlabel, npow, ncol in nodes:
        d.ellipse((ix0 + 18 * S, ny + 5 * S, ix0 + 27 * S, ny + 14 * S), fill=ncol)
        d.text((ix0 + 36 * S, ny), nlabel, font=fnt(FONT_REG, 12.5 * S), fill=TEXT_WHITE)
        d.text((ix0 + iw - 56 * S, ny), npow, font=fnt(FONT_MONO_B, 12 * S), fill=ncol)
        ny += 30 * S

    d.line([(ix0 + 18 * S, ny + 8 * S), (ix0 + iw - 18 * S, ny + 8 * S)], fill=(70, 100, 120, 110), width=1 * S)

    # Network status
    ny += 22 * S
    d.text((ix0 + 18 * S, ny), "NETWORK STATUS", font=fnt(FONT_BOLD, 11 * S), fill=TEXT_MUTED)
    draw_wifi_icon(d, ix0 + 18 * S, ny + 26 * S, scale=0.72 * S, active_bars=2)
    d.text((ix0 + 62 * S, ny + 24 * S), "Wi-Fi: CONGESTED", font=fnt(FONT_BOLD, 12 * S), fill=ACCENT_AMBER)
    d.text((ix0 + 62 * S, ny + 43 * S), "280 ms · 12% loss", font=fnt(FONT_MONO, 11 * S), fill=TEXT_MUTED)

    # Trip risk footer box inside Inspector
    draw_panel(d, (ix0 + 18 * S, iy0 + ih - 52 * S, ix0 + iw - 18 * S, iy0 + ih - 16 * S), radius=8 * S, fill=tint_dark(ACCENT_RED, 0.28), outline=ACCENT_RED, width=2 * S)
    d.text((ix0 + 32 * S, iy0 + ih - 42 * S), "TRIP RISK:", font=fnt(FONT_BOLD, 12 * S), fill=TEXT_WHITE)
    d.text((ix0 + iw - 102 * S, iy0 + ih - 43 * S), "CRITICAL", font=fnt(FONT_MONO_B, 13 * S), fill=(255, 118, 120, 255))

    # Bottom-center compact build toolbar
    tools = [
        ("Q", "Place Strip"),
        ("W", "Route Cable"),
        ("E", "Tap Outlet"),
        ("R", "Cut Power"),
        ("TAB", "Desk View"),
    ]
    tw_box, th_box = 780 * S, 52 * S
    tx0 = (W - tw_box) // 2
    ty0 = H - 72 * S
    draw_panel(d, (tx0, ty0, tx0 + tw_box, ty0 + th_box), radius=12 * S, fill=BG_CARD_DARK, outline=BORDER_SLATE, width=2 * S)
    step = tw_box // len(tools)
    for i, (key, label) in enumerate(tools):
        cx = tx0 + i * step + 18 * S
        kw = 44 * S if key == "TAB" else 28 * S
        d.rounded_rectangle((cx, ty0 + 12 * S, cx + kw, ty0 + 40 * S), radius=6 * S, fill=(32, 52, 68, 240), outline=BORDER_CYAN if i == 1 else BORDER_SLATE, width=1 * S)
        kb = d.textbbox((0, 0), key, font=fnt(FONT_MONO_B, 11 * S))
        d.text((cx + (kw - (kb[2] - kb[0])) // 2, ty0 + 18 * S), key, font=fnt(FONT_MONO_B, 11 * S), fill=ACCENT_CYAN if i == 1 else TEXT_WHITE)
        d.text((cx + kw + 10 * S, ty0 + 17 * S), label, font=fnt(FONT_BOLD, 12 * S), fill=TEXT_WHITE if i == 1 else TEXT_MUTED)
        if i < len(tools) - 1:
            d.line([(tx0 + (i + 1) * step, ty0 + 12 * S), (tx0 + (i + 1) * step, ty0 + th_box - 12 * S)], fill=(65, 92, 110, 120), width=1 * S)

    ov_small = ov.resize((1280, 800), Image.Resampling.LANCZOS)
    final = Image.alpha_composite(base, ov_small).convert("RGB")
    final.save(OUT_TACTICAL, quality=95)
    print(f"[UI] Saved {OUT_TACTICAL}")


# ---------------------------------------------------------------------------
# 3. Model & Prop Showcase Sheet (1920x1200, 2x supersampled)
# ---------------------------------------------------------------------------
def build_prop_sheet():
    W, H = 1920, 1200
    canvas = Image.new("RGBA", (W, H), (14, 24, 32, 255))
    d_bg = ImageDraw.Draw(canvas)

    # Subtle blueprint grid background
    for gx in range(0, W, 60):
        d_bg.line([(gx, 0), (gx, H)], fill=(28, 48, 64, 95), width=1)
    for gy in range(0, H, 60):
        d_bg.line([(0, gy), (W, gy)], fill=(28, 48, 64, 95), width=1)

    # Top header bar
    d_bg.rectangle((0, 0, W, 108), fill=(9, 16, 22, 240))
    d_bg.line([(0, 108), (W, 108)], fill=(32, 210, 240, 150), width=2)
    d_bg.text((54, 28), "CABLEFIELD  ·  3D ASSET SHOWCASE", font=fnt(FONT_BOLD, 34), fill=TEXT_WHITE)
    d_bg.text((56, 72), "BLENDER 5.3.1 CYCLES   →   GODOT 4 glTF 2.0", font=fnt(FONT_MONO_B, 16), fill=ACCENT_CYAN)
    draw_pill(d_bg, (W - 332, 34), "PBR · 1280×800 PROTOTYPE", fnt(FONT_MONO_B, 14), (20, 42, 56, 240), ACCENT_CYAN, pad_x=18, pad_y=10, radius=8, outline=BORDER_CYAN, width=2)

    cards = [
        ("01", "Student Desk & Gaming Laptop", "HERO WORKSTATION", "Birchwood desk, RGB laptop, pixel-art mini-game", "prop_desk_laptop.png", ACCENT_CYAN),
        ("02", "Overloaded 6-Socket Strip", "POWER HAZARD", "Recessed sockets, plugs, tape, power brick", "prop_power_strip.png", ACCENT_ORANGE),
        ("03", "Circuit Breaker Box", "WALL INFRASTRUCTURE", "8 switches, status LEDs, hazard plaque, conduit", "prop_breaker_box.png", ACCENT_RED),
        ("04", "Campus Wi-Fi Router", "NETWORK NODE", "3 angled antennas, amber LEDs, signal rings", "prop_wifi_router.png", ACCENT_CYAN),
        ("05", "Mini-ITX Rig & Power Bank", "CONTRABAND HARDWARE", "Tempered glass PC, cyan fan, monitor, battery", "prop_mini_itx_pc.png", ACCENT_GREEN),
        ("06", "Teacher Boss", "PATROL AI UNIT", "Blazer, glasses, clipboard, pointer, vision cone", "prop_teacher_boss.png", ACCENT_AMBER),
    ]

    cols, rows = 3, 2
    mx, my_top, gap_x, gap_y = 54, 144, 34, 32
    cw = (W - mx * 2 - gap_x * (cols - 1)) // cols
    ch = 472

    for idx, (num, title, tag, caption, fname, accent) in enumerate(cards):
        col = idx % cols
        row = idx // cols
        x0 = mx + col * (cw + gap_x)
        y0 = my_top + row * (ch + gap_y)
        x1, y1 = x0 + cw, y0 + ch

        # Card body
        d_bg.rounded_rectangle((x0, y0, x1, y1), radius=14, fill=(10, 18, 25, 240), outline=(72, 106, 128, 165), width=2)

        # Paste studio prop render seamlessly inside upper frame
        img_box_h = 354
        prop_img = Image.open(os.path.join(PROPS_DIR, fname)).convert("RGBA")
        # Cover-fit cleanly to (cw - 8, img_box_h)
        target_w, target_h = cw - 8, img_box_h
        pw, ph = prop_img.size
        scale = max(target_w / pw, target_h / ph)
        rw, rh = int(pw * scale), int(ph * scale)
        prop_r = prop_img.resize((rw, rh), Image.Resampling.LANCZOS)
        crop_x = (rw - target_w) // 2
        crop_y = (rh - target_h) // 2
        prop_c = prop_r.crop((crop_x, crop_y, crop_x + target_w, crop_y + target_h))

        # Rounded top mask
        mask = Image.new("L", (target_w, target_h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, target_w, target_h + 16), radius=11, fill=255)
        canvas.paste(prop_c, (x0 + 4, y0 + 4), mask)

        # Subtle accent corner ticks
        tk = 16
        d_bg.line([(x0 + 10, y0 + 10), (x0 + 10 + tk, y0 + 10)], fill=accent, width=3)
        d_bg.line([(x0 + 10, y0 + 10), (x0 + 10, y0 + 10 + tk)], fill=accent, width=3)
        d_bg.line([(x1 - 10, y0 + 10), (x1 - 10 - tk, y0 + 10)], fill=accent, width=3)
        d_bg.line([(x1 - 10, y0 + 10), (x1 - 10, y0 + 10 + tk)], fill=accent, width=3)

        # Card number badge
        draw_pill(d_bg, (x0 + 18, y0 + 18), num, fnt(FONT_MONO_B, 14), (9, 16, 22, 220), accent, pad_x=10, pad_y=4, radius=6, outline=accent, width=1)

        # Lower info strip
        d_bg.line([(x0 + 16, y0 + img_box_h + 8), (x1 - 16, y0 + img_box_h + 8)], fill=(58, 86, 106, 130), width=1)
        d_bg.text((x0 + 20, y0 + img_box_h + 22), title, font=fnt(FONT_BOLD, 21), fill=TEXT_WHITE)
        draw_pill(d_bg, (x0 + 20, y0 + img_box_h + 56), tag, fnt(FONT_BOLD, 11), tint_dark(accent, 0.22), accent, pad_x=10, pad_y=4, radius=5, outline=accent, width=1)
        d_bg.text((x0 + 20, y0 + img_box_h + 84), caption, font=fnt(FONT_REG, 14), fill=TEXT_MUTED)

    # Footer
    d_bg.rectangle((0, H - 52, W, H), fill=(9, 16, 22, 235))
    d_bg.line([(0, H - 52), (W, H - 52)], fill=(58, 86, 106, 140), width=1)
    footer_text = r"Source: D:\Cablefield\assets\models\source\classroom_prototype.blend   ·   Exports: classroom_prototype.glb / desk_workstation_kit.glb"
    d_bg.text((54, H - 35), footer_text, font=fnt(FONT_MONO, 14), fill=TEXT_MUTED)

    canvas.convert("RGB").save(OUT_PROPS, quality=95)
    print(f"[UI] Saved {OUT_PROPS}")


if __name__ == "__main__":
    build_gameplay_hud()
    build_tactical_view()
    build_prop_sheet()
    print("[Done] All 3 Option 1 UI/Showcase images generated!")
