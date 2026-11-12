"""Region screen recording with click ripples, saved to ~/Documents/Videos.

Runs as one long-lived process. SIGTERM (sent by running the Vicinae command
again) or the pill's stop button ends the recording.
"""

import argparse
import os
import signal
import socket
import sys
from datetime import datetime
from pathlib import Path

from PySide6.QtCore import QProcess, QSocketNotifier, Qt, QTimer
from PySide6.QtGui import QColor, QPainter
from PySide6.QtWidgets import QApplication, QHBoxLayout, QLabel, QPushButton, QWidget

from . import cocoa
from .core import Rect, even_size, pill_origin, timestamped
from .region_select import cancel_selection, screen_rect, select_region
from .ripple import RecordingOverlay

VIDEOS_DIR = Path.home() / "Documents" / "Videos"
PID_FILE = Path.home() / ".local" / "state" / "demo-tools" / "record.pid"
PILL_SIZE = (150, 34)
PILL_GAP = 10
# Let the window server remove the selector before the first frame is captured.
SELECTOR_CLEAR_MS = 150


class Pill(QWidget):
    def __init__(self, on_stop):
        super().__init__(None, Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint)
        self.setAttribute(Qt.WA_TranslucentBackground)
        self.setAttribute(Qt.WA_ShowWithoutActivating)
        self.setFixedSize(*PILL_SIZE)
        self._seconds = 0
        self._label = QLabel("● REC 0:00")
        self._label.setStyleSheet("color: white; font: 13px 'Menlo';")
        stop = QPushButton("■ Stop")
        stop.setCursor(Qt.PointingHandCursor)
        stop.setStyleSheet(
            "QPushButton { color: white; background: #FF3B30; border: none; border-radius: 9px;"
            " padding: 3px 9px; font: bold 12px; } QPushButton:hover { background: #FF6259; }"
        )
        stop.clicked.connect(on_stop)
        layout = QHBoxLayout(self)
        layout.setContentsMargins(12, 4, 6, 4)
        layout.addWidget(self._label)
        layout.addStretch(1)
        layout.addWidget(stop)
        self._clock = QTimer(self, interval=1000)
        self._clock.timeout.connect(self._tick)

    def start(self) -> None:
        self._clock.start()

    def _tick(self) -> None:
        self._seconds += 1
        self._label.setText(f"● REC {self._seconds // 60}:{self._seconds % 60:02d}")

    def paintEvent(self, _event) -> None:
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(20, 20, 20, 225))
        p.drawRoundedRect(self.rect(), self.height() / 2, self.height() / 2)


class Recorder:
    def __init__(self, app: QApplication, ripples: bool):
        self._app = app
        self._ripples = ripples
        self._process: QProcess | None = None
        self._output: Path | None = None
        self._stopping = False
        self._overlay: RecordingOverlay | None = None
        self._pill: Pill | None = None

    def run(self) -> int:
        selection = select_region()
        if selection is None or self._stopping:
            return 0
        region = even_size(selection.rect)
        if region.empty:
            return 0
        self._overlay = RecordingOverlay(selection.screen, region, self._ripples)
        self._overlay.present()
        self._pill = Pill(self.stop)
        x, y, inside = pill_origin(region, screen_rect(selection.screen), PILL_SIZE, PILL_GAP)
        self._pill.move(x, y)
        self._pill.show()
        cocoa.float_above_everything(self._pill)
        if inside:
            cocoa.exclude_from_capture(self._pill)
        QTimer.singleShot(SELECTOR_CLEAR_MS, lambda: self._start(region))
        return self._app.exec()

    def _start(self, region: Rect) -> None:
        if self._stopping:
            self._app.quit()
            return
        VIDEOS_DIR.mkdir(parents=True, exist_ok=True)
        self._output = VIDEOS_DIR / timestamped("demo", ".mov", datetime.now())
        self._process = QProcess()
        self._process.setProcessChannelMode(QProcess.ForwardedChannels)
        self._process.finished.connect(self._finished)
        self._process.start("screencapture", ["-x", "-v", "-R", region.as_arg(), str(self._output)])
        if not self._process.waitForStarted(3000):
            cocoa.notify("Recording failed", "screencapture didn't start")
            self._app.quit()
            return
        self._pill.start()

    def stop(self) -> None:
        """Safe to call at any stage, and more than once."""
        if self._stopping:
            return
        self._stopping = True
        cancel_selection()
        # Before recording starts, run() and _start() see _stopping and exit on their own.
        if self._process is not None and self._process.state() != QProcess.NotRunning:
            # screencapture finalises the file on SIGINT; SIGTERM isn't guaranteed to.
            os.kill(self._process.processId(), signal.SIGINT)

    def _finished(self, code: int, _status) -> None:
        for window in (self._overlay, self._pill):
            if window is not None:
                window.close()
        if self._output is not None and self._output.exists() and self._output.stat().st_size > 0:
            cocoa.notify("Recording saved", str(self._output).replace(str(Path.home()), "~"))
            QProcess.startDetached("open", ["-R", str(self._output)])
        else:
            cocoa.notify("Recording failed", f"screencapture exited with {code}; check Screen Recording permission")
        self._app.quit()


def _route_sigterm(on_signal) -> QSocketNotifier:
    """Qt's event loop doesn't return to Python on a signal by itself; a wakeup fd makes it."""
    read, write = socket.socketpair()
    write.setblocking(False)
    signal.set_wakeup_fd(write.fileno())
    signal.signal(signal.SIGTERM, lambda *_: on_signal())
    signal.signal(signal.SIGINT, lambda *_: on_signal())
    notifier = QSocketNotifier(read.fileno(), QSocketNotifier.Read)
    notifier.activated.connect(lambda: read.recv(64))
    notifier._sockets = (read, write)
    return notifier


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--no-ripples", action="store_true")
    args = parser.parse_args()

    PID_FILE.parent.mkdir(parents=True, exist_ok=True)
    PID_FILE.write_text(str(os.getpid()))
    try:
        app = QApplication(sys.argv)
        app.setApplicationName("Record Region")
        app.setQuitOnLastWindowClosed(False)
        cocoa.use_accessory_policy()
        recorder = Recorder(app, ripples=not args.no_ripples)
        _notifier = _route_sigterm(recorder.stop)
        return recorder.run()
    finally:
        if PID_FILE.exists() and PID_FILE.read_text() == str(os.getpid()):
            PID_FILE.unlink()


if __name__ == "__main__":
    sys.exit(main())
