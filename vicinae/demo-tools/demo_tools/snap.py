"""Freeze-frame region snap: capture every display, select a region on the frozen
image, then annotate it and copy or save."""

import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from . import capture

AEROSPACE = shutil.which("aerospace") or "/opt/homebrew/bin/aerospace"


def _editor_screen(screens, fallback):
    """AeroSpace moves every new window to its focused monitor, wherever the window opened.
    Centre the editor there so it isn't moved off-centre; fall back when AeroSpace isn't running."""
    try:
        name = subprocess.run(
            [AEROSPACE, "list-monitors", "--focused", "--format", "%{monitor-name}"],
            capture_output=True, text=True, timeout=1,
        ).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return fallback
    return next((s for s in screens if s.name() == name), fallback)


def main() -> int:
    with tempfile.TemporaryDirectory(prefix="demo-snap-") as tmp:
        # Capture before importing Qt so the frozen frame is the moment of the trigger.
        frozen = capture.freeze(Path(tmp))

        from PySide6.QtGui import QPixmap
        from PySide6.QtWidgets import QApplication

        from . import cocoa
        from .core import to_pixels
        from .editor import Editor
        from .region_select import screen_rect, select_region

        app = QApplication(sys.argv)
        app.setApplicationName("Annotate")
        # The selector closes every window before the editor opens; that must not quit the app.
        app.setQuitOnLastWindowClosed(False)
        cocoa.use_accessory_policy()

        by_bounds = {f.bounds: QPixmap(str(f.path)) for f in frozen}
        backdrops = {}
        for screen in app.screens():
            pixmap = by_bounds.get(screen_rect(screen))
            if pixmap is not None:
                pixmap.setDevicePixelRatio(pixmap.width() / screen.geometry().width())
                backdrops[screen] = pixmap

        selection = select_region(backdrops)
        if selection is None or selection.rect.empty or selection.screen not in backdrops:
            return 0

        full = backdrops[selection.screen]
        scale = full.devicePixelRatio()
        r = to_pixels(selection.rect, screen_rect(selection.screen), scale)
        crop = full.copy(r.x, r.y, r.w, r.h)
        crop.setDevicePixelRatio(scale)

        cocoa.use_regular_policy()
        app.setQuitOnLastWindowClosed(True)
        editor = Editor(crop, scale)
        editor.present(_editor_screen(app.screens(), selection.screen))
        return app.exec()


if __name__ == "__main__":
    sys.exit(main())
