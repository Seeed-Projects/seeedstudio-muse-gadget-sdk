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

# Regenerates components/muse/fonts/muse_font_cjk_noto_16.c: Noto Sans SC
# Medium at 16 px, 4 bpp, for CJK punctuation, kana, the 6763 hanzi of GB2312
# and the fullwidth forms. Needs curl, python3 and npx.
set -eu

HERE="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$HERE/components/muse/fonts/muse_font_cjk_noto_16.c"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# The font falls back to the fonts partition's full CJK font
# (components/muse/muse_dyn_font.c) for what it lacks.
slot_fallback() {
    python3 -c '
import sys
src = sys.stdin.read()
decl = "/*Initialize a public general font descriptor*/\n"
for old in ("    .fallback = NULL,\n", decl):
    if src.count(old) != 1:
        sys.exit("lv_font_conv output changed: no single %r" % old)
src = src.replace("    .fallback = NULL,\n", "    .fallback = &muse_dyn_font_slot,\n")
src = src.replace(decl, "/*The fonts partition\x27s full CJK font (muse_dyn_font.c)*/\n"
                        "extern lv_font_t muse_dyn_font_slot;\n\n" + decl)
sys.stdout.write(src)'
}

curl -fsSL -o "$TMP/noto.otf" \
    "https://github.com/notofonts/noto-cjk/raw/main/Sans/SubsetOTF/SC/NotoSansSC-Medium.otf"
HANZI=$(python3 -c '
cps = set()
for hi in range(0xB0, 0xF8):
    for lo in range(0xA1, 0xFF):
        try:
            cps.add(ord(bytes([hi, lo]).decode("gb2312")))
        except UnicodeDecodeError:
            pass
print(",".join(hex(c) for c in sorted(cps)))')
npx -y lv_font_conv@1.5.3 --font "$TMP/noto.otf" --size 16 --bpp 4 \
    --format lvgl --lv-font-name muse_font_cjk_noto_16 --no-compress \
    -r 0x3000-0x30FF -r 0xFF00-0xFFEF -r "$HANZI" -o "$TMP/font.c"
sed -e 's|#include "lvgl/lvgl.h"|#include "lvgl.h"|' -e "s|$TMP/||g" "$TMP/font.c" | slot_fallback > "$OUT"
echo "wrote $OUT"
