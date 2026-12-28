import os
import math
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = r"D:\Cablefield\assets\icons"
SHEET_PATH = r"C:\Users\xue\.gemini\antigravity\brain\aa7eeceb-a444-47ce-833b-2b24898e3e54\scratch\icon_contact_sheet.png"

os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(os.path.dirname(SHEET_PATH), exist_ok=True)

# Cold Precision German Instrument Palette
BLACK = (5, 6, 8, 255)
INK = (10, 13, 18, 255)
CARD_BG = (12, 15, 20, 255)
DARK_METAL = (30, 36, 44, 255)
MID_METAL = (56, 66, 78, 255)
SLATE = (76, 94, 108, 255)
SLATE_LIGHT = (122, 142, 158, 255)
SLATE_EDGE = (162, 179, 192, 255)
TILE_EDGE = (125, 134, 143, 255)
HAIRLINE = (40, 43, 48, 255)
WHITE = (244, 246, 248, 255)
GRAY = (208, 214, 220, 255)
DIM = (118, 125, 133, 255)
RED = (226, 0, 26, 255)
GREEN = (69, 216, 130, 255)
CAL_GREEN = (124, 184, 152, 255)
AMBER = (255, 180, 30, 255)
ORANGE = (240, 128, 42, 255)
COPPER = (198, 118, 68, 255)
CYAN = (96, 196, 228, 255)

FONT_BOLD = r"C:\Windows\Fonts\segoeuib.ttf"
FONT_MONO = r"C:\Windows\Fonts\consolab.ttf"
FONT_CJK = r"C:\Windows\Fonts\msyhbd.ttc"


def new_canvas(w, h, scale=4):
    return Image.new("RGBA", (w * scale, h * scale), (0, 0, 0, 0)), scale


def finish(img, w, h, name):
    out = img.resize((w, h), Image.Resampling.LANCZOS)
    path = os.path.join(OUT_DIR, name)
    out.save(path, "PNG")
    print(f"Saved {name} ({out.width}x{out.height})")
    return path


def load_font(path, size):
    try:
        return ImageFont.truetype(path, size)
    except Exception:
        return ImageFont.load_default()


# -----------------------------------------------------------------------------
# 1. SIX CARTOON-STYLIZED HARDWARE EQUIPMENT ILLUSTRATIONS (256x256 RGBA)
# -----------------------------------------------------------------------------

def draw_equip_power_bank():
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)

    # Playful coiled braided cable looping around lower-left corner
    d.arc([20*s, 148*s, 128*s, 232*s], 110, 315, fill=INK, width=14*s)
    d.arc([20*s, 148*s, 128*s, 232*s], 112, 313, fill=SLATE, width=9*s)
    d.arc([26*s, 152*s, 124*s, 228*s], 125, 290, fill=SLATE_EDGE, width=2*s)
    # Cable plug tip entering bottom-left
    d.rounded_rectangle([94*s, 200*s, 122*s, 222*s], radius=5*s, fill=MID_METAL, outline=INK, width=4*s)
    d.rectangle([120*s, 205*s, 134*s, 217*s], fill=SLATE_EDGE, outline=INK, width=3*s)

    # Soft shadow under brick
    d.ellipse([48*s, 198*s, 222*s, 228*s], fill=(0, 0, 0, 90))

    # Main anodized dark-slate rounded brick (slight 3/4 tilt via layered back)
    d.rounded_rectangle([62*s, 44*s, 204*s, 202*s], radius=24*s, fill=BLACK, outline=INK, width=6*s)
    d.rounded_rectangle([54*s, 36*s, 196*s, 194*s], radius=24*s, fill=DARK_METAL, outline=INK, width=6*s)

    # Brushed silver top cap
    d.rounded_rectangle([54*s, 36*s, 196*s, 78*s], radius=22*s, fill=GRAY, outline=INK, width=5*s)
    d.rectangle([57*s, 58*s, 193*s, 78*s], fill=SLATE_EDGE)
    d.line([58*s, 78*s, 192*s, 78*s], fill=INK, width=4*s)

    # Top metallic specular highlight
    d.rounded_rectangle([68*s, 44*s, 146*s, 54*s], radius=5*s, fill=WHITE)

    # USB-C and USB-A ports on top edge
    d.rounded_rectangle([84*s, 47*s, 118*s, 61*s], radius=6*s, fill=BLACK, outline=INK, width=3*s)
    d.rectangle([90*s, 53*s, 112*s, 55*s], fill=SLATE_EDGE)
    d.rounded_rectangle([134*s, 46*s, 168*s, 62*s], radius=4*s, fill=BLACK, outline=INK, width=3*s)
    d.rectangle([139*s, 50*s, 163*s, 56*s], fill=SLATE)

    # Recessed front indicator panel
    d.rounded_rectangle([76*s, 96*s, 174*s, 174*s], radius=12*s, fill=CARD_BG, outline=HAIRLINE, width=3*s)

    # 4 glowing green charge dots
    for i in range(4):
        cx = (94 + i * 21) * s
        cy = 122 * s
        d.ellipse([cx - 10*s, cy - 10*s, cx + 10*s, cy + 10*s], fill=(69, 216, 130, 65))
        d.ellipse([cx - 6*s, cy - 6*s, cx + 6*s, cy + 6*s], fill=GREEN, outline=INK, width=2*s)
        d.ellipse([cx - 2*s, cy - 3*s, cx + 1*s, cy], fill=WHITE)

    # Crisp bolt badge + capacity readout
    bolt = [(127*s, 139*s), (116*s, 155*s), (125*s, 155*s), (121*s, 169*s), (136*s, 151*s), (126*s, 151*s)]
    d.polygon(bolt, fill=AMBER, outline=INK, width=2*s)

    # Side rim highlight
    d.line([62*s, 86*s, 62*s, 180*s], fill=SLATE_LIGHT, width=3*s)

    # Subtle spark dots
    f = load_font(FONT_MONO, 13*s)
    d.text((88*s, 147*s), "20K", fill=DIM, font=f)
    d.text((140*s, 147*s), "PD", fill=CAL_GREEN, font=f)

    return finish(img, 256, 256, "equip_power_bank.png")


def draw_equip_surge_strip():
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)

    # Safety-orange cord curving out bottom-right with grounded plug
    d.arc([120*s, 130*s, 238*s, 236*s], 350, 175, fill=INK, width=14*s)
    d.arc([120*s, 130*s, 238*s, 236*s], 352, 173, fill=ORANGE, width=9*s)
    d.arc([126*s, 136*s, 232*s, 230*s], 10, 150, fill=AMBER, width=2*s)
    # Grounded plug
    d.rounded_rectangle([188*s, 118*s, 224*s, 150*s], radius=7*s, fill=DARK_METAL, outline=INK, width=4*s)
    d.rectangle([196*s, 102*s, 202*s, 120*s], fill=GRAY, outline=INK, width=2*s)
    d.rectangle([210*s, 102*s, 216*s, 120*s], fill=GRAY, outline=INK, width=2*s)

    # Shadow
    d.ellipse([24*s, 170*s, 206*s, 212*s], fill=(0, 0, 0, 90))

    # 3/4 matte ivory/steel 6-socket strip
    side_poly = [(26*s, 116*s), (154*s, 198*s), (212*s, 160*s), (212*s, 176*s), (154*s, 218*s), (26*s, 136*s)]
    d.polygon(side_poly, fill=MID_METAL, outline=INK, width=5*s)

    top_poly = [(26*s, 116*s), (86*s, 72*s), (212*s, 160*s), (154*s, 198*s)]
    d.polygon(top_poly, fill=GRAY, outline=INK, width=6*s)

    # Crisp bevel highlight along top-left edge
    d.line([30*s, 116*s, 86*s, 76*s], fill=WHITE, width=4*s)

    # Recessed dark outlet rail
    rail_poly = [(58*s, 104*s), (86*s, 84*s), (188*s, 155*s), (160*s, 175*s)]
    d.polygon(rail_poly, fill=SLATE_EDGE, outline=INK, width=3*s)

    # 3 paired 3-prong recessed outlets (6 slots stylized cleanly)
    for i in range(4):
        t = 0.14 + i * 0.22
        cx = int((76 + t * 102) * s)
        cy = int((98 + t * 68) * s)
        d.ellipse([cx - 11*s, cy - 8*s, cx + 11*s, cy + 8*s], fill=DARK_METAL, outline=INK, width=2*s)
        d.line([cx - 5*s, cy - 3*s, cx - 2*s, cy + 1*s], fill=BLACK, width=3*s)
        d.line([cx + 2*s, cy - 3*s, cx + 5*s, cy + 1*s], fill=BLACK, width=3*s)
        d.ellipse([cx - 2*s, cy + 2*s, cx + 2*s, cy + 6*s], fill=BLACK)

    # Leica-red illuminated rocker switch
    sw = [(44*s, 118*s), (60*s, 107*s), (76*s, 118*s), (60*s, 129*s)]
    d.polygon(sw, fill=RED, outline=INK, width=3*s)
    d.line([50*s, 118*s, 60*s, 111*s], fill=(255, 160, 160, 255), width=2*s)

    # Yellow voltage warning badge on front bevel
    badge = [(46*s, 136*s), (72*s, 154*s), (72*s, 168*s), (46*s, 150*s)]
    d.polygon(badge, fill=AMBER, outline=INK, width=2*s)
    f = load_font(FONT_BOLD, 16*s)
    d.text((130*s, 54*s), "15A+", fill=AMBER, font=f)
    # Floating tiny surge shield
    d.rounded_rectangle([120*s, 46*s, 184*s, 78*s], radius=8*s, outline=AMBER, width=3*s)

    return finish(img, 256, 256, "equip_surge_strip.png")


def draw_equip_wifi_booster():
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)

    # Concentric steel-cyan signal arcs
    for i, rad in enumerate([48, 72, 96]):
        col = (96, 196, 228, 220 - i * 50)
        d.arc([(128 - rad)*s, (86 - rad)*s, (128 + rad)*s, (86 + rad)*s], 215, 325, fill=col, width=6*s)

    # Dual matte-black articulated antennas
    for ax, tilt in [(78, -14), (178, 14)]:
        d.polygon([
            ((ax - 7)*s, 128*s), ((ax + 7)*s, 128*s),
            ((ax + 5 + tilt)*s, 48*s), ((ax - 5 + tilt)*s, 48*s),
        ], fill=DARK_METAL, outline=INK, width=4*s)
        d.ellipse([(ax + tilt - 6)*s, 40*s, (ax + tilt + 6)*s, 52*s], fill=SLATE_EDGE, outline=INK, width=3*s)
        # Articulation hinge
        d.ellipse([(ax - 9)*s, 118*s, (ax + 9)*s, 136*s], fill=MID_METAL, outline=INK, width=3*s)

    # Soft shadow
    d.ellipse([36*s, 192*s, 220*s, 222*s], fill=(0, 0, 0, 90))

    # Desktop repeater chassis
    d.rounded_rectangle([42*s, 132*s, 214*s, 204*s], radius=16*s, fill=DARK_METAL, outline=INK, width=6*s)
    d.rounded_rectangle([48*s, 138*s, 208*s, 162*s], radius=12*s, fill=SLATE, outline=INK, width=3*s)
    d.line([58*s, 144*s, 160*s, 144*s], fill=SLATE_EDGE, width=3*s)

    # Ventilation slots
    for i in range(6):
        vx = (114 + i * 13) * s
        d.rounded_rectangle([vx, 174*s, vx + 6*s, 192*s], radius=2*s, fill=BLACK, outline=HAIRLINE, width=1*s)

    # Micro LEDs
    leds = [(64, GREEN), (82, AMBER), (100, CYAN)]
    for lx, col in leds:
        d.ellipse([(lx - 7)*s, 176*s, (lx + 7)*s, 190*s], fill=(col[0], col[1], col[2], 70))
        d.ellipse([(lx - 4)*s, 179*s, (lx + 4)*s, 187*s], fill=col, outline=INK, width=2*s)

    # Rubber feet
    d.rounded_rectangle([58*s, 202*s, 86*s, 212*s], radius=3*s, fill=BLACK)
    d.rounded_rectangle([170*s, 202*s, 198*s, 212*s], radius=3*s, fill=BLACK)

    return finish(img, 256, 256, "equip_wifi_booster.png")


def draw_equip_cooling_pad():
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)

    # Shadow
    d.ellipse([26*s, 186*s, 230*s, 222*s], fill=(0, 0, 0, 90))

    # Wedge stand side
    d.polygon([(26*s, 176*s), (230*s, 176*s), (222*s, 202*s), (34*s, 202*s)], fill=BLACK, outline=INK, width=5*s)
    # Angled gunmetal cooling deck
    d.rounded_rectangle([24*s, 72*s, 232*s, 188*s], radius=18*s, fill=MID_METAL, outline=INK, width=6*s)
    # Metallic perforated surface
    d.rounded_rectangle([36*s, 84*s, 220*s, 176*s], radius=12*s, fill=DARK_METAL, outline=SLATE_EDGE, width=3*s)

    # Twin stylized spinning turbine fans
    for cx in [86, 170]:
        cy = 130
        d.ellipse([(cx - 38)*s, (cy - 38)*s, (cx + 38)*s, (cy + 38)*s], fill=CARD_BG, outline=SLATE_EDGE, width=4*s)
        d.ellipse([(cx - 32)*s, (cy - 32)*s, (cx + 32)*s, (cy + 32)*s], outline=SLATE, width=2*s)
        # 5 curved turbine blades
        for b in range(5):
            ang = math.radians(b * 72 + 18)
            x1 = cx + math.cos(ang) * 10
            y1 = cy + math.sin(ang) * 10
            x2 = cx + math.cos(ang + 0.55) * 29
            y2 = cy + math.sin(ang + 0.55) * 29
            x3 = cx + math.cos(ang + 0.12) * 29
            y3 = cy + math.sin(ang + 0.12) * 29
            d.polygon([(x1*s, y1*s), (x2*s, y2*s), (x3*s, y3*s)], fill=SLATE_LIGHT, outline=INK, width=2*s)
        d.ellipse([(cx - 9)*s, (cy - 9)*s, (cx + 9)*s, (cy + 9)*s], fill=GRAY, outline=INK, width=3*s)
        d.ellipse([(cx - 3)*s, (cy - 3)*s, (cx + 3)*s, (cy + 3)*s], fill=CYAN)

    # Front rubber stopper lip + LED dot
    d.rounded_rectangle([68*s, 178*s, 188*s, 194*s], radius=5*s, fill=BLACK, outline=INK, width=3*s)
    d.ellipse([124*s, 183*s, 132*s, 191*s], fill=GREEN)

    # Subtle airflow arrows above
    for ax in [86, 170]:
        d.line([ax*s, 66*s, ax*s, 42*s], fill=CYAN, width=4*s)
        d.polygon([(ax*s, 36*s), ((ax - 8)*s, 49*s), ((ax + 8)*s, 49*s)], fill=CYAN)

    return finish(img, 256, 256, "equip_cooling_pad.png")


def draw_equip_privacy_screen():
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)

    # Metallic angled privacy glass pane
    glass_poly = [(34*s, 66*s), (168*s, 44*s), (186*s, 200*s), (52*s, 218*s)]
    d.polygon(glass_poly, fill=(24, 34, 44, 245), outline=INK, width=6*s)

    # Diagonal micro-louver stripes
    for i in range(9):
        x0 = 46 + i * 14
        d.line([(x0*s, 72*s), ((x0 + 16)*s, 198*s)], fill=(76, 94, 108, 170), width=4*s)

    # Metallic glass edge highlight
    d.line([38*s, 68*s, 166*s, 47*s], fill=WHITE, width=4*s)
    d.line([38*s, 68*s, 54*s, 214*s], fill=SLATE_EDGE, width=3*s)

    # Deflected peeking eye on right side
    ex, ey = 208, 106
    d.ellipse([(ex - 30)*s, (ey - 18)*s, (ex + 30)*s, (ey + 18)*s], fill=WHITE, outline=INK, width=4*s)
    d.ellipse([(ex - 13)*s, (ey - 12)*s, (ex + 5)*s, (ey + 12)*s], fill=SLATE, outline=INK, width=2*s)
    d.ellipse([(ex - 8)*s, (ey - 6)*s, (ex)*s, (ey + 4)*s], fill=BLACK)

    # Dashed peek ray hitting glass & bouncing off with crisp Leica-red X
    d.line([(182*s, 110*s), (144*s, 118*s)], fill=RED, width=5*s)
    d.line([(144*s, 118*s), (178*s, 152*s)], fill=RED, width=4*s)
    # Crisp red X mark
    cx, cy = 144, 118
    d.line([((cx - 10)*s, (cy - 10)*s), ((cx + 10)*s, (cy + 10)*s)], fill=RED, width=5*s)
    d.line([((cx - 10)*s, (cy + 10)*s), ((cx + 10)*s, (cy - 10)*s)], fill=RED, width=5*s)

    # Sleek corner [H] keycap badge
    d.rounded_rectangle([148*s, 170*s, 214*s, 224*s], radius=12*s, fill=DARK_METAL, outline=SLATE_EDGE, width=4*s)
    d.rounded_rectangle([156*s, 176*s, 206*s, 212*s], radius=8*s, fill=SLATE, outline=INK, width=2*s)
    f = load_font(FONT_BOLD, 28*s)
    d.text((170*s, 175*s), "H", fill=WHITE, font=f)

    return finish(img, 256, 256, "equip_privacy_screen.png")


def draw_equip_overclock_mod():
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)

    # Twin copper heatpipes arching out top
    for ox in [88, 168]:
        d.arc([(ox - 28)*s, 22*s, (ox + 28)*s, 92*s], 180, 360, fill=INK, width=15*s)
        d.arc([(ox - 28)*s, 22*s, (ox + 28)*s, 92*s], 182, 358, fill=COPPER, width=9*s)
        d.arc([(ox - 24)*s, 26*s, (ox + 24)*s, 88*s], 200, 330, fill=AMBER, width=2*s)

    # Matte-black PCB board
    d.rounded_rectangle([38*s, 62*s, 218*s, 208*s], radius=14*s, fill=CARD_BG, outline=INK, width=6*s)
    d.rounded_rectangle([44*s, 68*s, 212*s, 202*s], radius=10*s, outline=SLATE, width=2*s)

    # PCB gold contact fingers along bottom
    for i in range(9):
        fx = (58 + i * 16) * s
        d.rectangle([fx, 206*s, fx + 9*s, 220*s], fill=AMBER, outline=INK, width=2*s)

    # Brushed aluminum heatsink fins on left & right
    for i in range(5):
        fy = (84 + i * 20) * s
        d.rounded_rectangle([54*s, fy, 84*s, fy + 11*s], radius=3*s, fill=SLATE_EDGE, outline=INK, width=2*s)
        d.rounded_rectangle([172*s, fy, 202*s, fy + 11*s], radius=3*s, fill=SLATE_EDGE, outline=INK, width=2*s)

    # Miniature capacitors
    for cy in [88, 178]:
        d.ellipse([96*s, cy*s, 114*s, (cy + 18)*s], fill=MID_METAL, outline=INK, width=2*s)
        d.ellipse([142*s, cy*s, 160*s, (cy + 18)*s], fill=MID_METAL, outline=INK, width=2*s)

    # Glowing amber quartz core chip in center
    d.rounded_rectangle([94*s, 102*s, 162*s, 168*s], radius=10*s, fill=(255, 180, 30, 55))
    d.rounded_rectangle([98*s, 106*s, 158*s, 164*s], radius=8*s, fill=AMBER, outline=INK, width=4*s)
    d.rounded_rectangle([106*s, 114*s, 150*s, 156*s], radius=5*s, fill=DARK_METAL, outline=INK, width=2*s)

    # Crisp bolt emblem inside chip
    bolt = [(132*s, 118*s), (118*s, 137*s), (128*s, 137*s), (124*s, 152*s), (141*s, 133*s), (130*s, 133*s)]
    d.polygon(bolt, fill=AMBER, outline=WHITE, width=1*s)

    return finish(img, 256, 256, "equip_overclock_mod.png")


# -----------------------------------------------------------------------------
# 2. FOUR STYLIZED CARTOON TEACHER BOSS PORTRAITS (256x256 RGBA)
# -----------------------------------------------------------------------------

def draw_portrait_base(d, s, accent_color):
    # Sleek squircle/circle instrument badge backdrop
    d.ellipse([14*s, 14*s, 242*s, 242*s], fill=CARD_BG, outline=TILE_EDGE, width=5*s)
    d.ellipse([24*s, 24*s, 232*s, 232*s], fill=(20, 26, 34, 255), outline=HAIRLINE, width=2*s)
    # Subtle accent ring segment top-left
    d.arc([14*s, 14*s, 242*s, 242*s], 195, 295, fill=accent_color, width=5*s)


def draw_teacher_chen():
    # Mr. Chen · Math: neat parted hair, black rectangular glasses, steel blazer, crimson tie, chalk & triangle ruler
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)
    draw_portrait_base(d, s, CYAN)

    # Shoulders & cold-steel blazer
    d.rounded_rectangle([54*s, 158*s, 202*s, 232*s], radius=36*s, fill=SLATE, outline=INK, width=5*s)
    # Shirt V + crimson tie
    d.polygon([(104*s, 158*s), (152*s, 158*s), (128*s, 214*s)], fill=WHITE, outline=INK, width=3*s)
    d.polygon([(121*s, 162*s), (135*s, 162*s), (132*s, 208*s), (128*s, 216*s), (124*s, 208*s)], fill=RED, outline=INK, width=2*s)

    # Neck & head
    d.rectangle([114*s, 134*s, 142*s, 164*s], fill=(235, 198, 168, 255), outline=INK, width=3*s)
    d.rounded_rectangle([84*s, 62*s, 172*s, 148*s], radius=32*s, fill=(242, 206, 176, 255), outline=INK, width=5*s)

    # Neat parted dark hair
    d.pieslice([78*s, 48*s, 178*s, 118*s], 180, 360, fill=BLACK, outline=INK, width=4*s)
    d.polygon([(82*s, 82*s), (126*s, 66*s), (174*s, 84*s), (174*s, 72*s), (82*s, 72*s)], fill=DARK_METAL)

    # Black rectangular glasses
    d.rounded_rectangle([94*s, 96*s, 123*s, 114*s], radius=3*s, fill=(210, 230, 240, 120), outline=BLACK, width=4*s)
    d.rounded_rectangle([133*s, 96*s, 162*s, 114*s], radius=3*s, fill=(210, 230, 240, 120), outline=BLACK, width=4*s)
    d.line([123*s, 104*s, 133*s, 104*s], fill=BLACK, width=4*s)
    # Eyes & composed brow
    d.ellipse([105*s, 102*s, 112*s, 109*s], fill=BLACK)
    d.ellipse([144*s, 102*s, 151*s, 109*s], fill=BLACK)
    d.line([96*s, 91*s, 121*s, 90*s], fill=BLACK, width=3*s)
    d.line([135*s, 90*s, 160*s, 91*s], fill=BLACK, width=3*s)
    # Subtle smile
    d.arc([116*s, 122*s, 140*s, 134*s], 10, 170, fill=INK, width=3*s)

    # Wooden triangle ruler held in front-right
    tri = [(164*s, 198*s), (218*s, 198*s), (164*s, 142*s)]
    d.polygon(tri, fill=AMBER, outline=INK, width=4*s)
    d.polygon([(174*s, 188*s), (196*s, 188*s), (174*s, 166*s)], fill=CARD_BG, outline=INK, width=2*s)

    # Mask outside badge circle cleanly
    mask = Image.new("L", img.size, 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([14*s, 14*s, 242*s, 242*s], fill=255)
    img.putalpha(mask)
    # Crisp outer rim
    d.ellipse([14*s, 14*s, 242*s, 242*s], outline=TILE_EDGE, width=5*s)
    d.arc([14*s, 14*s, 242*s, 242*s], 195, 295, fill=CYAN, width=5*s)

    return finish(img, 256, 256, "teacher_chen.png")


def draw_teacher_lin():
    # Ms. Lin · Physics: sharp bob hair, rimless glasses, slate lab coat, holding amber multimeter
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)
    draw_portrait_base(d, s, AMBER)

    # White/slate lab coat
    d.rounded_rectangle([54*s, 158*s, 202*s, 232*s], radius=34*s, fill=GRAY, outline=INK, width=5*s)
    d.polygon([(102*s, 158*s), (154*s, 158*s), (128*s, 224*s)], fill=DARK_METAL, outline=INK, width=3*s)
    d.line([104*s, 162*s, 96*s, 224*s], fill=SLATE, width=3*s)
    d.line([152*s, 162*s, 160*s, 224*s], fill=SLATE, width=3*s)

    # Sharp dark bob hair (back layer)
    d.rounded_rectangle([72*s, 54*s, 184*s, 160*s], radius=34*s, fill=BLACK, outline=INK, width=5*s)

    # Face
    d.rectangle([114*s, 136*s, 142*s, 164*s], fill=(244, 212, 186, 255), outline=INK, width=3*s)
    d.rounded_rectangle([88*s, 68*s, 168*s, 146*s], radius=30*s, fill=(248, 218, 194, 255), outline=INK, width=4*s)

    # Side-swept bangs
    d.polygon([(82*s, 68*s), (174*s, 68*s), (168*s, 94*s), (126*s, 82*s), (84*s, 96*s)], fill=BLACK)

    # Rimless glasses + glint
    d.rounded_rectangle([96*s, 98*s, 122*s, 113*s], radius=4*s, fill=(220, 236, 246, 95), outline=SLATE_EDGE, width=2*s)
    d.rounded_rectangle([134*s, 98*s, 160*s, 113*s], radius=4*s, fill=(220, 236, 246, 95), outline=SLATE_EDGE, width=2*s)
    d.line([122*s, 104*s, 134*s, 104*s], fill=SLATE_EDGE, width=2*s)
    d.ellipse([106*s, 102*s, 112*s, 109*s], fill=BLACK)
    d.ellipse([144*s, 102*s, 150*s, 109*s], fill=BLACK)
    d.line([118*s, 126*s, 138*s, 126*s], fill=INK, width=3*s)

    # Amber multimeter held right
    d.rounded_rectangle([168*s, 150*s, 212*s, 212*s], radius=8*s, fill=AMBER, outline=INK, width=4*s)
    d.rounded_rectangle([175*s, 158*s, 205*s, 178*s], radius=3*s, fill=CARD_BG, outline=INK, width=2*s)
    d.ellipse([179*s, 185*s, 201*s, 207*s], fill=DARK_METAL, outline=INK, width=2*s)
    d.line([190*s, 188*s, 196*s, 199*s], fill=WHITE, width=2*s)

    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse([14*s, 14*s, 242*s, 242*s], fill=255)
    img.putalpha(mask)
    d.ellipse([14*s, 14*s, 242*s, 242*s], outline=TILE_EDGE, width=5*s)
    d.arc([14*s, 14*s, 242*s, 242*s], 195, 295, fill=AMBER, width=5*s)

    return finish(img, 256, 256, "teacher_lin.png")


def draw_teacher_wu():
    # Mr. Wu · CS: casual tech jacket, turtleneck, lanyard, RJ45 cable / router antenna
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)
    draw_portrait_base(d, s, GREEN)

    # Jacket & dark turtleneck
    d.rounded_rectangle([54*s, 158*s, 202*s, 232*s], radius=34*s, fill=DARK_METAL, outline=INK, width=5*s)
    d.polygon([(98*s, 158*s), (158*s, 158*s), (144*s, 232*s), (112*s, 232*s)], fill=BLACK, outline=INK, width=3*s)
    # ID Lanyard
    d.line([104*s, 158*s, 128*s, 206*s], fill=CAL_GREEN, width=5*s)
    d.line([152*s, 158*s, 128*s, 206*s], fill=CAL_GREEN, width=5*s)
    d.rounded_rectangle([118*s, 204*s, 138*s, 226*s], radius=3*s, fill=WHITE, outline=INK, width=2*s)

    # Head & neck
    d.rectangle([114*s, 136*s, 142*s, 164*s], fill=(232, 194, 162, 255), outline=INK, width=3*s)
    d.rounded_rectangle([84*s, 64*s, 172*s, 148*s], radius=32*s, fill=(238, 202, 170, 255), outline=INK, width=5*s)

    # Slightly tousled dark tech hair
    d.pieslice([78*s, 48*s, 178*s, 114*s], 175, 365, fill=DARK_METAL, outline=INK, width=4*s)
    d.polygon([(90*s, 66*s), (108*s, 48*s), (124*s, 62*s), (142*s, 50*s), (160*s, 68*s)], fill=BLACK)

    # Focused eyes & subtle grin
    d.ellipse([104*s, 102*s, 112*s, 110*s], fill=BLACK)
    d.ellipse([144*s, 102*s, 152*s, 110*s], fill=BLACK)
    d.line([96*s, 94*s, 118*s, 94*s], fill=BLACK, width=4*s)
    d.line([138*s, 94*s, 160*s, 94*s], fill=BLACK, width=4*s)
    d.arc([114*s, 120*s, 142*s, 134*s], 15, 165, fill=INK, width=3*s)

    # RJ45 Ethernet cable & green plug held on right
    d.line([184*s, 224*s, 192*s, 176*s], fill=CYAN, width=7*s)
    d.rounded_rectangle([180*s, 148*s, 204*s, 178*s], radius=4*s, fill=SLATE_EDGE, outline=INK, width=3*s)
    d.rectangle([184*s, 142*s, 200*s, 152*s], fill=AMBER, outline=INK, width=2*s)

    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse([14*s, 14*s, 242*s, 242*s], fill=255)
    img.putalpha(mask)
    d.ellipse([14*s, 14*s, 242*s, 242*s], outline=TILE_EDGE, width=5*s)
    d.arc([14*s, 14*s, 242*s, 242*s], 195, 295, fill=GREEN, width=5*s)

    return finish(img, 256, 256, "teacher_wu.png")


def draw_teacher_zhang():
    # Dean Zhang · Boss: stern brow, silver-templed hair, dark charcoal coat, red tie, clipboard & red-tipped pointer
    img, s = new_canvas(256, 256, 4)
    d = ImageDraw.Draw(img)
    draw_portrait_base(d, s, RED)

    # Authoritative charcoal coat
    d.rounded_rectangle([48*s, 156*s, 208*s, 234*s], radius=32*s, fill=(28, 32, 38, 255), outline=INK, width=6*s)
    d.polygon([(102*s, 156*s), (154*s, 156*s), (128*s, 214*s)], fill=WHITE, outline=INK, width=3*s)
    d.polygon([(121*s, 160*s), (135*s, 160*s), (132*s, 208*s), (128*s, 216*s), (124*s, 208*s)], fill=RED, outline=INK, width=2*s)

    # Neck & square authoritative head
    d.rectangle([112*s, 134*s, 144*s, 164*s], fill=(224, 184, 154, 255), outline=INK, width=3*s)
    d.rounded_rectangle([80*s, 60*s, 176*s, 148*s], radius=24*s, fill=(232, 192, 160, 255), outline=INK, width=5*s)

    # Silver-templed hair
    d.pieslice([76*s, 46*s, 180*s, 114*s], 180, 360, fill=DARK_METAL, outline=INK, width=4*s)
    d.rectangle([78*s, 78*s, 92*s, 110*s], fill=SLATE_EDGE, outline=INK, width=2*s)
    d.rectangle([164*s, 78*s, 178*s, 110*s], fill=SLATE_EDGE, outline=INK, width=2*s)

    # Stern dark sunglasses / heavy brows
    d.rounded_rectangle([92*s, 96*s, 124*s, 114*s], radius=4*s, fill=BLACK, outline=SLATE_EDGE, width=2*s)
    d.rounded_rectangle([132*s, 96*s, 164*s, 114*s], radius=4*s, fill=BLACK, outline=SLATE_EDGE, width=2*s)
    d.line([124*s, 102*s, 132*s, 102*s], fill=SLATE_EDGE, width=3*s)
    # Diagonal specular glint
    d.line([96*s, 110*s, 106*s, 99*s], fill=WHITE, width=2*s)
    d.line([136*s, 110*s, 146*s, 99*s], fill=WHITE, width=2*s)
    # Stern angled brows
    d.line([92*s, 88*s, 122*s, 93*s], fill=BLACK, width=5*s)
    d.line([164*s, 88*s, 134*s, 93*s], fill=BLACK, width=5*s)
    # Firm straight mouth
    d.line([114*s, 129*s, 142*s, 129*s], fill=INK, width=4*s)

    # Metal clipboard + red-tipped pointer
    d.rounded_rectangle([168*s, 152*s, 212*s, 214*s], radius=5*s, fill=SLATE_EDGE, outline=INK, width=4*s)
    d.rectangle([176*s, 162*s, 204*s, 204*s], fill=WHITE, outline=INK, width=2*s)
    d.line([48*s, 212*s, 82*s, 140*s], fill=GRAY, width=6*s)
    d.ellipse([78*s, 132*s, 90*s, 144*s], fill=RED, outline=INK, width=2*s)

    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse([14*s, 14*s, 242*s, 242*s], fill=255)
    img.putalpha(mask)
    d.ellipse([14*s, 14*s, 242*s, 242*s], outline=TILE_EDGE, width=5*s)
    d.arc([14*s, 14*s, 242*s, 242*s], 195, 295, fill=RED, width=6*s)

    return finish(img, 256, 256, "teacher_zhang.png")


# -----------------------------------------------------------------------------
# 3. PHYSICAL HARDWARE CHASSIS FRAME OVERLAYS (EXACT transparent cutouts!)
# -----------------------------------------------------------------------------

def draw_device_laptop_frame():
    # 1:1 MacBook Pro 14" Space Black Replica (560x364 RGBA, 4x supersampled)
    # Exact transparent screen cutout: x=14..546, y=14..312 (532x298, r=7 top / r=2 bottom)
    # Authentic opaque camera notch protruding at x=242..318, y=14..30
    W, H = 560, 364
    img, s = new_canvas(W, H, 4)
    d = ImageDraw.Draw(img)

    # Faint grounding shadow under unibody base
    d.rounded_rectangle([14*s, 353*s, 546*s, 363*s], radius=5*s, fill=(0, 0, 0, 110))

    # Outer Space Black anodized aluminum lid shell (x=6..554, y=4..320, r=14)
    for px in range(6*s, 554*s):
        t = (px - 6*s) / float(548*s)
        # Subtle bead-blasted Space Black horizontal sheen (#282C32 -> #171A1E -> #2E333A)
        wave = math.cos(t * math.pi * 2.0) * 0.5 + 0.5
        r_c = int(23 + wave * 20)
        g_c = int(26 + wave * 21)
        b_c = int(30 + wave * 24)
        d.line([(px, 4*s), (px, 318*s)], fill=(r_c, g_c, b_c, 255))

    # Mask outer lid to clean 14px rounded corners
    lid_mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(lid_mask).rounded_rectangle([6*s, 4*s, 554*s, 319*s], radius=14*s, fill=255)
    # Preserve shadow separately by applying mask to a temp lid layer
    lid = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(lid)
    for px in range(6*s, 554*s):
        t = (px - 6*s) / float(548*s)
        wave = math.cos(t * math.pi * 2.0) * 0.5 + 0.5
        ld.line([(px, 4*s), (px, 319*s)], fill=(int(23 + wave * 20), int(26 + wave * 21), int(30 + wave * 24), 255))
    lid.putalpha(lid_mask)

    img = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([14*s, 353*s, 546*s, 363*s], radius=5*s, fill=(0, 0, 0, 110))
    img.alpha_composite(lid)
    d = ImageDraw.Draw(img)

    # Machined chamfer rim (#656E7A top/sides, #0B0D10 bottom)
    d.rounded_rectangle([6*s, 4*s, 554*s, 319*s], radius=14*s, outline=(101, 110, 122, 235), width=int(1.5*s))
    d.line([18*s, 319*s, 542*s, 319*s], fill=(11, 13, 16, 255), width=2*s)

    # Subtle specular glint across top aluminum chamfer
    d.line([36*s, 5*s, 220*s, 5*s], fill=(182, 192, 204, 190), width=int(1.5*s))

    # Ultra-thin uniform Liquid Retina XDR black border + 1px rubber perimeter gasket
    d.rounded_rectangle([10*s, 8*s, 550*s, 316*s], radius=10*s, fill=(5, 6, 8, 255), outline=(10, 11, 13, 255), width=int(1.5*s))

    # Recessed dual-clutch matte-black hinge barrel (y=314..326) with rear exhaust slit
    d.rounded_rectangle([26*s, 314*s, 534*s, 327*s], radius=3*s, fill=(10, 11, 13, 255), outline=(42, 46, 52, 255), width=1*s)
    d.line([56*s, 319*s, 504*s, 319*s], fill=(2, 2, 3, 255), width=2*s)

    # Tapered Space Black unibody base / palm-rest lip (y=326..358)
    base_poly = [
        (2*s, 326*s), (558*s, 326*s),
        (556*s, 344*s), (546*s, 357*s),
        (14*s, 357*s), (4*s, 344*s),
    ]
    d.polygon(base_poly, fill=(38, 42, 48, 255), outline=(88, 96, 108, 230), width=int(1.5*s))
    # Subtle horizontal chamfer highlight along top front lip edge
    d.line([4*s, 327*s, 556*s, 327*s], fill=(122, 132, 145, 220), width=int(1.5*s))
    # Bottom darker underside taper
    d.polygon([(8*s, 346*s), (552*s, 346*s), (544*s, 357*s), (16*s, 357*s)], fill=(20, 23, 27, 255))

    # Authentic centered concave thumb-lift scoop indentation
    d.rounded_rectangle([238*s, 326*s, 322*s, 338*s], radius=6*s, fill=(16, 18, 22, 255), outline=(58, 64, 72, 220), width=1*s)
    d.line([244*s, 337*s, 316*s, 337*s], fill=(82, 90, 100, 180), width=1*s)

    # PUNCH 100% transparent inner screen cutout: x=14..546, y=14..312 (r=7 top / crisp bottom)
    cut_mask = Image.new("L", img.size, 255)
    cd = ImageDraw.Draw(cut_mask)
    cd.rounded_rectangle([14*s, 14*s, 546*s, 312*s], radius=7*s, fill=0)
    # Sharpen bottom corners of cutout to authentic 2px radius
    cd.rectangle([14*s, 298*s, 546*s, 312*s], fill=0)
    r, g, b, a = img.split()
    new_a = Image.composite(a, Image.new("L", img.size, 0), cut_mask)
    img.putalpha(new_a)

    # Crisp 1px inner screen rim around cutout
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([14*s, 14*s, 546*s, 312*s], radius=7*s, outline=(90, 98, 110, 120), width=1*s)

    # Authentic Centered Camera Notch (76x16px, x=242..318, y=14..30) protruding cleanly over screen
    d.rounded_rectangle([242*s, 8*s, 318*s, 30*s], radius=6*s, fill=(5, 6, 8, 255))
    d.rectangle([242*s, 8*s, 318*s, 16*s], fill=(5, 6, 8, 255))
    # Multi-ring 1080p FaceTime camera lens with blue-indigo optical reflection
    d.ellipse([273*s, 15*s, 287*s, 27*s], fill=(16, 18, 24, 255), outline=(44, 50, 60, 255), width=1*s)
    d.ellipse([276*s, 17*s, 284*s, 25*s], fill=(32, 48, 86, 255))
    d.ellipse([278*s, 18*s, 281*s, 21*s], fill=(112, 158, 232, 235))
    # Tiny green indicator LED right beside lens
    d.ellipse([292*s, 19*s, 297*s, 24*s], fill=GREEN)

    return finish(img, W, H, "device_laptop_frame.png")


def draw_device_phone_frame():
    # 1:1 iPhone 16 Pro Black Titanium Replica (226x452 RGBA, exact 1:2.0 ratio, 4x supersampled)
    # Exact transparent screen cutout: x=12..214, y=12..440 (202x428, r=26)
    # Dynamic Island pill: x=80..146, y=20..38 (66x18)
    W, H = 226, 452
    img, s = new_canvas(W, H, 4)
    d = ImageDraw.Draw(img)

    # Authentic protruding side buttons (3px outside titanium rail)
    # Left: Action Button (compact upper pill) + Volume Up + Volume Down
    d.rounded_rectangle([1*s, 96*s, 8*s, 120*s], radius=2*s, fill=(58, 63, 70, 255), outline=(14, 16, 18, 255), width=1*s)
    d.rounded_rectangle([1*s, 134*s, 8*s, 168*s], radius=2*s, fill=(58, 63, 70, 255), outline=(14, 16, 18, 255), width=1*s)
    d.rounded_rectangle([1*s, 176*s, 8*s, 210*s], radius=2*s, fill=(58, 63, 70, 255), outline=(14, 16, 18, 255), width=1*s)
    # Right: Side Power Button (upper) + Flush Sapphire Camera Control Button (lower)
    d.rounded_rectangle([218*s, 128*s, 225*s, 178*s], radius=2*s, fill=(58, 63, 70, 255), outline=(14, 16, 18, 255), width=1*s)
    d.rounded_rectangle([219*s, 286*s, 223*s, 326*s], radius=2*s, fill=(28, 34, 46, 255), outline=(88, 98, 114, 230), width=1*s)

    # Grade 5 Black Titanium microblasted outer band (x=4..222, y=4..448, r=34)
    band = Image.new("RGBA", img.size, (0, 0, 0, 0))
    bd = ImageDraw.Draw(band)
    for py in range(4*s, 448*s):
        t = (py - 4*s) / float(444*s)
        sh = 0.5 + 0.5 * math.sin(t * math.pi * 2.5 + 0.6)
        bd.line([(4*s, py), (222*s, py)], fill=(int(28 + sh * 30), int(31 + sh * 32), int(36 + sh * 36), 255))
    bmask = Image.new("L", img.size, 0)
    ImageDraw.Draw(bmask).rounded_rectangle([4*s, 4*s, 222*s, 448*s], radius=34*s, fill=255)
    band.putalpha(bmask)
    img.alpha_composite(band)
    d = ImageDraw.Draw(img)

    # Crisp titanium outer chamfer rim
    d.rounded_rectangle([4*s, 4*s, 222*s, 448*s], radius=34*s, outline=(104, 112, 124, 235), width=int(1.5*s))
    d.line([46*s, 5*s, 180*s, 5*s], fill=(192, 200, 212, 210), width=int(1.5*s))

    # 4 authentic color-matched dark antenna break slots
    d.rectangle([58*s, 4*s, 64*s, 9*s], fill=(10, 11, 13, 255))
    d.rectangle([4*s, 68*s, 9*s, 74*s], fill=(10, 11, 13, 255))
    d.rectangle([217*s, 68*s, 222*s, 74*s], fill=(10, 11, 13, 255))
    d.rectangle([4*s, 384*s, 9*s, 390*s], fill=(10, 11, 13, 255))
    d.rectangle([217*s, 384*s, 222*s, 390*s], fill=(10, 11, 13, 255))
    d.rectangle([162*s, 443*s, 168*s, 448*s], fill=(10, 11, 13, 255))

    # Ultra-thin symmetrical BRS Ceramic Shield black display border (7px)
    d.rounded_rectangle([7*s, 7*s, 219*s, 445*s], radius=30*s, fill=(4, 5, 7, 255), outline=(22, 25, 30, 255), width=1*s)

    # PUNCH 100% transparent inner screen cutout: x=12..214, y=12..440 (202x428, r=26)
    cut_mask = Image.new("L", img.size, 255)
    cd = ImageDraw.Draw(cut_mask)
    cd.rounded_rectangle([12*s, 12*s, 214*s, 440*s], radius=26*s, fill=0)
    r, g, b, a = img.split()
    new_a = Image.composite(a, Image.new("L", img.size, 0), cut_mask)
    img.putalpha(new_a)

    # Crisp 1px inner screen rim
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([12*s, 12*s, 214*s, 440*s], radius=26*s, outline=(88, 96, 108, 120), width=1*s)

    # Authentic Dynamic Island pill (66x18px, x=80..146, y=20..38)
    d.rounded_rectangle([80*s, 20*s, 146*s, 38*s], radius=9*s, fill=(4, 5, 7, 255), outline=(34, 38, 44, 230), width=1*s)
    # Multi-layer glossy sapphire front camera lens reflection (deep-blue/purple glint)
    d.ellipse([128*s, 24*s, 138*s, 34*s], fill=(14, 16, 24, 255), outline=(44, 50, 62, 255), width=1*s)
    d.ellipse([130*s, 26*s, 136*s, 32*s], fill=(56, 48, 118, 255))
    d.ellipse([131*s, 27*s, 134*s, 30*s], fill=(116, 162, 244, 235))

    # Translucent white Home Indicator pill centered at y=432
    d.rounded_rectangle([76*s, 430*s, 150*s, 434*s], radius=2*s, fill=(244, 246, 248, 195))

    return finish(img, W, H, "device_phone_frame.png")


# -----------------------------------------------------------------------------
# 4. SIX CRISP PRECISION INSTRUMENT DOCK ICONS (96x96 RGBA)
# -----------------------------------------------------------------------------

def draw_icon_hide():
    img, s = new_canvas(96, 96, 4)
    d = ImageDraw.Draw(img)
    # Eye contour
    d.arc([14*s, 24*s, 82*s, 74*s], 195, 345, fill=WHITE, width=5*s)
    d.arc([14*s, 22*s, 82*s, 72*s], 15, 165, fill=WHITE, width=5*s)
    # Iris
    d.ellipse([36*s, 36*s, 60*s, 60*s], outline=SLATE_EDGE, width=4*s)
    d.ellipse([43*s, 43*s, 53*s, 53*s], fill=SLATE_EDGE)
    # Boss Key diagonal shutter slash
    d.line([20*s, 76*s, 76*s, 20*s], fill=RED, width=6*s)
    return finish(img, 96, 96, "icon_hide.png")


def draw_icon_cable():
    img, s = new_canvas(96, 96, 4)
    d = ImageDraw.Draw(img)
    # Plug prongs
    d.line([38*s, 16*s, 38*s, 34*s], fill=SLATE_EDGE, width=6*s)
    d.line([58*s, 16*s, 58*s, 34*s], fill=SLATE_EDGE, width=6*s)
    # Plug body
    d.rounded_rectangle([26*s, 32*s, 70*s, 58*s], radius=8*s, outline=WHITE, width=5*s)
    # Cord loop
    d.line([48*s, 58*s, 48*s, 70*s], fill=WHITE, width=5*s)
    d.arc([32*s, 60*s, 68*s, 84*s], 0, 180, fill=AMBER, width=5*s)
    return finish(img, 96, 96, "icon_cable.png")


def draw_icon_breaker():
    img, s = new_canvas(96, 96, 4)
    d = ImageDraw.Draw(img)
    # Breaker frame
    d.rounded_rectangle([24*s, 12*s, 72*s, 84*s], radius=10*s, outline=WHITE, width=5*s)
    # Toggle recess
    d.rounded_rectangle([38*s, 26*s, 58*s, 70*s], radius=6*s, fill=DARK_METAL, outline=SLATE_EDGE, width=3*s)
    # Lever knob
    d.rounded_rectangle([33*s, 24*s, 63*s, 48*s], radius=5*s, fill=GREEN, outline=WHITE, width=3*s)
    return finish(img, 96, 96, "icon_breaker.png")


def draw_icon_wifi():
    img, s = new_canvas(96, 96, 4)
    d = ImageDraw.Draw(img)
    for i, rad in enumerate([16, 29, 42]):
        col = WHITE if i < 2 else SLATE_EDGE
        d.arc([(48 - rad)*s, (68 - rad)*s, (48 + rad)*s, (68 + rad)*s], 220, 320, fill=col, width=5*s)
    d.ellipse([42*s, 64*s, 54*s, 76*s], fill=CYAN)
    return finish(img, 96, 96, "icon_wifi.png")


def draw_icon_pulse():
    img, s = new_canvas(96, 96, 4)
    d = ImageDraw.Draw(img)
    # Subtle outer frame ticks
    d.line([14*s, 18*s, 26*s, 18*s], fill=SLATE_EDGE, width=3*s)
    d.line([14*s, 18*s, 14*s, 30*s], fill=SLATE_EDGE, width=3*s)
    d.line([70*s, 78*s, 82*s, 78*s], fill=SLATE_EDGE, width=3*s)
    d.line([82*s, 66*s, 82*s, 78*s], fill=SLATE_EDGE, width=3*s)
    # Crisp lightning waveform
    pts = [(14*s, 52*s), (30*s, 52*s), (40*s, 24*s), (52*s, 72*s), (62*s, 38*s), (70*s, 52*s), (84*s, 52*s)]
    d.line(pts, fill=AMBER, width=6*s, joint="curve")
    return finish(img, 96, 96, "icon_pulse.png")


def draw_icon_camera():
    img, s = new_canvas(96, 96, 4)
    d = ImageDraw.Draw(img)
    # Viewfinder corner brackets
    L = 16
    for (x, y, sx, sy) in [(16, 16, 1, 1), (80, 16, -1, 1), (16, 80, 1, -1), (80, 80, -1, -1)]:
        d.line([x*s, y*s, (x + sx*L)*s, y*s], fill=WHITE, width=5*s)
        d.line([x*s, y*s, x*s, (y + sy*L)*s], fill=WHITE, width=5*s)
    # Center grid reticle
    d.ellipse([32*s, 32*s, 64*s, 64*s], outline=SLATE_EDGE, width=4*s)
    d.line([48*s, 24*s, 48*s, 36*s], fill=SLATE_EDGE, width=3*s)
    d.line([48*s, 60*s, 48*s, 72*s], fill=SLATE_EDGE, width=3*s)
    d.line([24*s, 48*s, 36*s, 48*s], fill=SLATE_EDGE, width=3*s)
    d.line([60*s, 48*s, 72*s, 48*s], fill=SLATE_EDGE, width=3*s)
    d.ellipse([44*s, 44*s, 52*s, 52*s], fill=CYAN)
    return finish(img, 96, 96, "icon_camera.png")


# -----------------------------------------------------------------------------
# CONTACT SHEET VERIFICATION
# -----------------------------------------------------------------------------

def build_contact_sheet(paths):
    sheet = Image.new("RGBA", (1280, 960), (12, 15, 20, 255))
    d = ImageDraw.Draw(sheet)
    f_title = load_font(FONT_BOLD, 20)
    f_lbl = load_font(FONT_MONO, 13)

    d.text((24, 16), "CABLEFIELD — 18 ILLUSTRATED UI ASSETS CONTACT SHEET (Checkerboard = 100% Alpha)", fill=WHITE, font=f_title)

    def draw_checker(x0, y0, w, h, cell=14):
        for y in range(0, h, cell):
            for x in range(0, w, cell):
                c = (28, 34, 42, 255) if ((x // cell + y // cell) % 2 == 0) else (44, 52, 62, 255)
                d.rectangle([x0 + x, y0 + y, min(x0 + x + cell, x0 + w), min(y0 + y + cell, y0 + h)], fill=c)

    # Row 1: 6 equipment icons
    d.text((24, 56), "EQUIPMENT ILLUSTRATIONS (256x256)", fill=SLATE_EDGE, font=f_lbl)
    for i, name in enumerate([
        "equip_power_bank.png", "equip_surge_strip.png", "equip_wifi_booster.png",
        "equip_cooling_pad.png", "equip_privacy_screen.png", "equip_overclock_mod.png"
    ]):
        x = 24 + i * 206
        y = 80
        draw_checker(x, y, 180, 180)
        im = Image.open(os.path.join(OUT_DIR, name)).resize((180, 180), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (x, y))
        d.text((x, y + 186), name.replace(".png", ""), fill=GRAY, font=f_lbl)

    # Row 2: 4 teacher portraits + 6 dock icons
    d.text((24, 300), "TEACHER BOSS PORTRAITS (256x256)", fill=SLATE_EDGE, font=f_lbl)
    for i, name in enumerate([
        "teacher_chen.png", "teacher_lin.png", "teacher_wu.png", "teacher_zhang.png"
    ]):
        x = 24 + i * 200
        y = 324
        draw_checker(x, y, 172, 172)
        im = Image.open(os.path.join(OUT_DIR, name)).resize((172, 172), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (x, y))
        d.text((x, y + 178), name.replace(".png", ""), fill=GRAY, font=f_lbl)

    d.text((840, 300), "DOCK ICONS (96x96)", fill=SLATE_EDGE, font=f_lbl)
    for i, name in enumerate([
        "icon_hide.png", "icon_cable.png", "icon_breaker.png",
        "icon_wifi.png", "icon_pulse.png", "icon_camera.png"
    ]):
        cx = 840 + (i % 3) * 140
        cy = 324 + (i // 3) * 116
        draw_checker(cx, cy, 88, 88)
        im = Image.open(os.path.join(OUT_DIR, name)).resize((88, 88), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (cx, cy))
        d.text((cx, cy + 92), name.replace("icon_", "").replace(".png", ""), fill=GRAY, font=f_lbl)

    # Row 3: Hardware chassis frames (showing exact transparent screen cutouts!)
    d.text((24, 548), "HARDWARE CHASSIS FRAMES (Transparent Cutouts Over Checkerboard)", fill=SLATE_EDGE, font=f_lbl)
    draw_checker(24, 574, 456, 308)
    lap = Image.open(os.path.join(OUT_DIR, "device_laptop_frame.png"))
    sheet.alpha_composite(lap, (24, 574))
    d.text((24, 892), "device_laptop_frame.png (456x308 | cutout 18..438, 22..262)", fill=GRAY, font=f_lbl)

    draw_checker(540, 574, 212, 316)
    ph = Image.open(os.path.join(OUT_DIR, "device_phone_frame.png"))
    sheet.alpha_composite(ph, (540, 574))
    d.text((540, 898), "device_phone_frame.png (212x316 | cutout 14..198, 14..302)", fill=GRAY, font=f_lbl)

    sheet.save(SHEET_PATH, "PNG")
    print(f"Saved contact sheet -> {SHEET_PATH}")


def build_frames_check_sheet():
    check_path = r"C:\Users\xue\.gemini\antigravity\brain\aa7eeceb-a444-47ce-833b-2b24898e3e54\scratch\frames_v3_check.png"
    sheet = Image.new("RGBA", (920, 540), (14, 18, 24, 255))
    d = ImageDraw.Draw(sheet)
    f_title = load_font(FONT_BOLD, 16)
    f_lbl = load_font(FONT_MONO, 12)

    def draw_checker(x0, y0, w, h, cell=14):
        for y in range(0, h, cell):
            for x in range(0, w, cell):
                c = (30, 36, 44, 255) if ((x // cell + y // cell) % 2 == 0) else (48, 56, 66, 255)
                d.rectangle([x0 + x, y0 + y, min(x0 + x + cell, x0 + w), min(y0 + y + cell, y0 + h)], fill=c)

    d.text((24, 14), "1:1 FLAGSHIP HARDWARE CHASSIS REPLICAS (Checkerboard = 100% Transparent Cutout)", fill=WHITE, font=f_title)

    draw_checker(24, 52, 560, 364)
    lap = Image.open(os.path.join(OUT_DIR, "device_laptop_frame.png"))
    sheet.alpha_composite(lap, (24, 52))
    d.text((24, 428), "MacBook Pro 14\" Space Black (560x364)", fill=GRAY, font=f_lbl)
    d.text((24, 446), "Cutout: x=14..546, y=14..312 | Notch: x=242..318, y=14..30", fill=SLATE_EDGE, font=f_lbl)

    draw_checker(640, 52, 226, 452)
    ph = Image.open(os.path.join(OUT_DIR, "device_phone_frame.png"))
    sheet.alpha_composite(ph, (640, 52))
    d.text((640, 512), "iPhone 16 Pro Black Titanium (226x452)", fill=GRAY, font=f_lbl)

    sheet.save(check_path, "PNG")
    print(f"Saved frames preview -> {check_path}")


if __name__ == "__main__":
    import sys
    if "--frames-only" in sys.argv:
        draw_device_laptop_frame()
        draw_device_phone_frame()
        build_frames_check_sheet()
    else:
        paths = [
            draw_equip_power_bank(),
            draw_equip_surge_strip(),
            draw_equip_wifi_booster(),
            draw_equip_cooling_pad(),
            draw_equip_privacy_screen(),
            draw_equip_overclock_mod(),
            draw_teacher_chen(),
            draw_teacher_lin(),
            draw_teacher_wu(),
            draw_teacher_zhang(),
            draw_device_laptop_frame(),
            draw_device_phone_frame(),
            draw_icon_hide(),
            draw_icon_cable(),
            draw_icon_breaker(),
            draw_icon_wifi(),
            draw_icon_pulse(),
            draw_icon_camera(),
        ]
        build_contact_sheet(paths)
