from __future__ import annotations
from collections import OrderedDict
import cv2
import numpy as np
from board import SETTLE_SECONDS, Board
from ui import Rect, Zones
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import kit
BG = (43, 37, 26)
TRAY_BG = (33, 28, 20)
FRAME = (82, 74, 66)
GHOST = 0.17
GLOW = (142, 200, 232)
SPARK = (200, 220, 230)
def blit(canvas: np.ndarray, sprite: np.ndarray, alpha: np.ndarray,
         x: int, y: int, scale: float = 1.0,
         af: np.ndarray | None = None) -> None:
    ch, cw = canvas.shape[:2]
    h, w = sprite.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(cw, x + w), min(ch, y + h)
    if x1 <= x0 or y1 <= y0:
        return
    sx0, sy0 = x0 - x, y0 - y
    sy1, sx1 = sy0 + (y1 - y0), sx0 + (x1 - x0)
    sub = sprite[sy0:sy1, sx0:sx1]
    dst = canvas[y0:y1, x0:x1]
    if af is None:
        a = (alpha[sy0:sy1, sx0:sx1].astype(np.float32) / 255.0)[:, :, None]
    else:
        a = af[sy0:sy1, sx0:sx1]
    if scale >= 1.0:
        opaque = a[:, :, 0] > 0.996
        if opaque.all():
            dst[:] = sub
            return
        np.copyto(dst, sub, where=opaque[:, :, None])
        edge = ~opaque & (a[:, :, 0] > 0.0)
        if not edge.any():
            return
        ae = a[edge]
        dst[edge] = (dst[edge] * (1 - ae) + sub[edge] * ae).astype(np.uint8)
        return
    a = a * scale
    canvas[y0:y1, x0:x1] = (dst * (1 - a) + sub * a).astype(np.uint8)
CACHE_KEEP = 4
_ghost_cache: "OrderedDict[tuple, np.ndarray]" = OrderedDict()
def ghost_of(image: np.ndarray) -> np.ndarray:
    key = (id(image), image.shape)
    hit = _ghost_cache.get(key)
    if hit is not None:
        _ghost_cache.move_to_end(key)
        return hit
    g = (image.astype(np.float32) * GHOST
         + np.array(BG, np.float32) * (1 - GHOST)).astype(np.uint8)
    _ghost_cache[key] = g
    while len(_ghost_cache) > CACHE_KEEP:
        _ghost_cache.popitem(last=False)
    return g
def draw_reference(canvas: np.ndarray, image: np.ndarray,
                   origin: tuple[int, int]) -> None:
    h, w = image.shape[:2]
    x, y = origin
    ch, cw = canvas.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(cw, x + w), min(ch, y + h)
    if x1 <= x0 or y1 <= y0:
        return
    g = ghost_of(image)
    canvas[y0:y1, x0:x1] = g[y0 - y:y1 - y, x0 - x:x1 - x]
    cv2.rectangle(canvas, (x0 - 1, y0 - 1), (x1, y1), FRAME, 1, cv2.LINE_AA)
def fast_blit(canvas: np.ndarray, p, x: int, y: int) -> bool:
    ch, cw = canvas.shape[:2]
    cx0, cy0, cx1, cy1 = p.crop
    ox, oy = x + cx0, y + cy0
    if ox < 0 or oy < 0 or ox + (cx1 - cx0) > cw or oy + (cy1 - cy0) > ch:
        return False
    dst = canvas[oy:oy + (cy1 - cy0), ox:ox + (cx1 - cx0)]
    np.copyto(dst, p.csprite, where=p.ccore3)
    ys, xs = p.ceidx
    if ys.size:
        cur = dst[ys, xs, :].astype(np.float32)
        dst[ys, xs, :] = (cur + (p.ergb - cur) * p.ea).astype(np.uint8)
    return True
def base_of(canvas: np.ndarray, board: Board, image: np.ndarray) -> np.ndarray:
    key = (id(image), image.shape, canvas.shape, board.origin, board.tray)
    hit = _base_cache.get(key)
    if hit is not None:
        _base_cache.move_to_end(key)
        return hit
    base = np.empty_like(canvas)
    base[:] = BG
    tx, ty, tw, th = board.tray
    cv2.rectangle(base, (tx, ty), (tx + tw, ty + th), TRAY_BG, -1)
    _paint_reference(base, image, board.origin)
    _base_cache[key] = base
    while len(_base_cache) > CACHE_KEEP:
        _base_cache.popitem(last=False)
    return base
_base_cache: "OrderedDict[tuple, np.ndarray]" = OrderedDict()
def _paint_reference(canvas, image, origin) -> None:
    h, w = image.shape[:2]
    x, y = origin
    ch, cw = canvas.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(cw, x + w), min(ch, y + h)
    if x1 <= x0 or y1 <= y0:
        return
    g = ghost_of(image)
    canvas[y0:y1, x0:x1] = g[y0 - y:y1 - y, x0 - x:x1 - x]
    cv2.rectangle(canvas, (x0 - 1, y0 - 1), (x1, y1), FRAME, 1, cv2.LINE_AA)
def draw_board(canvas: np.ndarray, board: Board, image: np.ndarray,
               now: float, fx=None) -> None:
    canvas[:] = base_of(canvas, board, image)
    for p in board.pieces:
        if not p.placed:
            continue
        age = board.settle_age(p, now)
        if not fast_blit(canvas, p, p.pos[0], p.pos[1]):
            blit(canvas, p.sprite, p.alpha, p.pos[0], p.pos[1], af=p.af)
        if age < SETTLE_SECONDS:
            _halo(canvas, p, 1.0 - age / SETTLE_SECONDS)
    for idx in board.order:
        p = board.pieces[idx]
        if p.placed:
            continue
        lift = 3 if idx == board.held else 0
        if lift:
            _shadow(canvas, p)
        if not fast_blit(canvas, p, p.pos[0] - lift, p.pos[1] - lift):
            blit(canvas, p.sprite, p.alpha, p.pos[0] - lift, p.pos[1] - lift,
                 af=p.af)
    if fx is not None:
        draw_particles(canvas, fx)
def _shadow(canvas: np.ndarray, p) -> None:
    sh = np.zeros_like(p.sprite)
    blit(canvas, sh, p.alpha, p.pos[0] + 5, p.pos[1] + 6, scale=0.26, af=p.af)
def _halo(canvas: np.ndarray, p, t: float) -> None:
    glow = np.full_like(p.sprite, GLOW, dtype=np.uint8)
    blit(canvas, glow, p.alpha, p.pos[0], p.pos[1], scale=0.30 * t, af=p.af)
def draw_particles(canvas: np.ndarray, fx) -> None:
    for r in fx.rings:
        t = r.life / max(1e-6, r.full)
        rad = int(r.r0 * (1.0 + (1.0 - t) * 2.1))
        a = t * t * 0.5
        if rad < 1 or a <= 0.01:
            continue
        col = tuple(float(c * a) for c in r.colour)
        _add_circle(canvas, int(r.x), int(r.y), rad, col, 2)
    px, py, sz, col, t = fx.parts.view()
    if len(px) == 0:
        return
    h, w = canvas.shape[:2]
    xi = px.astype(np.int32)
    yi = py.astype(np.int32)
    keep = (xi >= 0) & (yi >= 0) & (xi < w) & (yi < h)
    if not keep.any():
        return
    xi, yi = xi[keep], yi[keep]
    a = (t[keep] ** 1.4)[:, None]
    c = col[keep] * a
    big = sz[keep] > 1.9
    if big.any():
        bx, by, bc = xi[big], yi[big], c[big] * 0.55
        ax = np.concatenate((xi, np.clip(bx + 1, 0, w - 1), bx))
        ay = np.concatenate((yi, by, np.clip(by + 1, 0, h - 1)))
        ac = np.concatenate((c, bc, bc))
    else:
        ax, ay, ac = xi, yi, c
    flat = canvas.reshape(-1, 3)
    idx = ay.astype(np.intp) * w + ax
    cur = flat[idx].astype(np.int16)
    cur += ac.astype(np.int16)
    np.clip(cur, 0, 255, out=cur)
    flat[idx] = cur.astype(np.uint8)
def _add_circle(canvas, cx, cy, rad, colour, thick) -> None:
    x0, y0 = max(0, cx - rad - thick), max(0, cy - rad - thick)
    x1 = min(canvas.shape[1], cx + rad + thick + 1)
    y1 = min(canvas.shape[0], cy + rad + thick + 1)
    if x1 <= x0 or y1 <= y0:
        return
    patch = np.zeros((y1 - y0, x1 - x0, 3), np.uint8)
    cv2.circle(patch, (cx - x0, cy - y0), rad, colour, thick, cv2.LINE_AA)
    dst = canvas[y0:y1, x0:x1]
    np.clip(dst.astype(np.int16) + patch, 0, 255, out=dst,
            casting="unsafe")
LOOK = kit.Look(top=0xFF223038, bottom=0xFF111A1F, accent=0xFFE8C88E,
                on_accent=0xFF2A2116, sheet=0xFF1B252B)
TOP_BAR = 64
SLIDER_PAD = 16
def backdrop(canvas: np.ndarray) -> None:
    kit.gradient(canvas, LOOK.top, LOOK.bottom)
def draw_hud(canvas: np.ndarray, board: Board, name: str,
             zones: Zones, sound: str = "") -> None:
    h, w = canvas.shape[:2]
    kit.fade_band(canvas, 0, TOP_BAR, 0.35)
    kit.text(canvas, f"{board.done} of {board.total}", 24, TOP_BAR // 2, 20,
             LOOK.text, "semi", "lm")
    if name:
        tw, _ = kit.measure(f"{board.done} of {board.total}", 20, "semi")
        kit.text(canvas, name, 24 + tw + 16, TOP_BAR // 2, 15, LOOK.faint,
                 "regular", "lm")
    bw = min(220, w // 5)
    x0 = w - 12 - 48 - 20 - bw
    frac = board.done / max(1, board.total)
    kit.rrect(canvas, kit.Rect(x0, TOP_BAR // 2 - 3, bw, 6), 3, LOOK.line)
    if frac > 0:
        kit.rrect(canvas, kit.Rect(x0, TOP_BAR // 2 - 3, max(6, int(bw * frac)),
                                   6), 3, LOOK.accent)
    if "stop" in zones:
        r = zones["stop"]
        kit.round_icon(canvas, r.cx, r.cy, LOOK, "pause", r.w)
PAUSE_ACTIONS = [("resume", "keep going", "play", True),
                 ("again", "start over", "refresh", False),
                 ("shuffle", "shuffle", "shuffle", False),
                 ("home", "pictures", "back", False)]
def pause_layout(w: int, h: int) -> dict:
    width = min(w, 720)
    x = (w - width) // 2
    top = h - (72 + 64 + 2 * 68 + 8)
    inner = width - 40
    cw = (inner - 10) // 2
    z = {"panel": Rect(x, top, width, h - top),
         "volume": Rect(x + 20, top + 62, inner, 52)}
    for i, (k, _, _, _) in enumerate(PAUSE_ACTIONS):
        r, c = divmod(i, 2)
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
def setup_layout(w: int, h: int) -> dict:
    wide = w > h
    if wide:
        pw = int(np.clip(w * 0.48, 320, 460))
        px = w - pw
        inner = pw - 40
        y = TOP_BAR + 8
        preview = Rect(20, TOP_BAR + 4, px - 28, h - TOP_BAR - 24)
    else:
        px, inner = 0, w - 40
        preview = Rect(20, TOP_BAR + 4, w - 40, int((h - TOP_BAR) * 0.30))
        y = preview.y1 + 20
    x = px + 20
    half = (inner - 12) // 2
    return {"preview": preview,
            "pieces": Rect(x, y + 64, inner, 44),
            "square": Rect(x, y + 180, half, 96),
            "interlock": Rect(x + half + 12, y + 180, half, 96),
            "start": Rect(x, h - 20 - 58, inner, 58),
            "back": Rect(16, 8, 48, 48),
            "words": (x, y), "edges": (x, y + 150)}
def draw_setup(canvas: np.ndarray, zones: Zones, sizes: list[int],
               size_pick: int, style: str, options: list[int],
               thumb: np.ndarray | None = None, title: str = "") -> None:
    backdrop(canvas)
    h, w = canvas.shape[:2]
    lay = setup_layout(w, h)
    if "back" in zones:
        r = zones["back"]
        kit.round_icon(canvas, r.cx, r.cy, LOOK, "back", r.w)
    kit.text(canvas, title or "how do you want it", 80, 32, 20, LOOK.text,
             "semi", "lm")
    if thumb is not None:
        pr = lay["preview"]
        th, tw = thumb.shape[:2]
        s = min(pr.w / tw, pr.h / th)
        nw, nh = max(1, int(tw * s)), max(1, int(th * s))
        img = cv2.resize(thumb, (nw, nh), interpolation=cv2.INTER_AREA)
        x, y = pr.x + (pr.w - nw) // 2, pr.y + (pr.h - nh) // 2
        mask = kit._mask(nw, nh, 20)
        roi = canvas[y:y + nh, x:x + nw]
        a = (mask.astype(np.float32) / 255.0)[..., None]
        canvas[y:y + nh, x:x + nw] = (img * a + roi * (1 - a)).astype(np.uint8)
    wx, wy = lay["words"]
    kit.section_label(canvas, wx, wy, LOOK, "pieces")
    if "pieces" in zones:
        r = zones["pieces"]
        side = sizes[size_pick]
        idx = options.index(side) if side in options else 0
        count = side * side
        name, detail = piece_shape(count)
        kit.text(canvas, str(count), r.x, r.y - 6, 36, LOOK.text, "bold", "ls")
        nw_, _ = kit.measure(str(count), 36, "bold")
        kit.text(canvas, "pieces", r.x + nw_ + 8, r.y - 6, 16, LOOK.dim,
                 "regular", "ls")
        kit.text(canvas, name, r.x1, r.y - 6, 16, LOOK.accent, "semi", "rs")
        kit.slider(canvas, r, LOOK, idx, 0, max(1, len(options) - 1))
        kit.text(canvas, detail, r.x, r.y1 + 8, 14, LOOK.faint)
    ex, ey = lay["edges"]
    kit.section_label(canvas, ex, ey, LOOK, "edges")
    for key, label, sub, glyph in (("square", "straight", "plain squares",
                                    "grid"),
                                   ("interlock", "interlocking",
                                    "tabs that hook", "puzzle")):
        if key in zones:
            kit.choice_tile(canvas, zones[key], LOOK, label, style == key, sub,
                            glyph)
    if "start" in zones:
        kit.big_button(canvas, zones["start"], LOOK, "start")
def done_layout(w: int, h: int) -> dict:
    cw = min(w - 48, 420)
    ch = 28 + 40 + 30 + 24 + 58 + 10 + 58 + 22
    x, y = (w - cw) // 2, (h - ch) // 2
    return {"card": Rect(x, y, cw, ch),
            "again": Rect(x + 22, y + 122, cw - 44, 58),
            "back": Rect(x + 22, y + 190, cw - 44, 58)}
def draw_done(canvas: np.ndarray, alpha: float, zones: Zones) -> None:
    h, w = canvas.shape[:2]
    kit.shade(canvas, 0.42 * alpha)
    if alpha < 0.55:
        return
    c = done_layout(w, h)["card"]
    kit.card(canvas, c, LOOK)
    kit.text(canvas, "all done", c.cx, c.y + 48, 30, LOOK.text, "bold", "mm")
    kit.text(canvas, "every piece is home", c.cx, c.y + 84, 15, LOOK.faint,
             "regular", "mm")
    if "again" in zones:
        kit.big_button(canvas, zones["again"], LOOK, "again")
    if "back" in zones:
        kit.big_button(canvas, zones["back"], LOOK, "pictures", primary=False)
PIECE_WORDS = (
    (9, "gentle", "a few big pieces"),
    (25, "easy", "room to see the picture"),
    (49, "steady", "a real puzzle"),
    (64, "busy", "small pieces, long sit"),
    (100, "deep", "the longest one"),
)
def piece_shape(count: int) -> tuple[str, str]:
    for top, name, detail in PIECE_WORDS:
        if count <= top:
            return name, detail
    return PIECE_WORDS[-1][1], PIECE_WORDS[-1][2]
def _tile(canvas, r: Rect, img: np.ndarray, label: str, on: bool) -> None:
    th, tw = img.shape[:2]
    mask = kit._mask(r.w, r.h, 18)
    roi = canvas[r.y:r.y + r.h, r.x:r.x + r.w]
    a = (mask.astype(np.float32) / 255.0)[..., None]
    pic = img[:r.h, :r.w]
    if pic.shape[:2] != (r.h, r.w):
        pic = cv2.resize(img, (r.w, r.h), interpolation=cv2.INTER_AREA)
    canvas[r.y:r.y + r.h, r.x:r.x + r.w] = (pic * a + roi * (1 - a)).astype(
        np.uint8)
    band = min(52, r.h // 2)
    sub = canvas[r.y1 - band:r.y1, r.x:r.x1]
    kit.fade_band(sub, 0, band, 0.55, down=False)
    canvas[r.y1 - band:r.y1, r.x:r.x1] = np.where(
        mask[r.h - band:, :, None] > 0, sub,
        canvas[r.y1 - band:r.y1, r.x:r.x1])
    kit.text(canvas, label, r.x + 14, r.y1 - 18, 16, LOOK.text, "semi", "lm")
    if on:
        kit.rrect_edge(canvas, r, 18, LOOK.accent, 3)
def draw_menu(canvas: np.ndarray, thumbs: dict, names: list[str],
              pick: int, sizes: list[int], size_pick: int,
              style: str, zones: Zones, sound: str = "",
              options: list[int] | None = None) -> None:
    key = (canvas.shape, pick, tuple(names),
           tuple(id(thumbs.get(n)) for n in names),
           tuple((k, r.x, r.y, r.w, r.h) for k, r in zones.items.items()))
    hit = _menu_cache.get("menu")
    if hit is not None and hit[0] == key:
        canvas[:] = hit[1]
        return
    _paint_menu(canvas, thumbs, names, pick, zones)
    _menu_cache["menu"] = (key, canvas.copy())
_menu_cache: dict = {}
def _paint_menu(canvas, thumbs: dict, names: list[str], pick: int,
                zones: Zones) -> None:
    backdrop(canvas)
    h, w = canvas.shape[:2]
    kit.text(canvas, "jigsaw", w // 2, 18, 34, LOOK.text, "bold", "mt")
    kit.text(canvas, "pick a picture", w // 2, 64, 16, LOOK.faint, "regular",
             "mt")
    for i, n in enumerate(names):
        key = f"pic:{i}"
        if key not in zones:
            continue
        r = zones[key]
        t = thumbs.get(n)
        if t is None:
            kit.rrect(canvas, r, 18, LOOK.surface)
            continue
        _tile(canvas, r, t, n, i == pick)
    if "own" in zones:
        r = zones["own"]
        kit.rrect(canvas, r, 18, LOOK.surface)
        kit.rrect_edge(canvas, r, 18, LOOK.line)
        kit.circle(canvas, r.cx, r.cy - 22, 24, LOOK.accent)
        kit.icon(canvas, "photo", r.cx, r.cy - 22, 22, LOOK.on_accent)
        kit.text(canvas, "your photo", r.cx, r.cy + 18, 16, LOOK.text, "semi",
                 "mm")
        kit.text(canvas, "use a picture from this computer", r.cx, r.cy + 40,
                 13, LOOK.faint, "regular", "mm")
    if "settings" in zones:
        kit.big_button(canvas, zones["settings"], LOOK, "settings",
                       primary=False)
    if "start" in zones:
        kit.big_button(canvas, zones["start"], LOOK, "start")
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
def make_thumb(image: np.ndarray, w: int, h: int) -> np.ndarray:
    ih, iw = image.shape[:2]
    s = max(w / iw, h / ih)
    nw, nh = max(w, int(iw * s + 0.5)), max(h, int(ih * s + 0.5))
    r = cv2.resize(image, (nw, nh), interpolation=cv2.INTER_AREA)
    x = (nw - w) // 2
    y = (nh - h) // 2
    return np.ascontiguousarray(r[y:y + h, x:x + w])
