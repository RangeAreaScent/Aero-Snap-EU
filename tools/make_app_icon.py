#!/usr/bin/env python3
"""Generate the Aero Snap (EU) app icon family (primary + alternates).

Design philosophy: clean and minimal — solid background with a
centered three-capsule airplane silhouette, set against a low-opacity
ring of 12 EU stars that establishes the EU identity without
overwhelming the silhouette. The primary uses iOS system blue; each
alternate matches one premium theme's outer background so it
visually belongs to the active theme.

Phase 3 (2026-06-03): EU stars ring added to differentiate from the
US/FAA sibling. Same airplane geometry, EU-blue + 12-star halo.

Run:
    python3 tools/make_app_icon.py

Output:
    AeroSnapEU/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png        (primary)
    AeroSnapEU/Assets.xcassets/AppIconSkyBlue.appiconset/...              (alternates)
    AeroSnapEU/Assets.xcassets/AppIconPeachPink.appiconset/...
    AeroSnapEU/Assets.xcassets/AppIconDeepCharcoal.appiconset/...
    AeroSnapEU/Assets.xcassets/AppIconBlueberry.appiconset/...

Each appiconset's Contents.json is created (overwritten) so the
asset catalog references the freshly-generated PNG by filename.
"""
from __future__ import annotations
import json
import math
from dataclasses import dataclass
from pathlib import Path
from PIL import Image, ImageDraw

SIZE = 1024
CENTER = SIZE // 2
ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "AeroSnapEU/Assets.xcassets"


@dataclass(frozen=True)
class IconVariant:
    """One icon in the family.

    appiconset = the folder name under Assets.xcassets (also the
    alternateIconName passed to UIApplication.setAlternateIconName).
    """
    appiconset: str
    background: tuple[int, int, int, int]
    plane_color: tuple[int, int, int, int]
    star_color: tuple[int, int, int, int]


# Primary uses iOS system blue (#0A84FF). Alternates use each premium
# theme's outer background hex from AppTheme.swift, with the airplane
# tinted to the theme's outerForeground color (white on light themes,
# warm ivory on dark themes) so the silhouette always reads cleanly.
WHITE = (255, 255, 255, 255)
IVORY = (245, 237, 224, 255)   # #F5EDE0 — matches AppTheme dark outerForeground

# EU stars use the canonical EU-flag yellow (#FFCC00) on dark backgrounds.
# On lighter backgrounds we tone them down to a warmer cream so they
# read as a halo rather than a busy field. Opacity is applied at render
# time so the silhouette always wins visually.
EU_GOLD       = (0xFF, 0xCC, 0x00, 255)
WARM_CREAM    = (0xFF, 0xE8, 0xA0, 255)

VARIANTS = [
    IconVariant("AppIcon.appiconset",              (0x0A, 0x3E, 0x90, 255), WHITE, EU_GOLD),
    IconVariant("AppIconSkyBlue.appiconset",       (0xC9, 0xD3, 0xDE, 255), WHITE, WARM_CREAM),
    IconVariant("AppIconPeachPink.appiconset",     (0xEA, 0xC3, 0xB7, 255), WHITE, WARM_CREAM),
    IconVariant("AppIconDeepCharcoal.appiconset",  (0x0A, 0x08, 0x08, 255), IVORY, EU_GOLD),
    IconVariant("AppIconBlueberry.appiconset",     (0x14, 0x1E, 0x2D, 255), IVORY, EU_GOLD),
]


def _five_point_star(draw: ImageDraw.ImageDraw,
                     cx: float, cy: float, r_outer: float,
                     color: tuple[int, int, int, int]) -> None:
    """Draw a 5-point star centred at (cx, cy) with outer radius r_outer.
    EU flag stars are upright (one point straight up)."""
    r_inner = r_outer * 0.42  # canonical EU star inner/outer ratio
    pts = []
    for i in range(10):
        r = r_outer if i % 2 == 0 else r_inner
        # Start at -π/2 so the first point is straight up.
        theta = -math.pi / 2 + i * math.pi / 5
        pts.append((cx + r * math.cos(theta),
                    cy + r * math.sin(theta)))
    draw.polygon(pts, fill=color)


def _capsule(draw: ImageDraw.ImageDraw,
             cx: int, cy: int, width: int, height: int,
             color: tuple[int, int, int, int]) -> None:
    draw.rounded_rectangle(
        [cx - width // 2, cy - height // 2,
         cx + width // 2, cy + height // 2],
        radius=height // 2,
        fill=color,
    )


def render(variant: IconVariant) -> Image.Image:
    """Render one icon: solid background + low-opacity EU stars halo +
    airplane silhouette on top. Same geometry across all variants;
    only the colors change."""
    img = Image.new("RGBA", (SIZE, SIZE), variant.background)

    # EU stars halo — 12 stars on a circle of radius ~360 px centred at
    # the icon centre. Stars sit BEHIND the airplane silhouette at low
    # opacity so they read as identity, not noise.
    halo_alpha = 95  # ~37% — visible but not competing with the plane
    star_color = variant.star_color[:3] + (halo_alpha,)
    halo = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    halo_draw = ImageDraw.Draw(halo)
    halo_radius = 380
    star_outer = 54
    for i in range(12):
        theta = -math.pi / 2 + i * (2 * math.pi / 12)
        cx_s = CENTER + halo_radius * math.cos(theta)
        cy_s = CENTER + halo_radius * math.sin(theta)
        _five_point_star(halo_draw, cx_s, cy_s, star_outer, star_color)
    img.alpha_composite(halo)

    # Airplane silhouette
    plane = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(plane)
    cx = CENTER

    # Fuselage
    _capsule(draw, cx, CENTER + 12, 124, 778, variant.plane_color)
    # Wings
    _capsule(draw, cx, 540,         780, 138, variant.plane_color)
    # H-stab
    _capsule(draw, cx, 845,         320, 86,  variant.plane_color)

    img.alpha_composite(plane)
    return img


def write_appiconset(variant: IconVariant) -> Path:
    appiconset_dir = ASSETS / variant.appiconset
    appiconset_dir.mkdir(parents=True, exist_ok=True)

    # Filename derived from the appiconset (drop ".appiconset" suffix
    # and add "-1024.png") so file references stay deterministic.
    base = variant.appiconset.removesuffix(".appiconset")
    png_name = f"{base}-1024.png"

    img = render(variant)
    img.save(appiconset_dir / png_name, format="PNG", optimize=True)

    contents = {
        "images": [
            {
                "filename": png_name,
                "idiom": "universal",
                "platform": "ios",
                "size": "1024x1024",
            }
        ],
        "info": {"author": "xcode", "version": 1},
    }
    (appiconset_dir / "Contents.json").write_text(
        json.dumps(contents, indent=2) + "\n"
    )
    return appiconset_dir / png_name


def write_preview_imageset(variant: IconVariant) -> Path:
    """Also write the icon as a regular Image Set, so the in-app
    AppIconPickerSheet can render a preview thumbnail. The compiled
    appiconset PNGs live inside Assets.car and aren't accessible via
    UIImage(named:), so we need a parallel preview asset."""
    base = variant.appiconset.removesuffix(".appiconset")
    preview_dir = ASSETS / f"{base}Preview.imageset"
    preview_dir.mkdir(parents=True, exist_ok=True)

    png_name = f"{base}-1024.png"
    img = render(variant)
    img.save(preview_dir / png_name, format="PNG", optimize=True)

    contents = {
        "images": [
            {"filename": png_name, "idiom": "universal", "scale": "1x"},
            {"idiom": "universal", "scale": "2x"},
            {"idiom": "universal", "scale": "3x"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    (preview_dir / "Contents.json").write_text(
        json.dumps(contents, indent=2) + "\n"
    )
    return preview_dir / png_name


def main() -> None:
    for v in VARIANTS:
        out = write_appiconset(v)
        size_kb = out.stat().st_size // 1024
        print(f"[icon] {out.relative_to(ROOT)} ({size_kb} KB)")
        preview = write_preview_imageset(v)
        print(f"[icon] {preview.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
