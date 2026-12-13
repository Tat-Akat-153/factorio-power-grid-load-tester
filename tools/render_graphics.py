#!/usr/bin/env python3
"""Deterministic, original Pillow artwork for the power-grid load tester.

All coordinates are authored in a 256x224 design space.  The 512x448 entity
plates are rendered at 2x density; animation and glow frames are 256x224.
No external images, fonts, or other assets are used.
"""

from __future__ import annotations

import math
import random
from pathlib import Path
from typing import Iterable, Sequence

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ENTITY = ROOT / "graphics" / "entity"
ICONS = ROOT / "graphics" / "icons"
TECH = ROOT / "graphics" / "technology"

Point = tuple[float, float]
Color = tuple[int, int, int, int]

# ---------------------------------------------------------------------------
# Palette


def rgb(value: tuple[int, int, int], alpha: int = 255) -> Color:
    return (value[0], value[1], value[2], alpha)


OUTLINE = (13, 19, 23, 255)
OUTLINE_SOFT = (24, 33, 38, 255)
STEEL_DARK = (31, 40, 46, 255)
STEEL = (52, 65, 72, 255)
STEEL_MID = (70, 84, 91, 255)
STEEL_LIGHT = (111, 127, 133, 255)
EDGE = (151, 166, 169, 255)
HIGHLIGHT = (202, 213, 211, 255)
BLACK_METAL = (18, 25, 29, 255)
YELLOW = (218, 164, 39, 255)
YELLOW_LIGHT = (247, 204, 76, 255)
YELLOW_DARK = (137, 95, 23, 255)
COPPER = (174, 91, 43, 255)
COPPER_LIGHT = (232, 143, 73, 255)
COPPER_DARK = (94, 46, 28, 255)
CYAN = (63, 224, 230, 255)
CYAN_LIGHT = (177, 255, 250, 255)
CYAN_DARK = (19, 111, 123, 255)
AMBER = (255, 184, 55, 255)
SCREEN = (8, 27, 32, 255)


def mix(a: Color, b: Color, t: float) -> Color:
    t = max(0.0, min(1.0, t))
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(4))  # type: ignore[return-value]


def with_alpha(c: Color, alpha: int) -> Color:
    return (c[0], c[1], c[2], alpha)


# ---------------------------------------------------------------------------
# Supersampled drawing surface


class Scene:
    def __init__(
        self,
        width: int,
        height: int,
        supersample: int = 4,
        scale: float = 1.0,
        ox: float = 0.0,
        oy: float = 0.0,
    ) -> None:
        self.width = width
        self.height = height
        self.ss = supersample
        self.image = Image.new("RGBA", (width * supersample, height * supersample))
        self.set_transform(scale, ox, oy)

    def set_transform(self, scale: float = 1.0, ox: float = 0.0, oy: float = 0.0) -> None:
        self.scale = scale
        self.ox = ox
        self.oy = oy

    def p(self, point: Point) -> tuple[float, float]:
        return (
            (self.ox + point[0] * self.scale) * self.ss,
            (self.oy + point[1] * self.scale) * self.ss,
        )

    def points(self, points: Iterable[Point]) -> list[tuple[float, float]]:
        return [self.p(p) for p in points]

    def width_px(self, width: float) -> int:
        return max(1, round(width * self.scale * self.ss))

    def _gradient(
        self,
        mask: Image.Image,
        top: Color,
        bottom: Color,
        y0: float,
        y1: float,
    ) -> None:
        w, h = self.image.size
        gradient = Image.new("RGBA", (w, h))
        draw = ImageDraw.Draw(gradient)
        y0 = max(0, int(math.floor(y0)))
        y1 = min(h - 1, int(math.ceil(y1)))
        if y1 <= y0:
            y1 = y0 + 1
        for y in range(y0, y1 + 1):
            t = (y - y0) / max(1, y1 - y0)
            draw.line((0, y, w, y), fill=mix(top, bottom, t))
        self.image.paste(gradient, (0, 0), mask)

    def poly(
        self,
        points: Sequence[Point],
        fill: Color | None,
        outline: Color | None = None,
        width: float = 1.0,
        gradient: tuple[Color, Color] | None = None,
    ) -> None:
        if len(points) < 2:
            return
        pp = self.points(points)
        if gradient is not None:
            mask = Image.new("L", self.image.size, 0)
            ImageDraw.Draw(mask).polygon(pp, fill=255)
            ys = [p[1] for p in pp]
            self._gradient(mask, gradient[0], gradient[1], min(ys), max(ys))
        elif fill is not None:
            ImageDraw.Draw(self.image).polygon(pp, fill=fill)
        if outline is not None and width > 0:
            ImageDraw.Draw(self.image).line(
                pp + [pp[0]], fill=outline, width=self.width_px(width), joint="curve"
            )

    def rect(
        self,
        box: tuple[float, float, float, float],
        fill: Color | None,
        radius: float = 0.0,
        outline: Color | None = None,
        width: float = 1.0,
        gradient: tuple[Color, Color] | None = None,
    ) -> None:
        x0, y0, x1, y1 = box
        p0, p1 = self.p((x0, y0)), self.p((x1, y1))
        pp = [p0, (p1[0], p0[1]), p1, (p0[0], p1[1])]
        radius_px = radius * self.scale * self.ss
        draw = ImageDraw.Draw(self.image)
        if gradient is not None:
            mask = Image.new("L", self.image.size, 0)
            md = ImageDraw.Draw(mask)
            if radius_px > 0:
                md.rounded_rectangle(
                    (p0[0], p0[1], p1[0], p1[1]), radius=radius_px, fill=255
                )
            else:
                md.rectangle((p0[0], p0[1], p1[0], p1[1]), fill=255)
            self._gradient(mask, gradient[0], gradient[1], p0[1], p1[1])
        elif fill is not None:
            if radius_px > 0:
                draw.rounded_rectangle(
                    (p0[0], p0[1], p1[0], p1[1]), radius=radius_px, fill=fill
                )
            else:
                draw.rectangle((p0[0], p0[1], p1[0], p1[1]), fill=fill)
        if outline is not None and width > 0:
            if radius_px > 0:
                draw.rounded_rectangle(
                    (p0[0], p0[1], p1[0], p1[1]),
                    radius=radius_px,
                    outline=outline,
                    width=self.width_px(width),
                )
            else:
                draw.rectangle(
                    (p0[0], p0[1], p1[0], p1[1]),
                    outline=outline,
                    width=self.width_px(width),
                )

    def ellipse(
        self,
        center: Point,
        radius: tuple[float, float] | float,
        fill: Color | None,
        outline: Color | None = None,
        width: float = 1.0,
    ) -> None:
        rx, ry = (radius, radius) if isinstance(radius, (int, float)) else radius
        cx, cy = center
        box = (cx - rx, cy - ry, cx + rx, cy + ry)
        p0 = self.p((box[0], box[1]))
        p1 = self.p((box[2], box[3]))
        draw = ImageDraw.Draw(self.image)
        xy = (p0[0], p0[1], p1[0], p1[1])
        if fill is not None:
            draw.ellipse(xy, fill=fill)
        if outline is not None and width > 0:
            draw.ellipse(xy, outline=outline, width=self.width_px(width))

    def line(
        self,
        points: Sequence[Point],
        fill: Color,
        width: float = 1.0,
    ) -> None:
        if len(points) < 2:
            return
        ImageDraw.Draw(self.image).line(
            self.points(points), fill=fill, width=self.width_px(width), joint="curve"
        )

    def arc(
        self,
        box: tuple[float, float, float, float],
        start: float,
        end: float,
        fill: Color,
        width: float = 1.0,
    ) -> None:
        p0 = self.p((box[0], box[1]))
        p1 = self.p((box[2], box[3]))
        ImageDraw.Draw(self.image).arc(
            (p0[0], p0[1], p1[0], p1[1]),
            start=start,
            end=end,
            fill=fill,
            width=self.width_px(width),
        )

    def downsample(self) -> Image.Image:
        return self.image.resize((self.width, self.height), Image.Resampling.LANCZOS)


# ---------------------------------------------------------------------------
# Geometry helpers


def top_point(x: float, depth: float) -> Point:
    return (x + 33.0 * depth, 64.0 - 19.0 * depth)


def side_point(depth: float, vertical: float) -> Point:
    return (164.0 + 33.0 * depth, 64.0 - 19.0 * depth + (117.0 - 2.0 * depth) * vertical)


def top_quad(x0: float, x1: float, d0: float, d1: float) -> list[Point]:
    return [top_point(x0, d0), top_point(x1, d0), top_point(x1, d1), top_point(x0, d1)]


def side_quad(d0: float, d1: float, v0: float, v1: float) -> list[Point]:
    return [side_point(d0, v0), side_point(d1, v0), side_point(d1, v1), side_point(d0, v1)]


def signed_area(poly: Sequence[Point]) -> float:
    return sum(
        poly[i][0] * poly[(i + 1) % len(poly)][1]
        - poly[(i + 1) % len(poly)][0] * poly[i][1]
        for i in range(len(poly))
    ) / 2.0


def clip_convex(subject: Sequence[Point], clip: Sequence[Point]) -> list[Point]:
    """Sutherland-Hodgman clipping used for the painted hazard stripes."""
    output = list(subject)
    clip_positive = signed_area(clip) >= 0.0
    for i, a in enumerate(clip):
        b = clip[(i + 1) % len(clip)]
        input_points = output
        output = []
        if not input_points:
            break

        def distance(p: Point) -> float:
            cross = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
            return cross if clip_positive else -cross

        previous = input_points[-1]
        previous_distance = distance(previous)
        for current in input_points:
            current_distance = distance(current)
            previous_inside = previous_distance >= 0.0
            current_inside = current_distance >= 0.0
            if current_inside != previous_inside:
                denominator = previous_distance - current_distance
                t = previous_distance / denominator if abs(denominator) > 1e-9 else 0.0
                output.append(
                    (
                        previous[0] + (current[0] - previous[0]) * t,
                        previous[1] + (current[1] - previous[1]) * t,
                    )
                )
            if current_inside:
                output.append(current)
            previous = current
            previous_distance = current_distance
    return output


def hazard_poly(sc: Scene, poly: Sequence[Point], spacing: float = 9.0) -> None:
    sc.poly(poly, YELLOW)
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    xmin, xmax, ymin, ymax = min(xs), max(xs), min(ys), max(ys)
    slope = max(7.0, (ymax - ymin) * 0.85)
    x = xmin - slope - 8.0
    while x < xmax + 8.0:
        stripe = [
            (x, ymin - 4.0),
            (x + 3.8, ymin - 4.0),
            (x + 3.8 - slope, ymax + 4.0),
            (x - slope, ymax + 4.0),
        ]
        clipped = clip_convex(stripe, poly)
        if len(clipped) >= 3:
            sc.poly(clipped, (24, 29, 31, 255))
        x += spacing
    sc.line(list(poly) + [poly[0]], OUTLINE_SOFT, 0.8)


def bolt(sc: Scene, x: float, y: float, radius: float = 1.5) -> None:
    sc.ellipse((x, y + 0.5), radius + 0.35, BLACK_METAL)
    sc.ellipse((x, y), radius, STEEL_LIGHT, OUTLINE_SOFT, 0.55)
    sc.line([(x - radius * 0.55, y), (x + radius * 0.45, y - 0.3)], HIGHLIGHT, 0.45)


# ---------------------------------------------------------------------------
# Cabinet artwork

FRONT = [(58.0, 64.0), (164.0, 64.0), (164.0, 181.0), (58.0, 181.0)]
RIGHT = [(164.0, 64.0), (197.0, 45.0), (197.0, 159.0), (164.0, 181.0)]
TOP = [(58.0, 64.0), (91.0, 45.0), (197.0, 45.0), (164.0, 64.0)]
FANS = ((87.0, 139.0, 21.0), (136.0, 139.0, 21.0))
SCREEN_BOX = (72.0, 82.0, 111.0, 99.0)


def draw_top(sc: Scene) -> None:
    sc.poly(
        TOP,
        STEEL,
        OUTLINE,
        2.2,
        gradient=((83, 98, 104, 255), (43, 55, 62, 255)),
    )
    inset = top_quad(65.0, 157.0, 0.16, 0.82)
    sc.poly(inset, (37, 48, 54, 255), (20, 29, 34, 255), 1.0)
    sc.line([top_point(67, 0.18), top_point(153, 0.18)], STEEL_LIGHT, 0.8)

    # Pressed seams and rivets.
    for x in (62.0, 160.0):
        p = top_point(x, 0.1)
        bolt(sc, *p, 1.7)
    for x in (96.0, 157.0):
        p = top_point(x, 0.86)
        bolt(sc, *p, 1.5)
    for x in (69.0, 124.0):
        sc.line([top_point(x, 0.25), top_point(x + 27, 0.25)], STEEL_MID, 0.65)

    # Copper bus bars and dark ceramic insulators.
    for x in (76.0, 108.0):
        under = top_quad(x - 1.0, x + 9.0, 0.27, 0.77)
        sc.poly(under, COPPER_DARK)
        bar = top_quad(x, x + 7.0, 0.29, 0.75)
        sc.poly(bar, COPPER, COPPER_DARK, 0.65)
        sc.line([top_point(x + 1.3, 0.31), top_point(x + 1.3, 0.73)], COPPER_LIGHT, 1.0)
        for depth in (0.22, 0.81):
            cx, cy = top_point(x + 3.5, depth)
            sc.ellipse((cx, cy + 1.2), (5.2, 3.2), BLACK_METAL)
            sc.ellipse((cx, cy), (4.6, 2.8), STEEL_MID, OUTLINE_SOFT, 0.65)
            sc.ellipse((cx - 0.7, cy - 0.5), (1.7, 0.8), STEEL_LIGHT)

    # A recessed top ventilation grille.
    vent = top_quad(139.0, 153.0, 0.30, 0.73)
    sc.poly(vent, BLACK_METAL, OUTLINE_SOFT, 0.8)
    for j in range(5):
        depth = 0.35 + j * 0.075
        sc.line(
            [top_point(141.0, depth), top_point(151.0, depth)],
            STEEL_LIGHT,
            1.15,
        )

    # Small high-voltage warning diamond, without any lettering.
    center = top_point(128.0, 0.53)
    cx, cy = center
    diamond = [(cx, cy - 6), (cx + 7, cy), (cx, cy + 6), (cx - 7, cy)]
    sc.poly(diamond, YELLOW, OUTLINE, 0.8)
    bolt_shape = [
        (cx + 1.0, cy - 4.0),
        (cx - 3.0, cy + 0.5),
        (cx, cy + 0.5),
        (cx - 1.2, cy + 4.0),
        (cx + 3.4, cy - 1.0),
        (cx + 0.4, cy - 1.0),
    ]
    sc.poly(bolt_shape, BLACK_METAL)


def draw_right_side(sc: Scene) -> None:
    sc.poly(
        RIGHT,
        STEEL_DARK,
        OUTLINE,
        2.2,
        gradient=((57, 70, 77, 255), (29, 38, 44, 255)),
    )
    panel = side_quad(0.09, 0.91, 0.12, 0.86)
    sc.poly(panel, (35, 46, 52, 255), (17, 25, 29, 255), 1.0)

    # Copper cooling fins follow the cabinet's side perspective.
    for j, v in enumerate((0.23, 0.35, 0.47, 0.59, 0.71)):
        sc.line(
            [side_point(0.16, v + 0.025), side_point(0.82, v + 0.025)],
            (18, 25, 28, 255),
            4.3,
        )
        sc.line(
            [side_point(0.16, v), side_point(0.82, v)],
            COPPER_DARK,
            3.4,
        )
        sc.line(
            [side_point(0.17, v - 0.008), side_point(0.81, v - 0.008)],
            COPPER_LIGHT if j % 2 == 0 else COPPER,
            1.25,
        )

    # Rear vertical protector and fasteners.
    sc.line([side_point(0.94, 0.08), side_point(0.94, 0.91)], STEEL_LIGHT, 1.2)
    for v in (0.13, 0.84):
        x, y = side_point(0.91, v)
        bolt(sc, x, y, 1.45)

    hazard_poly(sc, side_quad(0.10, 0.90, 0.885, 0.955), spacing=8.0)


def draw_front(sc: Scene) -> None:
    sc.poly(
        FRONT,
        STEEL,
        OUTLINE,
        2.3,
        gradient=((75, 89, 95, 255), (42, 54, 61, 255)),
    )
    # Folded front edges.
    sc.line([(60, 67), (60, 177)], STEEL_LIGHT, 1.15)
    sc.line([(161.5, 67), (161.5, 178)], BLACK_METAL, 1.4)
    sc.rect((64, 70, 158, 163), (29, 39, 45, 255), 3.0, (18, 26, 31, 255), 1.0)

    # Upper instrument cassette.
    sc.rect(
        (67, 74, 155, 108),
        (47, 60, 67, 255),
        2.4,
        (16, 24, 28, 255),
        1.1,
        gradient=((67, 81, 87, 255), (37, 48, 54, 255)),
    )
    sc.rect((70, 79, 113, 101), BLACK_METAL, 1.6)
    sc.rect(SCREEN_BOX, SCREEN, 1.2, CYAN_DARK, 0.65)
    # Static screen grid; illuminated bars are added per animation frame.
    for x in (78, 84, 90, 96, 102, 108):
        sc.line([(x, 83), (x, 98)], (24, 65, 71, 255), 0.4)
    for y in (86, 91, 96):
        sc.line([(73, y), (110, y)], (24, 65, 71, 255), 0.4)
    sc.line([(73, 98), (110, 98)], CYAN_DARK, 0.55)

    # Load-meter track.
    sc.rect((117, 79, 152, 101), (20, 29, 34, 255), 1.4)
    for i in range(5):
        x = 121 + i * 6
        sc.rect((x, 84, x + 3.5, 97), (11, 20, 24, 255), 0.7)
        sc.line([(x, 84), (x, 84)], STEEL_LIGHT, 0.5)

    # Three status lamps with metal collars.
    for x in (72, 80, 88):
        sc.ellipse((x, 71.5), 2.1, BLACK_METAL)
        sc.ellipse((x, 71.5), 1.25, (43, 53, 56, 255))
    sc.rect((143, 69.5, 152, 73.5), BLACK_METAL, 1.0)
    sc.rect((145, 70.5, 150, 72.5), YELLOW_DARK, 0.6)

    # Lower twin-fan cassette.
    sc.rect(
        (67, 109, 155, 162),
        (40, 52, 58, 255),
        2.2,
        (17, 25, 29, 255),
        1.0,
    )
    sc.line([(69, 111), (153, 111)], STEEL_LIGHT, 0.65)
    for cx, cy, radius in FANS:
        sc.ellipse((cx + 0.8, cy + 1.4), radius + 2.0, (15, 22, 26, 255))
        sc.ellipse((cx, cy), radius + 1.7, STEEL_MID, OUTLINE, 1.1)
        sc.ellipse((cx, cy), radius - 0.2, (31, 42, 48, 255), STEEL_LIGHT, 0.8)
        sc.ellipse((cx, cy), radius - 4.0, BLACK_METAL, (16, 23, 27, 255), 0.9)
        for j in range(8):
            a = j * math.tau / 8.0
            bx = cx + math.cos(a) * (radius - 0.2)
            by = cy + math.sin(a) * (radius - 0.2)
            bolt(sc, bx, by, 1.05)
        sc.arc(
            (cx - radius + 1, cy - radius + 1, cx + radius - 1, cy + radius - 1),
            202,
            318,
            HIGHLIGHT,
            0.7,
        )

    hazard_poly(sc, [(66, 165), (156, 165), (156, 175), (66, 175)], spacing=10.0)
    sc.poly(
        [(58, 179), (164, 179), (164, 187), (58, 187)],
        STEEL_DARK,
        OUTLINE,
        1.3,
        gradient=((60, 73, 79, 255), (29, 38, 43, 255)),
    )
    for x in range(70, 153, 12):
        sc.line([(x, 182), (x + 6, 182)], BLACK_METAL, 1.2)

    for x, y in ((62, 68), (160, 68), (62, 159), (160, 159)):
        bolt(sc, x, y, 1.6)


def draw_feet(sc: Scene) -> None:
    # Feet sit behind the folded plinth.
    for poly in (
        [(63, 181), (78, 181), (78, 194), (63, 194)],
        [(145, 181), (160, 181), (160, 194), (145, 194)],
    ):
        sc.poly(poly, (24, 32, 36, 255), OUTLINE, 1.3)
        sc.line([(65, 184), (65, 191)], STEEL_LIGHT, 0.8) if poly[0][0] < 100 else None
    rear = side_quad(0.72, 0.94, 0.93, 1.07)
    sc.poly(rear, (22, 30, 34, 255), OUTLINE, 1.2)


def draw_wear(sc: Scene, seed: int = 2102) -> None:
    rng = random.Random(seed)
    # Sparse edge scratches make the metal used, not dirty noise.
    for _ in range(18):
        x = rng.uniform(62, 158)
        y = rng.choice((rng.uniform(65, 73), rng.uniform(176, 181)))
        length = rng.uniform(1.5, 5.0)
        sc.line(
            [(x, y), (x + length, y + rng.uniform(-0.5, 0.5))],
            (178, 190, 188, rng.randint(24, 55)),
            0.45,
        )
    for _ in range(9):
        d = rng.uniform(0.18, 0.82)
        v = rng.uniform(0.16, 0.80)
        p = side_point(d, v)
        q = side_point(min(0.9, d + 0.08), v + rng.uniform(-0.01, 0.01))
        sc.line([p, q], (169, 181, 180, rng.randint(18, 40)), 0.45)


def draw_cabinet_body(sc: Scene) -> None:
    draw_feet(sc)
    draw_right_side(sc)
    draw_top(sc)
    draw_front(sc)
    draw_wear(sc)


def rotated_points(points: Sequence[Point], angle: float, cx: float, cy: float) -> list[Point]:
    c, s = math.cos(angle), math.sin(angle)
    return [
        (cx + x * c - y * s, cy + x * s + y * c)
        for x, y in ((px - cx, py - cy) for px, py in points)
    ]


def draw_fan_rotor(sc: Scene, cx: float, cy: float, radius: float, frame: int) -> None:
    angle = frame * math.tau / 8.0
    local_blade = [
        (cx + 1.5, cy - 3.0),
        (cx + 6.0, cy - 12.0),
        (cx + 13.0, cy - 15.0),
        (cx + 16.0, cy - 11.0),
        (cx + 10.0, cy - 4.0),
        (cx + 4.0, cy + 1.5),
    ]
    for blade in range(7):
        a = angle + blade * math.tau / 7.0
        points = rotated_points(local_blade, a, cx, cy)
        sc.poly(points, STEEL_LIGHT, OUTLINE_SOFT, 0.65)
        highlight = [points[1], points[2], points[3]]
        sc.line(highlight, (177, 190, 190, 210), 0.65)
    sc.ellipse((cx, cy), 5.0, STEEL_DARK, OUTLINE, 0.9)
    sc.ellipse((cx - 0.7, cy - 0.8), 2.4, STEEL_LIGHT)
    # Protective grille remains stationary while the blades cycle.
    for j in range(4):
        a = j * math.pi / 4.0
        dx, dy = math.cos(a) * (radius - 4.5), math.sin(a) * (radius - 4.5)
        sc.line([(cx - dx, cy - dy), (cx + dx, cy + dy)], (17, 25, 29, 235), 1.2)
    sc.ellipse((cx, cy), 10.0, None, (20, 29, 33, 220), 0.85)


def screen_bar_heights(frame: int) -> list[float]:
    return [3.5 + 10.5 * (0.5 + 0.5 * math.sin(frame * math.tau / 8.0 + i * 0.73)) for i in range(8)]


def load_level(frame: int) -> int:
    return (5, 6, 7, 8, 7, 5, 4, 6)[frame % 8]


def arc_paths(frame: int) -> list[list[Point]]:
    if frame not in (1, 3, 6):
        return []
    shift = (frame % 3) * 1.2
    return [
        [(96 + shift, 55), (101, 49), (99, 58), (106, 52), (103, 62)],
        [(121 - shift, 52), (117, 58), (121, 56), (117, 63)],
    ]


def draw_power_details(sc: Scene, frame: int, emit_only: bool = False) -> None:
    # Illuminated screen bars.
    heights = screen_bar_heights(frame)
    for i, height in enumerate(heights):
        x = 75.0 + i * 4.35
        y1 = 96.5
        y0 = y1 - height
        color = CYAN_LIGHT if i == (frame % 8) else CYAN
        if emit_only:
            sc.rect((x, y0, x + 2.2, y1), color, 0.45)
        else:
            sc.rect((x, y0, x + 2.2, y1), color, 0.45, CYAN_DARK, 0.35)

    # Five load segments, with the final segment turning amber at peak load.
    level = load_level(frame)
    for i in range(5):
        x = 121 + i * 6
        lit = i < level - 3
        if not lit:
            continue
        color = AMBER if i == 4 and level == 8 else CYAN
        if emit_only:
            sc.rect((x, 85 + (4 - i) * 1.1, x + 3.5, 97), color, 0.65)
        else:
            sc.rect((x, 85 + (4 - i) * 1.1, x + 3.5, 97), color, 0.65)

    # Status LEDs chase in a deterministic eight-frame cycle.
    for i, x in enumerate((72, 80, 88)):
        active = (frame + i) % 4 != 0
        color = CYAN if i < 2 else AMBER
        if active:
            sc.ellipse((x, 71.5), 1.35, color if emit_only else mix(color, HIGHLIGHT, 0.18))
        elif not emit_only:
            sc.ellipse((x, 71.5), 1.15, (36, 48, 51, 255))

    # Small cyan pilot lights in the fan hubs.
    if not emit_only:
        for cx, cy, _ in FANS:
            sc.ellipse((cx, cy), 1.15, CYAN_DARK)
    else:
        for cx, cy, _ in FANS:
            sc.ellipse((cx, cy), 0.8, with_alpha(CYAN, 150))

    for path in arc_paths(frame):
        sc.line(path, CYAN_DARK if not emit_only else CYAN, 2.4 if emit_only else 1.8)
        sc.line(path, CYAN_LIGHT, 0.8)


def draw_dynamic(sc: Scene, frame: int) -> None:
    for cx, cy, radius in FANS:
        draw_fan_rotor(sc, cx, cy, radius, frame)
    draw_power_details(sc, frame, emit_only=False)


def draw_cabinet(sc: Scene, frame: int = 0) -> None:
    draw_cabinet_body(sc)
    draw_dynamic(sc, frame)


def build_body_surface(width: int, height: int, ss: int, design_scale: float) -> Scene:
    sc = Scene(width, height, supersample=ss, scale=design_scale)
    draw_cabinet_body(sc)
    return sc


# ---------------------------------------------------------------------------
# Icons and technology art


def render_icon() -> Image.Image:
    sc = Scene(64, 64, supersample=8)
    # Compact grounding shape, kept separate from the cabinet silhouette.
    sc.ellipse((30, 55), (20, 3.4), (8, 13, 16, 90))

    # Feet, side, top, and a broad readable front.
    sc.poly([(14, 49), (23, 49), (23, 55), (14, 55)], BLACK_METAL, OUTLINE, 1.4)
    sc.poly([(32, 49), (41, 49), (41, 55), (32, 55)], BLACK_METAL, OUTLINE, 1.4)
    sc.poly(
        [(37, 19), (49, 12), (49, 45), (37, 53)],
        STEEL_DARK,
        OUTLINE,
        1.8,
        gradient=((67, 81, 87, 255), (30, 40, 46, 255)),
    )
    sc.poly(
        [(13, 19), (37, 19), (37, 53), (13, 53)],
        STEEL,
        OUTLINE,
        1.8,
        gradient=((83, 98, 103, 255), (38, 50, 57, 255)),
    )
    sc.poly(
        [(13, 19), (25, 12), (49, 12), (37, 19)],
        STEEL_MID,
        OUTLINE,
        1.8,
        gradient=((131, 146, 148, 255), (58, 72, 79, 255)),
    )
    sc.line([(16, 21), (16, 49)], EDGE, 0.9)
    sc.rect((17, 23, 33, 32), BLACK_METAL, 1.4, STEEL_LIGHT, 0.7)
    sc.rect((19, 25, 31, 30), SCREEN, 0.7)
    for i, h in enumerate((2, 4, 3, 5)):
        sc.rect((20.5 + i * 2.5, 29 - h, 22 + i * 2.5, 29), CYAN, 0.35)

    # Two oversized fan circles remain legible at 64 pixels.
    for cx in (21.5, 31.5):
        cy = 41.5
        sc.ellipse((cx, cy), 5.3, BLACK_METAL, EDGE, 0.9)
        for j in range(4):
            a = j * math.pi / 2.0 + 0.35
            sc.line(
                [(cx, cy), (cx + math.cos(a) * 4.1, cy + math.sin(a) * 4.1)],
                STEEL_LIGHT,
                1.0,
            )
        sc.ellipse((cx, cy), 1.3, STEEL_LIGHT)
    sc.rect((16, 49, 34, 52), YELLOW, 0.5)
    for x in (17, 23, 29):
        sc.poly([(x, 49), (x + 2, 49), (x, 52), (x - 2, 52)], BLACK_METAL)

    # Copper side fins.
    for y in (25, 31, 37):
        sc.line([(40, y), (46, y - 3.5)], COPPER_LIGHT, 1.5)

    # Lightning overlay: a strong yellow bolt with a dark outline.
    bolt_points = [
        (46.5, 19.0),
        (36.5, 34.0),
        (43.0, 34.0),
        (39.5, 47.0),
        (53.0, 29.5),
        (46.0, 29.5),
        (51.0, 19.0),
    ]
    sc.poly(bolt_points, OUTLINE, OUTLINE, 3.2)
    sc.poly(bolt_points, YELLOW_LIGHT, YELLOW_DARK, 0.8)
    sc.poly(
        [(46.2, 23.0), (40.2, 32.0), (45.0, 32.0), (43.2, 39.0), (49.8, 30.5), (44.8, 30.5)],
        (255, 231, 137, 255),
    )
    return sc.downsample()


def draw_tech_background(sc: Scene) -> None:
    sc.rect(
        (10, 10, 246, 246),
        STEEL_DARK,
        30,
        OUTLINE,
        3.0,
        gradient=((39, 55, 63, 255), (13, 22, 28, 255)),
    )
    sc.rect((16, 16, 240, 240), None, 25, (83, 104, 111, 255), 1.4)
    sc.rect((21, 21, 235, 235), None, 21, (43, 151, 158, 90), 0.8)

    # Technical grid, clipped by its own rounded badge mask.
    mask = Image.new("L", sc.image.size, 0)
    p0 = sc.p((18, 18))
    p1 = sc.p((238, 238))
    ImageDraw.Draw(mask).rounded_rectangle(
        (p0[0], p0[1], p1[0], p1[1]), radius=23 * sc.ss, fill=255
    )
    grid = Image.new("RGBA", sc.image.size)
    gd = ImageDraw.Draw(grid)
    for x in range(32, 232, 20):
        a, b = sc.p((x, 24)), sc.p((x, 232))
        gd.line((a, b), fill=(78, 137, 145, 30), width=sc.width_px(0.7))
    for y in range(32, 232, 20):
        a, b = sc.p((24, y)), sc.p((232, y))
        gd.line((a, b), fill=(78, 137, 145, 30), width=sc.width_px(0.7))
    grid.putalpha(ImageChops.multiply(grid.getchannel("A"), mask))
    sc.image.alpha_composite(grid)

    # Concentric power-grid halo behind the cabinet.
    sc.ellipse((128, 112), (91, 82), None, (41, 167, 174, 55), 1.0)
    sc.arc((35, 25, 221, 205), 196, 344, (56, 208, 213, 85), 1.5)
    sc.arc((47, 37, 209, 193), 16, 154, (218, 164, 39, 70), 1.1)

    for x, y in ((34, 34), (222, 34), (34, 222), (222, 222)):
        bolt(sc, x, y, 3.0)
    # Yellow corner dashes echo industrial safety markings.
    for x, y, dx in ((29, 52, 0), (227, 204, 0), (52, 227, 1), (204, 29, 1)):
        if dx:
            sc.line([(x - 9, y), (x + 9, y)], YELLOW, 2.2)
        else:
            sc.line([(x, y - 9), (x, y + 9)], YELLOW, 2.2)


def draw_tech_waveform(sc: Scene) -> None:
    sc.rect((31, 198, 225, 226), (9, 23, 29, 220), 7, (54, 100, 106, 180), 0.9)
    sc.line([(40, 213), (216, 213)], (32, 83, 88, 180), 0.7)
    points = [
        (41, 213),
        (57, 213),
        (64, 207),
        (72, 219),
        (81, 202),
        (91, 213),
        (108, 213),
        (116, 208),
        (124, 217),
        (133, 199),
        (143, 213),
        (160, 213),
        (168, 207),
        (176, 218),
        (185, 204),
        (194, 213),
        (215, 213),
    ]
    sc.line(points, (24, 103, 111, 220), 3.0)
    sc.line(points, CYAN, 1.45)
    for x, y in ((57, 213), (108, 213), (160, 213), (215, 213)):
        sc.ellipse((x, y), 2.0, CYAN_LIGHT, CYAN_DARK, 0.6)
    # Small power-node bars at either end, no lettering.
    for i in range(3):
        sc.rect((43 + i * 4, 219 - i * 2, 45 + i * 4, 221), CYAN_DARK, 0.4)
        sc.rect((201 + i * 4, 219 - (2 - i) * 2, 203 + i * 4, 221), YELLOW, 0.4)


def render_technology() -> Image.Image:
    sc = Scene(256, 256, supersample=4)
    draw_tech_background(sc)
    sc.set_transform(0.88, 17.0, 20.0)
    draw_cabinet(sc, 0)
    sc.set_transform()
    draw_tech_waveform(sc)
    return sc.downsample()


# ---------------------------------------------------------------------------
# Wreckage


def render_remnants() -> Image.Image:
    sc = Scene(256, 224, supersample=4)
    rng = random.Random(90210)

    # Irregular scorch and pooled grime beneath the fallen cabinet.
    scorch = [(48, 151), (69, 132), (105, 128), (143, 132), (181, 143), (207, 164),
              (194, 184), (157, 195), (107, 196), (65, 185), (39, 169)]
    sc.poly(scorch, (13, 18, 19, 90))
    sc.ellipse((126, 166), (82, 25), (9, 13, 14, 105))
    for _ in range(24):
        x = rng.uniform(45, 205)
        y = rng.uniform(146, 191)
        rx = rng.uniform(2, 9)
        ry = rng.uniform(1, 4)
        sc.ellipse((x, y), (rx, ry), (18, 22, 21, rng.randint(35, 85)))

    # Broken feet and detached structural members.
    sc.poly([(44, 142), (64, 135), (72, 146), (52, 155)], BLACK_METAL, OUTLINE, 1.4)
    sc.poly([(177, 165), (202, 153), (209, 164), (185, 178)], STEEL_DARK, OUTLINE, 1.3)

    # Main cabinet tub, tilted and split open.
    tub = [(58, 107), (145, 87), (184, 119), (174, 166), (82, 184), (48, 153)]
    sc.poly(tub, (35, 45, 49, 255), OUTLINE, 2.3,
            gradient=((68, 80, 84, 255), (24, 32, 36, 255)))
    inner = [(68, 115), (140, 98), (171, 123), (163, 155), (85, 171), (59, 148)]
    sc.poly(inner, (14, 20, 23, 255), (24, 31, 34, 255), 1.2)
    # Bent internal ribs and snapped copper bus bars.
    for i in range(4):
        sc.line([(76 + i * 19, 121 - i * 3), (83 + i * 18, 160 - i * 4)], STEEL_MID, 3.0)
    sc.line([(83, 130), (119, 121), (146, 135)], COPPER_DARK, 5.0)
    sc.line([(84, 128), (119, 119), (145, 133)], COPPER_LIGHT, 1.5)
    sc.line([(112, 151), (139, 143), (158, 149)], COPPER, 4.0)
    sc.line([(141, 135), (151, 126), (158, 128)], COPPER_LIGHT, 2.0)

    # Detached front/fan panel lies across the tub at a sharp angle.
    panel = [(72, 76), (151, 61), (177, 128), (96, 148)]
    sc.poly(panel, STEEL, OUTLINE, 2.1,
            gradient=((83, 96, 100, 255), (39, 50, 55, 255)))
    sc.line([(77, 80), (149, 67)], EDGE, 1.0)
    # Cracked instrument cassette.
    screen = [(84, 84), (115, 78), (121, 94), (90, 101)]
    sc.poly(screen, BLACK_METAL, OUTLINE_SOFT, 1.0)
    sc.poly([(88, 86), (112, 82), (116, 92), (92, 97)], SCREEN)
    sc.line([(102, 83), (98, 89), (104, 91), (99, 96)], (83, 111, 112, 255), 0.8)
    # One surviving fan ring and one torn-open empty well.
    sc.ellipse((119, 119), (22, 19), BLACK_METAL, STEEL_LIGHT, 1.3)
    for j in range(5):
        a = j * math.tau / 5 + 0.4
        points = [
            (119, 119),
            (119 + math.cos(a - 0.25) * 15, 119 + math.sin(a - 0.25) * 13),
            (119 + math.cos(a) * 17, 119 + math.sin(a) * 14),
            (119 + math.cos(a + 0.28) * 7, 119 + math.sin(a + 0.28) * 6),
        ]
        sc.poly(points, STEEL_LIGHT, OUTLINE_SOFT, 0.6)
    sc.ellipse((119, 119), 4.2, STEEL_DARK, OUTLINE, 0.8)
    torn = [(143, 88), (158, 84), (168, 111), (153, 116), (146, 106), (151, 99)]
    sc.poly(torn, (18, 25, 28, 255), OUTLINE, 1.2)
    for j in range(3):
        sc.line([(149 + j * 5, 91 + j), (155 + j * 3, 108 + j)], STEEL_LIGHT, 1.0)

    # Faded hazard strip, broken into separate painted fragments.
    hazard_poly(sc, [(99, 134), (160, 121), (164, 130), (103, 143)], spacing=10)

    # Scorched paint and impact scratches.
    sc.line([(82, 111), (92, 118), (88, 128)], (15, 20, 21, 210), 1.4)
    sc.line([(137, 72), (132, 82), (139, 86)], (17, 23, 25, 220), 1.2)
    for _ in range(15):
        x = rng.uniform(72, 166)
        y = rng.uniform(78, 141)
        sc.line(
            [(x, y), (x + rng.uniform(3, 10), y + rng.uniform(-3, 3))],
            (190, 197, 188, rng.randint(25, 55)),
            0.5,
        )

    # Loose fan, copper coil, circuit fragments, screws, and a bent panel.
    sc.ellipse((188, 166), (18, 14), (18, 25, 28, 255), STEEL_LIGHT, 1.2)
    sc.ellipse((188, 166), (13, 10), BLACK_METAL, OUTLINE, 0.9)
    for j in range(6):
        a = j * math.tau / 6.0
        sc.line(
            [(188, 166), (188 + math.cos(a) * 12, 166 + math.sin(a) * 9)],
            STEEL_MID,
            1.7,
        )
    sc.ellipse((188, 166), 3.5, STEEL_LIGHT, OUTLINE, 0.8)
    for j in range(4):
        sc.arc((160 + j * 2, 174 - j, 181 + j * 2, 190 - j), 10, 330, COPPER, 1.3)
    sc.poly([(48, 177), (67, 171), (78, 181), (58, 188)], (30, 43, 47, 255), OUTLINE, 1.0)
    sc.rect((55, 178, 68, 183), (24, 83, 76, 255), 0.8)
    for x, y in ((42, 164), (76, 193), (199, 187), (211, 151), (152, 194)):
        bolt(sc, x, y, 1.8)
        sc.line([(x + 3, y + 1), (x + 8, y + 3)], STEEL_LIGHT, 0.8)

    return sc.downsample()


# ---------------------------------------------------------------------------
# Shadow and glow composition


def render_shadow(body: Image.Image) -> Image.Image:
    w, h = body.size
    alpha = body.getchannel("A")
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    def silhouette(opacity: int, blur: float, offset: tuple[int, int]) -> None:
        nonlocal canvas
        layer = Image.new("RGBA", (w, h), (7, 11, 13, 0))
        layer.putalpha(alpha.point(lambda a: round(a * opacity / 255)))
        if blur > 0:
            layer = layer.filter(ImageFilter.GaussianBlur(blur))
        canvas.alpha_composite(layer, offset)

    # Both passes fall toward the lower right; the soft pass is deliberately broad.
    silhouette(105, 8.0, (31, 25))
    silhouette(105, 3.0, (15, 13))
    return canvas


def render_glow(frame: int) -> Image.Image:
    sc = Scene(256, 224, supersample=4)
    draw_power_details(sc, frame, emit_only=True)
    core = sc.downsample()
    halo = core.filter(ImageFilter.GaussianBlur(3.2))
    tight = core.filter(ImageFilter.GaussianBlur(0.8))
    output = Image.new("RGBA", core.size, (0, 0, 0, 0))
    output.alpha_composite(halo)
    output.alpha_composite(halo)
    output.alpha_composite(tight)
    output.alpha_composite(core)
    return output


# ---------------------------------------------------------------------------
# Output and validation


def save(image: Image.Image, relative: Path) -> None:
    destination = ROOT / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    image.save(destination, format="PNG", optimize=True)
    bbox = image.getchannel("A").getbbox()
    print(f"{relative.as_posix()}: {image.width}x{image.height}, alpha-bbox={bbox}")


def main() -> None:
    ICONS.mkdir(parents=True, exist_ok=True)
    TECH.mkdir(parents=True, exist_ok=True)
    ENTITY.mkdir(parents=True, exist_ok=True)

    save(render_icon(), Path("graphics/icons/power-grid-load-tester.png"))
    save(render_technology(), Path("graphics/technology/power-grid-load-tester.png"))

    # 512x448 static plates: 2x supersampled design density.
    body_large_sc = build_body_surface(512, 448, ss=2, design_scale=2.0)
    body_large = body_large_sc.downsample()
    base_large_sc = Scene(512, 448, supersample=2, scale=2.0)
    base_large_sc.image = body_large_sc.image.copy()
    draw_dynamic(base_large_sc, 0)
    save(base_large_sc.downsample(), Path("graphics/entity/load-tester-base.png"))
    save(render_shadow(body_large), Path("graphics/entity/load-tester-shadow.png"))

    frames: list[Image.Image] = []
    glow_frames: list[Image.Image] = []
    body_small_sc = build_body_surface(256, 224, ss=4, design_scale=1.0)
    for frame in range(8):
        sc = Scene(256, 224, supersample=4)
        sc.image = body_small_sc.image.copy()
        draw_dynamic(sc, frame)
        frames.append(sc.downsample())
        glow_frames.append(render_glow(frame))

    animation = Image.new("RGBA", (2048, 224), (0, 0, 0, 0))
    glow = Image.new("RGBA", (2048, 224), (0, 0, 0, 0))
    for i, (frame, emission) in enumerate(zip(frames, glow_frames)):
        animation.alpha_composite(frame, (i * 256, 0))
        glow.alpha_composite(emission, (i * 256, 0))
    save(animation, Path("graphics/entity/load-tester-animation.png"))
    save(glow, Path("graphics/entity/load-tester-glow.png"))
    save(render_remnants(), Path("graphics/entity/load-tester-remnants.png"))

    expected = {
        Path("graphics/icons/power-grid-load-tester.png"): (64, 64),
        Path("graphics/technology/power-grid-load-tester.png"): (256, 256),
        Path("graphics/entity/load-tester-shadow.png"): (512, 448),
        Path("graphics/entity/load-tester-base.png"): (512, 448),
        Path("graphics/entity/load-tester-animation.png"): (2048, 224),
        Path("graphics/entity/load-tester-glow.png"): (2048, 224),
        Path("graphics/entity/load-tester-remnants.png"): (256, 224),
    }
    for relative, size in expected.items():
        path = ROOT / relative
        assert path.is_file() and path.stat().st_size > 0, f"missing: {path}"
        with Image.open(path) as image:
            image.load()
            assert image.format == "PNG", f"not PNG: {path}"
            assert image.size == size, f"bad size: {path}: {image.size} != {size}"
            assert image.mode == "RGBA", f"bad mode: {path}: {image.mode}"
            assert image.getchannel("A").getbbox() is not None, f"fully transparent: {path}"

    # Every animation cell and every glow cell must contain artwork.
    with Image.open(ROOT / "graphics/entity/load-tester-animation.png") as sheet:
        for i in range(8):
            cell = sheet.crop((i * 256, 0, (i + 1) * 256, 224))
            assert cell.getchannel("A").getbbox() is not None, f"empty animation frame {i}"
    with Image.open(ROOT / "graphics/entity/load-tester-glow.png") as sheet:
        for i in range(8):
            cell = sheet.crop((i * 256, 0, (i + 1) * 256, 224))
            assert cell.getchannel("A").getbbox() is not None, f"empty glow frame {i}"

    print(f"Verified {len(expected)} PNG files; all dimensions and alpha channels pass.")


if __name__ == "__main__":
    main()
