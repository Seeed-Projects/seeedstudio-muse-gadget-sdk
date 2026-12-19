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

# Regenerates components/muse/fonts/muse_font_ja_<px>.c: Noto Sans JP Medium
# subsets holding only the glyphs the Japanese tables in
# components/muse/muse_lang.c use, plus the degree sign and the ellipsis the
# settings pages draw, at Montserrat's menu sizes and at 23 px for the panel
# type sets' title and label roles. muse_lang_montserrat() makes each the
# fallback of LVGL's font of its size, and each falls back to the fonts
# partition's full CJK font. Needs curl, shasum, python3 and npx.
set -eu

HERE="$(cd "$(dirname "$0")/../.." && pwd)"
FONTS="$HERE/components/muse/fonts"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Noto Sans JP Medium, from the same fixed noto-cjk commit as
# gen_cjk_noto_font.sh; anything else that comes back stops the script
# before it writes a font.
COMMIT=f8d157532fbfaeda587e826d4cd5b21a49186f7c
SHA256=f396a3b57256e4515be9cb41f7aac54766d654890082a9f1b5c2451b5c093d8a
curl -fsSL -o "$TMP/noto.otf" \
    "https://github.com/notofonts/noto-cjk/raw/$COMMIT/Sans/SubsetOTF/JP/NotoSansJP-Medium.otf"
echo "$SHA256  $TMP/noto.otf" | shasum -a 256 -c - >/dev/null || {
    echo "NotoSansJP-Medium.otf: SHA-256 is not $SHA256; not writing fonts" >&2
    exit 1
}

# Every non-ASCII glyph in the Japanese tables' translations (the second
# string of each entry; the LV_SYMBOL entries' text included), plus the
# degree sign and the ellipsis.
GLYPHS=$(python3 - "$HERE/components/muse/muse_lang.c" <<'PYEOF'
import re, sys
src = open(sys.argv[1], encoding="utf-8").read()
ja = src[src.index("#elif CONFIG_MUSE_UI_LANG_JA"):src.index("#endif /* language tables */")]
cps = {0xB0, 0x2026}
for entry in re.findall(r"\{ (.*?)\},", ja, re.S):
    strings = re.findall(r'"((?:[^"\\]|\\.)*)"', entry)
    for text in strings[1:]:
        cps.update(ord(c) for c in text if ord(c) > 0x7E)
print(",".join(hex(c) for c in sorted(cps)))
PYEOF
)

# Each font falls back to the fonts partition's full CJK font
# (components/muse/muse_dyn_font.c) for what its subset lacks.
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

for PX in 12 14 16 20 23 28; do
    OUT="$FONTS/muse_font_ja_$PX.c"
    npx -y lv_font_conv@1.5.3 --font "$TMP/noto.otf" --size "$PX" --bpp 4 \
        --format lvgl --lv-font-name "muse_font_ja_$PX" --no-compress \
        -r "$GLYPHS" -o "$TMP/font.c"
    # Noto's notice, above lv_font_conv's own header.
    { cat <<'EOF'
/*
 * Noto Sans JP Medium from Noto Sans CJK
 * (https://github.com/notofonts/noto-cjk), an unaltered subset converted for
 * LVGL by tools/muse/gen_ja_font.sh.
 * © 2014-2021 Adobe (http://www.adobe.com/).
 * Licensed under the SIL Open Font License 1.1; see LICENSE-noto-cjk.txt.
 */

EOF
      sed -e 's|#include "lvgl/lvgl.h"|#include "lvgl.h"|' -e "s|$TMP/||g" "$TMP/font.c" | slot_fallback; } > "$OUT"
    echo "wrote $OUT"
done
