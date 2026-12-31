import ctypes
import os
import sys
import time
from ctypes import wintypes
from PIL import Image

if len(sys.argv) < 3:
    sys.exit(1)

TARGET_PID = int(sys.argv[1])
OUT_PATH = sys.argv[2]
TMP_PATH = OUT_PATH + ".tmp.png"

user32 = ctypes.windll.user32
gdi32 = ctypes.windll.gdi32
kernel32 = ctypes.windll.kernel32
user32.SetProcessDPIAware()

SYNCHRONIZE = 0x00100000
STILL_ACTIVE = 259


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [
        ("biSize", wintypes.DWORD),
        ("biWidth", wintypes.LONG),
        ("biHeight", wintypes.LONG),
        ("biPlanes", wintypes.WORD),
        ("biBitCount", wintypes.WORD),
        ("biCompression", wintypes.DWORD),
        ("biSizeImage", wintypes.DWORD),
        ("biXPelsPerMeter", wintypes.LONG),
        ("biYPelsPerMeter", wintypes.LONG),
        ("biClrUsed", wintypes.DWORD),
        ("biClrImportant", wintypes.DWORD),
    ]


def parent_alive(pid: int) -> bool:
    h = kernel32.OpenProcess(SYNCHRONIZE | 0x0400, False, pid)
    if not h:
        return False
    code = wintypes.DWORD()
    ok = kernel32.GetExitCodeProcess(h, ctypes.byref(code))
    kernel32.CloseHandle(h)
    return bool(ok) and code.value == STILL_ACTIVE


def find_wry_hwnd(pid: int) -> int:
    top_hwnds = []

    @ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)
    def top_cb(h, l):
        p = wintypes.DWORD()
        user32.GetWindowThreadProcessId(h, ctypes.byref(p))
        if p.value == pid and user32.IsWindowVisible(h):
            cls = ctypes.create_unicode_buffer(64)
            user32.GetClassNameW(h, cls, 64)
            if cls.value == "Engine":
                top_hwnds.append(h)
        return True

    user32.EnumWindows(top_cb, 0)
    for th in top_hwnds:
        found = []

        @ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)
        def child_cb(ch, l):
            cls = ctypes.create_unicode_buffer(64)
            user32.GetClassNameW(ch, cls, 64)
            if cls.value == "WRY_WEBVIEW" and user32.IsWindowVisible(ch):
                found.append(ch)
                return False
            return True

        user32.EnumChildWindows(th, child_cb, 0)
        if found:
            return found[0]
    return 0


def capture_hwnd(hwnd: int, dst_tmp: str, dst_final: str) -> bool:
    r = wintypes.RECT()
    if not user32.GetClientRect(hwnd, ctypes.byref(r)):
        return False
    w = r.right - r.left
    h = r.bottom - r.top
    if w < 200 or h < 120:
        return False
    hdc_src = user32.GetDC(hwnd)
    if not hdc_src:
        return False
    hdc_mem = gdi32.CreateCompatibleDC(hdc_src)
    hbmp = gdi32.CreateCompatibleBitmap(hdc_src, w, h)
    gdi32.SelectObject(hdc_mem, hbmp)
    ok = user32.PrintWindow(hwnd, hdc_mem, 2)
    saved = False
    if ok:
        bmi = BITMAPINFOHEADER()
        bmi.biSize = ctypes.sizeof(BITMAPINFOHEADER)
        bmi.biWidth = w
        bmi.biHeight = -h
        bmi.biPlanes = 1
        bmi.biBitCount = 32
        bmi.biCompression = 0
        buf = ctypes.create_string_buffer(w * h * 4)
        if gdi32.GetDIBits(hdc_mem, hbmp, 0, h, buf, ctypes.byref(bmi), 0):
            img = Image.frombuffer("RGB", (w, h), buf, "raw", "BGRX", 0, 1)
            # Resize neatly to MacBook Safari viewport resolution for ultra-fast Godot upload
            if w > 960:
                img = img.resize((960, max(1, int(round(h * 960.0 / w)))), Image.BILINEAR)
            img.save(dst_tmp, format="PNG", compress_level=1)
            try:
                os.replace(dst_tmp, dst_final)
                saved = True
            except OSError:
                pass
    gdi32.DeleteObject(hbmp)
    gdi32.DeleteDC(hdc_mem)
    user32.ReleaseDC(hwnd, hdc_src)
    return saved


os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
while parent_alive(TARGET_PID):
    try:
        wh = find_wry_hwnd(TARGET_PID)
        if wh:
            capture_hwnd(wh, TMP_PATH, OUT_PATH)
    except Exception:
        pass
    time.sleep(0.85)
