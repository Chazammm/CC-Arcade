"""Render a dump from scripts/arcade_preview.lua as a Pocket screenshot.

usage: python3 scripts/arcade_preview.py dump.txt out.png [scale]
"""
import sys
from PIL import Image, ImageDraw, ImageFont

PALETTE = ["f0f0f0", "f2b233", "e57fd8", "99b2f2", "dede6c", "7fcc19", "f2b2cc", "4c4c4c",
           "999999", "4c99b2", "b266e5", "3366cc", "7f664c", "57a64e", "cc4c4c", "111111"]


def main(src, dst, scale=3):
    pal = [tuple(int(p[i:i + 2], 16) for i in (0, 2, 4)) for p in PALETTE]
    rows = []
    for line in open(src):
        parts = line.split()
        if parts[0] == "P":
            pal[int(parts[1], 16)] = tuple(int(parts[2][i:i + 2], 16) for i in (0, 2, 4))
        else:
            rows.append(parts)
    cw, ch = 6 * scale, 9 * scale
    width = len(rows[0][1])
    img = Image.new("RGB", (width * cw, len(rows) * ch))
    draw = ImageDraw.Draw(img)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf", 8 * scale)
    for y, (chars, fg, bg) in enumerate(rows):
        for x in range(width):
            code = int(chars[2 * x:2 * x + 2], 16)
            f, b = pal[int(fg[x], 16)], pal[int(bg[x], 16)]
            x0, y0 = x * cw, y * ch
            draw.rectangle([x0, y0, x0 + cw - 1, y0 + ch - 1], fill=b)
            if 128 <= code < 160:
                bits = code - 128
                for i in range(6):
                    on = i < 5 and bits >> i & 1
                    sx, sy = i % 2, i // 2
                    draw.rectangle([x0 + sx * 3 * scale, y0 + sy * 3 * scale,
                                    x0 + (sx + 1) * 3 * scale - 1, y0 + (sy + 1) * 3 * scale - 1],
                                   fill=f if on else b)
            elif code > 32:
                draw.text((x0 + cw // 2, y0 + ch // 2), chr(code), fill=f, font=font, anchor="mm")
    img.save(dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 3)
