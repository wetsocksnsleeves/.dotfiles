"""Freeze the desktop: one native-resolution PNG per display.

Deliberately free of Qt so it can run before PySide6 is imported; the frozen
image then shows the screen at the moment of the trigger.
"""

import subprocess
from dataclasses import dataclass
from pathlib import Path

import Quartz

from .core import Rect

MAX_DISPLAYS = 16


@dataclass(frozen=True)
class Frozen:
    bounds: Rect
    path: Path


def displays() -> list[Rect]:
    err, ids, count = Quartz.CGGetActiveDisplayList(MAX_DISPLAYS, None, None)
    if err:
        raise RuntimeError(f"CGGetActiveDisplayList failed with {err}")
    rects = []
    for display in ids[:count]:
        b = Quartz.CGDisplayBounds(display)
        rects.append(Rect(int(b.origin.x), int(b.origin.y), int(b.size.width), int(b.size.height)))
    return rects


def freeze(directory: Path) -> list[Frozen]:
    """Capture every display in parallel. `-R` per display avoids guessing screencapture's display order."""
    shots = [Frozen(bounds, directory / f"display-{n}.png") for n, bounds in enumerate(displays())]
    procs = [subprocess.Popen(["screencapture", "-x", "-R", s.bounds.as_arg(), str(s.path)]) for s in shots]
    failed = [s for s, p in zip(shots, procs) if p.wait() != 0 or not s.path.exists()]
    if failed:
        raise RuntimeError(f"screencapture failed for {[s.bounds for s in failed]}")
    return shots
