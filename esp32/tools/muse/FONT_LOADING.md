# Loading a full CJK font from flash at boot

The UI's built-in CJK fonts are subsets: characters outside the subset render
as boxes. On boards with spare flash, a complete font can be kept in a
dedicated `fonts` partition and loaded at boot instead; it then acts as the
last fallback behind the built-in Japanese and CJK fonts, so any character it
contains renders in the same Noto Sans face.

The loader is `components/muse/muse_dyn_font.c`. It is compiled in only when
the Japanese UI or the Noto CJK caption font is selected, and it is harmless
when unused: with no `fonts` partition, an empty one, or an unreadable image,
the UI keeps its built-in fonts and nothing changes.

## The font image

`tools/muse/gen_cjk_bin_font.sh` builds the image: Noto Sans CJK JP Medium,
28 px, 4 bpp, the full CJK Unified Ideographs block plus kana, fullwidth and
symbol ranges (about 22,500 glyphs, about 8 MB), as an LVGL `.bin` font with
an 8-byte header (`KTF1` magic, then the font size) and the font's OFL license
text appended. Write it to the partition offset with the usual flashing tool,
for example:

```
python3 tools/muse/paced_esptool.py -p PORT write-flash 0x1000000 build-fonts/muse_font_cjk_jp_28.img
```

## Enabling it (SenseCAP Watcher, 32 MB flash)

Everything is opt-in through sdkconfig; a stock build is unchanged.

1. Use a partition table with a `fonts` data partition.
   `partitions_muse_32mb.csv` is the stock 16 MB table plus a 12 MB `fonts`
   partition at 0x1000000; select it with
   `CONFIG_PARTITION_TABLE_CUSTOM_FILENAME="partitions_muse_32mb.csv"`.
2. Let LVGL see the memory-mapped font:
   `CONFIG_LV_USE_FS_MEMFS=y` and `CONFIG_LV_FS_MEMFS_LETTER=77` (`'M'`).
3. Mapping flash past 16 MB on quad flash needs 32-bit cache addressing, an
   experimental bootloader option:
   `CONFIG_IDF_EXPERIMENTAL_FEATURES=y` and
   `CONFIG_BOOTLOADER_CACHE_32BIT_ADDR_QUAD_FLASH=y`.
   The bootloader changes, so flash it too, not just the app. (A `fonts`
   partition below 16 MB does not need this.)
4. For Japanese, also select the language as usual
   (`CONFIG_MUSE_UI_LANG_JA=y`, optionally `CONFIG_MUSE_CJK_FONT_NOTO=y`).

At boot the log shows either
`muse_dyn_font: loaded the "fonts" partition's font: ... bytes, line height ...`
or a warning naming the step that failed, with the built-in fonts still in
use. Changing the gadget's owner never erases the `fonts` partition.
