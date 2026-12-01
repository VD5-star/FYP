from __future__ import annotations
import sys
from pathlib import Path
import cv2
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import kit
from kit import Look, Rect
from settings import MAX_MINUTES, MIN_MINUTES, clamp_minutes, shape
LOOK = Look(top=0xFF1E2A33, bottom=0xFF0E1418, accent=0xFF9FE0B0,
            on_accent=0xFF10261A, sheet=0xFF172128)
HUD_H = 96
FOOT_H = 24
SIDE_W = 128
EDGE = 12
WARN = 0xFFFFB86B
def is_wide(w: int, h: int) -> bool:
    return w > h
def play_room(w: int, h: int) -> Rect:
    if is_wide(w, h):
        return Rect(0, EDGE, w - SIDE_W, h - 2 * EDGE)
    return Rect(0, HUD_H, w, h - HUD_H - FOOT_H)
def picture(fw: int, fh: int, w: int, h: int) -> Rect:
    room = play_room(w, h)
    s = min(room.w / max(1, fw), room.h / max(1, fh))
    pw, ph = max(1, int(fw * s)), max(1, int(fh * s))
    left = int(np.clip((w - pw) / 2, 0, max(0, room.x1 - pw)))
    top = int(np.clip((h - ph) / 2, room.y, max(room.y, room.y1 - ph)))
    return Rect(left, top, pw, ph)
def pause_zone(w: int, h: int) -> Rect:
    if is_wide(w, h):
        return Rect(w - SIDE_W // 2 - 24, 12, 48, 48)
    return Rect(w - 12 - 48, 12, 48, 48)
def menu_panel(w: int, h: int) -> Rect:
    if is_wide(w, h):
        pw = int(np.clip(w * 0.46, 320, 460))
        return Rect(w - pw, 0, pw, h)
    return Rect(0, h - 306, w, 306)
def menu_zones(w: int, h: int, mode: str) -> dict[str, Rect]:
    p = menu_panel(w, h)
    inner = min(p.w - 40, 480)
    x = p.x + (p.w - inner) // 2
    y = p.y + (p.h - 266) // 2 if is_wide(w, h) else p.y + 20
    z = kit.segmented_cells(Rect(x, y, inner, 56), ["timed", "calm"])
    if mode == "timed":
        z["minutes"] = Rect(x, y + 76 + 34, inner, 44)
    z["begin"] = Rect(x, y + 56 + 20 + 116 + 16, inner, 58)
    return z
def draw_menu(canvas, mode: str, minutes: int, seen: bool) -> None:
    h, w = canvas.shape[:2]
    kit.fade_band(canvas, 0, 140, 0.8)
    kit.text(canvas, "reach", 20, 18, 34, LOOK.text, "bold")
    note = "I can see you, you are ready" if seen \
        else "stand back so your whole body fits"
    kit.pill(canvas, 20, 70, LOOK, note,
             LOOK.accent if seen else 0xFFF0C85A)
    key = (w, h, mode, minutes)
    hit = _panel_cache.get("panel")
    if hit is None or hit[0] != key:
        layer = np.zeros((h, w, 3), np.uint8)
        _paint_panel(layer, mode, minutes)
        mask = np.zeros((h, w), np.uint8)
        _panel_shape(mask, w, h)
        full = mask == 255
        ey, ex = np.nonzero((mask > 0) & (mask < 255))
        hit = (key, layer, full[..., None], ey, ex,
               (mask[ey, ex].astype(np.float32) / 255.0)[:, None])
        _panel_cache["panel"] = hit
    _, layer, full, ey, ex, ea = hit
    np.copyto(canvas, layer, where=full)
    if ey.size:
        cur = canvas[ey, ex].astype(np.float32)
        canvas[ey, ex] = (cur + (layer[ey, ex] - cur) * ea).astype(np.uint8)
_panel_cache: dict = {}
def _panel_shape(mask, w: int, h: int) -> None:
    p = menu_panel(w, h)
    if is_wide(w, h):
        big = Rect(p.x, p.y, p.w + 40, p.h)
    else:
        big = Rect(p.x, p.y, p.w, p.h + 40)
    m = kit._mask(big.w, big.h, 28)
    x1, y1 = min(w, big.x1), min(h, big.y1)
    mask[big.y:y1, big.x:x1] = m[:y1 - big.y, :x1 - big.x]
def _paint_panel(canvas, mode: str, minutes: int) -> None:
    h, w = canvas.shape[:2]
    p = menu_panel(w, h)
    if is_wide(w, h):
        kit.rrect(canvas, Rect(p.x, p.y, p.w + 40, p.h), 28, LOOK.sheet)
    else:
        kit.rrect(canvas, Rect(p.x, p.y, p.w, p.h + 40), 28, LOOK.sheet)
    z = menu_zones(w, h, mode)
    seg = Rect(z["timed"].x - 4, z["timed"].y - 4,
               z["calm"].x1 - z["timed"].x + 8, z["timed"].h + 8)
    kit.segmented(canvas, seg, LOOK, [("timed", "timed", "timer"),
                                     ("calm", "calm", "calm")], mode)
    top = seg.y1 + 20
    if mode == "timed":
        word = "minute" if minutes == 1 else "minutes"
        name, detail = shape(minutes)
        kit.text(canvas, str(minutes), seg.x, top + 30, 40, LOOK.text, "bold",
                 "ls")
        nw, _ = kit.measure(str(minutes), 40, "bold")
        kit.text(canvas, word, seg.x + nw + 8, top + 30, 16, LOOK.dim,
                 "regular", "ls")
        kit.text(canvas, name, seg.x1, top + 30, 16, LOOK.accent, "semi", "rs")
        kit.slider(canvas, z["minutes"], LOOK, minutes, MIN_MINUTES,
                   MAX_MINUTES)
        kit.text(canvas, detail, seg.x, top + 104, 14, LOOK.faint, "regular",
                 "lm")
    else:
        kit.text(canvas, "no clock", seg.cx, top + 46, 24, LOOK.text, "semi",
                 "mm")
        kit.text(canvas, "stop whenever you want", seg.cx, top + 76, 14,
                 LOOK.faint, "regular", "mm")
    kit.big_button(canvas, z["begin"], LOOK, "begin")
class StartMenu:
    def __init__(self, width: int, height: int, minutes: int = 1,
                 mode: str = "timed") -> None:
        self.minutes = clamp_minutes(minutes)
        self.mode = mode
        self.open = True
        self.sliding = False
        self.press: tuple[int, int] | None = None
        self.press_key: str | None = None
        self.resize(width, height)
    def resize(self, width: int, height: int) -> None:
        self.w = width
        self.h = height
        self.zones = menu_zones(width, height, self.mode)
    def set_mode(self, mode: str) -> None:
        self.mode = mode
        self.zones = menu_zones(self.w, self.h, mode)
    def set_minutes(self, x: int) -> None:
        self.minutes = kit.slider_pick(self.zones["minutes"], x, MIN_MINUTES,
                                       MAX_MINUTES)
    def on_mouse(self, event, x, y, flags=0, param=None) -> str | None:
        if not self.open:
            return None
        if event == cv2.EVENT_LBUTTONDOWN:
            self.press = (x, y)
            self.press_key = kit.zone_at(self.zones, x, y)
            if self.press_key == "minutes":
                self.sliding = True
                self.set_minutes(x)
            return None
        if event == cv2.EVENT_MOUSEMOVE:
            if self.sliding:
                self.set_minutes(x)
            return None
        if event == cv2.EVENT_LBUTTONUP:
            hit = None
            if self.sliding:
                self.set_minutes(x)
                self.sliding = False
            elif self.press is not None:
                moved = abs(x - self.press[0]) + abs(y - self.press[1])
                key = kit.zone_at(self.zones, x, y)
                if moved <= 8 and key is not None and key == self.press_key:
                    if key in ("timed", "calm"):
                        self.set_mode(key)
                    else:
                        hit = key
            self.press = None
            self.press_key = None
            return hit
        return None
    def draw(self, canvas, seen: bool = False) -> None:
        draw_menu(canvas, self.mode, self.minutes, seen)
PAUSE_ACTIONS = [("resume", "keep going", "play", True),
                 ("finish", "finish now", "flag", False)]
def pause_zones(w: int, h: int) -> dict[str, Rect]:
    z = kit.sheet_zones(w, h, [a[0] for a in PAUSE_ACTIONS])
    top = min(r.y for r in z.values()) - 72
    width = min(w, 560)
    return {"panel": Rect((w - width) // 2, top, width, h - top), **z}
def draw_pause_menu(canvas) -> None:
    kit.sheet(canvas, LOOK, "paused", PAUSE_ACTIONS)
def _summary_card(w: int, h: int, has_bands: bool) -> tuple[Rect, int]:
    wide = is_wide(w, h)
    cw = min(w - 48, 640 if wide else 460)
    buttons = 58 if wide else 58 * 3 + 20
    ch = 26 + 40 + 22 + 22 + 56 + (34 if has_bands else 0) + 24 + buttons + 20
    return Rect((w - cw) // 2, (h - ch) // 2, cw, ch), buttons
def summary_zones(w: int, h: int, has_bands: bool = True) -> dict[str, Rect]:
    card, buttons = _summary_card(w, h, has_bands)
    x, y = card.x + 22, card.y1 - 20 - buttons
    inner = card.w - 44
    keys = ["again", "menu", "close"]
    if is_wide(w, h):
        bw = (inner - 20) // 3
        return {k: Rect(x + i * (bw + 10), y, bw, 58) for i, k in enumerate(keys)}
    return {k: Rect(x, y + i * 68, inner, 58) for i, k in enumerate(keys)}
def draw_summary(canvas, summary: dict, mode: str = "timed",
                 alpha: float = 1.0) -> dict[str, Rect]:
    h, w = canvas.shape[:2]
    a = float(np.clip(alpha, 0.0, 1.0))
    kit.shade(canvas, 0.6 * a)
    bands = summary.get("bands") or {}
    zones = summary_zones(w, h, bool(bands))
    if a < 0.35:
        return zones
    card, _ = _summary_card(w, h, bool(bands))
    kit.card(canvas, card, LOOK)
    y = card.y + 26
    kit.text(canvas, "well done", card.cx, y + 20, 30, LOOK.text, "bold", "mm")
    kit.text(canvas, "nothing is saved, nothing is ranked", card.cx, y + 52,
             14, LOOK.faint, "regular", "mm")
    secs = int(float(summary.get("seconds", 0.0)))
    stats = [("touched", str(summary.get("hits", 0))),
             ("time", f"{secs // 60}:{secs % 60:02d}")]
    if mode == "timed":
        stats.insert(0, ("score", str(summary.get("score", 0))))
        stats.append(("bonus", str(summary.get("bonus", 0))))
    sy = y + 84
    step = min(140, (card.w - 44) // max(1, len(stats)))
    x0 = card.cx - step * (len(stats) - 1) / 2
    for i, (label, value) in enumerate(stats):
        cx = x0 + i * step
        kit.text(canvas, value, cx, sy + 16, 28, LOOK.text, "semi", "mm")
        kit.text(canvas, label, cx, sy + 44, 13, LOOK.faint, "regular", "mm")
    if bands:
        line = "   ".join(f"{k} {v}" for k, v in sorted(bands.items()))
        kit.text(canvas, line, card.cx, sy + 76, 14, LOOK.dim, "regular", "mm")
    for key, label, lead in (("again", "again", True),
                             ("menu", "main menu", False),
                             ("close", "close", False)):
        kit.big_button(canvas, zones[key], LOOK, label, primary=lead)
    return zones
def note(canvas, label: str) -> None:
    h, w = canvas.shape[:2]
    room = play_room(w, h)
    tw, _ = kit.measure(label, 15)
    r = Rect(room.cx - (tw + 36) // 2, room.y1 - 64, tw + 36, 44)
    kit.rrect(canvas, r, 16, 0xAA000000)
    kit.text(canvas, label, r.cx, r.cy, 15, LOOK.text, "regular", "mm")
def draw_hud(canvas, game, now: float) -> None:
    h, w = canvas.shape[:2]
    finished = game.state.phase == "finished"
    if is_wide(w, h):
        bar = Rect(w - SIDE_W, 0, SIDE_W, h)
        canvas[:, bar.x:] = np.array(kit.rgb(LOOK.sheet)[:3][::-1], np.uint8)
        if finished:
            return
        cx = bar.cx
        kit.text(canvas, str(game.state.score), cx, 104, 34, LOOK.text, "bold",
                 "mm")
        kit.text(canvas, "score", cx, 132, 13, LOOK.faint, "regular", "mm")
        if game.mode != "timed":
            return
        left = game.remaining(now)
        col = WARN if left <= 10.0 else LOOK.text
        y = max(200, h - 70)
        kit.text(canvas, _clock(left), cx, y, 28, col, "bold", "mm")
        _bar(canvas, Rect(bar.x + 18, y + 26, bar.w - 36, 6), left, game, col)
        return
    kit.fade_band(canvas, 0, HUD_H, 0.6)
    if finished:
        return
    kit.text(canvas, str(game.state.score), 20, 16, 30, LOOK.text, "bold")
    if game.mode != "timed":
        return
    left = game.remaining(now)
    col = WARN if left <= 10.0 else LOOK.text
    kit.text(canvas, _clock(left), w // 2, 34, 28, col, "bold", "mm")
    bw = int(w * 0.4)
    _bar(canvas, Rect((w - bw) // 2, 60, bw, 6), left, game, col)
def _clock(left: float) -> str:
    s = int(left + 0.999)
    return f"{s // 60}:{s % 60:02d}"
def _bar(canvas, r: Rect, left: float, game, col: int) -> None:
    kit.rrect(canvas, r, 3, 0x40FFFFFF)
    frac = float(np.clip(left / max(game.total_time(), 1e-6), 0.0, 1.0))
    if frac > 0:
        kit.rrect(canvas, Rect(r.x, r.y, max(6, int(r.w * frac)), r.h), 3, col)
def draw_pause_button(canvas) -> None:
    h, w = canvas.shape[:2]
    z = pause_zone(w, h)
    kit.round_icon(canvas, z.cx, z.cy, LOOK, "pause")
