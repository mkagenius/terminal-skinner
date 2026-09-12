#!/usr/bin/env python3
"""
make-statusitem.py <glyph.png> <out.tiff>

Build a macOS menu-bar status-item image from a monochrome brand glyph.

Menu-bar icons are TEMPLATE images: a solid black shape on a transparent
background. macOS ignores the color and tints the shape (dark in light menu
bar, light in dark menu bar) using the alpha channel. So we render the glyph
as pure black with its silhouette preserved in alpha.

Geometry matches iTerm2's original StatusItem: ~18px tall glyph, in a 28x16
(1x) / 56x32 (2x) canvas, saved as a multi-page TIFF.
"""
import sys
from PIL import Image, ImageOps

# base (1x) canvas — iTerm's StatusItem is 28x16 @1x (56x32 @2x)
CANVAS_1X = (28, 16)
GLYPH_H_1X = 15  # glyph height at 1x; leaves ~1px padding top/bottom


def build_page(glyph, scale):
    cw, ch = CANVAS_1X[0] * scale, CANVAS_1X[1] * scale
    gh = GLYPH_H_1X * scale

    g = glyph.convert("RGBA")
    # alpha silhouette: dark pixels -> opaque; combine with source alpha
    _, _, _, a = g.split()
    gray = ImageOps.grayscale(g.convert("RGB"))
    sil = gray.point(lambda v: 255 - v)
    sil = Image.composite(sil, Image.new("L", g.size, 0), a)

    # scale to target glyph height, keep aspect
    ratio = gh / g.height
    gw = max(1, int(g.width * ratio))
    sil = sil.resize((gw, gh), Image.LANCZOS)

    # pure-black template shape with the silhouette as alpha
    shape = Image.new("RGBA", (gw, gh), (0, 0, 0, 255))
    shape.putalpha(sil)

    page = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    page.alpha_composite(shape, ((cw - gw) // 2, (ch - gh) // 2))
    return page


def main(glyph_path, out_path):
    glyph = Image.open(glyph_path)
    p1 = build_page(glyph, 1)
    p2 = build_page(glyph, 2)
    # save as multi-page TIFF (1x first, 2x second) — matches iTerm layout.
    # set dpi so the reader knows the 2x page is @2x.
    p1.save(out_path, format="TIFF", save_all=True, append_images=[p2],
            compression="tiff_lzw")
    print(f"wrote {out_path}  ({p1.size} + {p2.size})")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("usage: make-statusitem.py <glyph.png> <out.tiff>", file=sys.stderr)
        sys.exit(2)
    main(sys.argv[1], sys.argv[2])
