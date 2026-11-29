from __future__ import annotations
import numpy as np
import cv2
from angles import IDX
from body import BONES, DRAW_THRESHOLD, HEAD
from targets import BONUS, BONUS_SECONDS, FAR, NEAR, VERY_FAR
import kit
COLOR_BODY = (235, 235, 235)
COLOR_SHADOW = (0, 0, 0)
COLOR_ENDING = (255, 120, 120)
BAND_COLORS = {
    NEAR: (120, 220, 120),
    FAR: (90, 200, 240),
    VERY_FAR: (255, 160, 120),
    BONUS: (255, 150, 255),
}
FLASH_SECONDS = 0.35
def clip_to_frame(a, b, width, height):
    a = np.asarray(a, dtype=float)
    b = np.asarray(b, dtype=float)
    direction = b - a
    t0, t1 = 0.0, 1.0
    for p, q in ((-direction[0], a[0]), (direction[0], width - a[0]),
                 (-direction[1], a[1]), (direction[1], height - a[1])):
        if abs(p) < 1e-12:
            if q < 0:
                return None
            continue
        r = q / p
        if p < 0:
            if r > t1:
                return None
            t0 = max(t0, r)
        else:
            if r < t0:
                return None
            t1 = min(t1, r)
    if t0 > t1:
        return None
    return a + direction * t0, a + direction * t1
def draw_body(image, points, visibility, discarded, unit):
    if points is None or visibility is None:
        return
    h, w = image.shape[:2]
    if discarded is None:
        discarded = np.zeros(len(points), dtype=bool)
    thickness = max(2, int(unit * 1.1))
    for a, b in BONES:
        ia, ib = IDX[a], IDX[b]
        if discarded[ia] or discarded[ib]:
            continue
        if visibility[ia] < DRAW_THRESHOLD or visibility[ib] < DRAW_THRESHOLD:
            continue
        clipped = clip_to_frame(points[ia], points[ib], w, h)
        if clipped is None:
            continue
        pa, pb = clipped
        cv2.line(image, tuple(pa.astype(int)), tuple(pb.astype(int)),
                 COLOR_SHADOW, thickness + 4, cv2.LINE_AA)
        cv2.line(image, tuple(pa.astype(int)), tuple(pb.astype(int)),
                 COLOR_BODY, thickness, cv2.LINE_AA)
    ls, rs = IDX["leftShoulder"], IDX["rightShoulder"]
    lh, rh = IDX["leftHip"], IDX["rightHip"]
    if not any(discarded[i] for i in (ls, rs, lh, rh)) and \
            all(visibility[i] >= DRAW_THRESHOLD for i in (ls, rs, lh, rh)):
        mid_s = (points[ls] + points[rs]) / 2
        mid_h = (points[lh] + points[rh]) / 2
        for pair in ((mid_s, mid_h), (points[ls], points[rs]),
                     (points[lh], points[rh])):
            clipped = clip_to_frame(pair[0], pair[1], w, h)
            if clipped is None:
                continue
            pa, pb = clipped
            cv2.line(image, tuple(pa.astype(int)), tuple(pb.astype(int)),
                     COLOR_SHADOW, thickness + 4, cv2.LINE_AA)
            cv2.line(image, tuple(pa.astype(int)), tuple(pb.astype(int)),
                     COLOR_BODY, thickness, cv2.LINE_AA)
    head = [IDX[n] for n in HEAD
            if not discarded[IDX[n]] and visibility[IDX[n]] >= DRAW_THRESHOLD]
    if head:
        xs = points[head, 0]
        ys = points[head, 1]
        cx = float(xs.mean())
        cy = float(ys.mean())
        r = max(unit * 2.2, float(max(xs.max() - xs.min(),
                                      ys.max() - ys.min())) * 0.9)
        cv2.circle(image, (int(cx), int(cy)), int(r), COLOR_SHADOW,
                   thickness + 4, cv2.LINE_AA)
        cv2.circle(image, (int(cx), int(cy)), int(r), COLOR_BODY,
                   thickness, cv2.LINE_AA)
    for name in ("leftWrist", "rightWrist", "leftAnkle", "rightAnkle",
                 "leftElbow", "rightElbow", "leftKnee", "rightKnee"):
        i = IDX[name]
        if discarded[i] or visibility[i] < DRAW_THRESHOLD:
            continue
        cv2.circle(image, tuple(points[i].astype(int)), max(3, int(unit * 0.8)),
                   COLOR_BODY, -1, cv2.LINE_AA)
def draw_targets(image, targets, now, fade=1.0, colour_override=None):
    for target in targets:
        colour = colour_override or BAND_COLORS.get(target.band, COLOR_BODY)
        cx, cy = int(target.x), int(target.y)
        life = target.life(now)
        r = int(target.current_radius(now) * fade)
        if r < 2:
            continue
        p0 = (cx - r, cy - r)
        p1 = (cx + r, cy + r)
        alpha = 0.78 * fade * (0.45 + 0.55 * life)
        overlay = image.copy()
        cv2.rectangle(overlay, p0, p1, colour, -1, cv2.LINE_AA)
        cv2.addWeighted(overlay, alpha, image, 1 - alpha, 0, image)
        cv2.rectangle(image, p0, p1, COLOR_SHADOW, 6, cv2.LINE_AA)
        cv2.rectangle(image, p0, p1, colour, 3, cv2.LINE_AA)
        label = f"+{int(BONUS_SECONDS)}s" if target.bonus else str(target.points)
        kit.text(image, label, cx, cy, max(14, int(r * 0.62)), 0xFF000000,
                 "bold", "mm")
def draw_burst(image, burst, now):
    if burst is None:
        return
    x, y, r, band, at = burst
    age = now - at
    if age < 0 or age > FLASH_SECONDS:
        return
    k = age / FLASH_SECONDS
    colour = BAND_COLORS.get(band, COLOR_BODY)
    overlay = image.copy()
    cv2.circle(overlay, (int(x), int(y)), int(r * (1.0 + 0.8 * k)), colour,
               max(1, int(5 * (1 - k) + 1)), cv2.LINE_AA)
    cv2.addWeighted(overlay, 1.0 - k, image, k, 0, image)
