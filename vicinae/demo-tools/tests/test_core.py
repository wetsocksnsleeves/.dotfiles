from datetime import datetime
from pathlib import Path

from demo_tools.core import (
    Rect,
    cocoa_to_global,
    even_size,
    is_click,
    pill_origin,
    resolve_save_path,
    selection_rect,
    timestamped,
    to_pixels,
)

MAIN = Rect(0, 0, 3440, 1440)
RETINA_BELOW = Rect(0, 1440, 1512, 982)


def test_selection_rect_normalises_a_reversed_drag():
    assert selection_rect((300, 200), (100, 50), MAIN) == Rect(100, 50, 200, 150)


def test_selection_rect_clamps_to_the_starting_screen():
    assert selection_rect((1400, 1500), (1700, 3000), RETINA_BELOW) == Rect(1400, 1500, 112, 922)


def test_is_click_below_threshold():
    assert is_click((10, 10), (13, 12))


def test_is_click_false_for_a_drag():
    assert not is_click((10, 10), (14, 10))


def test_to_pixels_offsets_by_screen_origin_and_scales():
    region = Rect(100, 1500, 400, 300)
    assert to_pixels(region, RETINA_BELOW, 2.0) == Rect(200, 120, 800, 600)


def test_to_pixels_at_1x_is_the_screen_local_rect():
    assert to_pixels(Rect(10, 20, 30, 40), MAIN, 1.0) == Rect(10, 20, 30, 40)


def test_even_size_drops_the_odd_point():
    assert even_size(Rect(5, 5, 401, 301)) == Rect(5, 5, 400, 300)


def test_cocoa_to_global_flips_against_the_primary_height():
    # Cocoa reports the display below the primary at negative y.
    assert cocoa_to_global(100, -100, 1440) == (100, 1540)


def test_pill_origin_goes_below_when_it_fits():
    assert pill_origin(Rect(100, 100, 400, 300), MAIN, (200, 40), 8) == (300, 408, False)


def test_pill_origin_goes_above_when_below_is_full():
    assert pill_origin(Rect(100, 1300, 400, 140), MAIN, (200, 40), 8) == (300, 1252, False)


def test_pill_origin_falls_inside_for_a_full_screen_region():
    assert pill_origin(MAIN, MAIN, (200, 40), 8) == (3240, 1392, True)


def test_pill_origin_stays_on_screen_for_a_region_at_the_left_edge():
    assert pill_origin(Rect(0, 100, 50, 50), MAIN, (200, 40), 8) == (0, 158, False)


def test_timestamped():
    assert timestamped("snap", ".png", datetime(2026, 11, 12, 9, 5, 3)) == "snap-20261112-090503.png"


def test_resolve_save_path_expands_home_and_adds_png():
    assert resolve_save_path(" ~/Desktop/shot ", Path("/Users/me")) == Path("/Users/me/Desktop/shot.png")


def test_resolve_save_path_keeps_a_jpeg_extension():
    assert resolve_save_path("/tmp/a.JPG", Path("/Users/me")) == Path("/tmp/a.JPG")
