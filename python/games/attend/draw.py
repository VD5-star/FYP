from __future__ import annotations
import cv2
import numpy as np
import session as S
import sounds
from ui import Rect, Zones
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import kit
LOOK = kit.Look(top=0xFF15506A, bottom=0xFF071822, accent=0xFFBFE9F0,
                on_accent=0xFF0B2A33, sheet=0xFF10232C, text=0xFFF1F4F7,
                dim=0xFFC3CCD6, faint=0xFF9AA8B4)
PALETTES = {
    "stream": (0xFF15506A, 0xFF071822, 0xFF5FC3D6),
    "bowl": (0xFF6A4318, 0xFF1C1007, 0xFFF2B866),
    "breeze": (0xFF2C5A3F, 0xFF0A1A12, 0xFF9AD8A9),
    "strings": (0xFF3E3172, 0xFF110D26, 0xFFB6A3F0),
    "deep": (0xFF5E2150, 0xFF1A0716, 0xFFE07FC0),
}
GLOW_ORBS = 3
GLOW_SPEED = 0.06
DIAL_SPAN = np.pi / 2
PROMPTS = {
    S.FOCUS: "stay with",
    S.SWITCH: "now move to",
    S.DIVIDE: "hold them all at once",
    S.SETTLE: "let it all go",
}
def _bgr(c: int) -> np.ndarray:
    r, g, b, _ = kit.rgb(c)
    return np.array((b, g, r), np.float32)
def mix_palette(weights: dict) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    total = sum(v for v in weights.values() if v > 0)
    first = PALETTES[sounds.NAMES[0]]
    if total <= 0:
        return tuple(_bgr(c) for c in first)
    acc = [np.zeros(3, np.float32) for _ in range(3)]
    for k, v in weights.items():
        p = PALETTES.get(k)
        if p is None or v <= 0:
            continue
        for i in range(3):
            acc[i] += _bgr(p[i]) * (v / total)
    return acc[0], acc[1], acc[2]
def backdrop(canvas, pal, t: float, ring: tuple | None = None) -> None:
    h, w = canvas.shape[:2]
    top, bottom, glow = pal
    sw, sh = max(32, w // 8), max(32, h // 8)
    ys = np.linspace(0.0, 1.0, sh, dtype=np.float32)[:, None, None]
    img = np.broadcast_to(top * (1 - ys) + bottom * ys, (sh, sw, 3)).copy()
    yy, xx = np.mgrid[0:sh, 0:sw].astype(np.float32)
    big = max(sw, sh)
    for i in range(GLOW_ORBS):
        ph = t * GLOW_SPEED + i * (2 * np.pi / GLOW_ORBS)
        cx = sw * (0.5 + 0.32 * np.sin(ph + i))
        cy = sh * (0.45 + 0.28 * np.cos(ph * 0.7 + i * 1.3))
        r = big * (0.38 + 0.06 * np.sin(ph * 1.3 + i))
        d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / r
        a = (0.20 * np.clip(1.0 - d, 0.0, 1.0))[..., None]
        img = img * (1 - a) + glow * a
    if ring is not None:
        r, k = ring
        d = np.sqrt((xx - sw / 2) ** 2 + (yy - sh / 2) ** 2) / (r * sw / w)
        a = np.where(d <= 1.0, np.clip((d - 0.6) / 0.4, 0, 1), 0.0)
        a = (a * (0.10 + 0.10 * k))[..., None]
        img = img * (1 - a) + glow * a
    canvas[:] = cv2.resize(img.astype(np.uint8), (w, h),
                           interpolation=cv2.INTER_LINEAR)
def dial_angle(minutes: int) -> float:
    m = S.clamp_minutes(minutes)
    d = S.DEFAULT_MINUTES
    if m <= d:
        return -DIAL_SPAN * (d - m) / max(1, d - S.MIN_MINUTES)
    return DIAL_SPAN * (m - d) / max(1, S.MAX_MINUTES - d)
def dial_minutes(angle: float) -> int:
    a = float(np.clip(angle, -DIAL_SPAN, DIAL_SPAN))
    d = S.DEFAULT_MINUTES
    if a <= 0:
        return S.clamp_minutes(round(d + a / DIAL_SPAN * (d - S.MIN_MINUTES)))
    return S.clamp_minutes(round(d + a / DIAL_SPAN * (S.MAX_MINUTES - d)))
def dial_pick(r: Rect, x: int, y: int) -> int | None:
    px, py = r.cx, r.y1 - 12
    dx, dy = x - px, y - py
    if np.hypot(dx, dy) < 8:
        return None
    return dial_minutes(float(np.arctan2(dx, -dy)))
_dial_cache: dict = {}
def draw_dial(canvas, r: Rect, minutes: int) -> None:
    key = (r.w, r.h, minutes)
    masks = _dial_cache.get(key)
    if masks is None:
        masks = _dial_masks(r, minutes)
        if len(_dial_cache) > 32:
            _dial_cache.clear()
        _dial_cache[key] = masks
    for m, col in zip(masks, (LOOK.surface_hi, LOOK.accent, LOOK.faint, LOOK.text)):
        kit._paint(canvas, r.x, r.y, m, col)
def _dial_masks(r: Rect, minutes: int) -> tuple:
    k = 3
    w, h = r.w * k, r.h * k
    layer = np.zeros((h, w), np.uint8)
    hi = np.zeros((h, w), np.uint8)
    pivot = (w // 2, h - 12 * k)
    rad = w // 2 - 18 * k
    cv2.ellipse(layer, pivot, (rad, rad), 0, 180, 360, 255, 10 * k,
                cv2.LINE_AA)
    a = dial_angle(minutes)
    a0 = -90.0
    a1 = -90.0 + np.degrees(a)
    cv2.ellipse(hi, pivot, (rad, rad), 0, min(a0, a1), max(a0, a1), 255,
                10 * k, cv2.LINE_AA)
    for cap in (a0, a1):
        t = np.radians(cap + 90.0)
        cx = int(pivot[0] + np.sin(t) * rad)
        cy = int(pivot[1] - np.cos(t) * rad)
        cv2.circle(hi, (cx, cy), 5 * k, 255, -1, cv2.LINE_AA)
    small = lambda m: cv2.resize(m, (r.w, r.h), interpolation=cv2.INTER_AREA)
    ticks = np.zeros((h, w), np.uint8)
    now = np.zeros((h, w), np.uint8)
    for m in range(S.MIN_MINUTES, S.MAX_MINUTES + 1):
        t = dial_angle(m)
        dx, dy = np.sin(t), -np.cos(t)
        big = m in (S.DEFAULT_MINUTES, S.MIN_MINUTES, S.MAX_MINUTES)
        p0 = (int(pivot[0] + dx * (rad - 22 * k)), int(pivot[1] + dy * (rad - 22 * k)))
        p1 = (int(pivot[0] + dx * (rad - (34 if big else 28) * k)),
              int(pivot[1] + dy * (rad - (34 if big else 28) * k)))
        cv2.line(now if m == minutes else ticks, p0, p1, 255,
                 (3 if big else 2) * k, cv2.LINE_AA)
    dx, dy = np.sin(a), -np.cos(a)
    tip = (int(pivot[0] + dx * (rad - 4 * k)), int(pivot[1] + dy * (rad - 4 * k)))
    cv2.line(now, pivot, tip, 255, 4 * k, cv2.LINE_AA)
    cv2.circle(now, (int(pivot[0] + dx * rad), int(pivot[1] + dy * rad)),
               13 * k, 255, -1, cv2.LINE_AA)
    cv2.circle(now, pivot, 9 * k, 255, -1, cv2.LINE_AA)
    return small(layer), small(hi), small(ticks), small(now)
def menu_layout(w: int, h: int) -> dict:
    wide = w > h
    if wide:
        half = (w - 96) // 2
        dw = min(half, 340)
        dh = dw // 2 + 18
        lx = 32 + (half - dw) // 2
        top = (h - (90 + 24 + dh)) // 2
        rx = 32 + half + 32
        bw = min(half, 380)
        bx = rx + (half - bw) // 2
        return {"wide": True, "title": (32 + half // 2, top),
                "minutes": Rect(lx, top + 114, dw, dh),
                "words": (bx + bw // 2, h // 2 - 70),
                "begin": Rect(bx, h // 2 + 40, bw, 58),
                "settings": Rect(w - 12 - 48, 12, 48, 48)}
    dw = min(w - 48, 340)
    dh = dw // 2 + 18
    return {"wide": False, "title": (w // 2, 40),
            "minutes": Rect((w - dw) // 2, h // 2 - dh - 10, dw, dh),
            "words": (w // 2, h // 2 + 10),
            "begin": Rect(24, h - 24 - 58, w - 48, 58),
            "settings": Rect(w - 12 - 48, 12, 48, 48)}
def draw_menu(canvas: np.ndarray, minutes: int,
              zones: Zones, sound: str, ready: bool, t: float = 0.0) -> None:
    h, w = canvas.shape[:2]
    backdrop(canvas, tuple(_bgr(c) for c in PALETTES[sounds.NAMES[0]]), t)
    lay = menu_layout(w, h)
    tx, ty = lay["title"]
    kit.text(canvas, "attend", tx, ty, 40, LOOK.text, "bold", "mt")
    kit.text(canvas, "five sounds, one at a time", tx, ty + 56, 16, LOOK.dim,
             "regular", "mt")
    if "minutes" in zones:
        draw_dial(canvas, zones["minutes"], minutes)
    name, detail = S.shape(minutes)
    wx, wy = lay["words"]
    kit.text(canvas, f"{minutes} minutes", wx, wy, 30, LOOK.text, "semi", "mt")
    kit.text(canvas, name, wx, wy + 46, 18, LOOK.accent, "semi", "mt")
    kit.text(canvas, detail, wx, wy + 72, 15, LOOK.faint, "regular", "mt")
    if "settings" in zones:
        r = zones["settings"]
        kit.round_icon(canvas, r.cx, r.cy, LOOK, "tune")
    if "begin" in zones:
        kit.big_button(canvas, zones["begin"], LOOK, "begin", busy=not ready)
def draw_session(canvas: np.ndarray, sess, zones: Zones) -> None:
    h, w = canvas.shape[:2]
    pal = mix_palette(sess.scene_weights())
    ph = (sess.elapsed / 9.0) % 1.0
    k = 0.5 - 0.5 * np.cos(2 * np.pi * ph)
    backdrop(canvas, pal, sess.elapsed, (min(w, h - 90) * (0.30 + 0.05 * k), k))
    _breath(canvas, sess, pal, w, h)
    stage = sess.stage
    t = sess.target
    cy = h // 2
    if stage in (S.FOCUS, S.SWITCH):
        kit.text(canvas, PROMPTS[stage], w // 2, cy - 34, 19, LOOK.dim,
                 "regular", "mm")
        kit.text(canvas, sounds.LABELS.get(t, t or ""), w // 2, cy + 26, 38,
                 LOOK.text, "regular", "mm")
    elif stage == S.DIVIDE:
        kit.text(canvas, PROMPTS[stage], w // 2, cy + 8, 28, LOOK.text,
                 "regular", "mm")
    elif stage == S.SETTLE:
        kit.text(canvas, PROMPTS[stage], w // 2, cy + 8, 28, LOOK.dim,
                 "regular", "mm")
    _bar(canvas, sess, w, h)
    if "open" in zones:
        r = zones["open"]
        kit.round_icon(canvas, r.cx, r.cy, LOOK, "pause", r.w)
def _breath(canvas, sess, pal, w, h) -> None:
    ph = (sess.elapsed / 9.0) % 1.0
    k = 0.5 - 0.5 * np.cos(2 * np.pi * ph)
    r = int(min(w, h - 90) * (0.30 + 0.05 * k))
    x0, y0 = max(0, w // 2 - r - 3), max(0, h // 2 - r - 3)
    x1, y1 = min(w, w // 2 + r + 4), min(h, h // 2 + r + 4)
    roi = canvas[y0:y1, x0:x1]
    over = roi.copy()
    glow = tuple(int(v) for v in pal[2])
    cv2.circle(over, (w // 2 - x0, h // 2 - y0), r, glow, 2, cv2.LINE_AA)
    a = 0.35 + 0.30 * k
    cv2.addWeighted(over, a, roi, 1 - a, 0, roi)
def _bar(canvas, sess, w, h) -> None:
    bw = int(min(w * 0.52, 420))
    x0 = (w - bw) // 2
    y = h - 42
    kit.rrect(canvas, Rect(x0, y - 1, bw, 3), 1, 0x26FFFFFF)
    p = sess.progress
    if p > 0:
        kit.rrect(canvas, Rect(x0, y - 1, max(3, int(bw * p)), 3), 1,
                  0xFFE8F1F4)
    left = int(sess.remaining)
    kit.text(canvas, f"{left // 60}:{left % 60:02d}", w // 2, y - 22, 14,
             LOOK.faint, "regular", "mm")
PAUSE_ACTIONS = [("resume", "keep going", "play", True),
                 ("again", "start over", "refresh", False),
                 ("home", "back to the start", "back", False),
                 ("quit", "close", "close", False)]
def pause_layout(w: int, h: int) -> dict:
    keys = [a[0] for a in PAUSE_ACTIONS]
    width = min(w, 560 if w <= h else 720)
    x = (w - width) // 2
    cols = 2 if w > h else 1
    rows = (len(keys) + cols - 1) // cols
    top = h - (72 + 64 + rows * 68 + 8)
    inner = width - 40
    cw = (inner - 10 * (cols - 1)) // cols
    z = {"panel": Rect(x, top, width, h - top),
         "volume": Rect(x + 20, top + 62, inner, 52)}
    for i, k in enumerate(keys):
        r, c = divmod(i, cols)
        z[k] = Rect(x + 20 + c * (cw + 10), top + 136 + r * 68, cw, 58)
    return z
def draw_pause(canvas: np.ndarray, zones: Zones, volume: int = 0,
               mute: bool = False) -> None:
    h, w = canvas.shape[:2]
    kit.shade(canvas, 0.45)
    p = zones["panel"]
    kit.rrect(canvas, Rect(p.x, p.y, p.w, p.h + 30), 24, LOOK.sheet)
    kit.rrect(canvas, Rect(w // 2 - 16, p.y + 10, 32, 4), 2, LOOK.faint)
    kit.text(canvas, "paused", w // 2, p.y + 44, 20, LOOK.text, "semi", "mm")
    v = zones["volume"]
    kit.text(canvas, "sound off" if mute else f"sound {volume}", v.x, v.y + 4,
             14, LOOK.faint if mute else LOOK.dim)
    kit.slider(canvas, Rect(v.x, v.y + 18, v.w, v.h - 18), LOOK,
               0 if mute else volume, 0, 100)
    for key, label, glyph, lead in PAUSE_ACTIONS:
        r = zones[key]
        if lead:
            kit.big_button(canvas, r, LOOK, label)
        else:
            kit.rrect(canvas, r, 18, LOOK.surface)
            kit.icon(canvas, glyph, r.x + 30, r.cy, 22, LOOK.dim)
            kit.text(canvas, label, r.x + 54, r.cy, 17, LOOK.text, "regular",
                     "lm")
def slider_value(rect: Rect, x: int, lo: int = 0, hi: int = 100) -> int:
    return kit.slider_pick(rect, x, lo, hi)
def settings_layout(w: int, h: int) -> dict:
    cw = min(w - 48, 460)
    ch = 26 + 40 + 24 + 60 + 24 + 58 + 22
    x, y = (w - cw) // 2, (h - ch) // 2
    return {"panel": Rect(x, y, cw, ch),
            "volume": Rect(x + 22, y + 90, cw - 44, 60),
            "close": Rect(x + 22, y + ch - 22 - 58, cw - 44, 58)}
def draw_settings(canvas: np.ndarray, zones: Zones, volume: int,
                  muted: bool) -> None:
    h, w = canvas.shape[:2]
    kit.shade(canvas, 0.55)
    p = zones["panel"]
    kit.card(canvas, p, LOOK)
    kit.text(canvas, "settings", p.cx, p.y + 46, 26, LOOK.text, "bold", "mm")
    v = zones["volume"]
    kit.text(canvas, "volume", v.x, v.y, 15, LOOK.dim)
    kit.text(canvas, "off" if muted else str(volume), v.x1, v.y, 15,
             LOOK.dim if muted else LOOK.text, "semi", "rt")
    kit.slider(canvas, Rect(v.x, v.y + 22, v.w, v.h - 22), LOOK,
               0 if muted else volume, 0, 100)
    kit.big_button(canvas, zones["close"], LOOK, "done")
def over_layout(w: int, h: int) -> dict:
    cw = min(w - 48, 460)
    ch = 28 + 34 + 30 + 24 + 58 + 10 + 58 + 20
    x, y = (w - cw) // 2, (h - ch) // 2
    return {"card": Rect(x, y, cw, ch),
            "again": Rect(x + 24, y + 28 + 34 + 30 + 24, cw - 48, 58),
            "stop": Rect(x + 24, y + 28 + 34 + 30 + 24 + 68, cw - 48, 58)}
def draw_over(canvas: np.ndarray, zones: Zones,
              alpha: float) -> None:
    h, w = canvas.shape[:2]
    kit.shade(canvas, 0.45 * alpha)
    if alpha < 0.35:
        return
    c = over_layout(w, h)["card"]
    kit.card(canvas, c, LOOK)
    kit.text(canvas, "that is the end of it", c.cx, c.y + 28 + 16, 26,
             LOOK.text, "bold", "mm")
    kit.text(canvas, "nothing was scored, nothing was kept", c.cx,
             c.y + 28 + 34 + 12, 15, LOOK.faint, "regular", "mm")
    if "again" in zones:
        kit.big_button(canvas, zones["again"], LOOK, "again")
    if "stop" in zones:
        kit.big_button(canvas, zones["stop"], LOOK, "back to the start",
                       primary=False)
