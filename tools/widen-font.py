"""Widen a TTF horizontally by scaling glyph outlines and advance widths.

Used for Bai Jamjuree Bold -> number.ttf: at 1080p the parameter-bar numerals in
FFXIV are much wider than their height, and the stock Bai advances measure
~0.60em against a ~0.71em cap height. Scaling x by 1.55 (outlines and advances,
y unchanged) lands the digit ink ratios on the reference (8: 1.28, 7: 1.14,
0: 1.25 wide-to-tall). The derivative is renamed "Bai Jamjuree Wide"; it stays
under the SIL Open Font License 1.1 like the original.

Usage: python widen-font.py <input.ttf> <output.ttf> [factor]
Requires fontTools (pip install fonttools).
"""
import sys

from fontTools.pens.transformPen import TransformPointPen
from fontTools.pens.ttGlyphPen import TTGlyphPointPen
from fontTools.ttLib import TTFont


def widen(src, dst, factor):
    orig = TTFont(src)
    font = TTFont(src)
    if "glyf" not in font:
        raise SystemExit(f"{src}: not a glyf-flavoured TTF (CFF fonts are not supported)")
    oglyf, glyf, hmtx = orig["glyf"], font["glyf"], font["hmtx"]
    glyph_set = orig.getGlyphSet()
    for name in orig.getGlyphOrder():
        pen = TTGlyphPointPen(glyph_set)
        oglyf[name].drawPoints(TransformPointPen(pen, (factor, 0, 0, 1, 0, 0)), oglyf)
        new = pen.glyph()
        glyf[name] = new
        adv, _lsb = hmtx[name]
        new.recalcBounds(glyf)
        hmtx[name] = (round(adv * factor), round(getattr(new, "xMin", 0) or 0))
    try:
        names = font["name"]
        for rec in list(names.names):
            if rec.nameID in (1, 4, 6, 16, 17):
                txt = rec.toUnicode()
                new_txt = txt.replace("Bai Jamjuree", "Bai Jamjuree Wide").replace(
                    "BaiJamjuree", "BaiJamjureeWide"
                )
                if new_txt != txt:
                    names.setName(
                        new_txt, rec.nameID,
                        platformID=rec.platformID, platEncID=rec.platEncID, langID=rec.langID,
                    )
    except Exception as e:  # names are cosmetic; never fail the widening for them
        print(f"warning: rename skipped ({e})", file=sys.stderr)
    font.save(dst)
    print(f"widened x{factor}: {src} -> {dst}")


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    widen(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 1.55)
