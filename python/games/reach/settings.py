from __future__ import annotations
import cv2
MIN_MINUTES = 1
MAX_MINUTES = 10
DEFAULT_MINUTES = 1
SHAPES = (
    (2, "quick", "a short warm up"),
    (4, "steady", "long enough to find a rhythm"),
    (7, "full", "a proper session"),
    (10, "long", "settle in and keep moving"),
)
def clamp_minutes(m: int) -> int:
    return int(min(MAX_MINUTES, max(MIN_MINUTES, int(m))))
def shape(minutes: int) -> tuple[str, str]:
    m = clamp_minutes(minutes)
    for top, name, detail in SHAPES:
        if m <= top:
            return name, detail
    return SHAPES[-1][1], SHAPES[-1][2]
class Screen:
    def __init__(self, zones: dict) -> None:
        self.zones = zones
        self.press: tuple[int, int] | None = None
        self.press_key: str | None = None
    def at(self, x: int, y: int) -> str | None:
        for k, r in reversed(list(self.zones.items())):
            if r.hit(x, y):
                return k
        return None
    def on_mouse(self, event, x, y, flags=0, param=None) -> str | None:
        if event == cv2.EVENT_LBUTTONDOWN:
            self.press = (x, y)
            self.press_key = self.at(x, y)
            return None
        if event == cv2.EVENT_LBUTTONUP:
            hit = None
            if self.press is not None:
                moved = abs(x - self.press[0]) + abs(y - self.press[1])
                key = self.at(x, y)
                if moved <= 8 and key is not None and key == self.press_key \
                        and key != "panel":
                    hit = key
            self.press = None
            self.press_key = None
            return hit
        return None
