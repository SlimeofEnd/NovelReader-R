#!/usr/bin/env python3
"""Generate original clean-room launcher icons for NovelReader-R."""

from __future__ import annotations

import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
CANVAS = 1024


def render_master_icon(*, rounded_transparent: bool = False) -> Image.Image:
    """Render a 1024x1024 warm espresso & amber cloth-bound book emblem."""
    bg_color = (23, 19, 15, 255)  # #17130F
    outer_glow = (43, 33, 24, 255)
    amber_main = (212, 163, 106, 255)  # #D4A36A
    amber_light = (232, 193, 140, 255)
    amber_spine = (146, 102, 54, 255)
    spine_crease = (92, 62, 31, 255)
    parchment = (244, 234, 216, 255)  # #F4EAD8
    parchment_edge = (218, 203, 178, 255)
    ribbon = (178, 69, 52, 255)  # warm terracotta ribbon
    ink = (26, 21, 16, 255)

    img = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    if rounded_transparent:
        draw.rounded_rectangle(
            [32, 32, CANVAS - 32, CANVAS - 32],
            radius=210,
            fill=bg_color,
        )
    else:
        draw.rectangle([0, 0, CANVAS, CANVAS], fill=bg_color)

    # Subtle warm radial vignette circle
    draw.ellipse([112, 96, 912, 896], fill=outer_glow)
    draw.ellipse([182, 166, 842, 826], fill=(54, 41, 29, 255))

    # Drop shadow beneath book
    draw.rounded_rectangle([244, 202, 804, 868], radius=56, fill=(10, 8, 6, 180))

    # Back cover edge (gives hardcover thickness)
    draw.rounded_rectangle([226, 174, 790, 844], radius=52, fill=spine_crease)

    # Parchment page block peeking at bottom/right
    draw.rounded_rectangle([258, 196, 774, 822], radius=38, fill=parchment)
    for y in range(772, 816, 12):
        draw.line([(294, y), (748, y)], fill=parchment_edge, width=3)

    # Front cloth cover
    draw.rounded_rectangle([226, 170, 766, 782], radius=48, fill=amber_main)
    # Soft top sheen highlight
    draw.rounded_rectangle([232, 176, 760, 290], radius=44, fill=amber_light)
    draw.rectangle([232, 232, 760, 310], fill=amber_main)

    # Left spine band + subtle vertical crease
    draw.rounded_rectangle([226, 170, 318, 782], radius=44, fill=amber_spine)
    draw.rectangle([282, 170, 318, 782], fill=amber_spine)
    draw.rectangle([318, 174, 330, 778], fill=spine_crease)
    draw.line([(336, 184), (336, 768)], fill=(238, 203, 152, 120), width=4)

    # Minimal terracotta bookmark ribbon hanging below cover
    draw.polygon(
        [(638, 768), (696, 768), (696, 876), (667, 846), (638, 876)],
        fill=ribbon,
    )

    # Framed cover deboss border
    draw.rounded_rectangle(
        [372, 240, 718, 706],
        radius=26,
        outline=(118, 82, 43, 255),
        width=6,
    )

    # Stylized minimal reading lines / emblem + crisp "R" monogram
    font = None
    for candidate in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ):
        if os.path.exists(candidate):
            font = ImageFont.truetype(candidate, 290)
            break
    if font is None:
        font = ImageFont.load_default()

    letter = "R"
    bbox = draw.textbbox((0, 0), letter, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = 545 - tw // 2 - bbox[0]
    ty = 438 - th // 2 - bbox[1]
    draw.text((tx, ty + 4), letter, fill=(244, 214, 171, 140), font=font)
    draw.text((tx, ty), letter, fill=ink, font=font)

    # Two subtle ruled lines beneath monogram
    draw.rounded_rectangle([430, 610, 660, 624], radius=7, fill=ink)
    draw.rounded_rectangle([474, 646, 616, 658], radius=6, fill=(76, 54, 30, 255))

    return img


def save_resized(master: Image.Image, path: Path, size: tuple[int, int], *, rgb: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    out = master.resize(size, Image.Resampling.LANCZOS)
    if rgb:
        out = out.convert("RGB")
    out.save(path)


def main() -> None:
    square = render_master_icon(rounded_transparent=False)
    rounded = render_master_icon(rounded_transparent=True)

    # Linux / packaging icon
    save_resized(rounded, ROOT / "packaging/assets/novel-reader-r.png", (512, 512))

    # Windows multi-size ICO
    win_ico = ROOT / "windows/runner/resources/app_icon.ico"
    win_ico.parent.mkdir(parents=True, exist_ok=True)
    rounded.save(
        win_ico,
        format="ICO",
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
    )

    # Android mipmaps
    for folder, px in [
        ("mipmap-mdpi", 48),
        ("mipmap-hdpi", 72),
        ("mipmap-xhdpi", 96),
        ("mipmap-xxhdpi", 144),
        ("mipmap-xxxhdpi", 192),
    ]:
        save_resized(
            rounded,
            ROOT / f"android/app/src/main/res/{folder}/ic_launcher.png",
            (px, px),
        )

    # Web icons
    save_resized(rounded, ROOT / "web/favicon.png", (32, 32))
    save_resized(square, ROOT / "web/icons/Icon-192.png", (192, 192), rgb=True)
    save_resized(square, ROOT / "web/icons/Icon-512.png", (512, 512), rgb=True)
    save_resized(square, ROOT / "web/icons/Icon-maskable-192.png", (192, 192))
    save_resized(square, ROOT / "web/icons/Icon-maskable-512.png", (512, 512))

    # iOS AppIcon set (RGB, no alpha channel)
    ios_specs = [
        ("Icon-App-20x20@1x.png", 20),
        ("Icon-App-20x20@2x.png", 40),
        ("Icon-App-20x20@3x.png", 60),
        ("Icon-App-29x29@1x.png", 29),
        ("Icon-App-29x29@2x.png", 58),
        ("Icon-App-29x29@3x.png", 87),
        ("Icon-App-40x40@1x.png", 40),
        ("Icon-App-40x40@2x.png", 80),
        ("Icon-App-40x40@3x.png", 120),
        ("Icon-App-60x60@2x.png", 120),
        ("Icon-App-60x60@3x.png", 180),
        ("Icon-App-76x76@1x.png", 76),
        ("Icon-App-76x76@2x.png", 152),
        ("Icon-App-83.5x83.5@2x.png", 167),
        ("Icon-App-1024x1024@1x.png", 1024),
    ]
    ios_dir = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for name, px in ios_specs:
        save_resized(square, ios_dir / name, (px, px), rgb=True)

    print("Generated all NovelReader-R platform icons successfully.")


if __name__ == "__main__":
    main()
