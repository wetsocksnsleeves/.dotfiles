"""AppKit glue for what Qt doesn't expose: window level and Spaces, click-through,
capture exclusion, a durable clipboard write, and a global mouse monitor."""

import subprocess
from collections.abc import Callable

import AppKit
import objc

from .core import cocoa_to_global

_SPACES = (
    AppKit.NSWindowCollectionBehaviorCanJoinAllSpaces
    | AppKit.NSWindowCollectionBehaviorFullScreenAuxiliary
    | AppKit.NSWindowCollectionBehaviorStationary
    | AppKit.NSWindowCollectionBehaviorIgnoresCycle
)


def ns_window(widget) -> AppKit.NSWindow:
    view = objc.objc_object(c_void_p=int(widget.winId()))
    return view.window()


def float_above_everything(widget, click_through: bool = False) -> None:
    """Above the menu bar, Dock and full-screen apps, on every Space."""
    window = ns_window(widget)
    window.setLevel_(AppKit.NSScreenSaverWindowLevel)
    window.setCollectionBehavior_(_SPACES)
    window.setHasShadow_(False)
    window.setIgnoresMouseEvents_(click_through)


def disable_fullscreen(widget) -> None:
    """No full-screen button. Tiling managers such as AeroSpace treat such windows as dialogs and float them."""
    ns_window(widget).setCollectionBehavior_(AppKit.NSWindowCollectionBehaviorFullScreenNone)


def exclude_from_capture(widget) -> None:
    ns_window(widget).setSharingType_(AppKit.NSWindowSharingNone)


def use_accessory_policy() -> None:
    """No Dock icon or menu bar while overlays are up."""
    AppKit.NSApp.setActivationPolicy_(AppKit.NSApplicationActivationPolicyAccessory)


def use_regular_policy() -> None:
    """A Dock icon and Cmd-Tab entry, so the editor window can't get lost."""
    AppKit.NSApp.setActivationPolicy_(AppKit.NSApplicationActivationPolicyRegular)


def activate() -> None:
    AppKit.NSRunningApplication.currentApplication().activateWithOptions_(
        AppKit.NSApplicationActivateAllWindows
    )


def copy_png(png: bytes) -> None:
    """Write the bytes themselves rather than a lazy promise, so the image survives this process exiting.
    TIFF is added for apps that only read the older pasteboard type."""
    data = AppKit.NSData.dataWithBytes_length_(png, len(png))
    tiff = AppKit.NSBitmapImageRep.imageRepWithData_(data).TIFFRepresentation()
    board = AppKit.NSPasteboard.generalPasteboard()
    board.clearContents()
    board.declareTypes_owner_([AppKit.NSPasteboardTypePNG, AppKit.NSPasteboardTypeTIFF], None)
    board.setData_forType_(data, AppKit.NSPasteboardTypePNG)
    board.setData_forType_(tiff, AppKit.NSPasteboardTypeTIFF)


def on_global_mouse_down(callback: Callable[[float, float, bool], None]):
    """Call callback(x, y, is_right) in global top-left points for clicks delivered to other apps.

    Mouse events don't need Accessibility permission (only key events do).
    Keep the returned monitor referenced for as long as it should run.
    """
    primary_height = AppKit.NSScreen.screens()[0].frame().size.height
    mask = AppKit.NSEventMaskLeftMouseDown | AppKit.NSEventMaskRightMouseDown

    def handler(event):
        x, y = cocoa_to_global(*event.locationInWindow(), primary_height)
        callback(x, y, event.type() == AppKit.NSEventTypeRightMouseDown)

    return AppKit.NSEvent.addGlobalMonitorForEventsMatchingMask_handler_(mask, handler)


def notify(title: str, message: str) -> None:
    script = f"display notification {_quote(message)} with title {_quote(title)}"
    subprocess.run(["osascript", "-e", script], check=False)


def _quote(text: str) -> str:
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'
