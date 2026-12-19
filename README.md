# SenseCAP Watcher 日本語ファームウェア

Seeed Studio の Muse Gadget SDK をフォークし、**SenseCAP Watcher 専用の日本語版**にしたものです。

- UI の全文字列（271件）を日本語化。設定画面も含みます
- 埋め込みフォントに無い漢字も、フラッシュに置いた完全なフォント（Noto Sans CJK JP 28px、約22,500字）を起動時に読み込んで表示します。豆腐になりません
- 個人用カスタム（リングメニュー等）は含みません

対応機種は **SenseCAP Watcher（W1）** のみです。他のボードでは動作確認していません。
英語の説明は [README.en.md](README.en.md)、上流リポジトリは [Seeed-Projects/seeedstudio-muse-gadget-sdk](https://github.com/Seeed-Projects/seeedstudio-muse-gadget-sdk) を参照してください。

## 用意するもの

- SenseCAP Watcher（W1）
- PC（Linux で確認。ESP-IDF が動く環境なら可）
- USB-C ケーブル
- ESP-IDF **v6.0.3**（バージョンが違うとビルドできません）

## 手順

### 1. 取得

```sh
git clone -b feat/ja-watcher https://github.com/motoki-kentaro/seeedstudio-muse-gadget-sdk.git
cd seeedstudio-muse-gadget-sdk
```

### 2. 購入時の状態をバックアップする（最初に必ず）

書き込みを始める前に、工場出荷時のフラッシュ内容をバックアップしてください。個体識別データ（nvsfactory）が入っていて、消すと復旧できません。

```sh
python3 esp32/tools/flash_backup.py watcher --chip esp32s3 -p <シリアルポート> --paced
```

`~/.local/share/muse-gadgets/backups/` に `watcher-<MACアドレス>.bin` が保存されます（自分だけが読める権限になります）。このファイルには個体固有の情報が含まれるので、公開したりリポジトリに入れたりしないでください。

### 3. ビルド

```sh
cd esp32
. <ESP-IDF v6.0.3 のパス>/export.sh
tools/muse/board.sh build watcher
```

このブランチでは日本語とフォント読み込みが最初から有効になっています。追加の設定は要りません。
成果物は `esp32/build-muse-sensecap-watcher/` にできます。

### 4. フォントイメージの生成

```sh
esp32/tools/muse/gen_cjk_bin_font.sh
```

`esp32/build-fonts/muse_font_cjk_jp_28.img`（約8MB）ができます。
実行には `lv_font_conv`（npm）と Noto Sans CJK JP の OTF が必要です。スクリプト内のパスを環境に合わせて直してください。

### 5. 書き込み

Watcher を USB で接続し、シリアルポート（ESP32-S3 側。デバイスは2つのポートとして見えます）を指定して書き込みます。
書き込みには SDK 付属の paced esptool を使ってください（通常の esptool では失敗することがあります）。

| 書き込むもの | オフセット | ファイル |
|---|---|---|
| ブートローダ | 0x0 | `bootloader/bootloader.bin` |
| パーティション表 | 0x10000 | `partition_table/partition-table.bin` |
| OTA 初期データ | 0x1d000 | `ota_data_initial.bin` |
| アプリ | 0x20000 | `muse-gadget.bin` |
| フォント | 0x1000000 | `build-fonts/muse_font_cjk_jp_28.img` |

（ファイルは `esp32/build-muse-sensecap-watcher/` の中。フォントイメージだけ `esp32/build-fonts/`）

**注意**

- **フル消去（erase-flash）は絶対にしないでください。** 工場出荷データ（nvsfactory）が消えて復旧できなくなります
- ブートローダも必ず一緒に書き込んでください。フォント読み込みに必要な設定がブートローダ側にあります。アプリだけ書き換えるとフォントが読み込まれません
- フォントを書き込まなくても起動します。その場合は埋め込みフォントだけの表示になります（無い字は豆腐になります）

### 6. 初回起動

起動すると日本語UIで立ち上がります。あとは通常の Muse Gadget と同じく、Muse アプリからペアリングしてください。
Muse Gadget としての登録方法は以下の Wiki を参照してください。
https://wiki.seeedstudio.com/ja/sensecap_watcher_for_muse/
起動ログに `muse_dyn_font: loaded the "fonts" partition's font` と出ればフォント読み込み成功です。

### 自分のアバターにする（任意）

アバターは `esp32/components/muse/avatar/muse_pixel.c` にある 64×64 ドット絵レンダラです。自分の Muse のアバターから作り直せます。

Watcher を USB でつないだ状態で：

```sh
cd esp32
python3 tools/muse/avatar.py
```

ボード経由で自分の Muse にアバターの描き直しを頼み、検証（ホスト側ビルドとアニメーション確認）を通ったら、ファームウェアをビルドして書き込むところまで自動でやります。

- 変更したいとき：`python3 tools/muse/avatar.py --edit "耳を大きくして目を緑に"` のように指示
- 既定のアバターに戻すとき：`python3 tools/muse/avatar.py --restore default`
- このファイルは git 管理対象外です。自分のアバターは自分の手元にだけ残ります

詳しくは上流の `esp32/tools/muse/AVATAR_RECIPE.md` を参照してください。

## ライセンス

本家に準じます（Apache License 2.0）。フォントは Noto Sans CJK（SIL Open Font License 1.1）です。
