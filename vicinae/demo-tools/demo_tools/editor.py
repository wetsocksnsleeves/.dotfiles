"""Annotation editor: pen, rectangle, ellipse, arrow and line over a cropped snap,
then copy to the clipboard or save to a path prefilled from the last save."""

import math
from datetime import datetime
from pathlib import Path

from PySide6.QtCore import QBuffer, QLineF, QPointF, QRectF, QSize, Qt
from PySide6.QtGui import (
    QAction,
    QActionGroup,
    QBrush,
    QColor,
    QIcon,
    QImage,
    QKeySequence,
    QPainter,
    QPainterPath,
    QPen,
    QPixmap,
    QPolygonF,
    QScreen,
    QUndoCommand,
    QUndoStack,
)
from PySide6.QtWidgets import (
    QFileDialog,
    QGraphicsEllipseItem,
    QGraphicsItem,
    QGraphicsLineItem,
    QGraphicsPathItem,
    QGraphicsPixmapItem,
    QGraphicsRectItem,
    QGraphicsScene,
    QGraphicsView,
    QHBoxLayout,
    QLineEdit,
    QMainWindow,
    QMessageBox,
    QPushButton,
    QToolBar,
    QVBoxLayout,
    QWidget,
)

from . import cocoa, state
from .core import resolve_save_path, timestamped

TOOLS = [
    ("select", "Select", "V"),
    ("pen", "Pen", "P"),
    ("rect", "Rectangle", "R"),
    ("ellipse", "Ellipse", "O"),
    ("arrow", "Arrow", "A"),
    ("line", "Line", "L"),
]
COLORS = ["#FF3B30", "#FFCC00", "#34C759", "#0A84FF", "#FFFFFF"]
WIDTHS = [("Thin", 3), ("Medium", 6), ("Thick", 10)]
MIN_SHAPE = 3
WINDOW_SIZE = (800, 600)
SNAP_ANGLE = math.pi / 4


def _arrow_path(start: QPointF, end: QPointF, width: float) -> QPainterPath:
    """Shaft ends at the head's base so a thick line doesn't poke past the tip."""
    path = QPainterPath()
    line = QLineF(start, end)
    if line.length() < 1:
        return path
    head = max(12.0, width * 3.5)
    angle = math.atan2(end.y() - start.y(), end.x() - start.x())
    back = QPointF(math.cos(angle), math.sin(angle))
    side = QPointF(-back.y(), back.x())
    base = end - back * min(head, line.length())
    path.moveTo(start)
    path.lineTo(base)
    path.addPolygon(QPolygonF([end, base + side * head * 0.55, base - side * head * 0.55, end]))
    return path


def _constrain(start: QPointF, end: QPointF, tool: str) -> QPointF:
    """Shift: squares and circles for boxes, 45° steps for lines."""
    d = end - start
    if tool in ("rect", "ellipse"):
        size = max(abs(d.x()), abs(d.y()))
        return start + QPointF(math.copysign(size, d.x()), math.copysign(size, d.y()))
    length = math.hypot(d.x(), d.y())
    angle = round(math.atan2(d.y(), d.x()) / SNAP_ANGLE) * SNAP_ANGLE
    return start + QPointF(math.cos(angle) * length, math.sin(angle) * length)


class _Add(QUndoCommand):
    def __init__(self, scene: QGraphicsScene, item: QGraphicsItem):
        super().__init__("Add")
        self._scene, self._item = scene, item

    def redo(self) -> None:
        if self._item.scene() is None:
            self._scene.addItem(self._item)

    def undo(self) -> None:
        self._scene.removeItem(self._item)


class _Delete(QUndoCommand):
    def __init__(self, scene: QGraphicsScene, items: list[QGraphicsItem]):
        super().__init__("Delete")
        self._scene, self._items = scene, items

    def redo(self) -> None:
        for item in self._items:
            self._scene.removeItem(item)

    def undo(self) -> None:
        for item in self._items:
            self._scene.addItem(item)


class _Move(QUndoCommand):
    def __init__(self, moves: list[tuple[QGraphicsItem, QPointF, QPointF]]):
        super().__init__("Move")
        self._moves = moves

    def redo(self) -> None:
        for item, _before, after in self._moves:
            item.setPos(after)

    def undo(self) -> None:
        for item, before, _after in self._moves:
            item.setPos(before)


class Canvas(QGraphicsView):
    def __init__(self, pixmap: QPixmap, undo: QUndoStack):
        super().__init__()
        self._undo = undo
        self._bounds = QRectF(QPointF(0, 0), pixmap.deviceIndependentSize())
        self.setScene(QGraphicsScene(self._bounds, self))
        background = QGraphicsPixmapItem(pixmap)
        background.setTransformationMode(Qt.SmoothTransformation)
        background.setZValue(-1)
        self.scene().addItem(background)
        self.setRenderHints(QPainter.Antialiasing | QPainter.SmoothPixmapTransform)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        self.setVerticalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        self.setAlignment(Qt.AlignCenter)
        self.setBackgroundBrush(QColor("#1e1e1e"))
        self.tool = "pen"
        self.color = QColor(COLORS[0])
        self.width = WIDTHS[1][1]
        self._start: QPointF | None = None
        self._item: QGraphicsItem | None = None
        self._pen_path: QPainterPath | None = None
        self._before_move: dict[QGraphicsItem, QPointF] = {}

    def set_tool(self, tool: str) -> None:
        self.tool = tool
        self.setDragMode(QGraphicsView.RubberBandDrag if tool == "select" else QGraphicsView.NoDrag)
        self.viewport().setCursor(Qt.ArrowCursor if tool == "select" else Qt.CrossCursor)
        if tool != "select":
            self.scene().clearSelection()

    def resizeEvent(self, event) -> None:
        super().resizeEvent(event)
        self.resetTransform()
        view = self.viewport().size()
        if self._bounds.width() > view.width() or self._bounds.height() > view.height():
            self.fitInView(self._bounds, Qt.KeepAspectRatio)

    def _pen(self) -> QPen:
        return QPen(self.color, self.width, Qt.SolidLine, Qt.RoundCap, Qt.RoundJoin)

    def _scene_point(self, event) -> QPointF:
        p = self.mapToScene(event.position().toPoint())
        return QPointF(min(max(p.x(), 0), self._bounds.width()), min(max(p.y(), 0), self._bounds.height()))

    def mousePressEvent(self, event) -> None:
        if self.tool == "select" or event.button() != Qt.LeftButton:
            super().mousePressEvent(event)
            self._before_move = {i: i.pos() for i in self.scene().selectedItems()}
            return
        self._start = self._scene_point(event)
        pen = self._pen()
        if self.tool == "pen":
            self._pen_path = QPainterPath(self._start)
            self._item = QGraphicsPathItem(self._pen_path)
        elif self.tool == "rect":
            self._item = QGraphicsRectItem()
        elif self.tool == "ellipse":
            self._item = QGraphicsEllipseItem()
        elif self.tool == "line":
            self._item = QGraphicsLineItem(QLineF(self._start, self._start))
        elif self.tool == "arrow":
            self._item = QGraphicsPathItem()
            self._item.setBrush(QBrush(self.color))
        self._item.setPen(pen)
        self._item.setFlags(QGraphicsItem.ItemIsSelectable | QGraphicsItem.ItemIsMovable)
        self.scene().addItem(self._item)

    def mouseMoveEvent(self, event) -> None:
        if self._item is None:
            super().mouseMoveEvent(event)
            return
        end = self._scene_point(event)
        if event.modifiers() & Qt.ShiftModifier and self.tool != "pen":
            end = _constrain(self._start, end, self.tool)
        if self.tool == "pen":
            self._pen_path.lineTo(end)
            self._item.setPath(self._pen_path)
        elif self.tool in ("rect", "ellipse"):
            self._item.setRect(QRectF(self._start, end).normalized())
        elif self.tool == "line":
            self._item.setLine(QLineF(self._start, end))
        elif self.tool == "arrow":
            self._item.setPath(_arrow_path(self._start, end, self.width))

    def mouseReleaseEvent(self, event) -> None:
        if self._item is None:
            super().mouseReleaseEvent(event)
            moves = [(i, before, i.pos()) for i, before in self._before_move.items() if i.pos() != before]
            if moves:
                self._undo.push(_Move(moves))
            self._before_move = {}
            return
        item, self._item = self._item, None
        size = item.boundingRect()
        if max(size.width(), size.height()) - self.width < MIN_SHAPE:
            self.scene().removeItem(item)
            return
        self._undo.push(_Add(self.scene(), item))

    def delete_selected(self) -> None:
        items = self.scene().selectedItems()
        if items:
            self._undo.push(_Delete(self.scene(), items))

    def render_png(self, scale: float) -> bytes:
        image = self.render_image(scale)
        buffer = QBuffer()
        buffer.open(QBuffer.WriteOnly)
        image.save(buffer, "PNG")
        return bytes(buffer.data())

    def render_image(self, scale: float) -> QImage:
        """Render at the capture's native pixel size, not the on-screen zoom."""
        self.scene().clearSelection()
        size = QSize(round(self._bounds.width() * scale), round(self._bounds.height() * scale))
        image = QImage(size, QImage.Format_ARGB32_Premultiplied)
        image.fill(Qt.transparent)
        painter = QPainter(image)
        painter.setRenderHints(QPainter.Antialiasing | QPainter.SmoothPixmapTransform)
        self.scene().render(painter, QRectF(image.rect()), self._bounds)
        painter.end()
        return image


def _swatch(color: str) -> QIcon:
    pixmap = QPixmap(36, 36)
    pixmap.setDevicePixelRatio(2)
    pixmap.fill(Qt.transparent)
    p = QPainter(pixmap)
    p.setRenderHint(QPainter.Antialiasing)
    p.setBrush(QColor(color))
    p.setPen(QPen(QColor(0, 0, 0, 90), 1))
    p.drawEllipse(QRectF(2, 2, 14, 14))
    p.end()
    return QIcon(pixmap)


def _stroke(width: int) -> QIcon:
    pixmap = QPixmap(48, 36)
    pixmap.setDevicePixelRatio(2)
    pixmap.fill(Qt.transparent)
    p = QPainter(pixmap)
    p.setRenderHint(QPainter.Antialiasing)
    p.setPen(QPen(QColor("#888"), min(width, 8), Qt.SolidLine, Qt.RoundCap))
    p.drawLine(QPointF(5, 9), QPointF(19, 9))
    p.end()
    return QIcon(pixmap)


class Editor(QMainWindow):
    def __init__(self, pixmap: QPixmap, scale: float):
        super().__init__()
        self.setWindowTitle("Annotate")
        self._scale = scale
        self._undo = QUndoStack(self)
        self.canvas = Canvas(pixmap, self._undo)
        self._build_toolbar()
        self._build_footer()
        self._select_tool("pen")
        # The path field must not start focused: it would take ⌘C and the one-key tool shortcuts.
        self._path.setFocusPolicy(Qt.ClickFocus)
        self.canvas.setFocus()

    def _action(self, text: str, shortcut, slot, checkable: bool = False, icon: QIcon | None = None) -> QAction:
        action = QAction(icon, text, self) if icon else QAction(text, self)
        action.setShortcut(QKeySequence(shortcut))
        action.setToolTip(f"{text} ({QKeySequence(shortcut).toString(QKeySequence.NativeText)})")
        action.setCheckable(checkable)
        action.triggered.connect(slot)
        return action

    def _build_toolbar(self) -> None:
        bar = QToolBar(movable=False)
        bar.setIconSize(QSize(18, 18))
        self.addToolBar(bar)

        self._tool_actions = {}
        tools = QActionGroup(self)
        for key, label, shortcut in TOOLS:
            action = self._action(label, shortcut, lambda _=False, k=key: self._select_tool(k), checkable=True)
            tools.addAction(action)
            bar.addAction(action)
            self._tool_actions[key] = action
        bar.addSeparator()

        colors = QActionGroup(self)
        for n, color in enumerate(COLORS, start=1):
            action = self._action(color, str(n), lambda _=False, c=color: self._set_color(c), True, _swatch(color))
            action.setChecked(n == 1)
            colors.addAction(action)
            bar.addAction(action)
        bar.addSeparator()

        widths = QActionGroup(self)
        for n, (label, width) in enumerate(WIDTHS):
            shortcut = ["[", "\\", "]"][n]
            action = self._action(label, shortcut, lambda _=False, w=width: self._set_width(w), True, _stroke(width))
            action.setChecked(width == self.canvas.width)
            widths.addAction(action)
            bar.addAction(action)
        bar.addSeparator()

        undo = self._undo.createUndoAction(self, "Undo")
        undo.setShortcut(QKeySequence.Undo)
        redo = self._undo.createRedoAction(self, "Redo")
        redo.setShortcut(QKeySequence.Redo)
        bar.addActions([undo, redo])
        self.addAction(self._action("Delete", QKeySequence.Delete, self.canvas.delete_selected))
        self.addAction(self._action("Delete", Qt.Key_Backspace, self.canvas.delete_selected))
        self.addAction(self._action("Close", Qt.Key_Escape, self.close))

    def _build_footer(self) -> None:
        name = timestamped("snap", ".png", datetime.now())
        self._path = QLineEdit(str(state.last_save_dir() / name))
        self._path.returnPressed.connect(self._save)
        browse = QPushButton("Browse…")
        browse.clicked.connect(self._browse)
        copy = QPushButton("Copy")
        copy.setToolTip("Copy to clipboard (⌘C)")
        copy.clicked.connect(self._copy)
        save = QPushButton("Save")
        save.setToolTip("Save to path (⌘S)")
        save.setDefault(True)
        save.clicked.connect(self._save)
        self.addAction(self._action("Copy", QKeySequence.Copy, self._copy))
        self.addAction(self._action("Save", QKeySequence.Save, self._save))

        footer = QHBoxLayout()
        footer.setContentsMargins(8, 6, 8, 8)
        for widget in (self._path, browse, copy, save):
            footer.addWidget(widget)
        footer.setStretch(0, 1)

        body = QVBoxLayout()
        body.setContentsMargins(0, 0, 0, 0)
        body.setSpacing(0)
        body.addWidget(self.canvas, 1)
        body.addLayout(footer)
        root = QWidget()
        root.setLayout(body)
        self.setCentralWidget(root)

    def present(self, screen: QScreen) -> None:
        """Show as a floating 800×600 window centred on the display the region came from."""
        self.resize(*WINDOW_SIZE)
        self.move(screen.availableGeometry().center() - self.rect().center())
        self.show()
        # Set straight after show(): the native window exists by then, and AeroSpace
        # reads the window's attributes when it first detects it.
        cocoa.disable_fullscreen(self)
        # The title bar only counts towards frameGeometry() once shown; centre the full frame.
        frame = self.frameGeometry()
        frame.moveCenter(screen.availableGeometry().center())
        self.move(frame.topLeft())
        self.raise_()
        cocoa.activate()

    def _select_tool(self, tool: str) -> None:
        self._tool_actions[tool].setChecked(True)
        self.canvas.set_tool(tool)

    def _set_color(self, color: str) -> None:
        self.canvas.color = QColor(color)

    def _set_width(self, width: int) -> None:
        self.canvas.width = width

    def _browse(self) -> None:
        current = Path(self._path.text()).expanduser()
        chosen, _ = QFileDialog.getSaveFileName(self, "Save snap", str(current), "Images (*.png *.jpg *.jpeg)")
        if chosen:
            self._path.setText(chosen)

    def _copy(self) -> None:
        cocoa.copy_png(self.canvas.render_png(self._scale))
        self.close()

    def _save(self) -> None:
        path = resolve_save_path(self._path.text(), Path.home())
        try:
            path.parent.mkdir(parents=True, exist_ok=True)
        except OSError as error:
            QMessageBox.warning(self, "Save failed", str(error))
            return
        if not self.canvas.render_image(self._scale).save(str(path)):
            QMessageBox.warning(self, "Save failed", f"Couldn't write {path}")
            return
        state.remember_save_dir(path.parent)
        self.close()
