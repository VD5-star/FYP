from __future__ import annotations

import math
from dataclasses import dataclass

import numpy as np

try:
    from pose_sim import IDX
except ImportError:
    IDX = {}


@dataclass(frozen=True)
class JointAngle:

    degrees: float
    confidence: float

    RELIABLE = 0.5

    @property
    def reliable(self) -> bool:
        return self.confidence >= self.RELIABLE

    def or_none(self) -> float | None:
        return self.degrees if self.reliable else None


def joint_angle(points: np.ndarray, visibility: np.ndarray,
                a: str, vertex: str, c: str) -> JointAngle | None:
    try:
        ia, iv, ic = IDX[a], IDX[vertex], IDX[c]
    except KeyError:
        return None

    if not (np.isfinite(points[ia]).all() and np.isfinite(points[iv]).all()
            and np.isfinite(points[ic]).all()):
        return None

    v1 = points[ia] - points[iv]
    v2 = points[ic] - points[iv]
    n1 = float(np.linalg.norm(v1))
    n2 = float(np.linalg.norm(v2))
    if not math.isfinite(n1) or not math.isfinite(n2) or n1 < 1e-6 or n2 < 1e-6:
        return None

    cosine = float(np.dot(v1, v2)) / (n1 * n2)
    degrees = math.degrees(math.acos(max(-1.0, min(1.0, cosine))))
    confidence = float(min(visibility[ia], visibility[iv], visibility[ic]))
    return JointAngle(degrees, confidence)


JOINTS: dict[str, tuple[str, str, str]] = {
    "leftKnee": ("leftHip", "leftKnee", "leftAnkle"),
    "rightKnee": ("rightHip", "rightKnee", "rightAnkle"),
    "leftHip": ("leftShoulder", "leftHip", "leftKnee"),
    "rightHip": ("rightShoulder", "rightHip", "rightKnee"),
    "leftElbow": ("leftShoulder", "leftElbow", "leftWrist"),
    "rightElbow": ("rightShoulder", "rightElbow", "rightWrist"),
    "leftShoulder": ("leftElbow", "leftShoulder", "leftHip"),
    "rightShoulder": ("rightElbow", "rightShoulder", "rightHip"),
}


def all_angles(points: np.ndarray,
               visibility: np.ndarray) -> dict[str, JointAngle]:
    out: dict[str, JointAngle] = {}
    for name, (a, vertex, c) in JOINTS.items():
        angle = joint_angle(points, visibility, a, vertex, c)
        if angle is not None:
            out[name] = angle
    return out


MAX_ANGLE_RATE = 500.0


class AngleRateGuard:

    def __init__(self, max_rate: float = MAX_ANGLE_RATE,
                 reset_gap: float = 0.5) -> None:
        self.max_rate = max_rate
        self.reset_gap = reset_gap
        """Seconds after which history is discarded.

        A gap in detection is a discontinuity, not fast movement. Judging a
        post-gap angle against a pre-gap one would reject a perfectly good
        measurement for having been separated by seconds.
        """
        self._last: dict[str, tuple[float, float]] = {}

    def check(self, name: str, degrees: float, timestamp: float) -> bool:
        previous = self._last.get(name)
        if previous is not None:
            dt = timestamp - previous[0]
            if dt <= 0:
                return True
            if dt <= self.reset_gap:
                if abs(degrees - previous[1]) / dt > self.max_rate:
                    return False
        self._last[name] = (timestamp, degrees)
        return True

    def filter(self, angles: dict[str, JointAngle],
               timestamp: float) -> dict[str, JointAngle]:
        return {n: a for n, a in angles.items()
                if self.check(n, a.degrees, timestamp)}

    def reset(self) -> None:
        self._last.clear()


def better_side(angles: dict[str, JointAngle], joint: str) -> JointAngle | None:
    left = angles.get(f"left{joint}")
    right = angles.get(f"right{joint}")
    if left is None:
        return right
    if right is None:
        return left
    return left if left.confidence >= right.confidence else right


class SideTracker:

    def __init__(self, margin: float = 0.25, patience: int = 5) -> None:
        self.margin = margin
        """How much more confident the other side must be before switching.

        0.25 on MediaPipe's 0-1 visibility scale: a clear difference, not a
        marginal one.
        """

        self.patience = patience
        """Consecutive frames the other side must be better before switching.

        Five frames is about 170 ms at 30 fps - long enough that a brief
        occlusion of the tracked side does not cause a switch.
        """

        self._side: str | None = None
        self._pressure = 0

    @property
    def side(self) -> str | None:
        return self._side

    def update(self, angles: dict[str, JointAngle],
               joint: str) -> JointAngle | None:
        left = angles.get(f"left{joint}")
        right = angles.get(f"right{joint}")

        if left is None and right is None:
            return None
        if left is None:
            self._side, self._pressure = "right", 0
            return right
        if right is None:
            self._side, self._pressure = "left", 0
            return left

        if self._side is None:
            self._side = "left" if left.confidence >= right.confidence else "right"
            self._pressure = 0

        current = left if self._side == "left" else right
        other = right if self._side == "left" else left

        if other.confidence > current.confidence + self.margin:
            self._pressure += 1
            if self._pressure >= self.patience:
                self._side = "right" if self._side == "left" else "left"
                self._pressure = 0
                return other
        else:
            self._pressure = 0

        return current

    def reset(self) -> None:
        self._side = None
        self._pressure = 0


def symmetry(angles: dict[str, JointAngle], joint: str) -> float | None:
    left = angles.get(f"left{joint}")
    right = angles.get(f"right{joint}")
    if left is None or right is None:
        return None
    if not (left.reliable and right.reliable):
        return None
    return abs(left.degrees - right.degrees)