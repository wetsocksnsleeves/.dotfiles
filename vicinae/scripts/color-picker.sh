#!/bin/bash

# @vicinae.schemaVersion 1
# @vicinae.title Pick Color
# @vicinae.mode silent
# @vicinae.packageName Capture
# @vicinae.icon 🎨
# @vicinae.keywords ["color", "colour", "picker", "eyedropper", "hex"]
# @vicinae.description Pick a pixel color with a magnifier and copy its hex. On sway, shift+click copies rgb()

if [[ $(uname) == Darwin ]]; then
  # NSColorSampler is the system loupe picker. It needs a native process, so compile once and cache by source hash
  src=$(cat <<'SWIFT'
import Cocoa

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.activate(ignoringOtherApps: true)

NSColorSampler().show { picked in
  guard let color = picked?.usingColorSpace(.sRGB) else { exit(1) }
  let r = Int((color.redComponent * 255).rounded())
  let g = Int((color.greenComponent * 255).rounded())
  let b = Int((color.blueComponent * 255).rounded())
  print(String(format: "#%02X%02X%02X rgb(%d, %d, %d)", r, g, b, r, g, b))
  exit(0)
}

app.run()
SWIFT
  )

  cache="$HOME/Library/Caches/pick-color"
  hash=$(printf '%s' "$src" | shasum | cut -c1-12)
  bin="$cache/pick-color-$hash"

  if [ ! -x "$bin" ]; then
    mkdir -p "$cache"
    rm -f "$cache"/pick-color-*
    printf '%s\n' "$src" > "$cache/main.swift"
    if ! swiftc -O "$cache/main.swift" -o "$bin" 2>"$cache/build.log"; then
      echo "Build failed, see $cache/build.log"
      exit 1
    fi
  fi

  read -r hex rgb < <("$bin")
  if [[ -z $hex ]]; then
    echo "Cancelled"
    exit 0
  fi

  printf '%s' "$hex" | pbcopy
  echo "Copied $hex  $rgb"
  exit 0
fi

# Freezes the focused output with grim and draws it in a fullscreen GTK window,
# so the crosshair, magnifier and readout are ours to render
src=$(cat <<'PY'
import colorsys, io, json, subprocess, sys, time

import cairo
import gi
gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("PangoCairo", "1.0")
gi.require_foreign("cairo")
from gi.repository import Gdk, Gtk, Pango, PangoCairo

ZOOMS = (4, 6, 8, 10, 14, 20)
GRID = 15            # magnifier shows GRID x GRID source pixels, odd so there is a centre pixel
OFFSET = 24          # gap between cursor and magnifier
PAD = 10
FONT = "JetBrainsMono Nerd Font Mono 10"


def focused_output():
    try:
        outputs = json.loads(subprocess.run(["swaymsg", "-t", "get_outputs"], capture_output=True, check=True).stdout)
        return next(o for o in outputs if o.get("focused"))
    except (OSError, subprocess.CalledProcessError, StopIteration, ValueError):
        return None


def capture(output):
    cmd = ["grim", "-o", output["name"], "-"] if output else ["grim", "-"]
    png = subprocess.run(cmd, capture_output=True, check=True).stdout
    return cairo.ImageSurface.create_from_png(io.BytesIO(png))


def describe(r, g, b):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r / 255, g / 255, b / 255)]
    lum = 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]
    return {
        "hex": f"#{r:02X}{g:02X}{b:02X}",
        "rgb": f"rgb({r}, {g}, {b})",
        "hsl": f"hsl({round(h * 360)}, {round(s * 100)}%, {round(l * 100)}%)",
        "lum": lum,
        "vs_white": 1.05 / (lum + 0.05),
        "vs_black": (lum + 0.05) / 0.05,
    }


class Picker(Gtk.Window):
    def __init__(self, shot, output):
        super().__init__(title="Color Picker")
        self.shot = shot
        self.output = output
        self.data = shot.get_data()
        self.stride = shot.get_stride()
        self.pos = None          # logical window coords, float
        self.zoom_i = 3
        self.result = None

        self.set_app_paintable(True)
        self.set_decorated(False)
        self.add_events(Gdk.EventMask.POINTER_MOTION_MASK | Gdk.EventMask.BUTTON_PRESS_MASK
                        | Gdk.EventMask.SCROLL_MASK | Gdk.EventMask.SMOOTH_SCROLL_MASK
                        | Gdk.EventMask.ENTER_NOTIFY_MASK | Gdk.EventMask.KEY_PRESS_MASK)
        self.connect("draw", self.on_draw)
        self.connect("motion-notify-event", self.on_motion)
        self.connect("enter-notify-event", self.on_motion)
        self.connect("button-press-event", self.on_button)
        self.connect("scroll-event", self.on_scroll)
        self.connect("key-press-event", self.on_key)
        self.connect("realize", lambda w: w.get_window().set_cursor(Gdk.Cursor.new_from_name(w.get_display(), "none")))
        self.connect("destroy", Gtk.main_quit)
        self.fullscreen()

    # Screenshot pixels per logical pixel; differs from 1 on scaled outputs
    def ratio(self):
        return self.shot.get_width() / max(1, self.get_allocated_width())

    def pixel_at(self):
        k = self.ratio()
        px = min(max(int(self.pos[0] * k), 0), self.shot.get_width() - 1)
        py = min(max(int(self.pos[1] * k), 0), self.shot.get_height() - 1)
        i = py * self.stride + px * 4
        b, g, r = self.data[i], self.data[i + 1], self.data[i + 2]
        return px, py, r, g, b

    def on_motion(self, _w, event):
        self.pos = (event.x, event.y)
        self.queue_draw()

    def on_scroll(self, _w, event):
        ok, _dx, dy = event.get_scroll_deltas()
        up = event.direction == Gdk.ScrollDirection.UP or (ok and dy < 0)
        down = event.direction == Gdk.ScrollDirection.DOWN or (ok and dy > 0)
        self.zoom_i = min(len(ZOOMS) - 1, self.zoom_i + 1) if up else max(0, self.zoom_i - 1) if down else self.zoom_i
        self.queue_draw()

    def on_button(self, _w, event):
        if event.button == 1 and self.pos:
            self.pick("rgb" if event.state & Gdk.ModifierType.SHIFT_MASK else "hex")
        elif event.button == 3:
            self.destroy()

    def on_key(self, _w, event):
        key = event.keyval
        if key in (Gdk.KEY_Escape, Gdk.KEY_q):
            return self.destroy()
        if not self.pos:
            return
        if key in (Gdk.KEY_Return, Gdk.KEY_KP_Enter, Gdk.KEY_space):
            return self.pick("rgb" if event.state & Gdk.ModifierType.SHIFT_MASK else "hex")
        if key in (Gdk.KEY_plus, Gdk.KEY_equal):
            self.zoom_i = min(len(ZOOMS) - 1, self.zoom_i + 1)
        elif key == Gdk.KEY_minus:
            self.zoom_i = max(0, self.zoom_i - 1)
        else:
            # Wayland clients cannot warp the pointer, so arrows nudge our own position instead
            step = (10 if event.state & Gdk.ModifierType.SHIFT_MASK else 1) / self.ratio()
            dx, dy = {Gdk.KEY_Left: (-step, 0), Gdk.KEY_Right: (step, 0),
                      Gdk.KEY_Up: (0, -step), Gdk.KEY_Down: (0, step)}.get(key, (0, 0))
            w, h = self.get_allocated_width(), self.get_allocated_height()
            self.pos = (min(max(self.pos[0] + dx, 0), w - 1), min(max(self.pos[1] + dy, 0), h - 1))
        self.queue_draw()

    def pick(self, fmt):
        *_xy, r, g, b = self.pixel_at()
        self.result = describe(r, g, b)[fmt]
        self.destroy()

    def on_draw(self, _w, cr):
        k = self.ratio()
        cr.save()
        cr.scale(1 / k, 1 / k)
        cr.set_source_surface(self.shot, 0, 0)
        cr.paint()
        cr.restore()
        if not self.pos:
            return

        x, y = self.pos
        px, py, r, g, b = self.pixel_at()
        info = describe(r, g, b)
        zoom = ZOOMS[self.zoom_i]
        size = GRID * zoom

        self.draw_crosshair(cr, x, y)

        lines = [
            info["hex"],
            info["rgb"],
            info["hsl"],
            f"x {px}  y {py}" + (f"  ({self.output['name']})" if self.output else ""),
            f"lum {info['lum']:.3f}  ⬜ {info['vs_white']:.1f}:1  ⬛ {info['vs_black']:.1f}:1",
            f"zoom {zoom}x  ·  click hex  ⇧ rgb  esc",
        ]
        layout = PangoCairo.create_layout(cr)
        layout.set_font_description(Pango.FontDescription.from_string(FONT))
        layout.set_text("\n".join(lines), -1)
        text_w, text_h = (v / Pango.SCALE for v in layout.get_size())
        panel_w = max(size, text_w + PAD * 2)
        panel_h = size + text_h + PAD * 2

        # Sit below-right of the cursor, flipping to stay on screen
        w, h = self.get_allocated_width(), self.get_allocated_height()
        mx = x + OFFSET if x + OFFSET + panel_w <= w else x - OFFSET - panel_w
        my = y + OFFSET if y + OFFSET + panel_h <= h else y - OFFSET - panel_h

        self.rounded(cr, mx - 2, my - 2, panel_w + 4, panel_h + 4, 8)
        cr.set_source_rgba(0.08, 0.08, 0.09, 0.92)
        cr.fill()

        # Magnified pixels, nearest-neighbour so each source pixel is a crisp block
        lx = mx + (panel_w - size) / 2
        cr.save()
        cr.rectangle(lx, my, size, size)
        cr.clip()
        cr.set_source_rgb(0, 0, 0)
        cr.paint()
        cr.translate(lx + (GRID // 2) * zoom - px * zoom, my + (GRID // 2) * zoom - py * zoom)
        cr.scale(zoom, zoom)
        cr.set_source_surface(self.shot, 0, 0)
        cr.get_source().set_filter(cairo.FILTER_NEAREST)
        cr.paint()
        cr.restore()

        if zoom >= 8:
            cr.set_source_rgba(0.5, 0.5, 0.5, 0.25)
            cr.set_line_width(1)
            for i in range(1, GRID):
                cr.move_to(lx + i * zoom + 0.5, my)
                cr.line_to(lx + i * zoom + 0.5, my + size)
                cr.move_to(lx, my + i * zoom + 0.5)
                cr.line_to(lx + size, my + i * zoom + 0.5)
            cr.stroke()

        cx, cy = lx + (GRID // 2) * zoom, my + (GRID // 2) * zoom
        for color, inset in (((0, 0, 0), -1.5), ((1, 1, 1), -0.5)):
            cr.set_source_rgb(*color)
            cr.set_line_width(1)
            cr.rectangle(cx + inset, cy + inset, zoom - inset * 2, zoom - inset * 2)
            cr.stroke()

        # Swatch next to the hex line
        ty = my + size + PAD
        _ink, logical = layout.get_line_readonly(0).get_pixel_extents()
        sw = logical.height
        cr.rectangle(mx + PAD, ty, sw, sw)
        cr.set_source_rgb(r / 255, g / 255, b / 255)
        cr.fill_preserve()
        cr.set_source_rgba(1, 1, 1, 0.6)
        cr.set_line_width(1)
        cr.stroke()

        lines[0] = " " * 3 + lines[0]
        layout.set_text("\n".join(lines), -1)
        cr.move_to(mx + PAD, ty)
        cr.set_source_rgb(0.92, 0.92, 0.92)
        PangoCairo.show_layout(cr, layout)

    @staticmethod
    def draw_crosshair(cr, x, y):
        x, y = int(x) + 0.5, int(y) + 0.5
        arm, gap = 12, 3
        segs = ((x - arm, y, x - gap, y), (x + gap, y, x + arm, y),
                (x, y - arm, x, y - gap), (x, y + gap, x, y + arm))
        for color, width in (((0, 0, 0), 3), ((1, 1, 1), 1)):
            cr.set_source_rgb(*color)
            cr.set_line_width(width)
            for x0, y0, x1, y1 in segs:
                cr.move_to(x0, y0)
                cr.line_to(x1, y1)
            cr.stroke()

    @staticmethod
    def rounded(cr, x, y, w, h, rad):
        cr.new_sub_path()
        cr.arc(x + w - rad, y + rad, rad, -1.5708, 0)
        cr.arc(x + w - rad, y + h - rad, rad, 0, 1.5708)
        cr.arc(x + rad, y + h - rad, rad, 1.5708, 3.1416)
        cr.arc(x + rad, y + rad, rad, 3.1416, 4.7124)
        cr.close_path()


def main():
    time.sleep(float(sys.argv[1]) if len(sys.argv) > 1 else 0)  # let the launcher hide before capture
    output = focused_output()
    try:
        shot = capture(output)
    except (OSError, subprocess.CalledProcessError) as e:
        subprocess.run(["notify-send", "-a", "Color Picker", "Capture failed", str(e)])
        return 1
    win = Picker(shot, output)
    win.show_all()
    Gtk.main()
    if win.result:
        subprocess.run(["wl-copy", "-n", win.result])
        subprocess.run(["notify-send", "-a", "Color Picker", "-t", "2500", win.result, "Copied to clipboard"])
    return 0


sys.exit(main())
PY
)

for bin in grim wl-copy python3; do
  command -v "$bin" >/dev/null || { notify-send "Color Picker" "$bin not found"; exit 1; }
done
if ! python3 -c 'import gi; gi.require_foreign("cairo")' 2>/dev/null; then
  notify-send "Color Picker" "Install python3-gi-cairo"
  exit 1
fi

setsid -f python3 -c "$src" "${1:-0.25}" >/dev/null 2>&1
