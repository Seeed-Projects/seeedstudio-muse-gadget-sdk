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

/* The fonts partition's CJK font as the last fallback of the UI's Japanese and
 * CJK fonts (muse_dyn_font.h). */

#include "muse_dyn_font.h"

#include <inttypes.h>
#include <stdint.h>
#include <string.h>

#include "esp_log.h"
#include "esp_partition.h"

static const char *TAG = "muse_dyn_font";

#define FONT_LABEL "fonts"
#define HDR_MAGIC "KTF1"
#define HDR_SIZE 8

/* No glyphs: the slot before anything is put in it, on a build without the
 * built-in Noto CJK. Its bitmap is never asked for. */
static bool no_glyph_dsc(const lv_font_t *font, lv_font_glyph_dsc_t *dsc, uint32_t letter, uint32_t next)
{
    (void)font;
    (void)dsc;
    (void)letter;
    (void)next;
    return false;
}

static const void *no_glyph_bitmap(lv_font_glyph_dsc_t *dsc, lv_draw_buf_t *buf)
{
    (void)dsc;
    (void)buf;
    return NULL;
}

lv_font_t muse_dyn_font_slot = {
    .get_glyph_dsc = no_glyph_dsc,
    .get_glyph_bitmap = no_glyph_bitmap,
    .line_height = 16,
    .base_line = 2,
    .fallback = NULL,
};

#if CONFIG_MUSE_CJK_FONT_NOTO
LV_FONT_DECLARE(muse_font_cjk_noto_16)
#endif

/* The built-in fallback: a copy of the captions' Noto CJK, whose own fallback
 * is this slot, so the copy's is NULL. */
static void use_builtin(void)
{
#if CONFIG_MUSE_CJK_FONT_NOTO
    muse_dyn_font_slot = muse_font_cjk_noto_16;
    muse_dyn_font_slot.fallback = NULL;
#endif
}

#if LV_USE_FS_MEMFS
/* The partition's font, or NULL with the reason logged. The mapping stays for
 * as long as the font is used: for good once it loads. */
static lv_font_t *load_partition(uint32_t *size_out)
{
    const esp_partition_t *part =
        esp_partition_find_first(ESP_PARTITION_TYPE_DATA, ESP_PARTITION_SUBTYPE_ANY, FONT_LABEL);
    if (!part) {
        ESP_LOGI(TAG, "no \"%s\" partition: built-in fonts only", FONT_LABEL);
        return NULL;
    }
    uint8_t hdr[HDR_SIZE];
    esp_err_t err = esp_partition_read(part, 0, hdr, sizeof(hdr));
    if (err != ESP_OK) {
        ESP_LOGW(TAG, "reading the font header: %s", esp_err_to_name(err));
        return NULL;
    }
    if (memcmp(hdr, HDR_MAGIC, 4) != 0) {
        ESP_LOGW(TAG, "\"%s\" partition holds no font (no %s header)", FONT_LABEL, HDR_MAGIC);
        return NULL;
    }
    uint32_t size = (uint32_t)hdr[4] | (uint32_t)hdr[5] << 8 | (uint32_t)hdr[6] << 16 | (uint32_t)hdr[7] << 24;
    if (size == 0 || size > part->size - HDR_SIZE) {
        ESP_LOGW(TAG, "font size %" PRIu32 " doesn't fit the %" PRIu32 "-byte partition", size, part->size);
        return NULL;
    }
    /* Only the header and the font: the whole partition could be more of the
     * address space than is left for flash mappings. */
    const void *map;
    esp_partition_mmap_handle_t handle;
    err = esp_partition_mmap(part, 0, HDR_SIZE + size, ESP_PARTITION_MMAP_DATA, &map, &handle);
    if (err != ESP_OK) {
        ESP_LOGW(TAG, "mapping %" PRIu32 " bytes of the font: %s", HDR_SIZE + size, esp_err_to_name(err));
        return NULL;
    }
    const uint8_t *bin = (const uint8_t *)map + HDR_SIZE;
    if (size < 8 || memcmp(bin + 4, "head", 4) != 0) {   /* an LVGL .bin starts with its "head" table */
        ESP_LOGW(TAG, "the font after the header isn't an LVGL .bin font");
        esp_partition_munmap(handle);
        return NULL;
    }
    lv_binfont_dsc_t dsc = {
        .path = NULL,
        .buffer = bin,
        .buffer_size = size,
        .dynamic_glyph_load = true,   /* bitmaps stay in flash; only the glyph table is in RAM */
    };
    lv_font_t *font = lv_binfont_create_ex(&dsc);
    if (!font) {
        ESP_LOGW(TAG, "LVGL couldn't load the %" PRIu32 "-byte font", size);
        esp_partition_munmap(handle);
        return NULL;
    }
    *size_out = size;
    return font;
}
#endif

bool muse_dyn_font_load(void)
{
    static bool s_done;
    static bool s_loaded;
    if (s_done) {
        return s_loaded;
    }
    s_done = true;
    use_builtin();
#if LV_USE_FS_MEMFS
    uint32_t size = 0;
    lv_font_t *font = load_partition(&size);
    if (font) {
        /* The slot is a copy: the fonts that fall back to it point at it,
         * and the loaded font itself is never freed. */
        muse_dyn_font_slot = *font;
        muse_dyn_font_slot.fallback = NULL;
        s_loaded = true;
        ESP_LOGI(TAG, "loaded the \"%s\" partition's font: %" PRIu32 " bytes, line height %d", FONT_LABEL, size,
                 (int)muse_dyn_font_slot.line_height);
    }
#else
    ESP_LOGD(TAG, "LV_USE_FS_MEMFS is off: built-in fonts only");
#endif
    return s_loaded;
}
