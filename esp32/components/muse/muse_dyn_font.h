/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

#pragma once

#include <stdbool.h>

#include "lvgl.h"
#include "sdkconfig.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Built with the fonts that fall back to it: the Japanese UI's subsets and the
 * captions' Noto CJK. */
#define MUSE_DYN_FONT (CONFIG_MUSE_UI_LANG_JA || CONFIG_MUSE_CJK_FONT_NOTO)

/*
 * The last fallback of the Japanese UI fonts (muse_font_ja_<px>) and of the
 * captions' Noto CJK (muse_font_cjk_noto_16): a full CJK font, Noto Sans JP
 * Medium at 16 px, loaded from the fonts partition (partitions_muse_32mb.csv)
 * by muse_dyn_font_load(). Until then, and when there's no font to load, it
 * holds the built-in Noto CJK if the build has it, else no glyphs at all.
 * Its own fallback is always NULL.
 */
extern lv_font_t muse_dyn_font_slot;

/*
 * Loads the fonts partition's font into muse_dyn_font_slot: its 8-byte header
 * ("KTF1", then the font's size, uint32 little-endian) and the LVGL .bin font
 * after it (tools/muse/gen_cjk_bin_font.sh). Glyph bitmaps stay in flash,
 * memory-mapped, and are read as they're drawn. Needs LVGL running (after the
 * board's display_start()) with the LVGL lock held, and LV_USE_FS_MEMFS.
 * Returns whether the partition's font is in the slot. Any failure leaves the
 * built-in fallback and is logged; none stops the boot. Only the first call
 * does anything.
 */
bool muse_dyn_font_load(void);

#ifdef __cplusplus
}
#endif
