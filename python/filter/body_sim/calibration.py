from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

from movement import HysteresisConfig

MIN_USABLE_RANGE = 35.0

DEAD_ZONE_FRACTION = 0.5


@dataclass
class CalibrationResult:

    ok: bool
    reason: str = ""
    observed_min: float | None = None
    observed_max: float | None = None
    config: HysteresisConfig | None = None
    samples: int = 0

    @property
    def observed_range(self) -> float | None:
        if self.observed_min is None or self.observed_max is None:
            return None
        return self.observed_max - self.observed_min


class RangeCalibrator:

    def __init__(self, name: str, inverted: bool = False,
                 min_samples: int = 60) -> None:
        self.name = name
        self.inverted = inverted
        self.min_samples = min_samples
        """At 30 fps this is two seconds of usable frames.

        Enough to span a slow repetition; low enough not to punish a user who
        moves briskly.
        """
        self._samples: list[float] = []

    def add(self, angle: float | None) -> None:
        if angle is not None:
            self._samples.append(float(angle))

    @property
    def count(self) -> int:
        return len(self._samples)

    def result(self) -> CalibrationResult:
        if len(self._samples) < self.min_samples:
            return CalibrationResult(
                ok=False,
                reason=(f"only {len(self._samples)} usable frames, need "
                        f"{self.min_samples} - move into full view and try again"),
                samples=len(self._samples),
            )

        data = np.array(self._samples)
        low = float(np.percentile(data, 5))
        high = float(np.percentile(data, 95))
        span = high - low

        if span < MIN_USABLE_RANGE:
            return CalibrationResult(
                ok=False,
                reason=(f"range of motion was only {span:.0f} degrees, which is "
                        "too small to set a reliable threshold - the movement "
                        "may not have been performed, or the camera may not "
                        "have seen it clearly"),
                observed_min=low, observed_max=high, samples=len(data),
            )

        margin = span * (1 - DEAD_ZONE_FRACTION) / 2
        down_below = low + margin
        up_above = high - margin

        try:
            config = HysteresisConfig(
                name=self.name,
                down_below=down_below,
                up_above=up_above,
            )
        except ValueError as exc:
            return CalibrationResult(
                ok=False, reason=str(exc),
                observed_min=low, observed_max=high, samples=len(data),
            )

        return CalibrationResult(
            ok=True, observed_min=low, observed_max=high,
            config=config, samples=len(data),
        )

    def reset(self) -> None:
        self._samples.clear()


@dataclass
class UserProfile:

    exercises: dict[str, dict[str, float]] = field(default_factory=dict)

    def store(self, exercise: str, result: CalibrationResult) -> bool:
        if not result.ok or result.config is None:
            return False
        self.exercises[exercise] = {
            "down_below": result.config.down_below,
            "up_above": result.config.up_above,
            "observed_min": result.observed_min or 0.0,
            "observed_max": result.observed_max or 0.0,
        }
        return True

    def config_for(self, exercise: str,
                   default: HysteresisConfig) -> HysteresisConfig:
        stored = self.exercises.get(exercise)
        if stored is None:
            return default
        try:
            return HysteresisConfig(
                name=exercise,
                down_below=stored["down_below"],
                up_above=stored["up_above"],
                confirm_frames=default.confirm_frames,
                min_dwell_seconds=default.min_dwell_seconds,
            )
        except (KeyError, ValueError):
            return default

    def save(self, path: str | Path) -> None:
        Path(path).write_text(
            json.dumps({"exercises": self.exercises}, indent=2),
            encoding="utf-8",
        )

    @classmethod
    def load(cls, path: str | Path) -> "UserProfile":
        try:
            raw = json.loads(Path(path).read_text(encoding="utf-8"))
            exercises = raw.get("exercises", {})
            if not isinstance(exercises, dict):
                return cls()
            return cls(exercises=exercises)
        except (OSError, json.JSONDecodeError, AttributeError):
            return cls()