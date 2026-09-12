#!/usr/bin/env python3
"""Composite a monochrome brand glyph onto a rounded, colored 1024x1024 app-icon tile."""
import sys
from PIL import Image, ImageDraw, ImageOps

SIZE = 1024
CORNER = int(SIZE * 0.2237)  # macOS Big Sur squircle-ish corner radius


def make_tile(glyph_path, out_path, bg, glyph_color, inset=0.24, bezel=None):
    # rounded background tile
    tile = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    mask = Image.new("L", (SIZE, SIZE), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, SIZE - 1, SIZE - 1], radius=CORNER, fill=255)
    bg_layer = Image.new("RGBA", (SIZE, SIZE), bg)
    tile = Image.composite(bg_layer, tile, mask)

    # colored bezel ring (drawn inside the rounded edge) for quick ID
    if bezel is not None:
        bw = int(SIZE * 0.055)  # bezel thickness
        dr = ImageDraw.Draw(tile)
        half = bw // 2
        dr.rounded_rectangle(
            [half, half, SIZE - 1 - half, SIZE - 1 - half],
            radius=max(1, CORNER - half), outline=bezel, width=bw,
        )

    # load glyph, recolor it to glyph_color using its alpha (glyphs are black-on-transparent)
    g = Image.open(glyph_path).convert("RGBA")
    # build alpha from luminance: dark pixels = opaque glyph
    r, gg, b, a = g.split()
    gray = ImageOps.grayscale(g.convert("RGB"))
    # dark (low value) -> high alpha
    glyph_alpha = gray.point(lambda v: 255 - v)
    # combine with existing alpha so transparent stays transparent
    glyph_alpha = Image.composite(glyph_alpha, Image.new("L", g.size, 0), a)

    solid = Image.new("RGBA", g.size, glyph_color)
    solid.putalpha(glyph_alpha)

    # resize glyph to fit inside the inset area
    target = int(SIZE * (1 - 2 * inset))
    solid = solid.resize((target, target), Image.LANCZOS)
    off = (SIZE - target) // 2
    tile.alpha_composite(solid, (off, off))

    tile.save(out_path)
    print(f"wrote {out_path}  bg={bg} glyph={glyph_color}")


if __name__ == "__main__":
    # brand: (glyph, out, bg color, glyph color, inset, bezel color)
    brands = [
        # Kiro — near-black tile, white ghost, purple bezel
        ("icons/kiro.png",    "icons/kiro-tile.png",    (18, 18, 20, 255),   (255, 255, 255, 255), 0.26, (138, 92, 246, 255)),
        # Codex / OpenAI — white tile, black mark, teal bezel
        ("icons/codex.png",   "icons/codex-tile.png",   (255, 255, 255, 255),(16, 16, 16, 255),    0.24, (16, 185, 164, 255)),
        # Copilot — dark tile, white mark, amber bezel
        ("icons/copilot.png", "icons/copilot-tile.png", (13, 17, 23, 255),   (255, 255, 255, 255), 0.24, (245, 158, 11, 255)),
    ]
    for glyph, out, bg, gc, inset, bezel in brands:
        make_tile(glyph, out, bg, gc, inset, bezel)
