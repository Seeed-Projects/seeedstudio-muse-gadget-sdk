# Muse Gadget SDK（日本語フォーク）

Seeed Studio の [Muse Gadget SDK](https://github.com/Seeed-Projects/seeedstudio-muse-gadget-sdk) のフォークです。
本家に日本語UIと、フラッシュからフォントを読み込む仕組みを足しています。

## 本家との違い

### 日本語UI（i18n）

- UI言語として日本語（JA）を追加。設定画面を含む全271文字列を翻訳
- 埋め込みCJKフォントを日本語サブセット（常用漢字＋人名用漢字＋かな・全角記号）に差し替え
- 有効化：`CONFIG_MUSE_UI_LANG_JA=y`（任意で `CONFIG_MUSE_CJK_FONT_NOTO=y`）

### 動的フォントロード

- 専用の `fonts` パーティションに置いた完全なCJKフォント（.bin形式）を起動時に読み込み、埋め込みフォントの最終フォールバックとして使う
- サブセットに無い漢字も豆腐にならず、同じNoto Sansの字形で表示される
- 既定では無効（opt-in）。有効化手順とフォントイメージの作り方は
  [esp32/tools/muse/FONT_LOADING.md](esp32/tools/muse/FONT_LOADING.md) を参照

## ブランチ

| ブランチ | 内容 |
|---|---|
| `feat/ja-fontload` | バニラ＋日本語化＋動的フォントロード（機能のみ・全てopt-in）。上流へのPR用 |
| `feat/ui-lang-ja` | 日本語化のみ |


## ビルド（ESP32 / SenseCAP Watcher）

ESP-IDF v6.0.3 が必要です。

```sh
cd esp32
. <esp-idf>/export.sh
tools/muse/board.sh build watcher
```

## ライセンス

本家に準じます。フォントは Noto Sans CJK（SIL Open Font License 1.1）を使用しています。
