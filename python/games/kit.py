from __future__ import annotations
import os
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont
FONTS = Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts"
FACES = {"regular": "segoeui.ttf", "semi": "seguisb.ttf", "bold": "segoeuib.ttf"}
ICON_FACE = "SegoeIcons.ttf"
ICONS = {
    "pause": "\ue769",
    "play": "\ue768",
    "back": "\ue72b",
    "refresh": "\ue72c",
    "close": "\ue711",
    "flag": "\ue7c1",
    "tune": "\ue713",
    "timer": "\ue916",
    "calm": "\ue708",
    "camera": "\ue8ab",
    "grid": "\uf0e2",
    "puzzle": "\uea86",
    "photo": "\ue91b",
    "shuffle": "\ue8b1",
    "eye": "\ue7b3",
}
def rgb(hex_argb: int) -> tuple[int, int, int, float]:
    a = ((hex_argb >> 24) & 255) / 255.0
    return ((hex_argb >> 16) & 255, (hex_argb >> 8) & 255, hex_argb & 255, a)
@dataclass(frozen=True)
class Look:
    top: int
    bottom: int
    accent: int
    on_accent: int
    sheet: int = 0xFF1C2226
    text: int = 0xFFF3F1EC
    dim: int = 0xFFC2C7CC
    faint: int = 0xFF8E959C
    surface: int = 0x1AFFFFFF
    surface_hi: int = 0x2EFFFFFF
    line: int = 0x24FFFFFF
@dataclass
class Rect:
    x: int
    y: int
    w: int
    h: int
    def hit(self, px: int, py: int) -> bool:
        return self.x <= px < self.x + self.w and self.y <= py < self.y + self.h
    @property
    def cx(self) -> int:
        return self.x + self.w // 2
    @property
    def cy(self) -> int:
        return self.y + self.h // 2
    @property
    def x1(self) -> int:
        return self.x + self.w
    @property
    def y1(self) -> int:
        return self.y + self.h
    def touchable(self) -> bool:
        return self.w >= 44 and self.h >= 44
@lru_cache(maxsize=64)
def font(size: int, weight: str = "regular") -> ImageFont.FreeTypeFont:
    for name in (FACES.get(weight, FACES["regular"]), FACES["regular"]):
        try:
            return ImageFont.truetype(str(FONTS / name), size)
        except OSError:
            continue
    return ImageFont.load_default(size)
@lru_cache(maxsize=16)
def icon_font(size: int) -> ImageFont.FreeTypeFont | None:
    try:
        return ImageFont.truetype(str(FONTS / ICON_FACE), size)
    except OSError:
        return None
_PROBE = ImageDraw.Draw(Image.new("RGB", (4, 4)))
def measure(txt: str, size: int, weight: str = "regular") -> tuple[int, int]:
    l, t, r, b = _PROBE.textbbox((0, 0), txt, font=font(size, weight))
    return r - l, b - t
@lru_cache(maxsize=512)
def _glyphs(txt: str, f: ImageFont.FreeTypeFont, anchor: str):
    l, t, r, b = _PROBE.textbbox((0, 0), txt, font=f, anchor=anchor)
    x0, y0 = int(l) - 2, int(t) - 2
    w, h = int(r) + 3 - x0, int(b) + 3 - y0
    m = Image.new("L", (max(1, w), max(1, h)), 0)
    ImageDraw.Draw(m).text((-x0, -y0), txt, font=f, anchor=anchor, fill=255)
    return np.array(m, dtype=np.uint8, copy=True), x0, y0
def _blit_text(canvas, txt, x, y, f, colour, anchor) -> None:
    if not txt:
        return
    m, x0, y0 = _glyphs(txt, f, anchor)
    _paint(canvas, int(round(x)) + x0, int(round(y)) + y0, m, colour)
def text(canvas, txt: str, x: float, y: float, size: int, colour: int,
         weight: str = "regular", anchor: str = "lt") -> None:
    _blit_text(canvas, txt, x, y, font(size, weight), colour, anchor)
def icon(canvas, name: str, cx: float, cy: float, size: int,
         colour: int) -> None:
    f = icon_font(size)
    if f is None or name not in ICONS:
        return
    _blit_text(canvas, ICONS[name], cx, cy, f, colour, "mm")
@lru_cache(maxsize=256)
def _mask(w: int, h: int, rad: int, thick: int = -1) -> np.ndarray:
    k = 4
    m = np.zeros((h * k, w * k), np.uint8)
    r = max(0, min(rad, w // 2, h // 2)) * k
    x1, y1 = w * k - 1, h * k - 1
    t = -1 if thick < 0 else thick * k
    if t < 0:
        cv2.rectangle(m, (r, 0), (x1 - r, y1), 255, -1)
        cv2.rectangle(m, (0, r), (x1, y1 - r), 255, -1)
        for cx, cy in ((r, r), (x1 - r, r), (r, y1 - r), (x1 - r, y1 - r)):
            cv2.circle(m, (cx, cy), r, 255, -1)
    else:
        o = t // 2
        cv2.line(m, (r, o), (x1 - r, o), 255, t)
        cv2.line(m, (r, y1 - o), (x1 - r, y1 - o), 255, t)
        cv2.line(m, (o, r), (o, y1 - r), 255, t)
        cv2.line(m, (x1 - o, r), (x1 - o, y1 - r), 255, t)
        for cx, cy, a0 in ((r, r, 180), (x1 - r, r, 270),
                           (r, y1 - r, 90), (x1 - r, y1 - r, 0)):
            cv2.ellipse(m, (cx, cy), (r - o, r - o), 0, a0, a0 + 90, 255, t)
    return cv2.resize(m, (w, h), interpolation=cv2.INTER_AREA)
def _split(m: np.ndarray) -> tuple:
    full = (m == 255)[..., None]
    ey, ex = np.nonzero((m > 0) & (m < 255))
    return full, ey, ex, (m[ey, ex].astype(np.float32) / 255.0)[:, None]
_wholes: dict = {}
def _whole(mask: np.ndarray) -> tuple:
    key = id(mask)
    hit = _wholes.get(key)
    if hit is None or hit[0] is not mask:
        if len(_wholes) > 512:
            _wholes.clear()
        hit = (mask, _split(mask))
        _wholes[key] = hit
    return hit[1]
def _paint(canvas, x: int, y: int, mask: np.ndarray, colour: int,
           alpha: float = 1.0) -> None:
    h, w = canvas.shape[:2]
    mh, mw = mask.shape
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(w, x + mw), min(h, y + mh)
    if x1 <= x0 or y1 <= y0:
        return
    cr, cg, cb, ca = rgb(colour)
    k = ca * alpha / 255.0
    m = mask[y0 - y:y1 - y, x0 - x:x1 - x]
    dst = canvas[y0:y1, x0:x1]
    col = np.array((cb, cg, cr), np.float32)
    if k * 255.0 >= 0.999:
        full, ey, ex, ea = _split(m) if m.shape != mask.shape else _whole(mask)
        np.copyto(dst, np.array((cb, cg, cr), np.uint8), where=full)
        if ey.size:
            cur = dst[ey, ex].astype(np.float32)
            dst[ey, ex] = (cur + (col - cur) * ea).astype(np.uint8)
        return
    a = cv2.cvtColor(cv2.multiply(m, k, dtype=cv2.CV_32F), cv2.COLOR_GRAY2BGR)
    region = dst.astype(np.float32)
    region += (col - region) * a
    canvas[y0:y1, x0:x1] = region.astype(np.uint8)
def rrect(canvas, r: Rect, rad: int, colour: int, alpha: float = 1.0) -> None:
    if r.w <= 0 or r.h <= 0:
        return
    _paint(canvas, r.x, r.y, _mask(r.w, r.h, rad), colour, alpha)
def rrect_edge(canvas, r: Rect, rad: int, colour: int, thick: int = 1,
               alpha: float = 1.0) -> None:
    if r.w <= 0 or r.h <= 0:
        return
    _paint(canvas, r.x, r.y, _mask(r.w, r.h, rad, thick), colour, alpha)
def circle(canvas, cx: float, cy: float, rad: float, colour: int,
           thick: int = -1, alpha: float = 1.0) -> None:
    k = 4
    s = int(rad * 2 + max(0, thick) + 4)
    m = np.zeros((s * k, s * k), np.uint8)
    c = (s * k // 2, s * k // 2)
    cv2.circle(m, c, int(rad * k), 255, -1 if thick < 0 else thick * k)
    m = cv2.resize(m, (s, s), interpolation=cv2.INTER_AREA)
    _paint(canvas, int(round(cx - s / 2)), int(round(cy - s / 2)), m, colour,
           alpha)
def gradient(canvas, top: int, bottom: int) -> None:
    h, w = canvas.shape[:2]
    a = np.array(rgb(top)[:3][::-1], np.float32)
    b = np.array(rgb(bottom)[:3][::-1], np.float32)
    t = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    canvas[:] = (a * (1 - t) + b * t)[:, None, :].astype(np.uint8)
def shade(canvas, alpha: float, r: Rect | None = None) -> None:
    if r is None:
        cv2.convertScaleAbs(canvas, dst=canvas, alpha=1.0 - alpha, beta=0.0)
        return
    region = canvas[max(0, r.y):r.y1, max(0, r.x):r.x1]
    cv2.convertScaleAbs(region, dst=region, alpha=1.0 - alpha, beta=0.0)
def fade_band(canvas, y0: int, y1: int, alpha: float, down: bool = True) -> None:
    h, w = canvas.shape[:2]
    y0, y1 = max(0, y0), min(h, y1)
    if y1 <= y0:
        return
    g = np.linspace(1.0 - alpha, 1.0, y1 - y0, dtype=np.float32)
    if not down:
        g = g[::-1]
    region = canvas[y0:y1].astype(np.float32)
    canvas[y0:y1] = (region * g[:, None, None]).astype(np.uint8)
def big_button(canvas, r: Rect, look: Look, label: str, primary: bool = True,
               busy: bool = False) -> None:
    if primary:
        rrect(canvas, r, 18, look.accent, 0.45 if busy else 1.0)
        fg = look.on_accent
    else:
        rrect(canvas, r, 18, look.surface)
        fg = look.text
    text(canvas, "..." if busy else label, r.cx, r.cy, 18, fg, "semi", "mm")
def round_icon(canvas, cx: int, cy: int, look: Look, name: str,
               size: int = 48) -> Rect:
    circle(canvas, cx, cy, size / 2, look.surface)
    icon(canvas, name, cx, cy, size // 2, look.text)
    return Rect(cx - size // 2, cy - size // 2, size, size)
def choice_tile(canvas, r: Rect, look: Look, title: str, selected: bool,
                subtitle: str | None = None, glyph: str | None = None) -> None:
    rrect(canvas, r, 16, look.surface_hi if selected else look.surface)
    rrect_edge(canvas, r, 16, look.accent if selected else look.line,
               2 if selected else 1)
    lines = []
    if glyph:
        lines.append(("icon", 28))
    lines.append(("title", 22))
    if subtitle:
        lines.append(("sub", 18))
    total = sum(h for _, h in lines) + 4 * (len(lines) - 1)
    y = r.cy - total // 2
    for kind, hgt in lines:
        mid = y + hgt // 2
        if kind == "icon":
            icon(canvas, glyph, r.cx, mid, 26, look.accent if selected else look.dim)
        elif kind == "title":
            text(canvas, title, r.cx, mid, 16, look.text if selected else look.dim,
                 "semi", "mm")
        else:
            text(canvas, subtitle, r.cx, mid, 13, look.faint, "regular", "mm")
        y += hgt + 4
def section_label(canvas, x: int, y: int, look: Look, label: str) -> None:
    text(canvas, " ".join(label.upper()), x, y, 12, look.faint, "semi", "lt")
def top_bar(canvas, look: Look, title: str, back: bool = True,
            y: int = 0) -> Rect | None:
    zone = None
    x = 16
    if back:
        zone = round_icon(canvas, 40, y + 32, look, "back")
        x = 72
    text(canvas, title, x, y + 32, 20, look.text, "semi", "lm")
    return zone
def pill(canvas, x: int, y: int, look: Look, label: str, dot: int) -> Rect:
    tw, _ = measure(label, 14)
    r = Rect(x, y, tw + 46, 34)
    rrect(canvas, r, 17, 0x99000000)
    circle(canvas, x + 17, r.cy, 4.5, dot)
    text(canvas, label, x + 32, r.cy, 14, look.text, "regular", "lm")
    return r
def segmented_cells(r: Rect, keys: list[str]) -> dict[str, Rect]:
    w = (r.w - 8) // max(1, len(keys))
    return {k: Rect(r.x + 4 + i * w, r.y + 4, w, r.h - 8)
            for i, k in enumerate(keys)}
def segmented(canvas, r: Rect, look: Look, options: list[tuple[str, str, str]],
              selected: str) -> dict[str, Rect]:
    rrect(canvas, r, r.h // 2, look.surface)
    rrect_edge(canvas, r, r.h // 2, look.line)
    cells = segmented_cells(r, [o[0] for o in options])
    for key, label, glyph in options:
        cell = cells[key]
        on = key == selected
        if on:
            rrect(canvas, cell, cell.h // 2, look.accent)
        ink = look.on_accent if on else look.dim
        tw, _ = measure(label, 16, "semi")
        gx = cell.cx - (tw + 28) // 2
        icon(canvas, glyph, gx + 10, cell.cy, 18, ink)
        text(canvas, label, gx + 28, cell.cy, 16, ink, "semi", "lm")
    return cells
def slider(canvas, r: Rect, look: Look, value: int, lo: int, hi: int) -> None:
    pad = 16
    x0, x1 = r.x + pad, r.x1 - pad
    y = r.cy
    rrect(canvas, Rect(x0, y - 3, x1 - x0, 6), 3, look.line)
    f = (value - lo) / max(1, hi - lo)
    kx = int(x0 + (x1 - x0) * f)
    if kx > x0:
        rrect(canvas, Rect(x0, y - 3, kx - x0, 6), 3, look.accent)
    if hi - lo <= 20:
        for v in range(lo, hi + 1):
            tx = int(x0 + (x1 - x0) * (v - lo) / max(1, hi - lo))
            circle(canvas, tx, y, 1.6,
                   look.on_accent if tx <= kx else look.faint)
    circle(canvas, kx, y, 13, look.accent)
def slider_pick(r: Rect, x: int, lo: int, hi: int) -> int:
    pad = 16
    f = (x - (r.x + pad)) / max(1, r.w - 2 * pad)
    return int(round(lo + (hi - lo) * float(np.clip(f, 0.0, 1.0))))
def card(canvas, r: Rect, look: Look) -> None:
    rrect(canvas, r, 24, look.sheet)
def sheet_zones(w: int, h: int, keys: list[str]) -> dict[str, Rect]:
    width = min(w, 560)
    x = (w - width) // 2
    top = h - (76 + len(keys) * 68)
    return {k: Rect(x + 20, top + 72 + i * 68, width - 40, 58)
            for i, k in enumerate(keys)}
def sheet(canvas, look: Look, title: str,
          actions: list[tuple[str, str, str, bool]]) -> dict[str, Rect]:
    h, w = canvas.shape[:2]
    shade(canvas, 0.45)
    zones = sheet_zones(w, h, [a[0] for a in actions])
    width = min(w, 560)
    x = (w - width) // 2
    top = h - (76 + len(actions) * 68)
    rrect(canvas, Rect(x, top, width, h - top + 30), 24, look.sheet)
    rrect(canvas, Rect(w // 2 - 16, top + 10, 32, 4), 2, look.faint)
    text(canvas, title, w // 2, top + 44, 20, look.text, "semi", "mm")
    for key, label, glyph, lead in actions:
        r = zones[key]
        if lead:
            big_button(canvas, r, look, label)
        else:
            rrect(canvas, r, 18, look.surface)
            icon(canvas, glyph, r.x + 30, r.cy, 22, look.dim)
            text(canvas, label, r.x + 54, r.cy, 17, look.text, "regular", "lm")
    return zones
def zone_at(zones: dict[str, Rect], x: int, y: int) -> str | None:
    for k, r in reversed(list(zones.items())):
        if r.hit(x, y):
            return k
    return None
