#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title Flashlight
# @raycast.mode silent
# @raycast.packageName Utilities
# @raycast.icon 🔦
# @raycast.description Fill the focused monitor with light. Move the mouse for sliders, Esc to close

read -r -d '' app <<'PY'
import colorsys

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import Gdk, GLib, Gtk

# Warm yellow for the Warmth slider. Pure (1, 1, 0) looks greenish on most panels.
YELLOW = (1.0, 0.80, 0.30)
HIDE_AFTER_SECONDS = 3

DEFAULTS = {"brightness": 100, "warmth": 0, "hue": 0, "saturation": 0}
PRESETS = {
    "White": {"brightness": 100, "warmth": 0, "saturation": 0},
    "Warm": {"brightness": 100, "warmth": 40, "saturation": 0},
    "Yellow": {"brightness": 100, "warmth": 100, "saturation": 0},
    "Red": {"brightness": 60, "warmth": 0, "hue": 0, "saturation": 100},
}
SLIDERS = [
    ("brightness", "Brightness", 0, 100),
    ("warmth", "Warmth", 0, 100),
    ("hue", "Hue", 0, 360),
    ("saturation", "Color", 0, 100),
]

CSS = """
.panel {
  background: rgba(18, 18, 18, 0.85);
  border-radius: 16px;
  padding: 16px 20px;
}
.panel scale { min-width: 380px; }
.panel, .panel * { color: #eeeeee; }
.panel label.dim-label { color: #a0a0a0; opacity: 1; }
.panel button {
  color: #eeeeee;
  background: rgba(255, 255, 255, 0.10);
  border: none;
  box-shadow: none;
}
.panel button:hover { background: rgba(255, 255, 255, 0.20); }
"""


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


class Flashlight(Gtk.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Flashlight")
        self.values = dict(DEFAULTS)
        self.scales = {}
        self.hide_id = 0
        self.pinned = False
        self.over_panel = False
        self.last_pointer = None

        self.area = Gtk.DrawingArea(hexpand=True, vexpand=True)
        self.area.set_draw_func(self.draw)

        self.revealer = Gtk.Revealer(
            transition_type=Gtk.RevealerTransitionType.CROSSFADE,
            halign=Gtk.Align.CENTER,
            valign=Gtk.Align.END,
            margin_bottom=48,
        )
        self.revealer.set_child(self.build_panel())

        overlay = Gtk.Overlay()
        overlay.set_child(self.area)
        overlay.add_overlay(self.revealer)
        self.set_child(overlay)

        motion = Gtk.EventControllerMotion()
        motion.connect("motion", self.on_motion)
        self.add_controller(motion)

        keys = Gtk.EventControllerKey()
        keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        keys.connect("key-pressed", self.on_key)
        self.add_controller(keys)

        self.set_cursor_from_name("none")
        self.fullscreen()

    def build_panel(self):
        grid = Gtk.Grid(column_spacing=14, row_spacing=8)
        grid.add_css_class("panel")

        for row, (key, label, low, high) in enumerate(SLIDERS):
            grid.attach(Gtk.Label(label=label, xalign=0), 0, row, 1, 1)
            scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, low, high, 1)
            scale.set_value(self.values[key])
            scale.set_hexpand(True)
            scale.set_draw_value(True)
            scale.set_digits(0)
            scale.set_value_pos(Gtk.PositionType.RIGHT)
            scale.connect("value-changed", self.on_scale, key)
            grid.attach(scale, 1, row, 1, 1)
            self.scales[key] = scale

        presets = Gtk.Box(spacing=8, homogeneous=True, margin_top=6)
        for name in PRESETS:
            button = Gtk.Button(label=name)
            button.connect("clicked", self.on_preset, name)
            presets.append(button)
        grid.attach(presets, 0, len(SLIDERS), 2, 1)

        hint = Gtk.Label(label="Space pin/hide controls  ·  ↑ ↓ brightness  ·  Esc close")
        hint.add_css_class("dim-label")
        grid.attach(hint, 0, len(SLIDERS) + 1, 2, 1)

        hover = Gtk.EventControllerMotion()
        hover.connect("enter", lambda *_: setattr(self, "over_panel", True))
        hover.connect("leave", lambda *_: setattr(self, "over_panel", False))
        grid.add_controller(hover)
        return grid

    def color(self):
        v = self.values
        rgb = mix((1.0, 1.0, 1.0), YELLOW, v["warmth"] / 100)
        rgb = mix(rgb, colorsys.hsv_to_rgb(v["hue"] / 360, 1.0, 1.0), v["saturation"] / 100)
        k = v["brightness"] / 100
        return tuple(c * k for c in rgb)

    def draw(self, _area, cr, _width, _height):
        cr.set_source_rgb(*self.color())
        cr.paint()

    def on_scale(self, scale, key):
        self.values[key] = scale.get_value()
        self.area.queue_draw()

    def on_preset(self, _button, name):
        for key, value in PRESETS[name].items():
            self.scales[key].set_value(value)

    def on_motion(self, _ctl, x, y):
        # Revealing the panel can emit a motion event without the pointer moving.
        if self.last_pointer == (round(x), round(y)):
            return
        self.last_pointer = (round(x), round(y))
        self.show_panel()

    def show_panel(self):
        self.revealer.set_reveal_child(True)
        self.set_cursor_from_name("default")
        if self.hide_id:
            GLib.source_remove(self.hide_id)
            self.hide_id = 0
        if not self.pinned:
            self.hide_id = GLib.timeout_add_seconds(HIDE_AFTER_SECONDS, self.hide_panel)

    def hide_panel(self):
        self.hide_id = 0
        if self.over_panel and not self.pinned:
            self.hide_id = GLib.timeout_add_seconds(HIDE_AFTER_SECONDS, self.hide_panel)
            return GLib.SOURCE_REMOVE
        self.revealer.set_reveal_child(False)
        self.set_cursor_from_name("none")
        return GLib.SOURCE_REMOVE

    def on_key(self, _ctl, keyval, _keycode, _state):
        if keyval in (Gdk.KEY_Escape, Gdk.KEY_q):
            self.close()
        elif keyval == Gdk.KEY_space:
            self.pinned = not self.revealer.get_reveal_child() or not self.pinned
            if self.pinned:
                self.show_panel()
            else:
                self.hide_panel()
        elif keyval in (Gdk.KEY_Up, Gdk.KEY_Down):
            scale = self.scales["brightness"]
            scale.set_value(scale.get_value() + (5 if keyval == Gdk.KEY_Up else -5))
        else:
            return False
        return True


class App(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="com.wetsocksnsleeves.flashlight")

    def do_startup(self):
        Gtk.Application.do_startup(self)
        Gtk.Settings.get_default().set_property("gtk-application-prefer-dark-theme", True)
        css = Gtk.CssProvider()
        css.load_from_string(CSS)
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1
        )

    def do_activate(self):
        (self.props.active_window or Flashlight(self)).present()


if __name__ == "__main__":
    App().run([])
PY

setsid -f python3 -I -c "$app" >/dev/null 2>&1 </dev/null
