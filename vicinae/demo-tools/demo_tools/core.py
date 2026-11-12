"""Pure calculations: region maths, pixel mapping, placement, naming. No Qt, no I/O, no clock.

All rects are in global points with a top-left origin, the space shared by Qt,
CGDisplayBounds and `screencapture -R`.
"""

from dataclasses import dataclass
from datetime import datetime
from pathlib import Path

CLICK_THRESHOLD = 4
IMAGE_SUFFIXES = (".png", ".jpg", ".jpeg")


@dataclass(frozen=True)
class Rect:
    x: int
    y: int
    w: int
    h: int

    @property
    def right(self) -> int:
        return self.x + self.w

    @property
    def bottom(self) -> int:
        return self.y + self.h

    @property
    def empty(self) -> bool:
        return self.w <= 0 or self.h <= 0

    def as_arg(self) -> str:
        """The `x,y,w,h` form `screencapture -R` takes."""
        return f"{self.x},{self.y},{self.w},{self.h}"


def _clamp(value: float, low: float, high: float) -> float:
    return max(low, min(value, high))


def is_click(start: tuple[float, float], end: tuple[float, float]) -> bool:
    return max(abs(end[0] - start[0]), abs(end[1] - start[1])) < CLICK_THRESHOLD


def selection_rect(start: tuple[float, float], end: tuple[float, float], bounds: Rect) -> Rect:
    """Normalise a drag between two points, clamped to the screen it started on."""
    xs = sorted(round(_clamp(p[0], bounds.x, bounds.right)) for p in (start, end))
    ys = sorted(round(_clamp(p[1], bounds.y, bounds.bottom)) for p in (start, end))
    return Rect(xs[0], ys[0], xs[1] - xs[0], ys[1] - ys[0])


def to_pixels(region: Rect, screen: Rect, scale: float) -> Rect:
    """Map a region to pixel coordinates inside that screen's native-resolution capture."""
    return Rect(
        round((region.x - screen.x) * scale),
        round((region.y - screen.y) * scale),
        round(region.w * scale),
        round(region.h * scale),
    )


def even_size(region: Rect) -> Rect:
    """H.264 needs even frame dimensions; at 1x scale an odd point count gives odd pixels."""
    return Rect(region.x, region.y, region.w - region.w % 2, region.h - region.h % 2)


def cocoa_to_global(x: float, y: float, primary_height: float) -> tuple[float, float]:
    """AppKit screen coordinates have a bottom-left origin on the primary display."""
    return x, primary_height - y


def pill_origin(region: Rect, screen: Rect, size: tuple[int, int], gap: int) -> tuple[int, int, bool]:
    """Place the recording controls outside the region so they stay out of the video.

    Tries below, then above, right-aligned with the region. Returns (x, y, inside);
    inside is True when neither fits and the controls overlap the region.
    """
    w, h = size
    x = round(_clamp(region.right - w, screen.x, screen.right - w))
    below = region.bottom + gap
    if below + h <= screen.bottom:
        return x, below, False
    above = region.y - gap - h
    if above >= screen.y:
        return x, above, False
    return x, region.bottom - gap - h, True


def timestamped(prefix: str, suffix: str, now: datetime) -> str:
    return f"{prefix}-{now:%Y%m%d-%H%M%S}{suffix}"


def resolve_save_path(text: str, home: Path) -> Path:
    """Expand `~`, and default to PNG when the name has no image extension."""
    raw = text.strip()
    path = home / raw[2:] if raw.startswith("~/") else Path(raw)
    if path.suffix.lower() not in IMAGE_SUFFIXES:
        path = path.with_name(path.name + ".png")
    return path
