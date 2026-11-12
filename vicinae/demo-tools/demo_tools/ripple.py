"""Click-through overlay drawn over the recorded display: a border just outside the
region (so it isn't recorded) and a ripple on every mouse-down (so it is)."""

import time

from PySide6.QtCore import QPointF, QRect, Qt, QTimer
from PySide6.QtGui import QColor, QPainter, QPen, QScreen
from PySide6.QtWidgets import QWidget

from . import cocoa
from .core import Rect

RIPPLE_SECONDS = 0.45
START_RADIUS = 6
END_RADIUS = 34
LEFT = QColor(255, 184, 0)
RIGHT = QColor(255, 64, 160)
BORDER = QColor(255, 59, 48, 220)
BORDER_WIDTH = 2
FRAME_MS = 16


class RecordingOverlay(QWidget):
    def __init__(self, screen: QScreen, region: Rect, ripples: bool):
        super().__init__(
            None,
            Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowTransparentForInput,
        )
        self.setAttribute(Qt.WA_TranslucentBackground)
        self.setAttribute(Qt.WA_ShowWithoutActivating)
        origin = screen.geometry().topLeft()
        self._origin = QPointF(origin)
        self._region = QRect(region.x - origin.x(), region.y - origin.y(), region.w, region.h)
        self._ripples: list[tuple[QPointF, float, bool]] = []
        self._timer = QTimer(self, interval=FRAME_MS)
        self._timer.timeout.connect(self._tick)
        self._monitor = cocoa.on_global_mouse_down(self._click) if ripples else None
        self.setGeometry(screen.geometry())

    def present(self) -> None:
        self.show()
        cocoa.float_above_everything(self, click_through=True)

    def _click(self, x: float, y: float, right: bool) -> None:
        self._ripples.append((QPointF(x, y) - self._origin, time.monotonic(), right))
        if not self._timer.isActive():
            self._timer.start()
        self.update()

    def _tick(self) -> None:
        now = time.monotonic()
        self._ripples = [r for r in self._ripples if now - r[1] < RIPPLE_SECONDS]
        if not self._ripples:
            self._timer.stop()
        self.update()

    def paintEvent(self, _event) -> None:
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.setPen(QPen(BORDER, BORDER_WIDTH))
        p.setBrush(Qt.NoBrush)
        half = BORDER_WIDTH / 2
        p.drawRect(self._region.toRectF().adjusted(-half - 1, -half - 1, half + 1, half + 1))
        now = time.monotonic()
        for centre, started, right in self._ripples:
            t = min((now - started) / RIPPLE_SECONDS, 1.0)
            eased = 1 - (1 - t) ** 3
            color = QColor(RIGHT if right else LEFT)
            color.setAlphaF(0.95 * (1 - t))
            p.setPen(QPen(color, 3))
            p.setBrush(Qt.NoBrush)
            radius = START_RADIUS + (END_RADIUS - START_RADIUS) * eased
            p.drawEllipse(centre, radius, radius)
            color.setAlphaF(0.5 * (1 - t))
            p.setPen(Qt.NoPen)
            p.setBrush(color)
            p.drawEllipse(centre, START_RADIUS * (1 - t), START_RADIUS * (1 - t))
