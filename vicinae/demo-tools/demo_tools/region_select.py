"""Full-screen region selector, one overlay per display.

With backdrops it shows the frozen screenshots (snap); without, it dims the live
desktop (record). Drag to select, click to take the whole display, Esc or
right-click to cancel. A selection never spans two displays.
"""

from dataclasses import dataclass

from PySide6.QtCore import QEventLoop, QPoint, QRect, Qt
from PySide6.QtGui import QColor, QCursor, QFont, QGuiApplication, QPainter, QPen, QPixmap, QRegion, QScreen
from PySide6.QtWidgets import QWidget

from . import cocoa
from .core import Rect, is_click, selection_rect

DIM = QColor(0, 0, 0, 110)
BORDER = QColor(255, 255, 255, 230)


@dataclass(frozen=True)
class Selection:
    rect: Rect
    screen: QScreen


def screen_rect(screen: QScreen) -> Rect:
    g = screen.geometry()
    return Rect(g.x(), g.y(), g.width(), g.height())


class _Overlay(QWidget):
    def __init__(self, screen: QScreen, backdrop: QPixmap | None, picker: "_Picker"):
        super().__init__(None, Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint)
        self._bounds = screen_rect(screen)
        self._screen = screen
        self._backdrop = backdrop
        self._picker = picker
        self._start: tuple[float, float] | None = None
        self._current: Rect | None = None
        if backdrop is None:
            self.setAttribute(Qt.WA_TranslucentBackground)
        self.setCursor(Qt.CrossCursor)
        self.setMouseTracking(True)
        self.setGeometry(screen.geometry())

    def present(self) -> None:
        self.show()
        cocoa.float_above_everything(self)

    def _local(self, r: Rect) -> QRect:
        return QRect(r.x - self._bounds.x, r.y - self._bounds.y, r.w, r.h)

    def paintEvent(self, _event) -> None:
        p = QPainter(self)
        if self._backdrop is not None:
            p.drawPixmap(0, 0, self._backdrop)
        hole = QRegion(self._local(self._current)) if self._current and not self._current.empty else QRegion()
        p.setClipRegion(QRegion(self.rect()).subtracted(hole))
        p.fillRect(self.rect(), DIM)
        p.setClipping(False)
        if hole.isEmpty():
            return
        local = self._local(self._current)
        p.setPen(QPen(BORDER, 1))
        p.drawRect(local.adjusted(0, 0, -1, -1))
        scale = self._screen.devicePixelRatio()
        label = f"{round(self._current.w * scale)} × {round(self._current.h * scale)}"
        p.setFont(QFont("Menlo", 11))
        box = p.fontMetrics().boundingRect(label).adjusted(-6, -3, 6, 3)
        box.moveTopLeft(local.bottomLeft() + QPoint(0, 6))
        if box.bottom() > self.height():
            box.moveBottomLeft(local.topLeft() - QPoint(0, 6))
        p.fillRect(box, QColor(0, 0, 0, 180))
        p.setPen(Qt.white)
        p.drawText(box, Qt.AlignCenter, label)

    def mousePressEvent(self, event) -> None:
        if event.button() == Qt.RightButton:
            self._picker.finish(None)
        elif event.button() == Qt.LeftButton:
            pos = event.globalPosition()
            self._start = (pos.x(), pos.y())

    def mouseMoveEvent(self, event) -> None:
        if self._start is None:
            return
        pos = event.globalPosition()
        self._current = selection_rect(self._start, (pos.x(), pos.y()), self._bounds)
        self.update()

    def mouseReleaseEvent(self, event) -> None:
        if self._start is None or event.button() != Qt.LeftButton:
            return
        pos = event.globalPosition()
        end = (pos.x(), pos.y())
        rect = self._bounds if is_click(self._start, end) else selection_rect(self._start, end, self._bounds)
        self._picker.finish(Selection(rect, self._screen))

    def keyPressEvent(self, event) -> None:
        if event.key() == Qt.Key_Escape:
            self._picker.finish(None)


class _Picker:
    def __init__(self, backdrops: dict[QScreen, QPixmap] | None):
        self.result: Selection | None = None
        self._loop = QEventLoop()
        self._overlays = [
            _Overlay(s, backdrops.get(s) if backdrops else None, self) for s in QGuiApplication.screens()
        ]

    def run(self) -> Selection | None:
        for overlay in self._overlays:
            overlay.present()
        under_cursor = QGuiApplication.screenAt(QCursor.pos())
        focus = next((o for o in self._overlays if o._screen is under_cursor), self._overlays[0])
        cocoa.activate()
        focus.raise_()
        focus.activateWindow()
        self._loop.exec()
        return self.result

    def finish(self, result: Selection | None) -> None:
        self.result = result
        for overlay in self._overlays:
            overlay.close()
        self._loop.quit()


_active: _Picker | None = None


def select_region(backdrops: dict[QScreen, QPixmap] | None = None) -> Selection | None:
    """Block (in a nested event loop) until the user picks a region or cancels."""
    global _active
    _active = _Picker(backdrops)
    try:
        return _active.run()
    finally:
        _active = None


def cancel_selection() -> None:
    if _active is not None:
        _active.finish(None)
