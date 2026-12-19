#!/bin/sh
# Copyright (c) Meta Platforms, Inc. and affiliates.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# Makes the fonts partition's image (partitions_muse_32mb.csv, 0x1000000):
# Noto Sans JP Medium at 16 px, 4 bpp, as an LVGL .bin font, for
# components/muse/muse_dyn_font.c to load at boot as the last fallback of the
# Japanese UI fonts and the captions' Noto CJK. It holds general punctuation
# and symbols (U+2000-2FFF), CJK punctuation and kana (U+3000-30FF), every CJK
# Unified Ideograph (U+4E00-9FFF), the fullwidth forms (U+FF00-FFEF) and every
# other glyph the Japanese tables in components/muse/muse_lang.c use.
#
# The image is an 8-byte header ("KTF1", then the .bin font's size as a
# uint32, little-endian), the .bin font, then Noto's notice and the SIL Open
# Font License 1.1 as text, which the loader doesn't read. Write it with
#   python3 tools/muse/paced_esptool.py -p PORT write-flash 0x1000000 IMAGE
#
# Usage: tools/muse/gen_cjk_bin_font.sh [IMAGE]
# (default build-fonts/muse_font_cjk_jp_28.img, from esp32/). Needs curl,
# shasum, python3 and npx.
set -eu

HERE="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:-$HERE/build-fonts/muse_font_cjk_jp_28.img}"
LICENSE="$HERE/components/muse/fonts/LICENSE-noto-cjk.txt"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PART_SIZE=$((0xC00000))   # partitions_muse_32mb.csv: fonts

# Noto Sans CJK JP Medium, the full Japanese OTF rather than the SubsetOTF
# that gen_ja_font.sh uses: the subset holds 12747 of U+4E00-9FFF's 20992
# code points, this one all but the newest 16. The same fixed noto-cjk commit
# as gen_ja_font.sh; anything else that comes back stops the script.
COMMIT=f8d157532fbfaeda587e826d4cd5b21a49186f7c
SHA256=dd523e580e3413c480b2d701bf64e534c20f8419e3cfb6a44c2bdcd8d2a6c052
curl -fsSL -o "$TMP/noto.otf" \
    "https://github.com/notofonts/noto-cjk/raw/$COMMIT/Sans/OTF/Japanese/NotoSansCJKjp-Medium.otf"
echo "$SHA256  $TMP/noto.otf" | shasum -a 256 -c - >/dev/null || {
    echo "NotoSansCJKjp-Medium.otf: SHA-256 is not $SHA256; not writing the font" >&2
    exit 1
}

# Every non-ASCII glyph in the Japanese tables' translations, as
# gen_ja_font.sh takes them, plus the degree sign and the ellipsis. Then the
# glyphs the font lacks in each range, reported before converting.
UI_GLYPHS=$(python3 - "$HERE/components/muse/muse_lang.c" "$TMP/noto.otf" <<'PYEOF'
import re, struct, sys

src = open(sys.argv[1], encoding="utf-8").read()
ja = src[src.index("#elif CONFIG_MUSE_UI_LANG_JA"):src.index("#endif /* language tables */")]
ui = {0xB0, 0x2026}
for entry in re.findall(r"\{ (.*?)\},", ja, re.S):
    strings = re.findall(r'"((?:[^"\\]|\\.)*)"', entry)
    for text in strings[1:]:
        ui.update(ord(c) for c in text if ord(c) > 0x7E)

def cmap(path):
    """The code points an OpenType font maps (its cmap's format 4 and 12 subtables)."""
    d = open(path, "rb").read()
    tables = struct.unpack(">H", d[4:6])[0]
    off = next(struct.unpack(">I", d[12 + 16 * i + 8:12 + 16 * i + 12])[0]
               for i in range(tables) if d[12 + 16 * i:12 + 16 * i + 4] == b"cmap")
    cps = set()
    for i in range(struct.unpack(">H", d[off + 2:off + 4])[0]):
        t = off + struct.unpack(">I", d[off + 8 + 8 * i:off + 12 + 8 * i])[0]
        fmt = struct.unpack(">H", d[t:t + 2])[0]
        if fmt == 12:
            for g in range(struct.unpack(">I", d[t + 12:t + 16])[0]):
                start, end, _ = struct.unpack(">III", d[t + 16 + 12 * g:t + 28 + 12 * g])
                cps.update(range(start, end + 1))
        elif fmt == 4:
            seg = struct.unpack(">H", d[t + 6:t + 8])[0] // 2
            ends = struct.unpack(">%dH" % seg, d[t + 14:t + 14 + 2 * seg])
            starts = struct.unpack(">%dH" % seg, d[t + 16 + 2 * seg:t + 16 + 4 * seg])
            for start, end in zip(starts, ends):
                if start != 0xFFFF:
                    cps.update(range(start, end + 1))
    return cps

def spans(cps):
    out, run = [], []
    for c in sorted(cps):
        if run and c == run[-1] + 1:
            run.append(c)
        else:
            if run:
                out.append(run)
            run = [c]
    if run:
        out.append(run)
    return " ".join("U+%04X" % r[0] if len(r) == 1 else "U+%04X-%04X" % (r[0], r[-1]) for r in out)

have = cmap(sys.argv[2])
for name, lo, hi in (("General punctuation and symbols", 0x2000, 0x2FFF),
                     ("CJK punctuation and kana", 0x3000, 0x30FF),
                     ("CJK Unified Ideographs", 0x4E00, 0x9FFF),
                     ("Fullwidth forms", 0xFF00, 0xFFEF)):
    rng = set(range(lo, hi + 1))
    missing = rng - have
    line = "%s U+%04X-%04X: %d of %d in the font" % (name, lo, hi, len(rng) - len(missing), len(rng))
    # The ideographs and kana are the point: name each one missing there.
    if missing and (hi - lo < 0x1000 and lo >= 0x3000 or lo == 0x4E00):
        line += "; missing " + spans(missing)
    print(line, file=sys.stderr)
missing = ui - have
print("UI tables' glyphs: %d of %d in the font%s" % (len(ui) - len(missing), len(ui),
      "; missing " + spans(missing) if missing else ""), file=sys.stderr)
print(",".join(hex(c) for c in sorted(ui)))
PYEOF
)

npx -y lv_font_conv@1.5.3 --font "$TMP/noto.otf" --size 28 --bpp 4 \
    --format bin --no-compress \
    -r 0x2000-0x2FFF -r 0x3000-0x30FF -r 0x4E00-0x9FFF -r 0xFF00-0xFFEF \
    -r "$UI_GLYPHS" -o "$TMP/font.bin"

mkdir -p "$(dirname "$OUT")"
python3 - "$TMP/font.bin" "$LICENSE" "$OUT" "$PART_SIZE" "$COMMIT" <<'PYEOF'
import struct, sys

font_path, license_path, out, part_size, commit = sys.argv[1:6]
font = open(font_path, "rb").read()
if font[4:8] != b"head":
    sys.exit("lv_font_conv's output isn't an LVGL .bin font")
notice = ("\n\nNoto Sans CJK JP Medium (https://github.com/notofonts/noto-cjk, commit %s),\n"
          "an unaltered subset converted for LVGL by tools/muse/gen_cjk_bin_font.sh.\n"
          "(c) 2014-2021 Adobe (http://www.adobe.com/).\n"
          "Licensed under the SIL Open Font License 1.1:\n\n" % commit).encode()
image = b"KTF1" + struct.pack("<I", len(font)) + font + notice + open(license_path, "rb").read()
if len(image) > int(part_size):
    sys.exit("the image is %d bytes, more than the fonts partition's %d" % (len(image), int(part_size)))
open(out, "wb").write(image)
print("wrote %s: %d bytes (font %d), %.1f%% of the %d-byte fonts partition"
      % (out, len(image), len(font), 100.0 * len(image) / int(part_size), int(part_size)))
PYEOF
